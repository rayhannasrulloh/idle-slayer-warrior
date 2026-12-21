class_name GameHUD
extends Node
## Connects SafeAreaRoot UI widgets to CombatLoop, GameState, EventBus, and SaveManager.

const TAB_NAMES: PackedStringArray = ["hero", "equip", "skill", "summon"]

@export var combat_viewport_path: NodePath
@export var bottom_panel_path: NodePath

var _combat: CombatLoop
var _state: GameState
var _active_tab: String = "hero"
var _toast_timer: float = 0.0
var _save_flash_timer: float = 0.0

# Top HUD refs
var _lbl_gold: Label
var _lbl_diamonds: Label
var _lbl_shards: Label
var _lbl_stage: Label
var _lbl_wave: Label
var _bar_wave_fill: ColorRect
var _btn_boss: Button
var _btn_auto: Button
var _lbl_toast: Label

# Vitals refs
var _bar_hp_fill: ColorRect
var _lbl_hp: Label
var _bar_mp_fill: ColorRect
var _lbl_mp: Label
var _bar_exp_fill: ColorRect
var _lbl_exp: Label

# Skill slots
var _skill_overlays: Array[Label] = []
var _skill_icons: Array[TextureRect] = []

# Tab buttons & pages
var _tab_buttons: Dictionary = {}
var _tab_pages: Dictionary = {}
var _style_tab_active: StyleBoxTexture
var _style_tab_inactive: StyleBoxTexture
var _style_btn: StyleBoxTexture
var _style_slot: StyleBoxTexture

# Enhancement rows: key -> { lv_lbl, desc_lbl, btn }
var _enhance_rows: Dictionary = {}
var _lbl_footer: Label


func _ready() -> void:
	_state = SaveManager.state
	_load_styles()
	_cache_nodes()
	_build_tab_contents()
	_connect_signals()

	if _combat != null:
		var cv: Control = get_node(combat_viewport_path) as Control
		_combat.bind_parallax(
			cv.get_node("ParallaxMountains") as TextureRect,
			cv.get_node("ParallaxTrees") as TextureRect,
			cv.get_node("ParallaxGround") as TextureRect
		)
		_combat.initialize(_state, true)

	_select_tab("hero")
	_refresh_all()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _lbl_toast != null:
			_lbl_toast.modulate.a = clampf(_toast_timer / 0.45, 0.0, 1.0)
			if _toast_timer <= 0.0:
				_lbl_toast.visible = false
	if _save_flash_timer > 0.0:
		_save_flash_timer -= delta
		if _save_flash_timer <= 0.0:
			_update_footer()


func _load_styles() -> void:
	_style_tab_active = _make_style("res://assets/sprites/ui/tab_active.png", 5)
	_style_tab_inactive = _make_style("res://assets/sprites/ui/tab_inactive.png", 5)
	_style_btn = _make_style("res://assets/sprites/ui/btn_normal.png", 6)
	_style_slot = _make_style("res://assets/sprites/ui/slot_frame.png", 5)


func _make_style(path: String, margin: float) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(path) as Texture2D
	sb.texture_margin_left = margin
	sb.texture_margin_top = margin
	sb.texture_margin_right = margin
	sb.texture_margin_bottom = margin
	return sb


func _cache_nodes() -> void:
	var cv: Control = get_node(combat_viewport_path) as Control
	var bp: Control = get_node(bottom_panel_path) as Control
	_combat = cv.get_node("CombatLoop") as CombatLoop

	_lbl_gold = cv.get_node("TopHUD/GoldChip/Row/Val") as Label
	_lbl_diamonds = cv.get_node("TopHUD/DiamondChip/Row/Val") as Label
	_lbl_shards = cv.get_node("TopHUD/ShardChip/Row/Val") as Label
	_btn_auto = cv.get_node("TopHUD/AutoBtn") as Button
	_btn_boss = cv.get_node("TopHUD/BossBtn") as Button
	_lbl_stage = cv.get_node("StageBanner") as Label
	_bar_wave_fill = cv.get_node("WaveBar/Fill") as ColorRect
	_lbl_wave = cv.get_node("WaveBar/Label") as Label
	_lbl_toast = cv.get_node("ToastLabel") as Label

	_bar_hp_fill = bp.get_node("Body/VitalsRow/HpBar/Fill") as ColorRect
	_lbl_hp = bp.get_node("Body/VitalsRow/HpBar/Label") as Label
	_bar_mp_fill = bp.get_node("Body/VitalsRow/MpBar/Fill") as ColorRect
	_lbl_mp = bp.get_node("Body/VitalsRow/MpBar/Label") as Label
	_bar_exp_fill = bp.get_node("Body/VitalsRow/ExpBar/Fill") as ColorRect
	_lbl_exp = bp.get_node("Body/VitalsRow/ExpBar/Label") as Label

	_skill_overlays.clear()
	_skill_icons.clear()
	var skill_bar: HBoxContainer = bp.get_node("Body/SkillBar") as HBoxContainer
	for i in range(6):
		var slot: Control = skill_bar.get_child(i) as Control
		_skill_icons.append(slot.get_node("Icon") as TextureRect)
		_skill_overlays.append(slot.get_node("Overlay") as Label)

	for t in TAB_NAMES:
		var btn: Button = bp.get_node("Body/TabHeader/Tab_" + t) as Button
		_tab_buttons[t] = btn
		btn.pressed.connect(_select_tab.bind(t))
		_tab_pages[t] = bp.get_node("Body/TabScroll/TabStack/Page_" + t) as Control

	_lbl_footer = bp.get_node("Body/Footer") as Label


func _build_tab_contents() -> void:
	# Assign real icons to the 3 starter skill slots
	for i in range(_state.active_skill_ids.size()):
		if i >= _skill_icons.size():
			break
		var def: Dictionary = GameData.get_skill(_state.active_skill_ids[i])
		var icon_path: String = str(def.get("icon", ""))
		if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
			_skill_icons[i].texture = load(icon_path) as Texture2D

	# HERO tab: 5 Phase 2 Gold Enhancements
	var hero_page: VBoxContainer = _tab_pages["hero"] as VBoxContainer
	var specs := [
		{ "key": "atk", "name": "ATK", "icon": "res://assets/sprites/ui/icon_sword.png" },
		{ "key": "hp", "name": "Max HP", "icon": "res://assets/sprites/ui/icon_emerald.png" },
		{ "key": "regen", "name": "HP Regen", "icon": "res://assets/sprites/ui/icon_diamond.png" },
		{ "key": "crit_rate", "name": "CRIT Rate", "icon": "res://assets/sprites/ui/icon_skill.png" },
		{ "key": "crit_dmg", "name": "CRIT DMG", "icon": "res://assets/sprites/ui/icon_boss_skull.png" },
	]
	for sp in specs:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _style_slot)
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
		lv_lbl.add_theme_font_size_override("font_size", 10)
		info.add_child(lv_lbl)

		var desc_lbl := Label.new()
		desc_lbl.add_theme_font_size_override("font_size", 8)
		desc_lbl.add_theme_color_override("font_color", Color(0.71, 0.69, 0.79))
		info.add_child(desc_lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(78, 30)
		btn.add_theme_font_size_override("font_size", 9)
		btn.add_theme_stylebox_override("normal", _style_btn)
		btn.add_theme_stylebox_override("hover", _style_btn)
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

	# EQUIP tab: 6 starter weapon catalog preview
	var equip_page: VBoxContainer = _tab_pages["equip"] as VBoxContainer
	for w in GameData.get_weapons():
		var wid: String = str(w.get("id", ""))
		var owned: int = int(_state.owned_weapons.get(wid, 0))
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _style_slot)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		row.add_child(hbox)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(22, 22)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = load(str(w.get("icon", ""))) as Texture2D
		icon.modulate = Color.WHITE if owned > 0 else Color(0.45, 0.45, 0.55)
		hbox.add_child(icon)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		var title := Label.new()
		title.add_theme_font_size_override("font_size", 9)
		title.add_theme_color_override("font_color", Color.from_string(str(w.get("color", "#ffffff")), Color.WHITE))
		title.text = "%s (%s)" % [str(w.get("name", "")), str(w.get("rarity", ""))]
		var sub := Label.new()
		sub.add_theme_font_size_override("font_size", 8)
		sub.add_theme_color_override("font_color", Color(0.71, 0.69, 0.79))
		sub.text = "Equip +%d%% ATK · Owned +%d%%" % [
			int(round(float(w.get("equipped_atk_bonus", 0.0)) * 100.0)),
			int(round(float(w.get("owned_atk_bonus", 0.0)) * 100.0)),
		]
		info.add_child(title)
		info.add_child(sub)
		hbox.add_child(info)

		var status_lbl := Label.new()
		status_lbl.add_theme_font_size_override("font_size", 8)
		status_lbl.text = "EQUIPPED" if wid == _state.equipped_weapon_id else ("OWNED" if owned > 0 else "LOCKED")
		hbox.add_child(status_lbl)
		equip_page.add_child(row)

	# SKILL tab: 3 starter skills info cards
	var skill_page: VBoxContainer = _tab_pages["skill"] as VBoxContainer
	for sk in GameData.get_skills():
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _style_slot)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		row.add_child(hbox)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(22, 22)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = load(str(sk.get("icon", ""))) as Texture2D
		hbox.add_child(icon)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := Label.new()
		title.add_theme_font_size_override("font_size", 9)
		title.add_theme_color_override("font_color", Color.from_string(str(sk.get("tint", "#fce47e")), Color.WHITE))
		title.text = "%s · %s · %d MP" % [str(sk.get("name", "")), str(sk.get("element", "")), int(sk.get("mp_cost", 0))]
		var desc := Label.new()
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 8)
		desc.add_theme_color_override("font_color", Color(0.75, 0.73, 0.84))
		desc.text = str(sk.get("desc", ""))
		info.add_child(title)
		info.add_child(desc)
		hbox.add_child(info)
		skill_page.add_child(row)

	# SUMMON tab placeholder for Phase 3
	var summon_page: VBoxContainer = _tab_pages["summon"] as VBoxContainer
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style_slot)
	var slbl := Label.new()
	slbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slbl.add_theme_font_size_override("font_size", 9)
	slbl.text = "SUMMON & BATCH COMBINE\n\nArrives in Phase 3!\nFarm stages & defeat bosses now to stock Diamonds & Shards."
	card.add_child(slbl)
	summon_page.add_child(card)


func _connect_signals() -> void:
	_btn_boss.pressed.connect(_on_boss_pressed)
	_btn_auto.pressed.connect(_on_auto_pressed)

	EventBus.currency_changed.connect(_refresh_currencies)
	EventBus.currency_changed.connect(_refresh_enhance_rows)
	EventBus.vitals_changed.connect(_on_vitals_changed)
	EventBus.exp_changed.connect(_on_exp_changed)
	EventBus.stage_changed.connect(_on_stage_changed)
	EventBus.wave_progress_changed.connect(_on_wave_changed)
	EventBus.mode_changed.connect(_on_mode_changed)
	EventBus.boss_timer_changed.connect(_on_boss_timer_changed)
	EventBus.boss_hp_changed.connect(_on_boss_hp_changed)
	EventBus.skill_state_changed.connect(_on_skill_state_changed)
	EventBus.stats_changed.connect(_refresh_enhance_rows)
	EventBus.stats_changed.connect(_update_footer)
	EventBus.toast_message.connect(_show_toast)
	EventBus.save_completed.connect(_on_save_completed)


func _select_tab(tab_name: String) -> void:
	_active_tab = tab_name
	for t in TAB_NAMES:
		var is_active: bool = (t == tab_name)
		var btn: Button = _tab_buttons[t] as Button
		btn.add_theme_stylebox_override("normal", _style_tab_active if is_active else _style_tab_inactive)
		btn.add_theme_stylebox_override("hover", _style_tab_active if is_active else _style_tab_inactive)
		(_tab_pages[t] as Control).visible = is_active


func _on_buy_enhance(stat_key: String) -> void:
	if _state.try_buy_enhance(stat_key):
		_refresh_currencies()
		_refresh_enhance_rows()
		_update_footer()
		SaveManager.save_game()


func _on_boss_pressed() -> void:
	if _combat != null:
		_combat.start_boss_fight()


func _on_auto_pressed() -> void:
	if _combat != null:
		_combat.set_auto_boss(not _state.auto_boss)
	_refresh_auto_button()


func _refresh_all() -> void:
	_refresh_currencies()
	_refresh_auto_button()
	_refresh_enhance_rows()
	var zone: Dictionary = GameData.get_zone_for_stage(_state.stage)
	_on_stage_changed(_state.stage, str(zone.get("name", "SUNLIT MEADOW")))
	_on_wave_changed(_state.wave_kills, StatCalc.stage_wave_quota(_state.stage))
	_on_exp_changed(_state.level, _state.exp, StatCalc.level_exp_req(_state.level))
	_on_vitals_changed(_state.hero_hp, StatCalc.max_hp(_state), _state.hero_mp, StatCalc.max_mp(_state))
	_update_footer()


func _refresh_currencies() -> void:
	_lbl_gold.text = _state.gold.format(1)
	_lbl_diamonds.text = _state.diamonds.format(0)
	_lbl_shards.text = _state.shards.format(0)


func _refresh_auto_button() -> void:
	_btn_auto.text = "AUTO" if _state.auto_boss else "MAN"
	_btn_auto.modulate = Color(0.56, 0.90, 0.56) if _state.auto_boss else Color(0.75, 0.72, 0.85)


func _refresh_enhance_rows() -> void:
	for k in _enhance_rows.keys():
		var info: Dictionary = _enhance_rows[k]
		var lv: int = _state.get_enhance_level(k)
		var cost: BigNumber = StatCalc.enhance_cost(k, lv)
		var lv_lbl: Label = info["lv_lbl"] as Label
		var desc_lbl: Label = info["desc_lbl"] as Label
		var btn: Button = info["btn"] as Button

		lv_lbl.text = "%s  Lv.%d" % [str(info["name"]), lv]
		match k:
			"atk":
				desc_lbl.text = "Base ATK %s  (+10/lv)" % StatCalc.base_atk(_state).format(0)
			"hp":
				desc_lbl.text = "Max HP %d  (+80/lv)" % int(round(StatCalc.max_hp(_state)))
			"regen":
				desc_lbl.text = "Regen %.0f/s  (+6/lv)" % StatCalc.hp_regen(_state)
			"crit_rate":
				desc_lbl.text = "%.1f%% Crit  (Cap 100%%)" % (StatCalc.crit_rate(_state) * 100.0)
			"crit_dmg":
				desc_lbl.text = "%.0f%% DMG  (+2%%/lv)" % (StatCalc.crit_mult(_state) * 100.0)

		var maxed: bool = (k == "crit_rate" and lv >= 1000)
		btn.text = "MAX" if maxed else ("%s G" % cost.format(1))
		btn.disabled = maxed or _state.gold.lt(cost)


func _on_vitals_changed(hp: float, max_hp: float, mp: float, max_mp: float) -> void:
	var hp_r: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	var mp_r: float = clampf(mp / maxf(1.0, max_mp), 0.0, 1.0)
	_bar_hp_fill.anchor_right = hp_r
	_lbl_hp.text = "HP %d / %d" % [int(round(hp)), int(round(max_hp))]
	_bar_mp_fill.anchor_right = mp_r
	_lbl_mp.text = "MP %d / %d" % [int(round(mp)), int(round(max_mp))]


func _on_exp_changed(level: int, exp_cur: BigNumber, exp_req: BigNumber) -> void:
	var r: float = 0.0 if exp_req.is_zero() else clampf(exp_cur.div(exp_req).to_float(), 0.0, 1.0)
	_bar_exp_fill.anchor_right = r
	_lbl_exp.text = "Lv.%d  EXP %s / %s" % [level, exp_cur.format(0), exp_req.format(0)]


func _on_stage_changed(stage: int, zone_name: String) -> void:
	_lbl_stage.text = "%s · STAGE %d" % [zone_name, stage]


func _on_wave_changed(kills: int, quota: int) -> void:
	if _combat != null and _combat.mode == CombatLoop.MODE_BOSS:
		return
	var r: float = clampf(float(kills) / maxf(1.0, float(quota)), 0.0, 1.0)
	_bar_wave_fill.color = Color(0.31, 0.53, 0.31, 1.0)
	_bar_wave_fill.anchor_right = r
	_lbl_wave.text = "WAVE %d / %d" % [kills, quota]
	_btn_boss.modulate = Color(1.0, 0.92, 0.52) if kills >= quota else Color.WHITE


func _on_mode_changed(new_mode: String) -> void:
	_btn_boss.disabled = (new_mode == CombatLoop.MODE_BOSS)
	if new_mode == CombatLoop.MODE_FARMING:
		_btn_boss.text = "BOSS"
		_on_wave_changed(_state.wave_kills, StatCalc.stage_wave_quota(_state.stage))


func _on_boss_timer_changed(remaining: float, _total: float) -> void:
	if _combat != null and _combat.mode == CombatLoop.MODE_BOSS:
		_btn_boss.text = "%.0fs" % ceil(remaining)


func _on_boss_hp_changed(hp: BigNumber, max_hp: BigNumber, boss_name: String) -> void:
	if _combat == null or _combat.mode != CombatLoop.MODE_BOSS:
		return
	var r: float = 0.0 if max_hp.is_zero() else clampf(hp.div(max_hp).to_float(), 0.0, 1.0)
	_bar_wave_fill.color = Color(0.82, 0.25, 0.27, 1.0)
	_bar_wave_fill.anchor_right = r
	_lbl_wave.text = "%s  %s / %s" % [boss_name.to_upper(), hp.format(1), max_hp.format(1)]


func _on_skill_state_changed(slot_idx: int, progress: float, max_val: float, is_strike: bool, ready: bool) -> void:
	if slot_idx < 0 or slot_idx >= _skill_overlays.size():
		return
	var lbl: Label = _skill_overlays[slot_idx]
	var icon: TextureRect = _skill_icons[slot_idx]
	if ready:
		lbl.text = "RDY"
		lbl.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49))
		icon.modulate = Color.WHITE
	elif is_strike:
		lbl.text = "%d/%d" % [int(progress), int(max_val)]
		lbl.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
		icon.modulate = Color(0.75, 0.75, 0.82)
	else:
		lbl.text = "%.1fs" % progress
		lbl.add_theme_color_override("font_color", Color(0.75, 0.78, 0.88))
		icon.modulate = Color(0.55, 0.55, 0.65)


func _show_toast(text: String) -> void:
	if _lbl_toast == null:
		return
	_lbl_toast.text = text
	_lbl_toast.visible = true
	_lbl_toast.modulate.a = 1.0
	_toast_timer = 1.8


func _on_save_completed() -> void:
	_save_flash_timer = 1.2
	_update_footer()


func _update_footer() -> void:
	if _lbl_footer == null:
		return
	var dps: String = StatCalc.estimated_dps(_state).format(1)
	var saved_tag: String = "  ·  Saved" if _save_flash_timer > 0.0 else ""
	_lbl_footer.text = "%s  ·  DPS %s  ·  Stage %d%s" % [SaveManager.mode_label, dps, _state.stage, saved_tag]
	if _combat != null and _combat.mode != CombatLoop.MODE_BOSS:
		_btn_boss.text = "BOSS"
