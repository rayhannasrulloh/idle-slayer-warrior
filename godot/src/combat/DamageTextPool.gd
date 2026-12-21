class_name DamageTextPool
extends Control
## Pooled floating damage / crit / gold labels (zero instantiate/queue_free per hit).

const POOL_SIZE: int = 24

var _items: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	ensure_initialized()


func ensure_initialized() -> void:
	if not _items.is_empty():
		return
	for _i in range(POOL_SIZE):
		var lbl := Label.new()
		lbl.visible = false
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_color_override("font_outline_color", Color(0.078, 0.063, 0.122, 1.0))
		lbl.add_theme_constant_override("outline_size", 3)
		lbl.add_theme_font_size_override("font_size", 10)
		add_child(lbl)
		_items.append({
			"label": lbl,
			"active": false,
			"elapsed": 0.0,
			"duration": 0.65,
			"start_pos": Vector2.ZERO,
		})


func spawn_text(world_pos: Vector2, text_val: String, color: Color, font_size: int = 10) -> void:
	ensure_initialized()
	for it in _items:
		if not bool(it["active"]):
			var lbl: Label = it["label"] as Label
			lbl.text = text_val
			lbl.add_theme_color_override("font_color", color)
			lbl.add_theme_font_size_override("font_size", font_size)
			lbl.position = world_pos + Vector2(-28.0 + randf_range(-8.0, 8.0), -14.0)
			lbl.size = Vector2(56.0, 16.0)
			lbl.modulate = Color(1.0, 1.0, 1.0, 1.0)
			lbl.visible = true
			it["active"] = true
			it["elapsed"] = 0.0
			it["duration"] = 0.68
			it["start_pos"] = lbl.position
			return


func step(delta: float) -> void:
	for it in _items:
		if not bool(it["active"]):
			continue
		var elapsed: float = float(it["elapsed"]) + delta
		var dur: float = float(it["duration"])
		var lbl: Label = it["label"] as Label
		if elapsed >= dur:
			it["active"] = false
			lbl.visible = false
			continue
		it["elapsed"] = elapsed
		var t: float = elapsed / dur
		lbl.position = (it["start_pos"] as Vector2) + Vector2(0.0, -28.0 * t)
		lbl.modulate = Color(1.0, 1.0, 1.0, 1.0 - t * t)


func get_pool_capacity() -> int:
	return _items.size()
