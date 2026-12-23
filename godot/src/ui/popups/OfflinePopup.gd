class_name OfflinePopup
extends HudPopup
## Offline reward popup shown at startup.

var _offline_overlay: Control
var _lbl_offline_body: Label
var _btn_offline_claim: Button
var _pending_offline_reward: Dictionary = {}


func build() -> void:
	var root_ctrl := hud.get_parent() as Control
	if root_ctrl == null:
		return
	_offline_overlay = ColorRect.new()
	_offline_overlay.color = Color(0.05, 0.04, 0.09, 0.80)
	_offline_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_offline_overlay.visible = false
	_offline_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.add_child.call_deferred(_offline_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_offline_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(284, 190)
	panel.add_theme_stylebox_override("panel", _kit.style_panel)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49))
	title.text = "OFFLINE REWARD"
	vb.add_child(title)

	_lbl_offline_body = Label.new()
	_lbl_offline_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lbl_offline_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_offline_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_offline_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_offline_body.add_theme_font_size_override("font_size", 9)
	vb.add_child(_lbl_offline_body)

	_btn_offline_claim = _kit.make_btn("CLAIM", Vector2(0, 28), 9)
	_btn_offline_claim.pressed.connect(claim)
	vb.add_child(_btn_offline_claim)


func check_startup_reward() -> void:
	if not SaveManager.had_local_save:
		return
	var elapsed: int = SaveManager.pending_offline_seconds
	if elapsed < OfflineProgress.MIN_OFFLINE_SEC:
		return
	var reward: Dictionary = OfflineProgress.calculate_reward(_state, elapsed)
	if not bool(reward.get("eligible", false)):
		return
	_pending_offline_reward = reward
	if _offline_overlay != null:
		_lbl_offline_body.text = Loc.t("Away: %s (50%% eff, max %dh)\nEst. Kills: %d\n+%s Gold | +%s EXP | +%s Shd") % [
			OfflineProgress.format_duration(int(reward["elapsed_sec"])),
			int(OfflineProgress.max_offline_sec(_state) / 3600),
			int(reward["kills"]),
			(reward["gold"] as BigNumber).format(1),
			(reward["exp"] as BigNumber).format(0),
			(reward["shards"] as BigNumber).format(0),
		]
		_btn_offline_claim.disabled = false
		_offline_overlay.visible = true


func claim() -> void:
	if _pending_offline_reward.is_empty():
		if _offline_overlay != null:
			_offline_overlay.visible = false
		return
	if SupabaseClient.is_enabled():
		_btn_offline_claim.disabled = true
		SupabaseClient.rpc_claim_offline_reward(_on_rpc_offline_done)
		return
	var lv_up: int = OfflineProgress.apply_reward(_state, _pending_offline_reward)
	SaveManager.pending_offline_seconds = 0
	_pending_offline_reward = {}
	if _offline_overlay != null:
		_offline_overlay.visible = false
	hud.refresh_all()
	hud.show_toast(Loc.t("Offline reward claimed!") + (" (Lv.+%d)" % lv_up if lv_up > 0 else ""))
	SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "offline_claim")


func _on_rpc_offline_done(res: Dictionary) -> void:
	SaveManager.pending_offline_seconds = 0
	_pending_offline_reward = {}
	if _btn_offline_claim != null:
		_btn_offline_claim.disabled = false
	if _offline_overlay != null:
		_offline_overlay.visible = false
	if not bool(res.get("ok", false)):
		var err: String = str(res.get("error", "ERR"))
		hud.show_toast(Loc.t("No server offline reward (%s)") % err)
		return
	var lv_up: int = int(res.get("levels_gained", 0))
	hud.refresh_all()
	hud.show_toast(Loc.t("Offline reward claimed!") + (" (Lv.+%d)" % lv_up if lv_up > 0 else ""))


func is_open() -> bool:
	return _offline_overlay != null and _offline_overlay.visible


## Back collects the reward instead of silently discarding it (the popup
## cannot be reopened and the next autosave would reset the offline timer).
func on_back() -> void:
	if _btn_offline_claim != null and not _btn_offline_claim.disabled:
		claim()
