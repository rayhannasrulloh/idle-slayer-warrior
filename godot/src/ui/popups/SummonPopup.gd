class_name SummonPopup
extends HudPopup
## Card reveal shown after every pull.

const SUMMON_CARD_SIZE := Vector2(60, 76)
const SUMMON_REVEAL_STEP: float = 0.14
const RARITY_RANK := {"Common": 0, "Uncommon": 1, "Rare": 2, "Epic": 3, "Legendary": 4, "Mythic": 5}

var _summon_overlay: ColorRect
var _lbl_summon_title: Label
var _lbl_summon_extra: Label
var _summon_grid: GridContainer
var _summon_cards: Array[Dictionary] = []
var _summon_items: Array = []
var _summon_kind: String = "weapon"
var _summon_count: int = 1
var _summon_revealed: int = 0
var _summon_extra_text: String = ""
var _summon_tween: Tween
var _btn_summon_again: Button
var _btn_summon_ok: Button


func build() -> void:
	var root_ctrl := hud.get_parent() as Control
	if root_ctrl == null:
		return
	_summon_overlay = ColorRect.new()
	_summon_overlay.color = Color(0.03, 0.02, 0.07, 0.86)
	_summon_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_summon_overlay.visible = false
	_summon_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_summon_overlay.gui_input.connect(_on_summon_overlay_input)
	root_ctrl.add_child.call_deferred(_summon_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_summon_overlay.add_child(center)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_PASS
	center.add_child(vb)

	_lbl_summon_title = Label.new()
	_lbl_summon_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_summon_title.add_theme_font_size_override("font_size", 12)
	_lbl_summon_title.add_theme_constant_override("outline_size", 4)
	_lbl_summon_title.add_theme_color_override("font_outline_color", Color(0.078, 0.063, 0.122))
	_lbl_summon_title.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49))
	vb.add_child(_lbl_summon_title)

	_summon_grid = GridContainer.new()
	_summon_grid.columns = 5
	_summon_grid.add_theme_constant_override("h_separation", 5)
	_summon_grid.add_theme_constant_override("v_separation", 6)
	_summon_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	vb.add_child(_summon_grid)
	_summon_cards.clear()
	for _i in range(10):
		var card := PanelContainer.new()
		card.custom_minimum_size = SUMMON_CARD_SIZE
		card.add_theme_stylebox_override("panel", _kit.style_slot)
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 1)
		card.add_child(cv)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(32, 32)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cv.add_child(icon)
		var name_lbl := Label.new()
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.custom_minimum_size = Vector2(54, 0)
		name_lbl.add_theme_font_size_override("font_size", 7)
		cv.add_child(name_lbl)
		var tag_lbl := Label.new()
		tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_lbl.add_theme_font_size_override("font_size", 7)
		cv.add_child(tag_lbl)
		_summon_grid.add_child(card)
		_summon_cards.append({"card": card, "icon": icon, "name": name_lbl, "tag": tag_lbl})

	_lbl_summon_extra = Label.new()
	_lbl_summon_extra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_summon_extra.add_theme_font_size_override("font_size", 8)
	_lbl_summon_extra.add_theme_color_override("font_color", Color(0.91, 0.42, 0.89))
	vb.add_child(_lbl_summon_extra)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 8)
	vb.add_child(btns)
	_btn_summon_again = _kit.make_btn("AGAIN", Vector2(120, 28), 9)
	_btn_summon_again.pressed.connect(_on_summon_again)
	btns.add_child(_btn_summon_again)
	_btn_summon_ok = _kit.make_btn("OK", Vector2(120, 28), 9)
	_btn_summon_ok.pressed.connect(close)
	btns.add_child(_btn_summon_ok)


## items: [{icon, name, tag, color, rank}], revealed lowest rank first so the
## best pull lands last.
func play(kind: String, count: int, items: Array, extra: String) -> void:
	if _summon_overlay == null or items.is_empty():
		return
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["rank"]) < int(b["rank"]))
	_summon_items = items
	_summon_kind = kind
	_summon_count = count
	_summon_revealed = 0
	_lbl_summon_title.text = Loc.t("%s SUMMON  x%d") % [Loc.t("WEAPON" if kind == "weapon" else "SKILL"), count]
	_lbl_summon_extra.text = ""
	_summon_extra_text = extra
	_summon_grid.columns = mini(5, items.size())
	for i in range(_summon_cards.size()):
		var c: Dictionary = _summon_cards[i]
		var card: PanelContainer = c["card"] as PanelContainer
		card.visible = i < items.size()
		card.scale = Vector2.ONE
		card.modulate = Color(0.35, 0.33, 0.45)
		(c["icon"] as TextureRect).texture = null
		(c["name"] as Label).text = "?"
		(c["name"] as Label).add_theme_color_override("font_color", Color(0.75, 0.73, 0.84))
		(c["tag"] as Label).text = ""
	_btn_summon_again.visible = false
	_btn_summon_ok.visible = false
	_summon_overlay.visible = true
	hud.hint_banner.hide_for_popup()
	if _summon_tween != null and _summon_tween.is_valid():
		_summon_tween.kill()
	_summon_tween = create_tween()
	# A single pull gets a short build-up; a x10 deals cards quickly.
	_summon_tween.tween_interval(0.35 if items.size() == 1 else 0.15)
	for i in range(items.size()):
		_summon_tween.tween_callback(_reveal_summon_card.bind(i))
		_summon_tween.tween_interval(SUMMON_REVEAL_STEP if int((items[i] as Dictionary)["rank"]) < 3 else SUMMON_REVEAL_STEP * 3.0)
	_summon_tween.tween_callback(_finish_summon_reveal)


func _reveal_summon_card(i: int) -> void:
	if i < _summon_revealed or i >= _summon_items.size():
		return
	_summon_revealed = i + 1
	var it: Dictionary = _summon_items[i]
	var c: Dictionary = _summon_cards[i]
	var card: PanelContainer = c["card"] as PanelContainer
	var col: Color = it["color"] as Color
	(c["icon"] as TextureRect).texture = it["icon"] as Texture2D
	(c["name"] as Label).text = str(it["name"])
	(c["name"] as Label).add_theme_color_override("font_color", col)
	(c["tag"] as Label).text = str(it["tag"])
	(c["tag"] as Label).add_theme_color_override("font_color", col)
	var rank: int = int(it["rank"])
	card.pivot_offset = SUMMON_CARD_SIZE * 0.5
	card.scale = Vector2(0.05, 1.15)
	card.modulate = Color(2.0, 2.0, 2.0) if rank >= 3 else Color(1.4, 1.4, 1.4)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate", Color.WHITE, 0.30 if rank < 3 else 0.6)
	if rank >= 4:
		hud.play_sfx("level_up")
	elif rank >= 3:
		hud.play_sfx("crit")
	else:
		hud.play_sfx("hit")


func _finish_summon_reveal() -> void:
	for i in range(_summon_revealed, _summon_items.size()):
		_reveal_summon_card(i)
	_lbl_summon_extra.text = _summon_extra_text
	_btn_summon_ok.visible = true
	_btn_summon_again.visible = true
	var cost: BigNumber = hud.summon_tab.cost(_summon_kind, _summon_count)
	_btn_summon_again.text = Loc.t("AGAIN x%d (%s Dia)") % [_summon_count, cost.format(0)]
	_btn_summon_again.disabled = hud.rpc_in_flight or _state.diamonds.lt(cost)


func _on_summon_overlay_input(ev: InputEvent) -> void:
	# Tap anywhere skips the deal and shows every card at once.
	var tapped: bool = (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed)
	if tapped and _summon_tween != null and _summon_tween.is_valid() and _summon_tween.is_running():
		_summon_tween.kill()
		_finish_summon_reveal()


func _on_summon_again() -> void:
	close()
	if _summon_kind == "weapon":
		hud.summon_tab.summon_weapons(_summon_count)
	else:
		hud.summon_tab.summon_skills(_summon_count)


func close() -> void:
	if _summon_tween != null and _summon_tween.is_valid():
		_summon_tween.kill()
	if _summon_overlay != null:
		_summon_overlay.visible = false


func weapon_items(results: Dictionary) -> Array:
	var items: Array = []
	for wid in results.keys():
		var w: Dictionary = GameData.get_weapon(str(wid))
		var rarity: String = str(w.get("rarity", ""))
		for _n in range(int(results[wid])):
			items.append({
				"icon": load(str(w.get("icon", ""))) as Texture2D,
				"name": str(w.get("name", wid)),
				"tag": rarity.to_upper(),
				"color": Color.from_string(str(w.get("color", "#ffffff")), Color.WHITE),
				"rank": int(RARITY_RANK.get(rarity, 0)),
			})
	return items


func skill_items(results: Dictionary) -> Array:
	var items: Array = []
	for sid in results.keys():
		var sk: Dictionary = GameData.get_skill(str(sid))
		var slv: int = _state.get_skill_level(str(sid))
		for _n in range(int(results[sid])):
			items.append({
				"icon": load(str(sk.get("icon", ""))) as Texture2D,
				"name": str(sk.get("name", sid)),
				"tag": "Lv.MAX" if slv >= GameState.MAX_SKILL_LEVEL else "Lv.%d" % slv,
				"color": Color.from_string(str(sk.get("tint", "#fce47e")), Color.WHITE),
				"rank": 2,
			})
	return items


func is_open() -> bool:
	return _summon_overlay != null and _summon_overlay.visible


func on_back() -> void:
	close()
