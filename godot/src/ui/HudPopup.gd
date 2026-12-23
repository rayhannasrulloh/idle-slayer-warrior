class_name HudPopup
extends HudPart
## A HudPart that covers the screen and takes the Back button while it is open.

var _overlay: ColorRect


func is_open() -> bool:
	return _overlay != null and _overlay.visible


func on_back() -> void:
	close()


func close() -> void:
	if _overlay != null:
		_overlay.visible = false


## Dimmed overlay with a titled panel and an X button. Returns the panel's body.
func _build_frame(title_text: String, panel_size: Vector2) -> VBoxContainer:
	_overlay = ColorRect.new()
	_overlay.color = Color(0.05, 0.04, 0.09, 0.86)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.get_parent().add_child.call_deferred(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = panel_size
	panel.add_theme_stylebox_override("panel", _kit.style_panel)
	center.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	panel.add_child(body)
	var hdr := HBoxContainer.new()
	var title: Label = _kit.make_label(title_text, 11, Color(0.99, 0.89, 0.49))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var close_btn := _kit.make_btn("X", Vector2(28, 22), 8)
	close_btn.pressed.connect(close)
	hdr.add_child(close_btn)
	body.add_child(hdr)
	return body
