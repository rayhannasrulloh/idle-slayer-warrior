class_name SummonTab
extends HudPart
## SUMMON tab: weapon and skill pulls, local or through the server.

const NO_PULL_TEXT: String = "Pull weapons or skills to expand your build."

var _last_pull_text: String = NO_PULL_TEXT
var _lbl_last_pull: Label
var _btn_w1: Button
var _btn_w10: Button
var _btn_s1: Button
var _btn_s10: Button


func build() -> void:
	var summon_page: VBoxContainer = hud.tab_pages["summon"] as VBoxContainer
	_kit.clear_container(summon_page)

	# Weapon Summon Card
	var w_card := _kit.make_card()
	var w_v := VBoxContainer.new()
	w_v.add_theme_constant_override("separation", 4)
	w_card.add_child(w_v)
	var w_title := Label.new()
	w_title.add_theme_font_size_override("font_size", 9)
	w_title.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49))
	w_title.text = "WEAPON SUMMON"
	var w_rates := Label.new()
	w_rates.add_theme_font_size_override("font_size", 8)
	w_rates.add_theme_color_override("font_color", Color(0.71, 0.69, 0.79))
	w_rates.text = "Rates: 60%C | 25%U | 10%R | 3.8%E | 1%L | 0.2%M"
	var w_btns := HBoxContainer.new()
	w_btns.add_theme_constant_override("separation", 6)
	_btn_w1 = _kit.make_btn("PULL x1 (10 Dia)", Vector2(0, 26), 8)
	_btn_w1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_w1.pressed.connect(summon_weapons.bind(1))
	_btn_w10 = _kit.make_btn("PULL x10 (90 Dia)", Vector2(0, 26), 8)
	_btn_w10.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_w10.pressed.connect(summon_weapons.bind(10))
	w_btns.add_child(_btn_w1)
	w_btns.add_child(_btn_w10)
	w_v.add_child(w_title)
	w_v.add_child(w_rates)
	w_v.add_child(w_btns)
	summon_page.add_child(w_card)

	# Skill Summon Card
	var s_card := _kit.make_card()
	var s_v := VBoxContainer.new()
	s_v.add_theme_constant_override("separation", 4)
	s_card.add_child(s_v)
	var s_title := Label.new()
	s_title.add_theme_font_size_override("font_size", 9)
	s_title.add_theme_color_override("font_color", Color(0.44, 0.78, 0.91))
	s_title.text = "SKILL SUMMON"
	var s_desc := Label.new()
	s_desc.add_theme_font_size_override("font_size", 8)
	s_desc.add_theme_color_override("font_color", Color(0.71, 0.69, 0.79))
	s_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s_desc.text = Loc.t("%d skills. Duplicates level up (max Lv.%d); extras give +%d Shards.") % [GameData.get_skills().size(), GameState.MAX_SKILL_LEVEL, GameState.SKILL_OVERFLOW_SHARDS]
	var s_btns := HBoxContainer.new()
	s_btns.add_theme_constant_override("separation", 6)
	_btn_s1 = _kit.make_btn("PULL x1 (15 Dia)", Vector2(0, 26), 8)
	_btn_s1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_s1.pressed.connect(summon_skills.bind(1))
	_btn_s10 = _kit.make_btn("PULL x10 (135 Dia)", Vector2(0, 26), 8)
	_btn_s10.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_s10.pressed.connect(summon_skills.bind(10))
	s_btns.add_child(_btn_s1)
	s_btns.add_child(_btn_s10)
	s_v.add_child(s_title)
	s_v.add_child(s_desc)
	s_v.add_child(s_btns)
	summon_page.add_child(s_card)

	# Result Card
	var r_card := _kit.make_card()
	_lbl_last_pull = Label.new()
	_lbl_last_pull.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_last_pull.add_theme_font_size_override("font_size", 8)
	_lbl_last_pull.text = _last_pull_text
	r_card.add_child(_lbl_last_pull)
	summon_page.add_child(r_card)


## The summary was written in the old language.
func on_language_changed() -> void:
	_last_pull_text = NO_PULL_TEXT
	build()
	refresh_buttons()


func summon_weapons(count: int) -> void:
	if hud.rpc_in_flight:
		return
	if SupabaseClient.is_enabled():
		hud.rpc_in_flight = true
		refresh_buttons()
		SupabaseClient.rpc_summon("weapon", count, _on_rpc_summon_done.bind("weapon", count))
		return
	var res: Dictionary = SummonSystem.summon_weapons(_state, count)
	if not bool(res["ok"]):
		hud.show_toast("Not enough Diamonds!")
		return
	_apply_weapon_summon_summary(count, res["results"] as Dictionary)
	hud.play_sfx("summon")
	SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "summon")


func summon_skills(count: int) -> void:
	if hud.rpc_in_flight:
		return
	if SupabaseClient.is_enabled():
		hud.rpc_in_flight = true
		refresh_buttons()
		SupabaseClient.rpc_summon("skill", count, _on_rpc_summon_done.bind("skill", count))
		return
	var res: Dictionary = SummonSystem.summon_skills(_state, count)
	if not bool(res["ok"]):
		hud.show_toast("Not enough Diamonds!")
		return
	_apply_skill_summon_summary(count, res["results"] as Dictionary, int(res.get("overflow_shards", 0)))
	hud.play_sfx("summon")
	SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "summon")


func _on_rpc_summon_done(res: Dictionary, kind: String, count: int) -> void:
	hud.rpc_in_flight = false
	if not bool(res.get("ok", false)):
		var err: String = str(res.get("error", "ERR"))
		hud.show_toast("Not enough Diamonds!" if err == "INSUFFICIENT_DIAMONDS" else Loc.t("Summon failed: %s") % err)
		refresh_buttons()
		return
	var results: Dictionary = res.get("results", {}) as Dictionary
	if kind == "weapon":
		_apply_weapon_summon_summary(count, results)
	else:
		_apply_skill_summon_summary(count, results, int(res.get("overflow_shards", 0)))
	hud.hero_tab.refresh()


func _apply_weapon_summon_summary(count: int, results: Dictionary) -> void:
	var parts: PackedStringArray = []
	for wid in results.keys():
		var w: Dictionary = GameData.get_weapon(str(wid))
		parts.append("%s x%d" % [str(w.get("rarity", wid)), int(results[wid])])
	_last_pull_text = Loc.t("Weapon Pull (x%d): %s") % [count, ", ".join(parts)]
	if _lbl_last_pull != null:
		_lbl_last_pull.text = _last_pull_text
	hud.summon_popup.play("weapon", count, hud.summon_popup.weapon_items(results), "")
	hud.refresh_currencies()
	refresh_buttons()
	hud.refresh_tab_badges()
	hud.update_footer()
	EventBus.quests_changed.emit()


func _apply_skill_summon_summary(count: int, results: Dictionary, overflow_shards: int = 0) -> void:
	var parts: PackedStringArray = []
	for sid in results.keys():
		var sk: Dictionary = GameData.get_skill(str(sid))
		parts.append("%s x%d" % [str(sk.get("name", sid)), int(results[sid])])
	_last_pull_text = Loc.t("Skill Pull (x%d): %s") % [count, ", ".join(parts)]
	if overflow_shards > 0:
		_last_pull_text += Loc.t(" | MAX skills -> +%d Shards") % overflow_shards
	if _lbl_last_pull != null:
		_lbl_last_pull.text = _last_pull_text
	hud.summon_popup.play("skill", count, hud.summon_popup.skill_items(results), (Loc.t("MAX skills -> +%d Shards") % overflow_shards) if overflow_shards > 0 else "")
	hud.refresh_currencies()
	refresh_buttons()
	hud.refresh_tab_badges()
	hud.update_footer()
	EventBus.quests_changed.emit()


func cost(kind: String, count: int) -> BigNumber:
	return SummonSystem.get_weapon_cost(count) if kind == "weapon" else SummonSystem.get_skill_cost(count)


func refresh_buttons() -> void:
	if _btn_w1 == null:
		return
	_btn_w1.disabled = hud.rpc_in_flight or _state.diamonds.lt(SummonSystem.get_weapon_cost(1))
	_btn_w10.disabled = hud.rpc_in_flight or _state.diamonds.lt(SummonSystem.get_weapon_cost(10))
	_btn_s1.disabled = hud.rpc_in_flight or _state.diamonds.lt(SummonSystem.get_skill_cost(1))
	_btn_s10.disabled = hud.rpc_in_flight or _state.diamonds.lt(SummonSystem.get_skill_cost(10))
