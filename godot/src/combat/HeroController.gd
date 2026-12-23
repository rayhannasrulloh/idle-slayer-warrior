class_name HeroController
extends Node2D
## Drives hero.png tag animations and syncs WeaponPivot from `hero_anchors.json`.

const ANCHOR_PATH := "res://assets/sprites/hero/hero_anchors.json"
const HERO_TEX_PATH := "res://assets/sprites/hero/hero.png"

const TAG_RANGES := {
	"idle":     [0, 3, 6.0, true],
	"run":      [4, 7, 10.0, true],
	"attack_1": [8, 11, 14.0, false],
	"attack_2": [12, 15, 14.0, false],
	"cast":     [16, 18, 11.0, false],
	"hit":      [19, 20, 8.0, false],
}

var _sprite: Sprite2D
var _weapon_pivot: Node2D
var _weapon_sprite: Sprite2D
var _frames_meta: Array = []
var _grip: Vector2 = Vector2(5, 8)
var _tag: String = "idle"
var _tag_time: float = 0.0
var _attack_toggle: bool = false
var _weapon_id: String = ""
var _lunge: float = 0.0  # visual-only step into each swing; combat uses CombatLoop.HERO_X
var _home_x: float = NAN
var _hit_cooldown: float = 0.0


func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.position = Vector2(-24, -43)
	_sprite.hframes = 21
	add_child(_sprite)

	_weapon_pivot = Node2D.new()
	add_child(_weapon_pivot)

	_weapon_sprite = Sprite2D.new()
	_weapon_sprite.centered = false
	_weapon_pivot.add_child(_weapon_sprite)


func _ready() -> void:
	if ResourceLoader.exists(HERO_TEX_PATH):
		_sprite.texture = load(HERO_TEX_PATH) as Texture2D
	_load_anchors()
	_apply_frame(0)


func _load_anchors() -> void:
	if not FileAccess.file_exists(ANCHOR_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ANCHOR_PATH))
	if parsed is Dictionary:
		_frames_meta = parsed.get("frames", [])
		var g: Dictionary = parsed.get("weapon_grip", {"x": 5, "y": 8})
		_grip = Vector2(float(g.get("x", 5)), float(g.get("y", 8)))
		_weapon_sprite.offset = -_grip


func set_weapon(weapon_id: String) -> void:
	if _weapon_id == weapon_id:
		return
	_weapon_id = weapon_id
	var w_def: Dictionary = GameData.get_weapon(weapon_id)
	var path: String = str(w_def.get("inhand", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		_weapon_sprite.texture = load(path) as Texture2D
		_weapon_sprite.offset = -_grip


func play_tag(tag_name: String, force_restart: bool = false) -> void:
	if not TAG_RANGES.has(tag_name):
		return
	if _tag == tag_name and not force_restart:
		return
	_tag = tag_name
	_tag_time = 0.0
	_apply_frame(int(TAG_RANGES[tag_name][0]))


func play_attack() -> void:
	_attack_toggle = not _attack_toggle
	_lunge = 0.0 if GameSettings.reduce_motion else 5.0
	play_tag("attack_1" if _attack_toggle else "attack_2", true)


func play_cast() -> void:
	play_tag("cast", true)


func play_hit() -> void:
	# With a full pack several mobs land hits each second; flinching on every one
	# kept the hero white and cut off the swing. Swings and casts win, and the
	# flinch plays at most once per second.
	if _hit_cooldown > 0.0 or _tag.begins_with("attack") or _tag == "cast":
		return
	_hit_cooldown = 1.0
	play_tag("hit", true)


func step(delta: float, is_running: bool) -> void:
	_tag_time += delta
	if is_nan(_home_x):
		_home_x = position.x
	_lunge = maxf(0.0, _lunge - delta * 30.0)
	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)
	position.x = _home_x + _lunge
	var spec: Array = TAG_RANGES[_tag]
	var f0: int = int(spec[0])
	var f1: int = int(spec[1])
	var fps: float = float(spec[2])
	var looping: bool = bool(spec[3])
	var count: int = f1 - f0 + 1
	var offset: int = int(floor(_tag_time * fps))
	if not looping and offset >= count:
		play_tag("run" if is_running else "idle", true)
		return
	_apply_frame(f0 + (offset % count))


func _apply_frame(frame_idx: int) -> void:
	_sprite.frame = frame_idx
	if frame_idx >= 0 and frame_idx < _frames_meta.size():
		var f: Dictionary = _frames_meta[frame_idx]
		var ax: float = float(f.get("x", 30)) - 24.0
		var ay: float = float(f.get("y", 29)) - 43.0
		_weapon_pivot.position = Vector2(ax, ay)
		_weapon_pivot.rotation_degrees = float(f.get("angle_deg", -18.0))
