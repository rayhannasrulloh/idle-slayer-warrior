class_name AscendPopup
extends HudPopup
## Ascension screen: this run's Embers, the Ember tree, a separate confirmation
## page and the short "ascended" sequence.

## The confirm button stays locked this long, so one mistap can never ascend.
const CONFIRM_LOCK_SEC: float = 1.5
const BRANCH_LABELS := {
	"wrath": "WRATH  -  damage",
	"fortune": "FORTUNE  -  rewards",
	"haste": "HASTE  -  time",
}
const LOSE_TEXT: String = "- Stage: you restart at Stage %d\n- All your Gold\n- All Gold enhancements"
const KEEP_TEXT: String = "- Level, growth points and rank\n- Weapons, skills and Shards\n- Diamonds, quests and daily streak\n- Best stage, skill slots and Ember tree"
const NOTE_TEXT: String = "Climbing back takes about a quarter of the time. The gain builds up over days, not minutes. Offline rewards follow your current stage, so ascend when you have time to play."

var _tree_page: VBoxContainer
var _confirm_page: VBoxContainer
var _lbl_embers: Label
var _lbl_count: Label
var _lbl_run: Label
var _btn_ascend: Button
var _node_rows: Dictionary = {}
var _lbl_confirm_gain: Label
var _lbl_lose: Label
var _btn_confirm: Button
var _confirm_lock: float = 0.0
var _burst: ColorRect
var _lbl_burst: Label
var _burst_tween: Tween
var _busy: bool = false


func build() -> void:
	var root_ctrl := hud.get_parent() as Control
	if root_ctrl == null:
		return
	_overlay = ColorRect.new()
	_overlay.color = Color(0.05, 0.04, 0.09, 0.86)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.add_child.call_deferred(_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(328, 540)
	panel.add_theme_stylebox_override("panel", _kit.style_panel)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	hdr.add_child(_ember_icon())
	var title: Label = _label("ASCENSION", 11, Color(0.99, 0.89, 0.49))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var close_btn := _kit.make_btn("X", Vector2(28, 22), 8)
	close_btn.pressed.connect(close)
	hdr.add_child(close_btn)
	vb.add_child(hdr)

	_build_tree_page(vb)
	_build_confirm_page(vb)
	_build_burst()
	EventBus.stage_changed.connect(_on_run_changed.unbind(2))
	EventBus.state_reloaded.connect(_on_run_changed)


func _build_tree_page(parent: Control) -> void:
	_tree_page = _page(parent)
	var info := HBoxContainer.new()
	_lbl_embers = _label("", 9, Color(0.95, 0.62, 0.35))
	_lbl_embers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_count = _label("", 8, Color(0.75, 0.73, 0.84))
	info.add_child(_lbl_embers)
	info.add_child(_lbl_count)
	_tree_page.add_child(info)

	var run_card := _kit.make_card()
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	run_card.add_child(hb)
	_lbl_run = _label("", 8, Color(0.96, 0.97, 1.0))
	_lbl_run.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_run.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hb.add_child(_lbl_run)
	_btn_ascend = _kit.make_btn("ASCEND", Vector2(76, 30), 9)
	_btn_ascend.pressed.connect(show_confirm)
	hb.add_child(_btn_ascend)
	_tree_page.add_child(run_card)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tree_page.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 3)
	scroll.add_child(list)
	_node_rows.clear()
	var branch: String = ""
	for n in GameData.get_ember_nodes():
		var def: Dictionary = n
		if str(def.get("branch", "")) != branch:
			branch = str(def.get("branch", ""))
			list.add_child(_kit.make_section_label(str(BRANCH_LABELS.get(branch, branch.to_upper()))))
		_add_node_row(list, def)


func _add_node_row(list: Control, def: Dictionary) -> void:
	var id: String = str(def["id"])
	var row := _kit.make_card()
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	row.add_child(hb)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	hb.add_child(info)
	var name_lbl: Label = _label("", 9, Color(0.96, 0.97, 1.0))
	var desc_lbl: Label = _label("", 8, Color(0.71, 0.69, 0.79))
	info.add_child(name_lbl)
	info.add_child(desc_lbl)
	var btn := _kit.make_btn("", Vector2(76, 28), 8)
	btn.pressed.connect(buy.bind(id))
	hb.add_child(btn)
	list.add_child(row)
	_node_rows[id] = { "def": def, "name": name_lbl, "desc": desc_lbl, "btn": btn }


func _build_confirm_page(parent: Control) -> void:
	_confirm_page = _page(parent)
	_confirm_page.visible = false
	_lbl_confirm_gain = _label("", 12, Color(0.95, 0.62, 0.35))
	_lbl_confirm_gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_page.add_child(_lbl_confirm_gain)

	_confirm_page.add_child(_label("YOU LOSE", 9, Color(0.93, 0.45, 0.45)))
	_lbl_lose = _label("", 8, Color(0.96, 0.97, 1.0))
	_confirm_page.add_child(_card_with(_lbl_lose))
	_confirm_page.add_child(_label("YOU KEEP", 9, Color(0.56, 0.90, 0.56)))
	_confirm_page.add_child(_card_with(_label(KEEP_TEXT, 8, Color(0.96, 0.97, 1.0))))
	var note: Label = _label(NOTE_TEXT, 8, Color(0.75, 0.73, 0.84))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_confirm_page.add_child(note)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	_confirm_page.add_child(btns)
	# BACK sits on the right, where the ASCEND button was: a double tap goes back.
	_btn_confirm = _kit.make_btn("", Vector2(0, 32), 9)
	_btn_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_confirm.pressed.connect(confirm)
	btns.add_child(_btn_confirm)
	var back := _kit.make_btn("BACK", Vector2(0, 32), 9)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(show_tree)
	btns.add_child(back)


func _build_burst() -> void:
	_burst = ColorRect.new()
	_burst.set_anchors_preset(Control.PRESET_FULL_RECT)
	_burst.visible = false
	_burst.mouse_filter = Control.MOUSE_FILTER_STOP
	_burst.gui_input.connect(_on_burst_input)
	_overlay.add_child(_burst)
	_lbl_burst = _label("", 14, Color(0.99, 0.89, 0.49))
	_lbl_burst.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lbl_burst.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_burst.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_burst.add_theme_constant_override("outline_size", 4)
	_lbl_burst.add_theme_color_override("font_outline_color", Color(0.078, 0.063, 0.122))
	_burst.add_child(_lbl_burst)


func _page(parent: Control) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 6)
	parent.add_child(page)
	return page


func _label(text: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _card_with(content: Control) -> PanelContainer:
	var card := _kit.make_card()
	card.add_child(content)
	return card


func _ember_icon() -> TextureRect:
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(16, 16)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = load("res://assets/sprites/ui/icon_ember.png") as Texture2D
	return icon


func open() -> void:
	if _overlay == null:
		return
	show_tree()
	_overlay.visible = true
	hud.hint_banner.hide_for_popup()


func close() -> void:
	if _burst_tween != null and _burst_tween.is_valid():
		_burst_tween.kill()
	if _overlay != null:
		_burst.visible = false
		_overlay.visible = false


func show_tree() -> void:
	_confirm_page.visible = false
	_tree_page.visible = true
	refresh()


func show_confirm() -> void:
	if not AscensionSystem.can_ascend(_state):
		return
	_tree_page.visible = false
	_confirm_page.visible = true
	_confirm_lock = CONFIRM_LOCK_SEC
	refresh()


func _process(delta: float) -> void:
	if _confirm_lock <= 0.0 or _confirm_page == null or not _confirm_page.visible:
		return
	_confirm_lock -= delta
	if _confirm_lock <= 0.0:
		refresh()


func _on_run_changed() -> void:
	if is_open():
		refresh()


func refresh() -> void:
	if _overlay == null:
		return
	var can: bool = AscensionSystem.can_ascend(_state)
	var gain: int = AscensionSystem.embers_for_stage(_state.stage)
	_lbl_embers.text = Loc.t("SOUL EMBERS: %d") % _state.embers
	_lbl_count.text = Loc.t("Ascended %dx") % _state.ascensions
	if can:
		_lbl_run.text = Loc.t("Stage %d gives +%d Embers.\nEvery stage deeper gives about 2%% more.") % [_state.stage, gain]
	else:
		_lbl_run.text = Loc.t("Reach Stage %d to ascend: trade this run for permanent power. (Now: Stage %d)") % [GameData.get_ascension_unlock_stage(), _state.stage]
	_btn_ascend.disabled = not can or _busy or hud.rpc_in_flight

	for id in _node_rows.keys():
		_refresh_node_row(str(id))

	_lbl_confirm_gain.text = Loc.t("+%d SOUL EMBERS") % gain
	_lbl_lose.text = Loc.t(LOSE_TEXT) % AscensionSystem.start_stage(_state)
	_btn_confirm.disabled = not can or _busy or hud.rpc_in_flight or _confirm_lock > 0.0
	_btn_confirm.text = "ASCENDING..." if _busy else ("READ FIRST..." if _confirm_lock > 0.0 else "ASCEND NOW")


func _refresh_node_row(id: String) -> void:
	var r: Dictionary = _node_rows[id]
	var def: Dictionary = r["def"]
	var lv: int = AscensionSystem.node_level(_state, id)
	var cost: int = AscensionSystem.node_cost(_state, id)
	var per: float = float(def.get("per_level", 0.0))
	var effect: String = str(def.get("effect", ""))
	(r["name"] as Label).text = "%s  %d/%d" % [str(def.get("name", id)), lv, int(def.get("max_level", 0))]
	var now_text: String = effect_text(effect, per * float(lv))
	(r["desc"] as Label).text = now_text if cost < 0 else ("%s  >  %s" % [effect_value(effect, per * float(lv)), effect_text(effect, per * float(lv + 1))])
	var btn: Button = r["btn"] as Button
	btn.text = "MAX" if cost < 0 else ("%d Ember" % cost)
	btn.disabled = not AscensionSystem.can_buy(_state, id) or _busy or hud.rpc_in_flight


static func effect_value(effect: String, total: float) -> String:
	match effect:
		"start_stage": return "Stage %d" % (1 + int(total))
		"offline_hours": return Loc.t("%dh") % (int(OfflineProgress.MAX_OFFLINE_SEC / 3600) + int(total))
		_: return "+%d%%" % int(round(total * 100.0))


static func effect_text(effect: String, total: float) -> String:
	var v: String = effect_value(effect, total)
	match effect:
		"power": return Loc.t("%s ATK and Max HP") % v
		"boss_dmg": return Loc.t("%s damage to bosses") % v
		"gold": return "%s Gold" % v
		"exp": return "%s EXP" % v
		"shards": return Loc.t("%s Shards") % v
		"start_stage": return Loc.t("%s start (next run)") % v
		"offline_hours": return Loc.t("%s offline cap") % v
		_: return v


func buy(id: String) -> void:
	if _busy or hud.rpc_in_flight or not AscensionSystem.can_buy(_state, id):
		return
	if SupabaseClient.is_enabled():
		_set_busy(true)
		SupabaseClient.rpc_buy_ember_node(id, AscensionSystem.node_level(_state, id), _on_rpc_buy_done)
		return
	AscensionSystem.buy_node(_state, id)
	SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "ember")
	_after_buy()


func _on_rpc_buy_done(res: Dictionary) -> void:
	_set_busy(false)
	if bool(res.get("ok", false)):
		_after_buy()
	else:
		hud.show_toast(_error_text(str(res.get("error", "ERR"))))
		_sync_hud()


func _after_buy() -> void:
	hud.play_sfx("level_up")
	_sync_hud()


func confirm() -> void:
	if not _confirm_page.visible or _busy or hud.rpc_in_flight or _confirm_lock > 0.0 or not AscensionSystem.can_ascend(_state):
		return
	if SupabaseClient.is_enabled():
		_set_busy(true)
		SupabaseClient.rpc_ascend(_state.ascensions, _on_rpc_ascend_done)
		return
	var res: Dictionary = AscensionSystem.ascend(_state)
	SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "ascend")
	_after_ascend(res)


func _on_rpc_ascend_done(res: Dictionary) -> void:
	_set_busy(false)
	if bool(res.get("ok", false)):
		_after_ascend(res)
	else:
		hud.show_toast(_error_text(str(res.get("error", "ERR"))))
		show_tree()


func _after_ascend(res: Dictionary) -> void:
	# Same path as a replaced save: combat drops the old fight, wave and backdrop.
	EventBus.state_reloaded.emit()
	_sync_hud()
	show_tree()
	hud.play_sfx("level_up")
	_overlay.visible = true
	_lbl_burst.text = Loc.t("ASCENSION %d\n\n+%d SOUL EMBERS\n\nTap to spend them") % [_state.ascensions, int(res.get("embers_gained", 0))]
	_burst.color = Color(1.0, 0.78, 0.42, 1.0)
	_burst.modulate = Color.WHITE
	_lbl_burst.modulate.a = 0.0
	_burst.visible = true
	if _burst_tween != null and _burst_tween.is_valid():
		_burst_tween.kill()
	_burst_tween = create_tween()
	_burst_tween.tween_property(_burst, "color", Color(0.09, 0.05, 0.08, 0.97), 0.9).set_ease(Tween.EASE_OUT)
	_burst_tween.parallel().tween_property(_lbl_burst, "modulate:a", 1.0, 0.6).set_delay(0.3)


func _on_burst_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		_burst.visible = false


func _set_busy(busy: bool) -> void:
	_busy = busy
	hud.rpc_in_flight = busy
	refresh()


func _sync_hud() -> void:
	EventBus.stats_changed.emit()
	hud.refresh_all()
	refresh()


static func _error_text(error: String) -> String:
	match error:
		"STAGE_TOO_LOW": return "Your cloud save has not reached the unlock stage yet."
		"TOO_SOON": return "Too soon after your last Ascension. Try again later."
		"STALE_RUN": return "This run already ascended."
		"LEVEL_CHANGED": return "Ember tree updated from the cloud. Try again."
		"INSUFFICIENT_EMBERS": return "Not enough Embers."
		_: return Loc.t("Ascension needs the server (%s). Try again.") % error


func is_open() -> bool:
	return _overlay != null and _overlay.visible


func on_back() -> void:
	if _burst.visible:
		_burst.visible = false
	elif _confirm_page.visible:
		show_tree()
	else:
		close()
