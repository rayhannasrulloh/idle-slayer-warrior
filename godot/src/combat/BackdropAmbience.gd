class_name BackdropAmbience
extends Node2D
## Keeps the backdrop moving while the hero stands and fights: clouds drift and
## each zone has its own particles. Display only: it has its own RNG and never
## touches the combat state, so seeded runs do not change.

const AREA := Vector2(360.0, 240.0)
const CLOUD_SPEED: float = 5.0
const SCROLL_FACTOR: float = 0.7
const BOLT_SEC: float = 0.22

## count, vel = base drift, jitter = random extra drift, sway = sideways px,
## size, colors, blink = fades in and out, streak = drawn as a falling line.
const ZONES := {
	"bg_meadow": {"count": 14, "vel": Vector2(-9, 5), "jitter": 4.0, "sway": 5.0, "size": Vector2(2, 1), "colors": [Color("f5f7ff"), Color("fce47e"), Color("f0bfa0")]},
	"bg_hollow": {"count": 18, "vel": Vector2(2, -3), "jitter": 5.0, "sway": 9.0, "size": Vector2(2, 2), "colors": [Color("fce47e"), Color("8ec763")], "blink": true},
	"bg_ridge": {"count": 24, "vel": Vector2(9, -22), "jitter": 9.0, "sway": 4.0, "size": Vector2(1, 2), "colors": [Color("f27c3d"), Color("fce47e"), Color("d14045")], "blink": true},
	"bg_keep": {"count": 12, "vel": Vector2(-3, -5), "jitter": 4.0, "sway": 6.0, "size": Vector2(1, 1), "colors": [Color("e86be2"), Color("9b42b8")], "blink": true},
	"bg_frostfang": {"count": 40, "vel": Vector2(-13, 24), "jitter": 10.0, "sway": 5.0, "size": Vector2(1, 1), "colors": [Color("f5f7ff"), Color("dfe2f0")]},
	"bg_sunken": {"count": 16, "vel": Vector2(0, -19), "jitter": 8.0, "sway": 3.0, "size": Vector2(2, 2), "colors": [Color("70c7e8"), Color("dfe2f0")]},
	"bg_stormspire": {"count": 34, "vel": Vector2(-60, 230), "jitter": 40.0, "sway": 0.0, "size": Vector2(1, 6), "colors": [Color(0.71, 0.69, 0.79, 0.55)], "streak": true, "bolts": true},
	"bg_abyssal": {"count": 22, "vel": Vector2(-4, -14), "jitter": 7.0, "sway": 5.0, "size": Vector2(1, 1), "colors": [Color("d14045"), Color("f27c3d")], "blink": true},
}

var _spec: Dictionary = {}
var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _phase := PackedFloat32Array()
var _time: float = 0.0
var _cloud_x: float = 0.0
var _clouds: TextureRect = null
var _rng := RandomNumberGenerator.new()
var _bolt := PackedVector2Array()
var _bolt_left: float = 0.0
var _next_bolt: float = 3.0
var _still: bool = false


func _ready() -> void:
	_clouds = get_node_or_null("../ParallaxClouds") as TextureRect


func set_zone(bg_id: String) -> void:
	_spec = ZONES.get(bg_id, {})
	_bolt_left = 0.0
	if _clouds != null:
		var path: String = "res://assets/sprites/backgrounds/%s_clouds.png" % bg_id
		_clouds.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	var n: int = int(_spec.get("count", 0))
	_pos.resize(n)
	_vel.resize(n)
	_phase.resize(n)
	var jitter: float = float(_spec.get("jitter", 0.0))
	for i in range(n):
		_pos[i] = Vector2(_rng.randf() * AREA.x, _rng.randf() * AREA.y)
		_vel[i] = (_spec["vel"] as Vector2) + Vector2(_rng.randf_range(-jitter, jitter), _rng.randf_range(-jitter, jitter) * 0.6)
		_phase[i] = _rng.randf() * TAU
	queue_redraw()


## The world moved left under the hero by `dist` ground pixels.
func scroll(dist: float) -> void:
	_cloud_x = fmod(_cloud_x + dist * 0.05, AREA.x)
	for i in range(_pos.size()):
		_pos[i].x -= dist * SCROLL_FACTOR


func _process(delta: float) -> void:
	if GameSettings.reduce_motion:
		if _clouds != null:
			_clouds.position.x = -floorf(_cloud_x)  # still follows the hero's walk
		if not _still:
			_still = true
			queue_redraw()  # clears the last particles
		return
	_still = false
	_time += delta
	_cloud_x = fmod(_cloud_x + delta * CLOUD_SPEED, AREA.x)
	if _clouds != null:
		_clouds.position.x = -floorf(_cloud_x)
	for i in range(_pos.size()):
		var p: Vector2 = _pos[i] + _vel[i] * delta
		_pos[i] = Vector2(fposmod(p.x, AREA.x), fposmod(p.y, AREA.y))
	if bool(_spec.get("bolts", false)):
		_bolt_left -= delta
		_next_bolt -= delta
		if _next_bolt <= 0.0:
			_next_bolt = _rng.randf_range(4.0, 9.0)
			_strike()
	queue_redraw()


func _strike() -> void:
	# A thin bolt, never a full-screen flash: flashes are unsafe for some players.
	_bolt_left = BOLT_SEC
	_bolt.clear()
	var p := Vector2(_rng.randf_range(60.0, 330.0), 18.0)
	while p.y < 150.0:
		_bolt.append(p.floor())
		p += Vector2(_rng.randf_range(-11.0, 11.0), _rng.randf_range(7.0, 16.0))


func _draw() -> void:
	if _spec.is_empty() or GameSettings.reduce_motion:
		return
	if _bolt_left > 0.0 and _bolt.size() > 1:
		draw_polyline(_bolt, Color("e6a835"), 3.0)
		draw_polyline(_bolt, Color("f5f7ff"), 1.0)
	var colors: Array = _spec["colors"]
	var size: Vector2 = _spec["size"]
	var sway: float = float(_spec["sway"])
	var blink: bool = bool(_spec.get("blink", false))
	for i in range(_pos.size()):
		var c: Color = colors[i % colors.size()]
		if blink:
			c.a = 0.25 + 0.75 * absf(sin(_time * 1.3 + _phase[i]))
		var at := Vector2(_pos[i].x + sin(_time * 1.1 + _phase[i]) * sway, _pos[i].y).floor()
		if bool(_spec.get("streak", false)):
			draw_line(at, at + Vector2(-size.y * 0.26, size.y), c, 1.0)
		else:
			draw_rect(Rect2(at, size), c)
