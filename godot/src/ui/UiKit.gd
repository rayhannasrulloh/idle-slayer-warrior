class_name UiKit
extends RefCounted
## Shared styles and widget builders for the code-built HUD.

var style_tab_active: StyleBoxTexture
var style_tab_inactive: StyleBoxTexture
var _style_btn: StyleBoxTexture
var style_slot: StyleBoxTexture
var style_panel: StyleBoxTexture


func _init() -> void:
	_load_styles()


func _load_styles() -> void:
	style_panel = _make_style("res://assets/sprites/ui/panel_9slice.png", 6)
	style_tab_active = _make_style("res://assets/sprites/ui/tab_active.png", 5)
	style_tab_inactive = _make_style("res://assets/sprites/ui/tab_inactive.png", 5)
	_style_btn = _make_style("res://assets/sprites/ui/btn_normal.png", 6)
	style_slot = _make_style("res://assets/sprites/ui/slot_frame.png", 5)


func _make_style(path: String, margin: float) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(path) as Texture2D
	sb.texture_margin_left = margin
	sb.texture_margin_top = margin
	sb.texture_margin_right = margin
	sb.texture_margin_bottom = margin
	return sb


func clear_container(node: Node) -> void:
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


func make_card() -> PanelContainer:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", style_slot)
	# PanelContainer defaults to STOP, which swallowed every touch drag before
	# it reached TabScroll: the tabs could not be scrolled on a phone.
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	return row


func make_btn(text_val: String, min_size: Vector2, font_sz: int = 8) -> Button:
	return _style_as_btn(Button.new(), text_val, min_size, font_sz)


## Button for repeatable upgrades: a tap acts once, holding it keeps going.
func make_hold_btn(text_val: String, min_size: Vector2, font_sz: int, on_action: Callable, on_released: Callable = Callable()) -> HoldButton:
	var btn := HoldButton.new()
	btn.on_action = on_action
	btn.on_released = on_released
	_style_as_btn(btn, text_val, min_size, font_sz)
	return btn


func _style_as_btn(btn: Button, text_val: String, min_size: Vector2, font_sz: int) -> Button:
	btn.text = text_val
	btn.custom_minimum_size = min_size
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_stylebox_override("normal", _style_btn)
	btn.add_theme_stylebox_override("hover", _style_btn)
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	return btn


func make_section_label(text_val: String) -> Label:
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49))
	lbl.text = text_val
	return lbl


func make_label(text_val: String, font_sz: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", color)
	return lbl


## First idle frame of an enemy sheet, for lists and portraits.
func enemy_portrait(enemy_id: String) -> AtlasTexture:
	var def: Dictionary = GameData.get_enemy(enemy_id)
	var tex := AtlasTexture.new()
	tex.atlas = load(str(def.get("sprite", ""))) as Texture2D
	tex.region = Rect2(0, 0, float(def.get("frame_w", 48)), float(def.get("frame_h", 40)))
	return tex
