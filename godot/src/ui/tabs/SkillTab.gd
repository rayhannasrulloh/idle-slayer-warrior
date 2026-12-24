class_name SkillTab
extends HudPart
## SKILL tab: presets and the skill list. USE fills the first empty slot.


func rebuild() -> void:
	var skill_page: VBoxContainer = hud.tab_pages["skill"] as VBoxContainer
	_kit.clear_container(skill_page)

	var unlocked_slots: int = StatCalc.unlocked_skill_slots(_state)

	# Presets and how many slots are in use
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 4)
	for p in range(GameState.SKILL_PRESET_COUNT):
		var is_cur: bool = (p == _state.active_skill_preset)
		var pb := _kit.make_btn("P%d" % (p + 1), Vector2(36, 22), 8)
		pb.add_theme_stylebox_override("normal", _kit.style_tab_active if is_cur else _kit.style_tab_inactive)
		pb.add_theme_stylebox_override("hover", _kit.style_tab_active if is_cur else _kit.style_tab_inactive)
		pb.pressed.connect(_on_switch_preset.bind(p))
		preset_row.add_child(pb)

	var slot_lbl := Label.new()
	slot_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slot_lbl.add_theme_font_size_override("font_size", 8)
	slot_lbl.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49))
	slot_lbl.text = Loc.t("SLOTS USED: %d/%d") % [_state.get_unlocked_active_skills().size(), unlocked_slots]
	preset_row.add_child(slot_lbl)
	skill_page.add_child(preset_row)

	for sk in GameData.get_skills():
		var sid: String = str(sk.get("id", ""))
		var slv: int = _state.get_skill_level(sid)
		var unlocked: bool = slv > 0
		var equipped_at: int = -1
		for i in range(unlocked_slots):
			if i < _state.active_skill_ids.size() and _state.active_skill_ids[i] == sid:
				equipped_at = i
				break

		var row := _kit.make_card()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		row.add_child(hbox)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(32, 32)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.texture = load(str(sk.get("icon", ""))) as Texture2D
		icon.modulate = Color.WHITE if unlocked else Color(0.40, 0.40, 0.50)
		hbox.add_child(icon)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		var title := Label.new()
		title.add_theme_font_size_override("font_size", 8)
		title.add_theme_color_override("font_color", Color.from_string(str(sk.get("tint", "#fce47e")), Color.WHITE))
		var lv_tag: String = Loc.t("LOCKED")
		if unlocked:
			lv_tag = "Lv.MAX" if slv >= GameState.MAX_SKILL_LEVEL else "Lv.%d" % slv
		title.text = "%s | %s | %s" % [str(sk.get("name", "")), str(sk.get("element", "")), lv_tag]
		var desc := Label.new()
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 8)
		desc.add_theme_color_override("font_color", Color(0.75, 0.73, 0.84))
		desc.text = str(sk.get("desc", ""))
		info.add_child(title)
		info.add_child(desc)
		var hint: String = _skill_element_hint(sk)
		if not hint.is_empty():
			var hint_lbl := Label.new()
			hint_lbl.add_theme_font_size_override("font_size", 7)
			var counters: bool = StatCalc.element_mult(str(sk.get("element", "")), GameData.get_zone_element(_state.stage)) > 1.0
			hint_lbl.add_theme_color_override("font_color", Color(0.56, 0.90, 0.56) if counters else Color(0.82, 0.25, 0.27))
			hint_lbl.text = hint
			info.add_child(hint_lbl)
		hbox.add_child(info)

		var btn_label: String = "LOCKED"
		if unlocked:
			btn_label = "REMOVE" if equipped_at != -1 else "USE"
		var act_btn := _kit.make_btn(btn_label, Vector2(56, 26), 7)
		act_btn.disabled = not unlocked
		if equipped_at != -1:
			act_btn.pressed.connect(_on_unequip_skill_slot.bind(equipped_at))
		else:
			act_btn.pressed.connect(_on_equip_skill.bind(sid))
		hbox.add_child(act_btn)
		skill_page.add_child(row)


## "COUNTERS FROST ZONE x1.5" / "RESISTED HERE x0.75" for damaging skills, "" otherwise.
func _skill_element_hint(sk: Dictionary) -> String:
	if float(sk.get("coeff", 0.0)) <= 0.0 or _state == null:
		return ""
	var zone_el: String = GameData.get_zone_element(_state.stage)
	var m: float = StatCalc.element_mult(str(sk.get("element", "")), zone_el)
	if m > 1.0:
		return Loc.t("COUNTERS %s ZONE  x%s") % [zone_el.to_upper(), str(StatCalc.ELEMENT_COUNTER_MULT)]
	if m < 1.0:
		return Loc.t("RESISTED IN %s ZONE  x%s") % [zone_el.to_upper(), str(StatCalc.ELEMENT_SAME_MULT)]
	return ""


func _on_switch_preset(preset_idx: int) -> void:
	if _state.switch_skill_preset(preset_idx):
		if _combat != null:
			_combat.refresh_skills()
		else:
			hud.on_skills_changed()
		SaveManager.save_game()


func _on_equip_skill(sid: String) -> void:
	if _state.first_empty_skill_slot() == -1:
		hud.show_toast("All skill slots are full. Remove a skill first.")
		return
	if _state.equip_skill(sid):
		if _combat != null:
			_combat.refresh_skills()
		else:
			hud.on_skills_changed()
		SaveManager.save_game()


func _on_unequip_skill_slot(slot_idx: int) -> void:
	if _state.set_skill_in_slot(slot_idx, ""):
		if _combat != null:
			_combat.refresh_skills()
		else:
			hud.on_skills_changed()
		SaveManager.save_game()
