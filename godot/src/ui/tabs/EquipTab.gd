class_name EquipTab
extends HudPart
## EQUIP tab: weapon list, enhancing and combining.

var _equip_rows: Dictionary = {}
var _lbl_equip_summary: Label
var _btn_batch_combine: Button


func build() -> void:
	# Rows are built once and refreshed in place: shard drops and equip changes
	# used to rebuild all 24 rows, which churned nodes and could eat a tap.
	var equip_page: VBoxContainer = hud.tab_pages["equip"] as VBoxContainer
	_kit.clear_container(equip_page)
	_equip_rows.clear()

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 4)
	_lbl_equip_summary = Label.new()
	_lbl_equip_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_equip_summary.add_theme_font_size_override("font_size", 8)
	_lbl_equip_summary.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49))
	top_bar.add_child(_lbl_equip_summary)

	_btn_batch_combine = _kit.make_btn("BATCH COMBINE", Vector2(104, 24), 8)
	_btn_batch_combine.pressed.connect(_on_batch_combine)
	top_bar.add_child(_btn_batch_combine)
	equip_page.add_child(top_bar)

	for w in GameData.get_weapons():
		var wid: String = str(w.get("id", ""))
		var row := _kit.make_card()
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 3)
		row.add_child(vbox)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		vbox.add_child(top)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(22, 22)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = load(str(w.get("icon", ""))) as Texture2D
		top.add_child(icon)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		var title := Label.new()
		title.add_theme_font_size_override("font_size", 9)
		title.add_theme_color_override("font_color", Color.from_string(str(w.get("color", "#ffffff")), Color.WHITE))
		var sub := Label.new()
		sub.add_theme_font_size_override("font_size", 8)
		sub.add_theme_color_override("font_color", Color(0.71, 0.69, 0.79))
		info.add_child(title)
		info.add_child(sub)
		var trait_def: Dictionary = GameData.get_weapon_trait(wid)
		var trait_lbl := Label.new()
		trait_lbl.add_theme_font_size_override("font_size", 8)
		trait_lbl.add_theme_color_override("font_color", Color(0.56, 0.90, 0.56))
		trait_lbl.text = "%s: %s" % [str(trait_def.get("name", "")), Loc.t(str(trait_def.get("desc", "")))]
		info.add_child(trait_lbl)
		top.add_child(info)

		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 4)
		vbox.add_child(actions)

		var eq_btn := _kit.make_btn("EQUIP", Vector2(72, 22), 7)
		eq_btn.pressed.connect(_on_equip_weapon.bind(wid))
		actions.add_child(eq_btn)

		var lv_btn := _kit.make_btn("+LV", Vector2(78, 22), 7)
		lv_btn.pressed.connect(_on_enhance_weapon.bind(wid))
		actions.add_child(lv_btn)

		var cmb_btn: Button = null
		if wid != "mythic_1":
			cmb_btn = _kit.make_btn("5->1", Vector2(74, 22), 7)
			cmb_btn.pressed.connect(_on_combine_weapon.bind(wid))
			actions.add_child(cmb_btn)

		equip_page.add_child(row)
		_equip_rows[wid] = {
			"def": w, "icon": icon, "title": title, "sub": sub,
			"eq_btn": eq_btn, "lv_btn": lv_btn, "cmb_btn": cmb_btn,
		}
	refresh()


func refresh() -> void:
	if _lbl_equip_summary == null:
		return
	_lbl_equip_summary.text = Loc.t("EQUIP BONUS: +%d%% ATK") % int(round((StatCalc.equip_atk_multiplier(_state) - 1.0) * 100.0))
	_btn_batch_combine.disabled = not EquipSystem.can_any_batch_combine(_state)
	for wid in _equip_rows.keys():
		var r: Dictionary = _equip_rows[wid] as Dictionary
		var w: Dictionary = r["def"] as Dictionary
		var unlocked: bool = _state.is_weapon_unlocked(wid)
		var count: int = _state.get_weapon_count(wid)
		var wlv: int = _state.get_weapon_level(wid)
		var is_eq: bool = (wid == _state.equipped_weapon_id)
		(r["icon"] as TextureRect).modulate = Color.WHITE if unlocked else Color(0.42, 0.42, 0.52)
		(r["title"] as Label).text = "%s  Lv.%d  x%d" % [str(w.get("name", "")), wlv, count]
		(r["sub"] as Label).text = Loc.t("Eq +%d%% | Own +%d%% ATK (%s)") % [
			int(round(StatCalc.weapon_equipped_bonus(_state, wid) * 100.0)),
			int(round(StatCalc.weapon_owned_bonus(_state, wid) * 100.0)),
			str(w.get("rarity", "")),
		]
		var eq_btn: Button = r["eq_btn"] as Button
		eq_btn.text = "EQUIPPED" if is_eq else ("EQUIP" if unlocked else "LOCKED")
		eq_btn.disabled = (not unlocked) or is_eq
		var lv_btn: Button = r["lv_btn"] as Button
		lv_btn.text = "MAX" if wlv >= EquipSystem.MAX_WEAPON_LEVEL else "+LV (%sS)" % StatCalc.weapon_enhance_cost(wlv).format(0)
		lv_btn.disabled = not EquipSystem.can_enhance(_state, wid)
		var cmb_btn: Button = r["cmb_btn"] as Button
		if cmb_btn != null:
			cmb_btn.text = "5->1 (%d/5)" % mini(count, 5)
			cmb_btn.disabled = not EquipSystem.can_combine(_state, wid)


func _on_equip_weapon(wid: String) -> void:
	if EquipSystem.equip_weapon(_state, wid):
		if _combat != null:
			_combat.refresh_equipment()
		else:
			hud.on_equipment_changed()
		SaveManager.save_game()


func _on_enhance_weapon(wid: String) -> void:
	if EquipSystem.enhance_weapon(_state, wid):
		hud.refresh_currencies()
		refresh()
		hud.hero_tab.refresh()
		hud.update_footer()
		SaveManager.save_game()


func _on_combine_weapon(wid: String) -> void:
	var res: Dictionary = EquipSystem.combine_weapon(_state, wid)
	if bool(res["ok"]):
		var w_next: Dictionary = GameData.get_weapon(str(res["to_id"]))
		hud.show_toast(Loc.t("Forged %s!%s") % [str(w_next.get("name", "")), Loc.t(" (Equipped)") if bool(res["auto_equipped"]) else ""])
		if _combat != null:
			_combat.refresh_equipment()
		refresh()
		hud.refresh_tab_badges()
		hud.update_footer()
		hud.play_sfx("combine")
		SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "combine")


func _on_batch_combine() -> void:
	if hud.rpc_in_flight:
		return
	if SupabaseClient.is_enabled():
		hud.rpc_in_flight = true
		SupabaseClient.rpc_batch_combine(_on_rpc_combine_done)
		return
	var res: Dictionary = EquipSystem.batch_combine(_state)
	var total: int = int(res["total_combines"])
	if total > 0:
		hud.show_toast(Loc.t("Batch combined %dx!") % total)
		if _combat != null:
			_combat.refresh_equipment()
		refresh()
		hud.refresh_tab_badges()
		hud.update_footer()
		hud.play_sfx("combine")
		SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "combine")


func _on_rpc_combine_done(res: Dictionary) -> void:
	hud.rpc_in_flight = false
	if not bool(res.get("ok", false)):
		hud.show_toast(Loc.t("Combine failed: %s") % str(res.get("error", "ERR")))
		return
	var total: int = int(res.get("total_combines", 0))
	hud.show_toast(Loc.t("Batch combined %dx!") % total)
	if _combat != null:
		_combat.refresh_equipment()
	refresh()
	hud.refresh_tab_badges()
	hud.update_footer()
