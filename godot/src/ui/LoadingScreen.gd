class_name LoadingScreen
extends Control
## Initial dark-fantasy pixel-art loading screen (portrait 360x640).
## Asynchronously loads `SafeAreaRoot.tscn` via ResourceLoader.load_threaded_request
## with smooth eased progress, animated hero idle sprite, and fade transition.

const TARGET_SCENE: String = "res://src/ui/SafeAreaRoot.tscn"
const MIN_DISPLAY_SEC: float = 1.05
const FADE_OUT_SEC: float = 0.24
const TIPS: PackedStringArray = [
	"TIP: Combine 5 matching weapons to forge the next grade!",
	"TIP: Challenge Promotion Trials to multiply ATK & HP!",
	"TIP: Passive skills use 0 MP and boost DPS nonstop.",
	"TIP: Reach Stage 20 to unlock Execute burst stats.",
	"TIP: Toggle SFX & BGM anytime inside the RANK menu.",
]

@onready var safe_margin: MarginContainer = $SafeMargin
@onready var hero_sprite: Sprite2D = $SafeMargin/CenterWrap/Column/HeroFrame/HeroSprite
@onready var bar_fill: ColorRect = $SafeMargin/CenterWrap/Column/LoadCard/Body/BarBg/Fill
@onready var bar_shine: ColorRect = $SafeMargin/CenterWrap/Column/LoadCard/Body/BarBg/Fill/Shine
@onready var lbl_status: Label = $SafeMargin/CenterWrap/Column/LoadCard/Body/Row/Status
@onready var lbl_pct: Label = $SafeMargin/CenterWrap/Column/LoadCard/Body/Row/Pct
@onready var lbl_tip: Label = $SafeMargin/CenterWrap/Column/TipLabel
@onready var lbl_version: Label = $SafeMargin/CenterWrap/Column/VersionLabel
@onready var fade_rect: ColorRect = $FadeRect

var _elapsed: float = 0.0
var _display_progress: float = 0.0
var _anim_time: float = 0.0
var _threaded_started: bool = false
var _loaded_scene: PackedScene = null
var _transitioning: bool = false
var _fade_timer: float = 0.0
var _load_progress_arr: Array = []


func _ready() -> void:
	GameSettings.load_from_disk()  # the language, before the first text
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)

	# Single source of truth: application/config/version in project.godot.
	lbl_version.text = Loc.t("IDLE ACTION RPG  |  v%s") % str(ProjectSettings.get_setting("application/config/version", "dev"))
	lbl_tip.text = TIPS[randi() % TIPS.size()]
	_set_bar_ratio(0.0)
	lbl_status.text = "INITIALIZING..."

	var err: Error = ResourceLoader.load_threaded_request(TARGET_SCENE, "PackedScene")
	_threaded_started = (err == OK)
	if not _threaded_started:
		_loaded_scene = load(TARGET_SCENE) as PackedScene


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	_elapsed += dt
	_anim_time += dt

	# Animate hero idle frames (0..3 @ 6fps)
	if hero_sprite != null:
		hero_sprite.frame = int(floor(_anim_time * 6.0)) % 4

	if _transitioning:
		_fade_timer += dt
		fade_rect.color.a = clampf(_fade_timer / FADE_OUT_SEC, 0.0, 1.0)
		if _fade_timer >= FADE_OUT_SEC:
			_finish_transition()
		return

	var real_progress: float = 1.0
	if _threaded_started and _loaded_scene == null:
		var st: int = ResourceLoader.load_threaded_get_status(TARGET_SCENE, _load_progress_arr)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			real_progress = float(_load_progress_arr[0]) if not _load_progress_arr.is_empty() else 0.1
		elif st == ResourceLoader.THREAD_LOAD_LOADED:
			_loaded_scene = ResourceLoader.load_threaded_get(TARGET_SCENE) as PackedScene
			real_progress = 1.0
		else:
			_loaded_scene = load(TARGET_SCENE) as PackedScene
			real_progress = 1.0

	var paced_cap: float = clampf(_elapsed / MIN_DISPLAY_SEC, 0.0, 1.0)
	var target_progress: float = minf(real_progress, paced_cap) if _loaded_scene != null else minf(real_progress, 0.92)
	_display_progress = move_toward(_display_progress, target_progress, dt * 1.45)
	_set_bar_ratio(_display_progress)

	if _display_progress < 0.30:
		lbl_status.text = "INITIALIZING..."
	elif _display_progress < 0.65:
		lbl_status.text = "LOADING WORLD..."
	elif _display_progress < 0.99:
		lbl_status.text = "PREPARING HERO..."
	else:
		lbl_status.text = "READY!"

	if _loaded_scene != null and _elapsed >= MIN_DISPLAY_SEC and _display_progress >= 0.99:
		_transitioning = true
		_fade_timer = 0.0
		fade_rect.visible = true


func _set_bar_ratio(ratio: float) -> void:
	var r: float = clampf(ratio, 0.0, 1.0)
	bar_fill.anchor_right = r
	bar_shine.visible = r > 0.02
	lbl_pct.text = "%d%%" % int(round(r * 100.0))


func _finish_transition() -> void:
	if _loaded_scene != null:
		get_tree().change_scene_to_packed(_loaded_scene)
	else:
		get_tree().change_scene_to_file(TARGET_SCENE)


func _apply_safe_area() -> void:
	if safe_margin == null:
		return
	var left_px: int = 0
	var top_px: int = 0
	var right_px: int = 0
	var bottom_px: int = 0
	if OS.has_feature("android") or OS.has_feature("ios"):
		var win_size: Vector2i = DisplayServer.window_get_size()
		var vp_size: Vector2 = get_viewport_rect().size
		var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
		if win_size.x > 0 and win_size.y > 0 and vp_size.x > 0.0 and vp_size.y > 0.0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
			var win_pos: Vector2i = DisplayServer.window_get_position()
			var sx: float = vp_size.x / float(win_size.x)
			var sy: float = vp_size.y / float(win_size.y)
			left_px = int(ceil(maxf(0.0, float(safe_rect.position.x - win_pos.x)) * sx))
			top_px = int(ceil(maxf(0.0, float(safe_rect.position.y - win_pos.y)) * sy))
			right_px = int(ceil(maxf(0.0, float((win_pos.x + win_size.x) - safe_rect.end.x)) * sx))
			bottom_px = int(ceil(maxf(0.0, float((win_pos.y + win_size.y) - safe_rect.end.y)) * sy))
	safe_margin.add_theme_constant_override("margin_left", left_px)
	safe_margin.add_theme_constant_override("margin_top", top_px)
	safe_margin.add_theme_constant_override("margin_right", right_px)
	safe_margin.add_theme_constant_override("margin_bottom", bottom_px)
