class_name HeroTab
extends HudPart
## HERO tab: promotion trial, Gold enhancements and growth points.

var _lbl_promo_title: Label
var _lbl_promo_desc: Label
var _btn_promo_trial: Button
var _lbl_ascend_title: Label
var _lbl_ascend_desc: Label
var _btn_ascend: Button
var _enhance_rows: Dictionary = {}
var _growth_rows: Dictionary = {}
var _lbl_growth_header: Label


func build() -> void:
	var hero_page: VBoxContainer = hud.tab_pages["hero"] as VBoxContainer
	_kit.clear_container(hero_page)
	_enhance_rows.clear()
	_growth_rows.clear()

	# Promotion Rank Trial Card
	var promo_card := _kit.make_card()
	var promo_hb := HBoxContainer.new()
	promo_hb.add_theme_constant_override("separation", 6)
	promo_card.add_child(promo_hb)
	var promo_info := VBoxContainer.new()
	promo_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	promo_info.add_theme_constant_override("separation", 0)
	_lbl_promo_title = Label.new()
	_lbl_promo_title.add_theme_font_size_override("font_size", 9)
	_lbl_promo_desc = Label.new()
	_lbl_promo_desc.add_theme_font_size_override("font_size", 8)
	_lbl_promo_desc.add_theme_color_override("font_color", Color(0.75, 0.73, 0.84))
	promo_info.add_child(_lbl_promo_title)
	promo_info.add_child(_lbl_promo_desc)
	promo_hb.add_child(promo_info)
	_btn_promo_trial = _kit.make_btn("TRIAL", Vector2(64, 28), 8)
	_btn_promo_trial.pressed.connect(_on_promo_trial_pressed)
	promo_hb.add_child(_btn_promo_trial)
	hero_page.add_child(promo_card)
	_build_ascension_card(hero_page)

	# Gold Enhancements (7 stats; Execute unlocks at Stage 20)
	var specs := [
		{ "key": "atk",          "name": "ATK",          "icon": "res://assets/sprites/ui/icon_sword.png" },
		{ "key": "hp",           "name": "Max HP",       "icon": "res://assets/sprites/ui/icon_emerald.png" },
		{ "key": "regen",        "name": "HP Regen",     "icon": "res://assets/sprites/ui/icon_diamond.png" },
		{ "key": "crit_rate",    "name": "CRIT Rate",    "icon": "res://assets/sprites/ui/icon_skill.png" },
		{ "key": "crit_dmg",     "name": "CRIT DMG",     "icon": "res://assets/sprites/ui/icon_boss_skull.png" },
		{ "key": "execute_rate", "name": "Execute Rate", "icon": "res://assets/sprites/weapons/icon_epic.png" },
		{ "key": "execute_dmg",  "name": "Execute DMG",  "icon": "res://assets/sprites/weapons/icon_mythic.png" },
	]
	for sp in specs:
		var row := _kit.make_card()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		row.add_child(hbox)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(18, 18)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = load(str(sp["icon"])) as Texture2D
		hbox.add_child(icon)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		hbox.add_child(info)

		var lv_lbl := Label.new()
		lv_lbl.add_theme_font_size_override("font_size", 9)
		info.add_child(lv_lbl)

		var desc_lbl := Label.new()
		desc_lbl.add_theme_font_size_override("font_size", 8)
		desc_lbl.add_theme_color_override("font_color", Color(0.71, 0.69, 0.79))
		info.add_child(desc_lbl)

		var btn := _kit.make_btn("10 G", Vector2(78, 28), 8)
		var stat_key: String = str(sp["key"])
		btn.pressed.connect(_on_buy_enhance.bind(stat_key))
		hbox.add_child(btn)

		hero_page.add_child(row)
		_enhance_rows[stat_key] = {
			"name": str(sp["name"]),
			"lv_lbl": lv_lbl,
			"desc_lbl": desc_lbl,
			"btn": btn,
		}

	# Growth Points Allocation Section
	_lbl_growth_header = Label.new()
	_lbl_growth_header.add_theme_font_size_override("font_size", 9)
	_lbl_growth_header.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49))
	hero_page.add_child(_lbl_growth_header)

	var growth_specs := [
		{ "key": "str", "name": "STR (Power)",     "unit": "+5 ATK/pt" },
		{ "key": "hp",  "name": "HP (Vitality)",   "unit": "+30 HP/pt" },
		{ "key": "vit", "name": "VIT (Recovery)",  "unit": "+5 Regen/pt" },
		{ "key": "cri", "name": "CRI (Precision)", "unit": "+0.2% CritDMG/pt" },
		{ "key": "luk", "name": "LUK (Fortune)",   "unit": "+0.5% Gold/Shd" },
	]
	for gs in growth_specs:
		var row := _kit.make_card()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		row.add_child(hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 8)
		var sub := Label.new()
		sub.add_theme_font_size_override("font_size", 8)
		sub.add_theme_color_override("font_color", Color(0.71, 0.69, 0.79))
		sub.text = str(gs["unit"])
		info.add_child(lbl)
		info.add_child(sub)
		hbox.add_child(info)

		var btn := _kit.make_btn("+1", Vector2(44, 24), 8)
		var gkey: String = str(gs["key"])
		btn.pressed.connect(_on_allocate_growth.bind(gkey))
		hbox.add_child(btn)

		hero_page.add_child(row)
		_growth_rows[gkey] = { "name": str(gs["name"]), "lbl": lbl, "btn": btn }


func _build_ascension_card(page: Control) -> void:
	var card := _kit.make_card()
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	card.add_child(hb)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(18, 18)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = load("res://assets/sprites/ui/icon_ember.png") as Texture2D
	hb.add_child(icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	_lbl_ascend_title = Label.new()
	_lbl_ascend_title.add_theme_font_size_override("font_size", 9)
	_lbl_ascend_desc = Label.new()
	_lbl_ascend_desc.add_theme_font_size_override("font_size", 8)
	_lbl_ascend_desc.add_theme_color_override("font_color", Color(0.75, 0.73, 0.84))
	info.add_child(_lbl_ascend_title)
	info.add_child(_lbl_ascend_desc)
	hb.add_child(info)
	_btn_ascend = _kit.make_btn("OPEN", Vector2(64, 28), 8)
	_btn_ascend.pressed.connect(hud.ascend_popup.open)
	hb.add_child(_btn_ascend)
	page.add_child(card)


func _refresh_ascension_card() -> void:
	if _lbl_ascend_title == null:
		return
	var can: bool = AscensionSystem.can_ascend(_state)
	_lbl_ascend_title.text = "ASCENSION" if _state.ascensions == 0 else Loc.t("ASCENSION  x%d") % _state.ascensions
	_lbl_ascend_title.add_theme_color_override("font_color", Color(0.95, 0.62, 0.35) if can or _state.ascensions > 0 else Color(0.75, 0.73, 0.84))
	var parts: PackedStringArray = []
	if _state.embers > 0:
		parts.append("%d Embers" % _state.embers)
	if can:
		parts.append(Loc.t("Ascend now for +%d") % AscensionSystem.embers_for_stage(_state.stage))
	else:
		parts.append((Loc.t("Unlocks at Stage %d") if _state.ascensions == 0 else Loc.t("Next at Stage %d")) % GameData.get_ascension_unlock_stage())
	_lbl_ascend_desc.text = " | ".join(parts)


func _on_buy_enhance(stat_key: String) -> void:
	if _state.try_buy_enhance(stat_key):
		hud.hint_banner.complete_for("tab:hero")
		hud.refresh_currencies()
		refresh()
		hud.update_footer()
		hud.refresh_tab_badges()
		if hud.active_tab == "quest":
			hud.quest_tab.refresh()
		SaveManager.save_game()


func _on_allocate_growth(key: String) -> void:
	if _state.allocate_growth(key):
		refresh()
		hud.update_footer()
		hud.refresh_tab_badges()
		SaveManager.save_game()


func _on_promo_trial_pressed() -> void:
	if _combat != null:
		_combat.start_promotion_trial()


func refresh() -> void:
	_refresh_ascension_card()
	if _lbl_promo_title != null:
		var pdef: Dictionary = _state.get_promotion_def()
		var p_mult: int = int(round(float(pdef.get("stat_mult", 1.0))))
		var exp_pct: int = int(round(float(pdef.get("exp_bonus", 0.0)) * 100.0))
		var gld_pct: int = int(round(float(pdef.get("gold_bonus", 0.0)) * 100.0))
		_lbl_promo_title.add_theme_color_override("font_color", Color.from_string(str(pdef.get("color", "#b5b1c9")), Color.WHITE))
		_lbl_promo_title.text = "RANK: %s (%dx ATK/HP)" % [str(pdef.get("name", "Wood")).to_upper(), p_mult]
		if _state.has_next_promotion():
			var ndef: Dictionary = _state.get_next_promotion_def()
			var n_exp: int = int(round(float(ndef.get("exp_bonus", 0.0)) * 100.0))
			var n_gld: int = int(round(float(ndef.get("gold_bonus", 0.0)) * 100.0))
			var bonus_txt: String = "+%d%% EXP" % n_exp
			if n_gld > 0:
				bonus_txt += "/+%d%% G" % n_gld
			_lbl_promo_desc.text = Loc.t("Next: %s (%dx) | STG %d | %s") % [
				str(ndef.get("name", "")),
				int(round(float(ndef.get("stat_mult", 1.0)))),
				int(ndef.get("rec_stage", 15)),
				bonus_txt,
			]
			_btn_promo_trial.text = "TRIAL"
			_btn_promo_trial.disabled = (_combat != null and _combat.is_boss_like_mode())
		else:
			_lbl_promo_desc.text = "MAX RANK | +%d%% EXP | +%d%% Gold" % [exp_pct, gld_pct]
			_btn_promo_trial.text = "MAX"
			_btn_promo_trial.disabled = true

	var exec_unlocked: bool = (_state.max_stage_reached >= 20)
	for k in _enhance_rows.keys():
		var info: Dictionary = _enhance_rows[k]
		var lv: int = _state.get_enhance_level(k)
		var cost: BigNumber = StatCalc.enhance_cost(k, lv)
		var lv_lbl: Label = info["lv_lbl"] as Label
		var desc_lbl: Label = info["desc_lbl"] as Label
		var btn: Button = info["btn"] as Button

		lv_lbl.text = "%s  Lv.%d" % [Loc.t(str(info["name"])), lv]
		match k:
			"atk":
				desc_lbl.text = Loc.t("Base ATK %s  (+10, +%s%%/lv)") % [StatCalc.base_atk(_state).format(0), _pct_label(StatCalc.ATK_ENHANCE_GROWTH)]
			"hp":
				desc_lbl.text = Loc.t("Max HP %s  (+80, +%s%%/lv)") % [BigNumber.from_float(StatCalc.max_hp(_state)).format(0), _pct_label(StatCalc.HP_ENHANCE_GROWTH)]
			"regen":
				desc_lbl.text = Loc.t("Regen %.0f/s  (+6/lv)") % StatCalc.hp_regen(_state)
			"crit_rate":
				desc_lbl.text = Loc.t("%.1f%% Crit  (Cap 100%%)") % (StatCalc.crit_rate(_state) * 100.0)
			"crit_dmg":
				desc_lbl.text = Loc.t("%.1f%% DMG  (+2%%/lv)") % (StatCalc.crit_mult(_state) * 100.0)
			"execute_rate":
				desc_lbl.text = Loc.t("%.1f%% Exec  (Cap 50%%)") % (StatCalc.execute_rate(_state) * 100.0)
			"execute_dmg":
				desc_lbl.text = Loc.t("%.0f%% DMG  (+5%%/lv)") % (StatCalc.execute_mult(_state) * 100.0)

		var stage_locked: bool = (k == "execute_rate" or k == "execute_dmg") and not exec_unlocked
		var maxed: bool = (k == "crit_rate" and lv >= GameState.CRIT_RATE_MAX_LEVEL) or (k == "execute_rate" and lv >= GameState.EXECUTE_RATE_MAX_LEVEL)
		if stage_locked:
			btn.text = "STG 20"
			btn.disabled = true
		elif maxed:
			btn.text = "MAX"
			btn.disabled = true
		else:
			btn.text = "%s G" % cost.format(1)
			btn.disabled = _state.gold.lt(cost)

	if _lbl_growth_header != null:
		_lbl_growth_header.text = Loc.t("GROWTH POINTS: %d  (+3 / Level)") % _state.growth_points
	for gk in _growth_rows.keys():
		var gi: Dictionary = _growth_rows[gk]
		(gi["lbl"] as Label).text = "%s: %d" % [Loc.t(str(gi["name"])), _state.get_growth_alloc(gk)]
		(gi["btn"] as Button).disabled = (_state.growth_points <= 0)


## "1.055" -> "5.5", "1.01" -> "1": compounding growth shown as a percentage.
func _pct_label(growth: float) -> String:
	var pct: float = (growth - 1.0) * 100.0
	return ("%.0f" % pct) if is_equal_approx(pct, roundf(pct)) else ("%.1f" % pct)


## Boss fights and promotion trials block starting another trial.
func set_trial_busy(busy: bool) -> void:
	if _btn_promo_trial != null:
		_btn_promo_trial.disabled = busy or (not _state.has_next_promotion())
