class_name BestiaryPopup
extends HudPopup
## Bestiary: one row per mob and boss with its picture, element, kills and tiers.

var _rows: Dictionary = {}
var _lbl_total: Label
var _btn_claim: Button


func build() -> void:
	var body: VBoxContainer = _build_frame("BESTIARY", Vector2(328, 540))
	var top := HBoxContainer.new()
	_lbl_total = _kit.make_label("", 8, Color(0.75, 0.73, 0.84))
	_lbl_total.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_lbl_total)
	_btn_claim = _kit.make_btn("", Vector2(120, 28), 8)
	_btn_claim.pressed.connect(claim_all)
	top.add_child(_btn_claim)
	body.add_child(top)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 3)
	scroll.add_child(list)
	for id in BestiarySystem.entries():
		_add_row(list, id)
	EventBus.quests_changed.connect(_refresh_if_open)
	EventBus.state_reloaded.connect(_refresh_if_open)


func _add_row(list: Control, id: String) -> void:
	var row := _kit.make_card()
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	row.add_child(hb)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(48, 44)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = _kit.enemy_portrait(id)
	hb.add_child(pic)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	hb.add_child(info)
	var name_lbl: Label = _kit.make_label("", 9, Color.WHITE)
	var zone_lbl: Label = _kit.make_label("", 8, Color(0.71, 0.69, 0.79))
	var kills_lbl: Label = _kit.make_label("", 8, Color(0.96, 0.97, 1.0))
	info.add_child(name_lbl)
	info.add_child(zone_lbl)
	info.add_child(kills_lbl)
	list.add_child(row)
	_rows[id] = { "pic": pic, "name": name_lbl, "zone": zone_lbl, "kills": kills_lbl }


func _zone_text(id: String) -> String:
	var names: PackedStringArray = []
	for z in GameData.get_zones():
		var zone: Dictionary = z
		if str(zone.get("boss", "")) == id or (zone.get("enemies", []) as Array).has(id):
			names.append(str(zone.get("name", "")).capitalize())
	if names.size() > 2:
		return Loc.t("%s and %d more zones") % [names[0], names.size() - 1]
	return ", ".join(names)


func open() -> void:
	refresh()
	_overlay.visible = true
	hud.hint_banner.hide_for_popup()


func _refresh_if_open() -> void:
	if is_open():
		refresh()


func refresh() -> void:
	var seen: int = 0
	for key in _rows.keys():
		var id: String = str(key)
		var r: Dictionary = _rows[id]
		var def: Dictionary = GameData.get_enemy(id)
		var kills: int = BestiarySystem.kills(_state, id)
		var tiers: Array = BestiarySystem.tiers(id)
		var reached: int = BestiarySystem.tier_reached(_state, id)
		var known: bool = kills > 0
		if known:
			seen += 1
		# Unmet enemies are a dark shape, so the list shows what is still out there.
		(r["pic"] as TextureRect).modulate = Color.WHITE if known else Color(0.0, 0.0, 0.0, 0.75)
		(r["zone"] as Label).text = _zone_text(id)
		var name_lbl: Label = r["name"] as Label
		name_lbl.text = "%s | %s" % [str(def.get("name", "")), str(def.get("element", ""))] if known else "???"
		name_lbl.add_theme_color_override("font_color", GameData.get_element_color(str(def.get("element", ""))) if known else Color(0.55, 0.53, 0.65))
		var kills_lbl: Label = r["kills"] as Label
		if reached >= tiers.size():
			kills_lbl.text = Loc.t("%d kills | Tier %d/%d COMPLETE") % [kills, reached, tiers.size()]
		else:
			var next: Dictionary = tiers[reached]
			kills_lbl.text = Loc.t("%d / %d kills | Tier %d/%d | +%d Dia") % [kills, int(next["kills"]), reached, tiers.size(), int(next["reward_dia"])]
		kills_lbl.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49) if reached > BestiarySystem.tier_claimed(_state, id) else Color(0.96, 0.97, 1.0))
	_lbl_total.text = Loc.t("Found %d / %d") % [seen, _rows.size()]
	var dia: int = BestiarySystem.claimable_dia(_state)
	_btn_claim.text = Loc.t("CLAIM +%d Dia") % dia if dia > 0 else "NOTHING YET"
	_btn_claim.disabled = dia <= 0


func claim_all() -> void:
	var dia: int = BestiarySystem.claim_all(_state)
	if dia <= 0:
		return
	hud.show_toast(Loc.t("Bestiary +%d Dia!") % dia)
	hud.play_sfx("level_up")
	EventBus.currency_changed.emit()
	EventBus.quests_changed.emit()
	refresh()
	SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "bestiary")
