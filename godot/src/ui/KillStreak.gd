class_name KillStreak
extends HudPart
## "N KILLS!" counter over the fight.

var _lbl_streak: Label
var _streak_tween: Tween
var _streak_fade: float = 0.0


func build() -> void:
	var cv: Control = hud.combat_viewport()
	_lbl_streak = Label.new()
	_lbl_streak.position = Vector2(200, 70)
	_lbl_streak.size = Vector2(152, 20)
	_lbl_streak.pivot_offset = Vector2(152, 10)
	_lbl_streak.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_streak.add_theme_font_size_override("font_size", 12)
	_lbl_streak.add_theme_constant_override("outline_size", 4)
	_lbl_streak.add_theme_color_override("font_outline_color", Color(0.078, 0.063, 0.122))
	_lbl_streak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_streak.visible = false
	cv.add_child(_lbl_streak)


func on_mob_killed(streak: int) -> void:
	if _lbl_streak == null:
		return
	_streak_fade = 2.2
	if streak < 3:
		return
	_lbl_streak.visible = true
	_lbl_streak.modulate.a = 1.0
	_lbl_streak.text = Loc.t("%d KILLS!") % streak
	var col: Color = Color(0.96, 0.97, 1.0)
	if streak >= 50:
		col = Color(0.91, 0.42, 0.89)
	elif streak >= 25:
		col = Color(0.95, 0.49, 0.24)
	elif streak >= 10:
		col = Color(0.99, 0.89, 0.49)
	_lbl_streak.add_theme_color_override("font_color", col)
	if GameSettings.reduce_motion:
		return
	_lbl_streak.scale = Vector2(1.35, 1.35)
	if _streak_tween != null and _streak_tween.is_valid():
		_streak_tween.kill()
	_streak_tween = create_tween()
	_streak_tween.tween_property(_lbl_streak, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _streak_fade > 0.0:
		_streak_fade -= delta
		if _lbl_streak != null and _lbl_streak.visible:
			_lbl_streak.modulate.a = clampf(_streak_fade / 0.5, 0.0, 1.0)
			if _streak_fade <= 0.0:
				_lbl_streak.visible = false
