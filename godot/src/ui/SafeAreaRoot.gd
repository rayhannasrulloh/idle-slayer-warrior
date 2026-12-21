class_name SafeAreaRoot
extends Control
## Portrait-first mobile root shell (base 360x640).
## - Applies DisplayServer.get_display_safe_area() insets dynamically so HUD buttons
##   never sit beneath Android camera cutouts/notches or bottom gesture bars.
## - Intercepts Android Back button (NOTIFICATION_WM_GO_BACK_REQUEST) and lets
##   child popups/tabs consume it before exiting the app.

signal back_requested

const BASE_WIDTH: float = 360.0

@onready var safe_margin: MarginContainer = $SafeMargin
@onready var content_column: Control = $SafeMargin/CenterWrap/ContentColumn

var _back_handlers: Array[Callable] = []


func _ready() -> void:
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_go_back()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_apply_safe_area()


func register_back_handler(handler: Callable) -> void:
	if not _back_handlers.has(handler):
		_back_handlers.append(handler)


func unregister_back_handler(handler: Callable) -> void:
	_back_handlers.erase(handler)


func _handle_go_back() -> void:
	# LIFO: let top-most registered popup/tab consume back press first.
	for i in range(_back_handlers.size() - 1, -1, -1):
		var handler: Callable = _back_handlers[i]
		if handler.is_valid() and bool(handler.call()):
			return
	back_requested.emit()
	if OS.has_feature("android"):
		# quit() skips NOTIFICATION_WM_CLOSE_REQUEST, so persist progress first.
		var sm: Node = get_node_or_null("/root/SaveManager")
		if sm != null:
			sm.call("save_game", "user://save.json", "close")
		get_tree().quit()


func _apply_safe_area() -> void:
	if safe_margin == null:
		return

	var win_size: Vector2i = DisplayServer.window_get_size()
	var vp_size: Vector2 = get_viewport_rect().size
	if win_size.x <= 0 or win_size.y <= 0 or vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return

	var left_px: int = 0
	var top_px: int = 0
	var right_px: int = 0
	var bottom_px: int = 0

	# Only apply OS display safe-area cutouts on mobile platforms; on desktop/web
	# DisplayServer.get_display_safe_area() returns global multi-monitor work area.
	if OS.has_feature("android") or OS.has_feature("ios"):
		var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
		if safe_rect.size.x > 0 and safe_rect.size.y > 0:
			var win_pos: Vector2i = DisplayServer.window_get_position()
			var scale_x: float = vp_size.x / float(win_size.x)
			var scale_y: float = vp_size.y / float(win_size.y)
			left_px = int(ceil(maxf(0.0, float(safe_rect.position.x - win_pos.x)) * scale_x))
			top_px = int(ceil(maxf(0.0, float(safe_rect.position.y - win_pos.y)) * scale_y))
			right_px = int(ceil(maxf(0.0, float((win_pos.x + win_size.x) - safe_rect.end.x)) * scale_x))
			bottom_px = int(ceil(maxf(0.0, float((win_pos.y + win_size.y) - safe_rect.end.y)) * scale_y))

	safe_margin.add_theme_constant_override("margin_left", left_px)
	safe_margin.add_theme_constant_override("margin_top", top_px)
	safe_margin.add_theme_constant_override("margin_right", right_px)
	safe_margin.add_theme_constant_override("margin_bottom", bottom_px)

	if content_column != null:
		var usable_w: float = maxf(0.0, vp_size.x - float(left_px + right_px))
		var usable_h: float = maxf(0.0, vp_size.y - float(top_px + bottom_px))
		content_column.custom_minimum_size = Vector2(minf(BASE_WIDTH, usable_w), minf(640.0, usable_h))
