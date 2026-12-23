class_name RiftPopup
extends HudPopup
## Weekly Rift: this week's rule and boss, the best result and the reward tiers.

var _pic: TextureRect
var _lbl_rule: Label
var _lbl_desc: Label
var _lbl_boss: Label
var _lbl_reset: Label
var _lbl_how: Label
var _lbl_best: Label
var _tier_rows: Array[Label] = []
var _lbl_note: Label
var _btn_enter: Button
var _last_layers: int = -1


func build() -> void:
	var body: VBoxContainer = _build_frame("WEEKLY RIFT", Vector2(316, 0))
	_lbl_reset = _kit.make_label("", 8, Color(0.75, 0.73, 0.84))
	body.add_child(_lbl_reset)

	var card := _kit.make_card()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)
	_pic = TextureRect.new()
	_pic.custom_minimum_size = Vector2(80, 84)
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	vb.add_child(_pic)
	_lbl_boss = _centered("", 8, Color.WHITE)
	vb.add_child(_lbl_boss)
	_lbl_rule = _centered("", 11, Color(0.91, 0.52, 0.89))
	vb.add_child(_lbl_rule)
	_lbl_desc = _centered("", 8, Color(0.96, 0.97, 1.0))
	_lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_lbl_desc)
	body.add_child(card)

	_lbl_how = _kit.make_label("", 8, Color(0.75, 0.73, 0.84))
	_lbl_how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_lbl_how)

	_lbl_best = _kit.make_label("", 9, Color(0.99, 0.89, 0.49))
	body.add_child(_lbl_best)
	for _t in GameData.get_rift().get("tiers", []):
		var lbl: Label = _kit.make_label("", 8, Color.WHITE)
		_tier_rows.append(lbl)
		body.add_child(lbl)
	_lbl_note = _kit.make_label("", 8, Color(0.93, 0.62, 0.45))
	_lbl_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_lbl_note)
	_btn_enter = _kit.make_btn("ENTER THE RIFT", Vector2(0, 34), 9)
	_btn_enter.pressed.connect(enter)
	body.add_child(_btn_enter)
	EventBus.rift_finished.connect(_on_rift_finished)
	EventBus.mode_changed.connect(_refresh_if_open.unbind(1))
	EventBus.state_reloaded.connect(_refresh_if_open)


func _centered(text: String, font_size: int, color: Color) -> Label:
	var lbl: Label = _kit.make_label(text, font_size, color)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return lbl


func open() -> void:
	_last_layers = -1
	_show()


func _show() -> void:
	RiftSystem.ensure_week(_state, DailySystem.now_unix(), SupabaseClient.is_enabled())
	collect()
	refresh()
	_overlay.visible = true
	hud.hint_banner.hide_for_popup()


func _refresh_if_open() -> void:
	if is_open():
		refresh()


func refresh() -> void:
	var now: int = DailySystem.now_unix()
	var rule: Dictionary = RiftSystem.rule_for(_state.rift_week)
	var boss_id: String = str(rule.get("boss", "stone_warden"))
	var boss: Dictionary = GameData.get_enemy(boss_id)
	var left: int = RiftSystem.seconds_left(now)
	@warning_ignore("integer_division")
	_lbl_reset.text = Loc.t("New Rift in %dd %dh  (Monday 00:00 WIB)") % [left / 86400, (left % 86400) / 3600]
	_pic.texture = _kit.enemy_portrait(boss_id)
	_lbl_boss.text = "%s | %s" % [str(boss.get("name", "")), str(boss.get("element", ""))]
	_lbl_boss.add_theme_color_override("font_color", GameData.get_element_color(str(boss.get("element", ""))))
	_lbl_rule.text = str(rule.get("name", "")).to_upper()
	_lbl_desc.text = str(rule.get("desc", ""))
	_lbl_how.text = Loc.t("Break as many layers as you can in %d seconds. Each layer is tougher. Its strength follows your best stage. Try as often as you like: your best result counts.") % int(GameData.get_rift().get("time_limit", 45.0))
	_lbl_best.text = Loc.t("BEST THIS WEEK: %d / %d layers") % [_state.rift_best, RiftSystem.max_layers()]
	if _last_layers >= 0:
		_lbl_best.text += Loc.t("  (last: %d)") % _last_layers
	var tiers: Array = GameData.get_rift().get("tiers", [])
	for i in range(_tier_rows.size()):
		var t: Dictionary = tiers[i]
		var paid: bool = i < _state.rift_tiers
		_tier_rows[i].text = (Loc.t("%d layer: +%d Dia") if int(t["layers"]) == 1 else Loc.t("%d layers: +%d Dia")) % [int(t["layers"]), int(t["reward_dia"])] + (Loc.t("  RECEIVED") if paid else "")
		_tier_rows[i].add_theme_color_override("font_color", Color(0.56, 0.90, 0.56) if paid else Color(0.96, 0.97, 1.0))
	var unpaid: int = RiftSystem.unpaid_dia(_state)
	_lbl_note.visible = unpaid > 0
	_lbl_note.text = Loc.t("+%d Dia is waiting for the server.") % unpaid
	_btn_enter.disabled = not RiftSystem.is_unlocked(_state) or _combat == null or _combat.is_boss_like_mode()
	_btn_enter.text = "ENTER THE RIFT" if RiftSystem.is_unlocked(_state) else Loc.t("UNLOCKS AT STAGE %d") % RiftSystem.unlock_stage()


func enter() -> void:
	var now: int = DailySystem.now_unix()
	RiftSystem.ensure_week(_state, now, SupabaseClient.is_enabled())
	if _combat != null and _combat.start_rift(now):
		close()


func _on_rift_finished(week: int, layers: int) -> void:
	_last_layers = layers
	RiftSystem.record_result(_state, week, layers)
	SaveManager.save_game()
	_show()
	EventBus.quests_changed.emit()


## Pays the open tiers: at once offline, through the server in cloud mode. A
## result that could not be sent stays open and is sent when the screen opens.
func collect() -> void:
	if RiftSystem.unpaid_dia(_state) <= 0 or hud.rpc_in_flight:
		return
	if SupabaseClient.is_enabled():
		hud.rpc_in_flight = true
		SupabaseClient.rpc_rift_result(_state.rift_week, _state.rift_best, _on_server_result)
		return
	_after_payout(RiftSystem.claim_local(_state))
	SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "rift")


func _on_server_result(resp: Dictionary) -> void:
	hud.rpc_in_flight = false
	if bool(resp.get("ok", false)):
		_after_payout(int(resp.get("reward_dia", 0)))
	elif str(resp.get("error", "")) == "WEEK_CHANGED":
		hud.show_toast("A new Rift has opened.")
	else:
		hud.show_toast(Loc.t("Rift result not sent: %s") % str(resp.get("error", "ERR")))
	_refresh_if_open()
	hud.quest_tab.refresh()


func _after_payout(dia: int) -> void:
	if dia <= 0:
		return
	hud.show_toast(Loc.t("Rift +%d Dia!") % dia)
	hud.play_sfx("level_up")
	EventBus.currency_changed.emit()
