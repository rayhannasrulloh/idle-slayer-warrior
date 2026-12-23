class_name QuestTab
extends HudPart
## QUEST tab: daily missions, login streak and milestones.

var _quest_rows: Dictionary = {}
var _daily_rows: Dictionary = {}
var _lbl_rift: Label
var _btn_rift: Button
var _lbl_bestiary: Label
var _btn_bestiary: Button


func rebuild() -> void:
	var quest_page: VBoxContainer = hud.tab_pages["quest"] as VBoxContainer
	_kit.clear_container(quest_page)
	_quest_rows.clear()
	_daily_rows.clear()
	DailySystem.ensure_day(_state, DailySystem.now_unix())

	quest_page.add_child(_kit.make_section_label("CHALLENGES"))
	_lbl_rift = _kit.make_label("", 8, Color(0.71, 0.69, 0.79))
	_btn_rift = _add_challenge_row(quest_page, "Weekly Rift", _lbl_rift, hud.rift_popup.open)
	_lbl_bestiary = _kit.make_label("", 8, Color(0.71, 0.69, 0.79))
	_btn_bestiary = _add_challenge_row(quest_page, "Bestiary", _lbl_bestiary, hud.bestiary_popup.open)
	_update_challenges()

	quest_page.add_child(_kit.make_section_label("DAILY  (resets 00:00 WIB)"))
	var login_def := { "id": DailySystem.LOGIN_ID }
	_add_daily_row(quest_page, login_def)
	for m in GameData.get_daily_missions():
		_add_daily_row(quest_page, m)
	quest_page.add_child(_kit.make_section_label("MILESTONES"))

	for q in GameData.get_quests():
		var qid: String = str(q.get("id", ""))
		var claimed: bool = QuestSystem.is_claimed(_state, qid)
		var claimable: bool = QuestSystem.is_claimable(_state, q)
		var cur: int = QuestSystem.get_metric_value(_state, str(q.get("metric", "")))
		var target: int = int(q.get("target", 1))
		var r_type: String = str(q.get("reward_type", "diamonds"))
		var r_amt: int = int(q.get("reward_amount", 0))
		var r_unit: String = _reward_unit(r_type)

		var row := _kit.make_card()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		row.add_child(hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		var title := Label.new()
		title.add_theme_font_size_override("font_size", 9)
		title.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49) if claimable else Color(0.96, 0.97, 1.0))
		title.text = "%s  (%d/%d)" % [Loc.t(str(q.get("title", ""))), mini(cur, target), target]
		var desc := Label.new()
		desc.add_theme_font_size_override("font_size", 8)
		desc.add_theme_color_override("font_color", Color(0.71, 0.69, 0.79))
		desc.text = "%s | +%d %s" % [Loc.t(str(q.get("desc", ""))), r_amt, r_unit]
		info.add_child(title)
		info.add_child(desc)
		hbox.add_child(info)

		var btn_txt: String = "DONE" if claimed else ("CLAIM" if claimable else "...")
		var btn := _kit.make_btn(btn_txt, Vector2(54, 26), 8)
		btn.disabled = not claimable
		btn.pressed.connect(_on_claim_quest.bind(qid))
		hbox.add_child(btn)
		quest_page.add_child(row)
		_quest_rows[qid] = { "def": q, "title": title, "btn": btn }


static func _reward_unit(reward_type: String) -> String:
	return "Dia" if reward_type == "diamonds" else ("G" if reward_type == "gold" else "Shd")


func _add_challenge_row(page: VBoxContainer, title_text: String, desc: Label, on_open: Callable) -> Button:
	var row := _kit.make_card()
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	row.add_child(hbox)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	info.add_child(_kit.make_label(title_text, 9, Color(0.96, 0.97, 1.0)))
	info.add_child(desc)
	hbox.add_child(info)
	var btn := _kit.make_btn("OPEN", Vector2(54, 26), 8)
	btn.pressed.connect(on_open)
	hbox.add_child(btn)
	page.add_child(row)
	return btn


func _update_challenges() -> void:
	RiftSystem.ensure_week(_state, DailySystem.now_unix(), SupabaseClient.is_enabled())
	if RiftSystem.is_unlocked(_state):
		_lbl_rift.text = Loc.t("%s | best %d / %d layers") % [str(RiftSystem.rule_for(_state.rift_week).get("name", "")), _state.rift_best, RiftSystem.max_layers()]
	else:
		_lbl_rift.text = Loc.t("Unlocks at Stage %d") % RiftSystem.unlock_stage()
	_btn_rift.disabled = not RiftSystem.is_unlocked(_state)
	var dia: int = BestiarySystem.claimable_dia(_state)
	_lbl_bestiary.text = Loc.t("+%d Dia ready") % dia if dia > 0 else Loc.t("%d reward tiers reached") % BestiarySystem.total_tiers(_state)
	_lbl_bestiary.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49) if dia > 0 else Color(0.71, 0.69, 0.79))


func _add_daily_row(page: VBoxContainer, def: Dictionary) -> void:
	var row := _kit.make_card()
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	row.add_child(hbox)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	var title := Label.new()
	title.add_theme_font_size_override("font_size", 9)
	var desc := Label.new()
	desc.add_theme_font_size_override("font_size", 8)
	desc.add_theme_color_override("font_color", Color(0.71, 0.69, 0.79))
	info.add_child(title)
	info.add_child(desc)
	hbox.add_child(info)
	var id: String = str(def.get("id", ""))
	var btn := _kit.make_btn("...", Vector2(54, 26), 8)
	btn.pressed.connect(_on_claim_daily.bind(id))
	hbox.add_child(btn)
	page.add_child(row)
	_daily_rows[id] = { "def": def, "title": title, "desc": desc, "btn": btn }
	_update_daily_row(id)


func _update_daily_row(id: String) -> void:
	var r: Dictionary = _daily_rows.get(id, {})
	if r.is_empty():
		return
	var title: Label = r["title"] as Label
	var desc: Label = r["desc"] as Label
	var btn: Button = r["btn"] as Button
	var claimable: bool = false
	var claimed: bool = false
	if id == DailySystem.LOGIN_ID:
		var ls: Dictionary = DailySystem.login_status(_state, DailySystem.now_unix())
		claimable = bool(ls.get("claimable", false))
		claimed = not claimable
		title.text = Loc.t("Login Streak  (Day %d)") % (int(ls.get("streak", 0)) if claimable else _state.login_streak)
		desc.text = (Loc.t("Come back daily | +%d Dia") % int(ls.get("reward_dia", 0))) if claimable else "Claimed today | streak resets after a missed day"
	else:
		var def: Dictionary = r["def"] as Dictionary
		var cur: int = DailySystem.get_progress(_state, str(def.get("metric", "")))
		var target: int = int(def.get("target", 1))
		claimed = DailySystem.is_claimed(_state, id)
		claimable = DailySystem.is_claimable(_state, def)
		title.text = "%s  (%d/%d)" % [Loc.t(str(def.get("title", ""))), mini(cur, target), target]
		desc.text = "%s | +%d Dia" % [Loc.t(str(def.get("desc", ""))), int(def.get("reward_dia", 0))]
	title.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49) if claimable else Color(0.96, 0.97, 1.0))
	btn.text = "DONE" if claimed else ("CLAIM" if claimable else "...")
	btn.disabled = not claimable or hud.rpc_in_flight


func _on_claim_daily(id: String) -> void:
	if hud.rpc_in_flight:
		return
	if SupabaseClient.is_enabled():
		hud.rpc_in_flight = true
		_update_daily_row(id)
		SupabaseClient.rpc_claim_daily(id, _on_rpc_daily_done.bind(id))
		return
	var now: int = DailySystem.now_unix()
	var res: Dictionary = DailySystem.claim_login(_state, now) if id == DailySystem.LOGIN_ID else DailySystem.claim_mission(_state, id)
	_after_daily_claim(id, res)
	if bool(res.get("ok", false)):
		SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "daily_claim")


func _on_rpc_daily_done(res: Dictionary, id: String) -> void:
	hud.rpc_in_flight = false
	if not bool(res.get("ok", false)) and str(res.get("error", "")) == "ALREADY_CLAIMED":
		# The server date decides; a moved device clock cannot claim twice.
		if id == DailySystem.LOGIN_ID:
			_state.login_last_day = DailySystem.day_key(DailySystem.now_unix())
			_state.login_streak = maxi(_state.login_streak, int(res.get("streak", _state.login_streak)))
		else:
			DailySystem.mark_claimed(_state, id)
		SaveManager.save_game()
	_after_daily_claim(id, res)


func _after_daily_claim(id: String, res: Dictionary) -> void:
	if bool(res.get("ok", false)):
		var extra: String = (Loc.t(" (Day %d)") % int(res.get("streak", 1))) if id == DailySystem.LOGIN_ID else ""
		hud.show_toast(Loc.t("Daily +%d Dia%s!") % [int(res.get("reward_dia", 0)), extra])
		hud.play_sfx("level_up")
	else:
		hud.show_toast(Loc.t("Daily claim failed: %s") % str(res.get("error", "ERR")))
	hud.refresh_currencies()
	hud.summon_tab.refresh_buttons()
	refresh()
	hud.refresh_tab_badges()


## Updates quest progress text and buttons without recreating nodes, so a kill
## (which emits quests_changed) never frees a button the player is pressing.
func refresh() -> void:
	if _quest_rows.is_empty():
		rebuild()
		return
	if DailySystem.ensure_day(_state, DailySystem.now_unix()):
		rebuild()
		return
	_update_challenges()
	for id in _daily_rows.keys():
		_update_daily_row(str(id))
	for qid in _quest_rows.keys():
		var r: Dictionary = _quest_rows[qid]
		var q: Dictionary = r["def"] as Dictionary
		var claimed: bool = QuestSystem.is_claimed(_state, str(qid))
		var claimable: bool = QuestSystem.is_claimable(_state, q)
		var cur: int = QuestSystem.get_metric_value(_state, str(q.get("metric", "")))
		var target: int = int(q.get("target", 1))
		var title: Label = r["title"] as Label
		title.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49) if claimable else Color(0.96, 0.97, 1.0))
		title.text = "%s  (%d/%d)" % [Loc.t(str(q.get("title", ""))), mini(cur, target), target]
		var btn: Button = r["btn"] as Button
		btn.text = "DONE" if claimed else ("CLAIM" if claimable else "...")
		btn.disabled = not claimable


func _on_claim_quest(qid: String) -> void:
	var res: Dictionary = QuestSystem.claim_quest(_state, qid)
	if bool(res["ok"]):
		hud.show_toast(Loc.t("Claimed +%d %s!") % [int(res["reward_amount"]), _reward_unit(str(res["reward_type"]))])
		hud.refresh_currencies()
		hud.hero_tab.refresh()
		rebuild()
		hud.refresh_tab_badges()
		hud.update_footer()
		SaveManager.save_game()
