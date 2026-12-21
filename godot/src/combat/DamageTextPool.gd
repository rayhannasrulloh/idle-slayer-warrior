class_name DamageTextPool
extends Control
## Pooled floating damage / crit / gold / loot labels with vertical AoE stagger
## (zero instantiate/queue_free per hit).

const POOL_SIZE: int = 28
const STAGGER_WINDOW_SEC: float = 0.35
const STAGGER_DIST_X: float = 34.0
const STAGGER_STEP_Y: float = 11.0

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
			"duration": 0.68,
			"start_pos": Vector2.ZERO,
			"origin_x": 0.0,
		})


func spawn_text(world_pos: Vector2, text_val: String, color: Color, font_size: int = 10) -> void:
	ensure_initialized()
	# Count recently spawned active labels nearby so simultaneous AoE hits stack cleanly.
	var nearby: int = 0
	for other in _items:
		if bool(other["active"]) and float(other["elapsed"]) < STAGGER_WINDOW_SEC:
			if absf(float(other["origin_x"]) - world_pos.x) < STAGGER_DIST_X:
				nearby += 1

	var slot: Dictionary = {}
	for it in _items:
		if not bool(it["active"]):
			slot = it
			break
	if slot.is_empty():
		return

	var stagger_y: float = -STAGGER_STEP_Y * float(nearby % 5)
	var x_shift: float = (float(nearby % 3) - 1.0) * 10.0
	var lbl: Label = slot["label"] as Label
	lbl.text = text_val
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.position = world_pos + Vector2(-42.0 + x_shift, -14.0 + stagger_y)
	lbl.size = Vector2(84.0, 16.0)
	lbl.modulate = Color(1.0, 1.0, 1.0, 1.0)
	lbl.visible = true
	slot["active"] = true
	slot["elapsed"] = 0.0
	slot["duration"] = 0.72
	slot["start_pos"] = lbl.position
	slot["origin_x"] = world_pos.x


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
