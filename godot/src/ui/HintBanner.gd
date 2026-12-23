class_name HintBanner
extends HudPart
## First-session TIP banner (rules are in HintSystem).

const HINT_CHECK_SEC: float = 1.0
const HINT_START_DELAY_SEC: float = 3.0

var _hint_panel: Panel
var _lbl_hint: Label
var _hint_id: String = ""
var _hint_check_timer: float = HINT_START_DELAY_SEC
var _hint_target: Control
var _hint_tween: Tween


func hide_for_popup() -> void:
	if _hint_panel != null:
		_hint_panel.visible = false


func build() -> void:
	# Fixed-size panel (not a container): an autowrapping Label inside containers
	# sized itself from a zero width first and left the banner far too tall.
	# Every tip fits in two lines at this width.
	var cv: Control = hud.combat_viewport()
	_hint_panel = Panel.new()
	_hint_panel.add_theme_stylebox_override("panel", _kit.style_panel)
	# Below the toast line (y 74..96), above the fighters, so it hides no combat.
	_hint_panel.position = Vector2(8, 100)
	_hint_panel.size = Vector2(344, 62)
	_hint_panel.visible = false
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	cv.add_child(_hint_panel)

	_lbl_hint = Label.new()
	_lbl_hint.position = Vector2(8, 5)
	_lbl_hint.size = Vector2(328, 26)
	_lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_hint.clip_text = true
	_lbl_hint.add_theme_font_size_override("font_size", 8)
	_hint_panel.add_child(_lbl_hint)

	var skip_btn := _kit.make_btn("SKIP TIPS", Vector2(76, 20), 7)
	skip_btn.position = Vector2(192, 36)
	skip_btn.size = Vector2(76, 20)
	skip_btn.pressed.connect(_on_hint_skip_all)
	_hint_panel.add_child(skip_btn)
	var ok_btn := _kit.make_btn("GOT IT", Vector2(64, 20), 7)
	ok_btn.position = Vector2(272, 36)
	ok_btn.size = Vector2(64, 20)
	ok_btn.pressed.connect(_dismiss_hint)
	_hint_panel.add_child(ok_btn)


func _hint_blocked() -> bool:
	if hud.is_popup_open():
		return true
	return _combat != null and _combat.is_boss_like_mode()


func _maybe_show_hint() -> void:
	if _hint_panel == null or _state == null or HintSystem.all_seen(_state) or _hint_blocked():
		return
	var id: String = HintSystem.next_hint(_state)
	if id.is_empty():
		return
	var hint: Dictionary = HintSystem.get_hint(id)
	_hint_id = id
	refresh_text()
	_hint_panel.visible = true
	_set_hint_target(_hint_target_control(str(hint.get("target", ""))))


func refresh_text() -> void:
	if not _hint_id.is_empty():
		_lbl_hint.text = "TIP: " + Loc.t(str(HintSystem.get_hint(_hint_id).get("text", "")))


func _hint_target_control(target: String) -> Control:
	if target == "boss":
		return hud.btn_boss
	if target.begins_with("tab:"):
		return hud.tab_buttons.get(target.substr(4), null) as Control
	return null


func _set_hint_target(ctrl: Control) -> void:
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	if _hint_target != null and is_instance_valid(_hint_target):
		_hint_target.self_modulate = Color.WHITE
	_hint_target = ctrl
	if ctrl == null:
		return
	# self_modulate, because the BOSS button already uses modulate for its state.
	_hint_tween = create_tween().set_loops()
	_hint_tween.tween_property(ctrl, "self_modulate", Color(1.0, 0.85, 0.35), 0.45)
	_hint_tween.tween_property(ctrl, "self_modulate", Color.WHITE, 0.45)


func _dismiss_hint() -> void:
	if _hint_id.is_empty():
		return
	HintSystem.mark_seen(_state, _hint_id)
	_hint_id = ""
	_hint_check_timer = HINT_START_DELAY_SEC
	if _hint_panel != null:
		_hint_panel.visible = false
	_set_hint_target(null)
	SaveManager.save_game()


func _on_hint_skip_all() -> void:
	HintSystem.skip_all(_state)
	_dismiss_hint()


## The player did what the tip asks: count it as read.
func complete_for(target: String) -> void:
	if _hint_id.is_empty():
		return
	if str(HintSystem.get_hint(_hint_id).get("target", "")) == target:
		_dismiss_hint()


func _process(delta: float) -> void:
	if _hint_id.is_empty():
		_hint_check_timer -= delta
		if _hint_check_timer <= 0.0:
			_hint_check_timer = HINT_CHECK_SEC
			_maybe_show_hint()
