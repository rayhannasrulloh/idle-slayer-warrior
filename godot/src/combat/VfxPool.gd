class_name VfxPool
extends Node2D
## Pooled grayscale tintable VFX player (reuses Sprite2D nodes with zero per-hit allocs).

const POOL_SIZE: int = 24
const VFX_SPECS := {
	"slash": { "path": "res://assets/sprites/vfx/vfx_slash.png", "hframes": 4, "fps": 16.0, "offset": Vector2(0, 0) },
	"burst": { "path": "res://assets/sprites/vfx/vfx_burst.png", "hframes": 5, "fps": 14.0, "offset": Vector2(0, 0) },
	"bolt":  { "path": "res://assets/sprites/vfx/vfx_bolt.png",  "hframes": 5, "fps": 16.0, "offset": Vector2(0, -40) },
	"aura":  { "path": "res://assets/sprites/vfx/vfx_aura.png",  "hframes": 4, "fps": 10.0, "offset": Vector2(0, -8) },
}

var _items: Array[Dictionary] = []
var _tex_cache: Dictionary = {}


func _ready() -> void:
	ensure_initialized()


func ensure_initialized() -> void:
	if not _items.is_empty():
		return
	for key in VFX_SPECS.keys():
		var path: String = str(VFX_SPECS[key]["path"])
		if ResourceLoader.exists(path):
			_tex_cache[key] = load(path) as Texture2D
	for _i in range(POOL_SIZE):
		var sp := Sprite2D.new()
		sp.visible = false
		add_child(sp)
		_items.append({
			"sprite": sp,
			"active": false,
			"elapsed": 0.0,
			"fps": 16.0,
			"hframes": 4,
		})


func play(vfx_key: String, world_pos: Vector2, tint: Color = Color.WHITE, scale_val: float = 1.0) -> void:
	ensure_initialized()
	if not VFX_SPECS.has(vfx_key):
		return
	var slot: Dictionary = {}
	for it in _items:
		if not bool(it["active"]):
			slot = it
			break
	if slot.is_empty():
		return
	var spec: Dictionary = VFX_SPECS[vfx_key]
	var sp: Sprite2D = slot["sprite"] as Sprite2D
	var tex: Texture2D = _tex_cache.get(vfx_key, null) as Texture2D
	if tex == null:
		return
	sp.texture = tex
	sp.hframes = int(spec["hframes"])
	sp.frame = 0
	sp.position = world_pos + (spec["offset"] as Vector2)
	sp.scale = Vector2(scale_val, scale_val)
	sp.modulate = tint
	sp.visible = true
	slot["active"] = true
	slot["elapsed"] = 0.0
	slot["fps"] = float(spec["fps"])
	slot["hframes"] = int(spec["hframes"])


func step(delta: float) -> void:
	for it in _items:
		if not bool(it["active"]):
			continue
		var elapsed: float = float(it["elapsed"]) + delta
		it["elapsed"] = elapsed
		var sp: Sprite2D = it["sprite"] as Sprite2D
		var f: int = int(floor(elapsed * float(it["fps"])))
		if f >= int(it["hframes"]):
			it["active"] = false
			sp.visible = false
		else:
			sp.frame = f


func get_pool_capacity() -> int:
	return _items.size()
