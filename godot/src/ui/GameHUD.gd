class_name GameHUD
extends Node
## Connects SafeAreaRoot UI widgets to CombatLoop, GameState, EventBus, SaveManager,
## and all Phase 3 progression systems (Growth, Equip/Combine, Skills/Presets, Summon, Quests).

const TAB_NAMES: PackedStringArray = ["hero", "equip", "skill", "summon", "quest"]
const TAB_LABELS := {
	"hero": "HERO",
	"equip": "EQUIP",
	"skill": "SKILL",
	"summon": "SUMMON",
	"quest": "QUEST",
}

@export var combat_viewport_path: NodePath
@export var bottom_panel_path: NodePath

var _combat: CombatLoop
var _state: GameState
var _active_tab: String = "hero"
var _selected_skill_slot: int = 0
var _toast_timer: float = 0.0
var _save_flash_timer: float = 0.0
var _last_pull_text: String = "Pull weapons or skills to expand your build."
var _last_shards: BigNumber = BigNumber.zero()
var _lock_tex: Texture2D

# Top HUD refs
var _lbl_gold: Label
var _lbl_diamonds: Label
var _lbl_shards: Label
var _lbl_stage: Label
var _lbl_zone_element: Label
var _zone_element: String = ""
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

# Skill bar slots
var _skill_slot_panels: Array[PanelContainer] = []
var _skill_overlays: Array[Label] = []
var _skill_icons: Array[TextureRect] = []

# Tab buttons & pages
var _tab_buttons: Dictionary = {}
var _tab_pages: Dictionary = {}
var _style_tab_active: StyleBoxTexture
var _style_tab_inactive: StyleBoxTexture
var _style_btn: StyleBoxTexture
var _style_slot: StyleBoxTexture

# Hero tab refs
var _lbl_promo_title: Label
var _lbl_promo_desc: Label
var _btn_promo_trial: Button
var _enhance_rows: Dictionary = {}
var _growth_rows: Dictionary = {}
var _lbl_growth_header: Label

# Summon tab dynamic refs
var _lbl_last_pull: Label
var _btn_w1: Button
var _btn_w10: Button
var _btn_s1: Button
var _btn_s10: Button
var _rpc_in_flight: bool = false
var _quest_rows: Dictionary = {}
var _equip_rows: Dictionary = {}
var _lbl_equip_summary: Label
var _btn_batch_combine: Button
var _daily_rows: Dictionary = {}

var _lbl_footer: Label
var _btn_rank: Button

# Offline Reward popup refs
var _offline_overlay: Control
var _lbl_offline_body: Label
var _btn_offline_claim: Button
var _pending_offline_reward: Dictionary = {}

# Cloud / Settings popup refs
var _cloud_overlay: Control
var _lbl_cloud_status: Label
var _edit_display_name: LineEdit
var _lbl_account: Label
var _edit_email: LineEdit
var _edit_code: LineEdit
var _btn_secure: Button
var _btn_signin: Button
var _btn_verify: Button
var _account_flow: String = ""  # "", "link" or "signin": which code we are waiting for
var _account_busy: bool = false
var _btn_cloud_sync: Button
var _btn_cloud_refresh: Button
var _btn_sfx_toggle: Button
var _btn_bgm_toggle: Button
var _btn_dmg_toggle: Button
var _btn_shake_toggle: Button
var _btn_notation_toggle: Button

# First-session tips (HintSystem)
const HINT_CHECK_SEC: float = 1.0
const HINT_START_DELAY_SEC: float = 3.0
var _hint_panel: Panel
var _lbl_hint: Label
var _hint_id: String = ""
var _hint_check_timer: float = HINT_START_DELAY_SEC
var _hint_target: Control
var _hint_tween: Tween
var _lb_list: VBoxContainer

# Summon reveal popup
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

# Kill streak counter
var _lbl_streak: Label
var _streak_tween: Tween
var _streak_fade: float = 0.0
var _style_panel: StyleBoxTexture


func _ready() -> void:
	_state = SaveManager.state
	GameSettings.load_from_disk()
	_lock_tex = load("res://assets/sprites/ui/icon_lock.png") as Texture2D
	_load_styles()
	_cache_nodes()
	_build_hero_tab()
	_build_equip_tab()
	_rebuild_skill_tab()
	_build_summon_tab()
	_rebuild_quest_tab()
	_build_offline_popup()
	_build_cloud_popup()
	_build_hint_panel()
	_build_summon_popup()
	_build_streak_label()
	_connect_signals()

	if _combat != null:
		var cv: Control = get_node(combat_viewport_path) as Control
		_combat.bind_parallax(
			cv.get_node("ParallaxMountains") as TextureRect,
			cv.get_node("ParallaxTrees") as TextureRect,
			cv.get_node("ParallaxGround") as TextureRect,
			cv.get_node("Sky") as TextureRect,
			cv.get_node("Ambience") as BackdropAmbience
		)
		_combat.initialize(_state, true)

	_select_tab("hero")
	_refresh_all()
	call_deferred("_check_startup_offline_reward")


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
	if _streak_fade > 0.0:
		_streak_fade -= delta
		if _lbl_streak != null and _lbl_streak.visible:
			_lbl_streak.modulate.a = clampf(_streak_fade / 0.5, 0.0, 1.0)
			if _streak_fade <= 0.0:
				_lbl_streak.visible = false
	if _hint_id.is_empty():
		_hint_check_timer -= delta
		if _hint_check_timer <= 0.0:
			_hint_check_timer = HINT_CHECK_SEC
			_maybe_show_hint()


func _load_styles() -> void:
	_style_panel = _make_style("res://assets/sprites/ui/panel_9slice.png", 6)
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
	# Zone element tag, right of the wave bar (x 280..356).
	_lbl_zone_element = Label.new()
	_lbl_zone_element.position = Vector2(282, 51)
	_lbl_zone_element.size = Vector2(74, 14)
	_lbl_zone_element.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_lbl_zone_element.add_theme_font_size_override("font_size", 8)
	_lbl_zone_element.add_theme_constant_override("outline_size", 3)
	_lbl_zone_element.add_theme_color_override("font_outline_color", Color(0.078, 0.063, 0.122, 1.0))
	_lbl_zone_element.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(_lbl_zone_element)
	_lbl_toast = cv.get_node("ToastLabel") as Label

	_bar_hp_fill = bp.get_node("Body/VitalsRow/HpBar/Fill") as ColorRect
	_lbl_hp = bp.get_node("Body/VitalsRow/HpBar/Label") as Label
	_bar_mp_fill = bp.get_node("Body/VitalsRow/MpBar/Fill") as ColorRect
	_lbl_mp = bp.get_node("Body/VitalsRow/MpBar/Label") as Label
	_bar_exp_fill = bp.get_node("Body/VitalsRow/ExpBar/Fill") as ColorRect
	_lbl_exp = bp.get_node("Body/VitalsRow/ExpBar/Label") as Label

	_skill_slot_panels.clear()
	_skill_overlays.clear()
	_skill_icons.clear()
	var skill_bar: HBoxContainer = bp.get_node("Body/SkillBar") as HBoxContainer
	for i in range(GameState.MAX_SKILL_SLOTS):
		var slot: PanelContainer = skill_bar.get_child(i) as PanelContainer
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.gui_input.connect(_on_skill_slot_gui_input.bind(i))
		_skill_slot_panels.append(slot)
		_skill_icons.append(slot.get_node("Icon") as TextureRect)
		_skill_overlays.append(slot.get_node("Overlay") as Label)

	for t in TAB_NAMES:
		var btn: Button = bp.get_node("Body/TabHeader/Tab_" + t) as Button
		_tab_buttons[t] = btn
		btn.pressed.connect(_select_tab.bind(t))
		_tab_pages[t] = bp.get_node("Body/TabScroll/TabStack/Page_" + t) as Control

	_lbl_footer = bp.get_node("Body/Footer/Label") as Label
	_btn_rank = bp.get_node("Body/Footer/RankBtn") as Button


func _clear_container(node: Node) -> void:
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


func _make_card() -> PanelContainer:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _style_slot)
	# PanelContainer defaults to STOP, which swallowed every touch drag before
	# it reached TabScroll: the tabs could not be scrolled on a phone.
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	return row


func _make_btn(text_val: String, min_size: Vector2, font_sz: int = 8) -> Button:
	var btn := Button.new()
	btn.text = text_val
	btn.custom_minimum_size = min_size
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_stylebox_override("normal", _style_btn)
	btn.add_theme_stylebox_override("hover", _style_btn)
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	return btn


func _build_hero_tab() -> void:
	var hero_page: VBoxContainer = _tab_pages["hero"] as VBoxContainer
	_clear_container(hero_page)
	_enhance_rows.clear()
	_growth_rows.clear()

	# Promotion Rank Trial Card
	var promo_card := _make_card()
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
	_btn_promo_trial = _make_btn("TRIAL", Vector2(64, 28), 8)
	_btn_promo_trial.pressed.connect(_on_promo_trial_pressed)
	promo_hb.add_child(_btn_promo_trial)
	hero_page.add_child(promo_card)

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
		var row := _make_card()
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

		var btn := _make_btn("10 G", Vector2(78, 28), 8)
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
		var row := _make_card()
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

		var btn := _make_btn("+1", Vector2(44, 24), 8)
		var gkey: String = str(gs["key"])
		btn.pressed.connect(_on_allocate_growth.bind(gkey))
		hbox.add_child(btn)

		hero_page.add_child(row)
		_growth_rows[gkey] = { "name": str(gs["name"]), "lbl": lbl, "btn": btn }


func _build_equip_tab() -> void:
	# Rows are built once and refreshed in place: shard drops and equip changes
	# used to rebuild all 24 rows, which churned nodes and could eat a tap.
	var equip_page: VBoxContainer = _tab_pages["equip"] as VBoxContainer
	_clear_container(equip_page)
	_equip_rows.clear()

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 4)
	_lbl_equip_summary = Label.new()
	_lbl_equip_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_equip_summary.add_theme_font_size_override("font_size", 8)
	_lbl_equip_summary.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49))
	top_bar.add_child(_lbl_equip_summary)

	_btn_batch_combine = _make_btn("BATCH COMBINE", Vector2(104, 24), 8)
	_btn_batch_combine.pressed.connect(_on_batch_combine)
	top_bar.add_child(_btn_batch_combine)
	equip_page.add_child(top_bar)

	for w in GameData.get_weapons():
		var wid: String = str(w.get("id", ""))
		var row := _make_card()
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
		top.add_child(info)

		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 4)
		vbox.add_child(actions)

		var eq_btn := _make_btn("EQUIP", Vector2(72, 22), 7)
		eq_btn.pressed.connect(_on_equip_weapon.bind(wid))
		actions.add_child(eq_btn)

		var lv_btn := _make_btn("+LV", Vector2(78, 22), 7)
		lv_btn.pressed.connect(_on_enhance_weapon.bind(wid))
		actions.add_child(lv_btn)

		var cmb_btn: Button = null
		if wid != "mythic_1":
			cmb_btn = _make_btn("5->1", Vector2(74, 22), 7)
			cmb_btn.pressed.connect(_on_combine_weapon.bind(wid))
			actions.add_child(cmb_btn)

		equip_page.add_child(row)
		_equip_rows[wid] = {
			"def": w, "icon": icon, "title": title, "sub": sub,
			"eq_btn": eq_btn, "lv_btn": lv_btn, "cmb_btn": cmb_btn,
		}
	_refresh_equip_rows()


func _refresh_equip_rows() -> void:
	if _lbl_equip_summary == null:
		return
	_lbl_equip_summary.text = "EQUIP BONUS: +%d%% ATK" % int(round((StatCalc.equip_atk_multiplier(_state) - 1.0) * 100.0))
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
		(r["sub"] as Label).text = "Eq +%d%% | Own +%d%% ATK (%s)" % [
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


func _rebuild_skill_tab() -> void:
	var skill_page: VBoxContainer = _tab_pages["skill"] as VBoxContainer
	_clear_container(skill_page)

	var unlocked_slots: int = StatCalc.unlocked_skill_slots(_state)
	_selected_skill_slot = clampi(_selected_skill_slot, 0, unlocked_slots - 1)

	# Preset & Slot Selection Header
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 4)
	for p in range(GameState.SKILL_PRESET_COUNT):
		var is_cur: bool = (p == _state.active_skill_preset)
		var pb := _make_btn("P%d" % (p + 1), Vector2(36, 22), 8)
		pb.add_theme_stylebox_override("normal", _style_tab_active if is_cur else _style_tab_inactive)
		pb.add_theme_stylebox_override("hover", _style_tab_active if is_cur else _style_tab_inactive)
		pb.pressed.connect(_on_switch_preset.bind(p))
		preset_row.add_child(pb)

	var slot_lbl := Label.new()
	slot_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slot_lbl.add_theme_font_size_override("font_size", 8)
	slot_lbl.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49))
	slot_lbl.text = "TARGET SLOT #%d  (tap bar)" % (_selected_skill_slot + 1)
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

		var row := _make_card()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		row.add_child(hbox)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(22, 22)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = load(str(sk.get("icon", ""))) as Texture2D
		icon.modulate = Color.WHITE if unlocked else Color(0.40, 0.40, 0.50)
		hbox.add_child(icon)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		var title := Label.new()
		title.add_theme_font_size_override("font_size", 8)
		title.add_theme_color_override("font_color", Color.from_string(str(sk.get("tint", "#fce47e")), Color.WHITE))
		var lv_tag: String = "LOCKED"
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
			var counters: bool = hint.begins_with("COUNTERS")
			hint_lbl.add_theme_color_override("font_color", Color(0.56, 0.90, 0.56) if counters else Color(0.82, 0.25, 0.27))
			hint_lbl.text = hint
			info.add_child(hint_lbl)
		hbox.add_child(info)

		var btn_label: String = "LOCKED"
		if unlocked:
			btn_label = ("CLR #%d" % (equipped_at + 1)) if equipped_at != -1 else ("USE #%d" % (_selected_skill_slot + 1))
		var act_btn := _make_btn(btn_label, Vector2(56, 26), 7)
		act_btn.disabled = not unlocked
		if equipped_at != -1:
			act_btn.pressed.connect(_on_unequip_skill_slot.bind(equipped_at))
		else:
			act_btn.pressed.connect(_on_equip_skill.bind(sid))
		hbox.add_child(act_btn)
		skill_page.add_child(row)


func _build_summon_tab() -> void:
	var summon_page: VBoxContainer = _tab_pages["summon"] as VBoxContainer
	_clear_container(summon_page)

	# Weapon Summon Card
	var w_card := _make_card()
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
	_btn_w1 = _make_btn("PULL x1 (10 Dia)", Vector2(0, 26), 8)
	_btn_w1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_w1.pressed.connect(_on_summon_weapons.bind(1))
	_btn_w10 = _make_btn("PULL x10 (90 Dia)", Vector2(0, 26), 8)
	_btn_w10.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_w10.pressed.connect(_on_summon_weapons.bind(10))
	w_btns.add_child(_btn_w1)
	w_btns.add_child(_btn_w10)
	w_v.add_child(w_title)
	w_v.add_child(w_rates)
	w_v.add_child(w_btns)
	summon_page.add_child(w_card)

	# Skill Summon Card
	var s_card := _make_card()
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
	s_desc.text = "8 skills. Duplicates level up (max Lv.%d); extras give +%d Shards." % [GameState.MAX_SKILL_LEVEL, GameState.SKILL_OVERFLOW_SHARDS]
	var s_btns := HBoxContainer.new()
	s_btns.add_theme_constant_override("separation", 6)
	_btn_s1 = _make_btn("PULL x1 (15 Dia)", Vector2(0, 26), 8)
	_btn_s1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_s1.pressed.connect(_on_summon_skills.bind(1))
	_btn_s10 = _make_btn("PULL x10 (135 Dia)", Vector2(0, 26), 8)
	_btn_s10.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_s10.pressed.connect(_on_summon_skills.bind(10))
	s_btns.add_child(_btn_s1)
	s_btns.add_child(_btn_s10)
	s_v.add_child(s_title)
	s_v.add_child(s_desc)
	s_v.add_child(s_btns)
	summon_page.add_child(s_card)

	# Result Card
	var r_card := _make_card()
	_lbl_last_pull = Label.new()
	_lbl_last_pull.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_last_pull.add_theme_font_size_override("font_size", 8)
	_lbl_last_pull.text = _last_pull_text
	r_card.add_child(_lbl_last_pull)
	summon_page.add_child(r_card)


## "COUNTERS FROST ZONE x1.5" / "RESISTED HERE x0.75" for damaging skills, "" otherwise.
func _skill_element_hint(sk: Dictionary) -> String:
	if float(sk.get("coeff", 0.0)) <= 0.0 or _state == null:
		return ""
	var zone_el: String = GameData.get_zone_element(_state.stage)
	var m: float = StatCalc.element_mult(str(sk.get("element", "")), zone_el)
	if m > 1.0:
		return "COUNTERS %s ZONE  x%s" % [zone_el.to_upper(), str(StatCalc.ELEMENT_COUNTER_MULT)]
	if m < 1.0:
		return "RESISTED IN %s ZONE  x%s" % [zone_el.to_upper(), str(StatCalc.ELEMENT_SAME_MULT)]
	return ""


func _rebuild_quest_tab() -> void:
	var quest_page: VBoxContainer = _tab_pages["quest"] as VBoxContainer
	_clear_container(quest_page)
	_quest_rows.clear()
	_daily_rows.clear()
	DailySystem.ensure_day(_state, DailySystem.now_unix())

	quest_page.add_child(_make_section_label("DAILY  (resets 00:00 WIB)"))
	var login_def := { "id": DailySystem.LOGIN_ID }
	_add_daily_row(quest_page, login_def)
	for m in GameData.get_daily_missions():
		_add_daily_row(quest_page, m)
	quest_page.add_child(_make_section_label("MILESTONES"))

	for q in GameData.get_quests():
		var qid: String = str(q.get("id", ""))
		var claimed: bool = QuestSystem.is_claimed(_state, qid)
		var claimable: bool = QuestSystem.is_claimable(_state, q)
		var cur: int = QuestSystem.get_metric_value(_state, str(q.get("metric", "")))
		var target: int = int(q.get("target", 1))
		var r_type: String = str(q.get("reward_type", "diamonds"))
		var r_amt: int = int(q.get("reward_amount", 0))
		var r_unit: String = "Dia" if r_type == "diamonds" else ("G" if r_type == "gold" else "Shd")

		var row := _make_card()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		row.add_child(hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		var title := Label.new()
		title.add_theme_font_size_override("font_size", 9)
		title.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49) if claimable else Color(0.96, 0.97, 1.0))
		title.text = "%s  (%d/%d)" % [str(q.get("title", "")), mini(cur, target), target]
		var desc := Label.new()
		desc.add_theme_font_size_override("font_size", 8)
		desc.add_theme_color_override("font_color", Color(0.71, 0.69, 0.79))
		desc.text = "%s | +%d %s" % [str(q.get("desc", "")), r_amt, r_unit]
		info.add_child(title)
		info.add_child(desc)
		hbox.add_child(info)

		var btn_txt: String = "DONE" if claimed else ("CLAIM" if claimable else "...")
		var btn := _make_btn(btn_txt, Vector2(54, 26), 8)
		btn.disabled = not claimable
		btn.pressed.connect(_on_claim_quest.bind(qid))
		hbox.add_child(btn)
		quest_page.add_child(row)
		_quest_rows[qid] = { "def": q, "title": title, "btn": btn }


func _make_section_label(text_val: String) -> Label:
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49))
	lbl.text = text_val
	return lbl


func _add_daily_row(page: VBoxContainer, def: Dictionary) -> void:
	var row := _make_card()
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
	var btn := _make_btn("...", Vector2(54, 26), 8)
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
		title.text = "Login Streak  (Day %d)" % (int(ls.get("streak", 0)) if claimable else _state.login_streak)
		desc.text = ("Come back daily | +%d Dia" % int(ls.get("reward_dia", 0))) if claimable else "Claimed today | streak resets after a missed day"
	else:
		var def: Dictionary = r["def"] as Dictionary
		var cur: int = DailySystem.get_progress(_state, str(def.get("metric", "")))
		var target: int = int(def.get("target", 1))
		claimed = DailySystem.is_claimed(_state, id)
		claimable = DailySystem.is_claimable(_state, def)
		title.text = "%s  (%d/%d)" % [str(def.get("title", "")), mini(cur, target), target]
		desc.text = "%s | +%d Dia" % [str(def.get("desc", "")), int(def.get("reward_dia", 0))]
	title.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49) if claimable else Color(0.96, 0.97, 1.0))
	btn.text = "DONE" if claimed else ("CLAIM" if claimable else "...")
	btn.disabled = not claimable or _rpc_in_flight


func _on_claim_daily(id: String) -> void:
	if _rpc_in_flight:
		return
	if SupabaseClient.is_enabled():
		_rpc_in_flight = true
		_update_daily_row(id)
		SupabaseClient.rpc_claim_daily(id, _on_rpc_daily_done.bind(id))
		return
	var now: int = DailySystem.now_unix()
	var res: Dictionary = DailySystem.claim_login(_state, now) if id == DailySystem.LOGIN_ID else DailySystem.claim_mission(_state, id)
	_after_daily_claim(id, res)
	if bool(res.get("ok", false)):
		SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "daily_claim")


func _on_rpc_daily_done(res: Dictionary, id: String) -> void:
	_rpc_in_flight = false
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
		var extra: String = (" (Day %d)" % int(res.get("streak", 1))) if id == DailySystem.LOGIN_ID else ""
		_show_toast("Daily +%d Dia%s!" % [int(res.get("reward_dia", 0)), extra])
		_play_sfx("level_up")
	else:
		_show_toast("Daily claim failed: %s" % str(res.get("error", "ERR")))
	_refresh_currencies()
	_refresh_summon_buttons()
	_refresh_quest_rows()
	_refresh_tab_badges()


## Updates quest progress text and buttons without recreating nodes, so a kill
## (which emits quests_changed) never frees a button the player is pressing.
func _refresh_quest_rows() -> void:
	if _quest_rows.is_empty():
		_rebuild_quest_tab()
		return
	if DailySystem.ensure_day(_state, DailySystem.now_unix()):
		_rebuild_quest_tab()
		return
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
		title.text = "%s  (%d/%d)" % [str(q.get("title", "")), mini(cur, target), target]
		var btn: Button = r["btn"] as Button
		btn.text = "DONE" if claimed else ("CLAIM" if claimable else "...")
		btn.disabled = not claimable


func _connect_signals() -> void:
	_btn_boss.pressed.connect(_on_boss_pressed)
	_btn_auto.pressed.connect(_on_auto_pressed)

	EventBus.currency_changed.connect(_on_currency_changed)
	EventBus.vitals_changed.connect(_on_vitals_changed)
	EventBus.exp_changed.connect(_on_exp_changed)
	EventBus.stage_changed.connect(_on_stage_changed)
	EventBus.wave_progress_changed.connect(_on_wave_changed)
	EventBus.mode_changed.connect(_on_mode_changed)
	EventBus.boss_timer_changed.connect(_on_boss_timer_changed)
	EventBus.boss_hp_changed.connect(_on_boss_hp_changed)
	EventBus.skill_state_changed.connect(_on_skill_state_changed)
	EventBus.stats_changed.connect(_refresh_hero_rows)
	EventBus.stats_changed.connect(_refresh_tab_badges)
	EventBus.stats_changed.connect(_update_footer)
	EventBus.equipment_changed.connect(_on_equipment_changed)
	EventBus.skills_changed.connect(_on_skills_changed)
	EventBus.quests_changed.connect(_on_quests_changed)
	EventBus.toast_message.connect(_show_toast)
	EventBus.mob_killed.connect(_on_mob_killed)
	EventBus.save_completed.connect(_on_save_completed)
	EventBus.cloud_status_changed.connect(_on_cloud_status_changed)
	EventBus.leaderboard_updated.connect(_on_leaderboard_updated)
	_btn_rank.pressed.connect(_open_cloud_popup)


func _play_sfx(sfx_name: String) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", sfx_name)


func _select_tab(tab_name: String) -> void:
	_active_tab = tab_name
	_complete_hint_for("tab:" + tab_name)
	_play_sfx("click")
	for t in TAB_NAMES:
		var is_active: bool = (t == tab_name)
		var btn: Button = _tab_buttons[t] as Button
		btn.add_theme_stylebox_override("normal", _style_tab_active if is_active else _style_tab_inactive)
		btn.add_theme_stylebox_override("hover", _style_tab_active if is_active else _style_tab_inactive)
		(_tab_pages[t] as Control).visible = is_active
	if tab_name == "equip":
		_refresh_equip_rows()
	elif tab_name == "skill":
		_rebuild_skill_tab()
	elif tab_name == "quest":
		_rebuild_quest_tab()


func _on_skill_slot_gui_input(event: InputEvent, slot_idx: int) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var unlocked_slots: int = StatCalc.unlocked_skill_slots(_state)
	if slot_idx >= unlocked_slots:
		_show_toast("Slot #%d unlocks at Stage %d" % [slot_idx + 1, StatCalc.slot_unlock_stage(slot_idx)])
		return
	_selected_skill_slot = slot_idx
	_refresh_skill_bar_icons()
	_select_tab("skill")


func _on_buy_enhance(stat_key: String) -> void:
	if _state.try_buy_enhance(stat_key):
		_complete_hint_for("tab:hero")
		_refresh_currencies()
		_refresh_hero_rows()
		_update_footer()
		_refresh_tab_badges()
		if _active_tab == "quest":
			_refresh_quest_rows()
		SaveManager.save_game()


func _on_allocate_growth(key: String) -> void:
	if _state.allocate_growth(key):
		_refresh_hero_rows()
		_update_footer()
		_refresh_tab_badges()
		SaveManager.save_game()


func _on_equip_weapon(wid: String) -> void:
	if EquipSystem.equip_weapon(_state, wid):
		if _combat != null:
			_combat.refresh_equipment()
		else:
			_on_equipment_changed()
		SaveManager.save_game()


func _on_enhance_weapon(wid: String) -> void:
	if EquipSystem.enhance_weapon(_state, wid):
		_refresh_currencies()
		_refresh_equip_rows()
		_refresh_hero_rows()
		_update_footer()
		SaveManager.save_game()


func _on_combine_weapon(wid: String) -> void:
	var res: Dictionary = EquipSystem.combine_weapon(_state, wid)
	if bool(res["ok"]):
		var w_next: Dictionary = GameData.get_weapon(str(res["to_id"]))
		_show_toast("Forged %s!%s" % [str(w_next.get("name", "")), " (Equipped)" if bool(res["auto_equipped"]) else ""])
		if _combat != null:
			_combat.refresh_equipment()
		_refresh_equip_rows()
		_refresh_tab_badges()
		_update_footer()
		_play_sfx("combine")
		SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "combine")


func _on_promo_trial_pressed() -> void:
	if _combat != null:
		_combat.start_promotion_trial()


func _on_batch_combine() -> void:
	if _rpc_in_flight:
		return
	if SupabaseClient.is_enabled():
		_rpc_in_flight = true
		SupabaseClient.rpc_batch_combine(_on_rpc_combine_done)
		return
	var res: Dictionary = EquipSystem.batch_combine(_state)
	var total: int = int(res["total_combines"])
	if total > 0:
		_show_toast("Batch combined %dx!" % total)
		if _combat != null:
			_combat.refresh_equipment()
		_refresh_equip_rows()
		_refresh_tab_badges()
		_update_footer()
		_play_sfx("combine")
		SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "combine")


func _on_rpc_combine_done(res: Dictionary) -> void:
	_rpc_in_flight = false
	if not bool(res.get("ok", false)):
		_show_toast("Combine failed: %s" % str(res.get("error", "ERR")))
		return
	var total: int = int(res.get("total_combines", 0))
	_show_toast("Batch combined %dx! (Server)" % total)
	if _combat != null:
		_combat.refresh_equipment()
	_refresh_equip_rows()
	_refresh_tab_badges()
	_update_footer()


func _on_switch_preset(preset_idx: int) -> void:
	if _state.switch_skill_preset(preset_idx):
		if _combat != null:
			_combat.refresh_skills()
		else:
			_on_skills_changed()
		SaveManager.save_game()


func _on_equip_skill(sid: String) -> void:
	if _state.set_skill_in_slot(_selected_skill_slot, sid):
		if _combat != null:
			_combat.refresh_skills()
		else:
			_on_skills_changed()
		SaveManager.save_game()


func _on_unequip_skill_slot(slot_idx: int) -> void:
	if _state.set_skill_in_slot(slot_idx, ""):
		if _combat != null:
			_combat.refresh_skills()
		else:
			_on_skills_changed()
		SaveManager.save_game()


func _on_summon_weapons(count: int) -> void:
	if _rpc_in_flight:
		return
	if SupabaseClient.is_enabled():
		_rpc_in_flight = true
		_refresh_summon_buttons()
		SupabaseClient.rpc_summon("weapon", count, _on_rpc_summon_done.bind("weapon", count))
		return
	var res: Dictionary = SummonSystem.summon_weapons(_state, count)
	if not bool(res["ok"]):
		_show_toast("Not enough Diamonds!")
		return
	_apply_weapon_summon_summary(count, res["results"] as Dictionary)
	_play_sfx("summon")
	SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "summon")


func _on_summon_skills(count: int) -> void:
	if _rpc_in_flight:
		return
	if SupabaseClient.is_enabled():
		_rpc_in_flight = true
		_refresh_summon_buttons()
		SupabaseClient.rpc_summon("skill", count, _on_rpc_summon_done.bind("skill", count))
		return
	var res: Dictionary = SummonSystem.summon_skills(_state, count)
	if not bool(res["ok"]):
		_show_toast("Not enough Diamonds!")
		return
	_apply_skill_summon_summary(count, res["results"] as Dictionary, int(res.get("overflow_shards", 0)))
	_play_sfx("summon")
	SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "summon")


func _on_rpc_summon_done(res: Dictionary, kind: String, count: int) -> void:
	_rpc_in_flight = false
	if not bool(res.get("ok", false)):
		var err: String = str(res.get("error", "ERR"))
		_show_toast("Not enough Diamonds!" if err == "INSUFFICIENT_DIAMONDS" else "Summon failed: %s" % err)
		_refresh_summon_buttons()
		return
	var results: Dictionary = res.get("results", {}) as Dictionary
	if kind == "weapon":
		_apply_weapon_summon_summary(count, results)
	else:
		_apply_skill_summon_summary(count, results, int(res.get("overflow_shards", 0)))
	_refresh_hero_rows()


func _apply_weapon_summon_summary(count: int, results: Dictionary) -> void:
	var parts: PackedStringArray = []
	for wid in results.keys():
		var w: Dictionary = GameData.get_weapon(str(wid))
		parts.append("%s x%d" % [str(w.get("rarity", wid)), int(results[wid])])
	_last_pull_text = "Weapon Pull (x%d): %s" % [count, ", ".join(parts)]
	if _lbl_last_pull != null:
		_lbl_last_pull.text = _last_pull_text
	_play_summon_reveal("weapon", count, _weapon_reveal_items(results), "")
	_refresh_currencies()
	_refresh_summon_buttons()
	_refresh_tab_badges()
	_update_footer()
	EventBus.quests_changed.emit()


func _apply_skill_summon_summary(count: int, results: Dictionary, overflow_shards: int = 0) -> void:
	var parts: PackedStringArray = []
	for sid in results.keys():
		var sk: Dictionary = GameData.get_skill(str(sid))
		parts.append("%s x%d" % [str(sk.get("name", sid)), int(results[sid])])
	_last_pull_text = "Skill Pull (x%d): %s" % [count, ", ".join(parts)]
	if overflow_shards > 0:
		_last_pull_text += " | MAX skills -> +%d Shards" % overflow_shards
	if _lbl_last_pull != null:
		_lbl_last_pull.text = _last_pull_text
	_play_summon_reveal("skill", count, _skill_reveal_items(results), ("MAX skills -> +%d Shards" % overflow_shards) if overflow_shards > 0 else "")
	_refresh_currencies()
	_refresh_summon_buttons()
	_refresh_tab_badges()
	_update_footer()
	EventBus.quests_changed.emit()

# --- Summon reveal --------------------------------------------------------------

const SUMMON_CARD_SIZE := Vector2(60, 76)
const SUMMON_REVEAL_STEP: float = 0.14
const RARITY_RANK := {"Common": 0, "Uncommon": 1, "Rare": 2, "Epic": 3, "Legendary": 4, "Mythic": 5}


func _build_summon_popup() -> void:
	var root_ctrl := get_parent() as Control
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
		card.add_theme_stylebox_override("panel", _style_slot)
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
	_btn_summon_again = _make_btn("AGAIN", Vector2(120, 28), 9)
	_btn_summon_again.pressed.connect(_on_summon_again)
	btns.add_child(_btn_summon_again)
	_btn_summon_ok = _make_btn("OK", Vector2(120, 28), 9)
	_btn_summon_ok.pressed.connect(_close_summon_popup)
	btns.add_child(_btn_summon_ok)


## items: [{icon, name, tag, color, rank}], revealed lowest rank first so the
## best pull lands last.
func _play_summon_reveal(kind: String, count: int, items: Array, extra: String) -> void:
	if _summon_overlay == null or items.is_empty():
		return
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["rank"]) < int(b["rank"]))
	_summon_items = items
	_summon_kind = kind
	_summon_count = count
	_summon_revealed = 0
	_lbl_summon_title.text = "%s SUMMON  x%d" % ["WEAPON" if kind == "weapon" else "SKILL", count]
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
	_hide_hint_for_popup()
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
		_play_sfx("level_up")
	elif rank >= 3:
		_play_sfx("crit")
	else:
		_play_sfx("hit")


func _finish_summon_reveal() -> void:
	for i in range(_summon_revealed, _summon_items.size()):
		_reveal_summon_card(i)
	_lbl_summon_extra.text = _summon_extra_text
	_btn_summon_ok.visible = true
	_btn_summon_again.visible = true
	var cost: BigNumber = _summon_cost(_summon_kind, _summon_count)
	_btn_summon_again.text = "AGAIN x%d (%s Dia)" % [_summon_count, cost.format(0)]
	_btn_summon_again.disabled = _rpc_in_flight or _state.diamonds.lt(cost)


func _summon_cost(kind: String, count: int) -> BigNumber:
	return SummonSystem.get_weapon_cost(count) if kind == "weapon" else SummonSystem.get_skill_cost(count)


func _on_summon_overlay_input(ev: InputEvent) -> void:
	# Tap anywhere skips the deal and shows every card at once.
	var tapped: bool = (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed)
	if tapped and _summon_tween != null and _summon_tween.is_valid() and _summon_tween.is_running():
		_summon_tween.kill()
		_finish_summon_reveal()


func _on_summon_again() -> void:
	_close_summon_popup()
	if _summon_kind == "weapon":
		_on_summon_weapons(_summon_count)
	else:
		_on_summon_skills(_summon_count)


func _close_summon_popup() -> void:
	if _summon_tween != null and _summon_tween.is_valid():
		_summon_tween.kill()
	if _summon_overlay != null:
		_summon_overlay.visible = false


func _hide_hint_for_popup() -> void:
	if _hint_panel != null:
		_hint_panel.visible = false


func _weapon_reveal_items(results: Dictionary) -> Array:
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


func _skill_reveal_items(results: Dictionary) -> Array:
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


# --- Kill streak ----------------------------------------------------------------

func _build_streak_label() -> void:
	var cv: Control = get_node(combat_viewport_path) as Control
	_lbl_streak = Label.new()
	_lbl_streak.position = Vector2(200, 70)
	_lbl_streak.size = Vector2(152, 20)
	_lbl_streak.pivot_offset = Vector2(152, 10)
	_lbl_streak.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_streak.add_theme_font_size_override("font_size", 12)
	_lbl_streak.add_theme_constant_override("outline_size", 4)
	_lbl_streak.add_theme_color_override("font_outline_color", Color(0.078, 0.063, 0.122))
	_lbl_streak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_streak.visible = false
	cv.add_child(_lbl_streak)


func _on_mob_killed(streak: int) -> void:
	if _lbl_streak == null:
		return
	_streak_fade = 2.2
	if streak < 3:
		return
	_lbl_streak.visible = true
	_lbl_streak.modulate.a = 1.0
	_lbl_streak.text = "%d KILLS!" % streak
	var col: Color = Color(0.96, 0.97, 1.0)
	if streak >= 50:
		col = Color(0.91, 0.42, 0.89)
	elif streak >= 25:
		col = Color(0.95, 0.49, 0.24)
	elif streak >= 10:
		col = Color(0.99, 0.89, 0.49)
	_lbl_streak.add_theme_color_override("font_color", col)
	_lbl_streak.scale = Vector2(1.35, 1.35)
	if _streak_tween != null and _streak_tween.is_valid():
		_streak_tween.kill()
	_streak_tween = create_tween()
	_streak_tween.tween_property(_lbl_streak, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)



func _on_claim_quest(qid: String) -> void:
	var res: Dictionary = QuestSystem.claim_quest(_state, qid)
	if bool(res["ok"]):
		_show_toast("Claimed +%d %s!" % [int(res["reward_amount"]), str(res["reward_type"]).capitalize()])
		_refresh_currencies()
		_refresh_hero_rows()
		_rebuild_quest_tab()
		_refresh_tab_badges()
		_update_footer()
		SaveManager.save_game()


func _on_boss_pressed() -> void:
	_complete_hint_for("boss")
	if _combat != null:
		_combat.start_boss_fight()


func _on_auto_pressed() -> void:
	_complete_hint_for("boss")
	if _combat != null:
		_combat.set_auto_boss(not _state.auto_boss)
	_refresh_auto_button()


func _on_currency_changed() -> void:
	_refresh_currencies()
	_refresh_hero_rows()
	_refresh_summon_buttons()
	if not _state.shards.eq(_last_shards):
		_last_shards = _state.shards.clone()
		if _active_tab == "equip":
			_refresh_equip_rows()


func _on_equipment_changed() -> void:
	_refresh_hero_rows()
	if _active_tab == "equip":
		_refresh_equip_rows()
	_refresh_tab_badges()
	_update_footer()


func _on_skills_changed() -> void:
	_refresh_skill_bar_icons()
	_rebuild_skill_tab()
	_update_footer()


func _on_quests_changed() -> void:
	_refresh_tab_badges()
	if _active_tab == "quest":
		_refresh_quest_rows()


func _refresh_all() -> void:
	_refresh_currencies()
	_refresh_auto_button()
	_refresh_hero_rows()
	_refresh_skill_bar_icons()
	_refresh_summon_buttons()
	_refresh_tab_badges()
	_on_stage_changed(_state.stage, GameData.get_zone_name(_state.stage))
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


func _refresh_summon_buttons() -> void:
	if _btn_w1 == null:
		return
	_btn_w1.disabled = _rpc_in_flight or _state.diamonds.lt(SummonSystem.get_weapon_cost(1))
	_btn_w10.disabled = _rpc_in_flight or _state.diamonds.lt(SummonSystem.get_weapon_cost(10))
	_btn_s1.disabled = _rpc_in_flight or _state.diamonds.lt(SummonSystem.get_skill_cost(1))
	_btn_s10.disabled = _rpc_in_flight or _state.diamonds.lt(SummonSystem.get_skill_cost(10))


func _refresh_tab_badges() -> void:
	if _tab_buttons.is_empty():
		return
	(_tab_buttons["hero"] as Button).text = "HERO*" if _state.growth_points > 0 else TAB_LABELS["hero"]
	(_tab_buttons["equip"] as Button).text = "EQUIP*" if EquipSystem.can_any_batch_combine(_state) else TAB_LABELS["equip"]
	var q_ready: int = QuestSystem.count_claimable(_state) + DailySystem.count_claimable(_state, DailySystem.now_unix())
	(_tab_buttons["quest"] as Button).text = "QUEST*" if q_ready > 0 else TAB_LABELS["quest"]


func _refresh_skill_bar_icons() -> void:
	var unlocked_slots: int = StatCalc.unlocked_skill_slots(_state)
	for i in range(GameState.MAX_SKILL_SLOTS):
		var icon: TextureRect = _skill_icons[i]
		var lbl: Label = _skill_overlays[i]
		var panel: PanelContainer = _skill_slot_panels[i]
		panel.modulate = Color(1.0, 0.96, 0.76) if i == _selected_skill_slot and i < unlocked_slots else Color.WHITE

		if i >= unlocked_slots:
			icon.texture = _lock_tex
			icon.modulate = Color(0.75, 0.75, 0.82)
			lbl.text = "STG%d" % StatCalc.slot_unlock_stage(i)
			lbl.add_theme_color_override("font_color", Color(0.75, 0.73, 0.84))
			continue

		var sid: String = _state.active_skill_ids[i] if i < _state.active_skill_ids.size() else ""
		if sid.is_empty() or not _state.is_skill_unlocked(sid):
			icon.texture = null
			lbl.text = "EMPTY"
			lbl.add_theme_color_override("font_color", Color(0.55, 0.53, 0.65))
		else:
			var def: Dictionary = GameData.get_skill(sid)
			var p: String = str(def.get("icon", ""))
			icon.texture = load(p) as Texture2D if (not p.is_empty() and ResourceLoader.exists(p)) else null
			icon.modulate = Color.WHITE


func _refresh_hero_rows() -> void:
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
			_lbl_promo_desc.text = "Next: %s (%dx) | STG %d | %s" % [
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

		lv_lbl.text = "%s  Lv.%d" % [str(info["name"]), lv]
		match k:
			"atk":
				desc_lbl.text = "Base ATK %s  (+10, +%s%%/lv)" % [StatCalc.base_atk(_state).format(0), _pct_label(StatCalc.ATK_ENHANCE_GROWTH)]
			"hp":
				desc_lbl.text = "Max HP %s  (+80, +%s%%/lv)" % [BigNumber.from_float(StatCalc.max_hp(_state)).format(0), _pct_label(StatCalc.HP_ENHANCE_GROWTH)]
			"regen":
				desc_lbl.text = "Regen %.0f/s  (+6/lv)" % StatCalc.hp_regen(_state)
			"crit_rate":
				desc_lbl.text = "%.1f%% Crit  (Cap 100%%)" % (StatCalc.crit_rate(_state) * 100.0)
			"crit_dmg":
				desc_lbl.text = "%.1f%% DMG  (+2%%/lv)" % (StatCalc.crit_mult(_state) * 100.0)
			"execute_rate":
				desc_lbl.text = "%.1f%% Exec  (Cap 50%%)" % (StatCalc.execute_rate(_state) * 100.0)
			"execute_dmg":
				desc_lbl.text = "%.0f%% DMG  (+5%%/lv)" % (StatCalc.execute_mult(_state) * 100.0)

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
		_lbl_growth_header.text = "GROWTH POINTS: %d  (+3 / Level)" % _state.growth_points
	for gk in _growth_rows.keys():
		var gi: Dictionary = _growth_rows[gk]
		(gi["lbl"] as Label).text = "%s: %d" % [str(gi["name"]), _state.get_growth_alloc(gk)]
		(gi["btn"] as Button).disabled = (_state.growth_points <= 0)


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
	_lbl_stage.text = "%s | STAGE %d" % [zone_name, stage]
	_update_footer()
	var el: String = GameData.get_zone_element(stage)
	if _lbl_zone_element != null:
		_lbl_zone_element.text = el.to_upper()
		_lbl_zone_element.add_theme_color_override("font_color", GameData.get_element_color(el))
	if el != _zone_element:
		_zone_element = el
		if _tab_pages.has("skill"):
			_rebuild_skill_tab()
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_stage_bgm"):
		am.call("play_stage_bgm", stage)


func _on_wave_changed(kills: int, quota: int) -> void:
	if _combat != null and _combat.is_boss_like_mode():
		return
	var r: float = clampf(float(kills) / maxf(1.0, float(quota)), 0.0, 1.0)
	_bar_wave_fill.color = Color(0.31, 0.53, 0.31, 1.0)
	_bar_wave_fill.anchor_right = r
	_lbl_wave.text = "WAVE %d / %d" % [kills, quota]
	# Boss unlocks after the wave quota; dim the button until then.
	_btn_boss.modulate = Color(1.0, 0.92, 0.52) if kills >= quota else Color(0.62, 0.6, 0.72)


func _on_mode_changed(new_mode: String) -> void:
	var busy_boss: bool = (new_mode == CombatLoop.MODE_BOSS or new_mode == CombatLoop.MODE_PROMO_TRIAL)
	_btn_boss.disabled = busy_boss
	if _btn_promo_trial != null:
		_btn_promo_trial.disabled = busy_boss or (not _state.has_next_promotion())
	if new_mode == CombatLoop.MODE_FARMING:
		_btn_boss.text = "BOSS"
		_on_wave_changed(_state.wave_kills, StatCalc.stage_wave_quota(_state.stage))


func _on_boss_timer_changed(remaining: float, _total: float) -> void:
	if _combat != null and _combat.is_boss_like_mode():
		_btn_boss.text = "%.0fs" % ceil(remaining)


func _on_boss_hp_changed(hp: BigNumber, max_hp: BigNumber, boss_name: String) -> void:
	if _combat == null or not _combat.is_boss_like_mode():
		return
	var r: float = 0.0 if max_hp.is_zero() else clampf(hp.div(max_hp).to_float(), 0.0, 1.0)
	_bar_wave_fill.color = Color(0.82, 0.25, 0.27, 1.0)
	_bar_wave_fill.anchor_right = r
	_lbl_wave.text = "%s  %s / %s" % [boss_name.to_upper(), hp.format(1), max_hp.format(1)]


func _on_skill_state_changed(slot_idx: int, progress: float, max_val: float, is_strike: bool, ready: bool) -> void:
	if slot_idx < 0 or slot_idx >= _skill_overlays.size():
		return
	if slot_idx >= StatCalc.unlocked_skill_slots(_state):
		return
	var sid: String = _state.active_skill_ids[slot_idx] if slot_idx < _state.active_skill_ids.size() else ""
	if sid.is_empty():
		return
	var lbl: Label = _skill_overlays[slot_idx]
	var icon: TextureRect = _skill_icons[slot_idx]
	if progress < 0.0:
		lbl.text = "PSV"
		lbl.add_theme_color_override("font_color", Color(0.56, 0.78, 0.39))
		icon.modulate = Color.WHITE
	elif ready:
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
	var buff_bonus: float = _combat.get_active_buff_atk_bonus() if _combat != null else 0.0
	var dps: String = StatCalc.estimated_dps(_state, buff_bonus).format(1)
	var saved_tag: String = " | Saved" if _save_flash_timer > 0.0 else ""
	_lbl_footer.text = "%s | DPS %s | STG %d%s" % [SaveManager.mode_label, dps, _state.stage, saved_tag]
	if _combat != null and not _combat.is_boss_like_mode():
		_btn_boss.text = "BOSS"


func _build_offline_popup() -> void:
	var root_ctrl := get_parent() as Control
	if root_ctrl == null:
		return
	_offline_overlay = ColorRect.new()
	_offline_overlay.color = Color(0.05, 0.04, 0.09, 0.80)
	_offline_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_offline_overlay.visible = false
	_offline_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.add_child.call_deferred(_offline_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_offline_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(284, 190)
	panel.add_theme_stylebox_override("panel", _style_panel)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49))
	title.text = "OFFLINE REWARD"
	vb.add_child(title)

	_lbl_offline_body = Label.new()
	_lbl_offline_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lbl_offline_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_offline_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_offline_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_offline_body.add_theme_font_size_override("font_size", 9)
	vb.add_child(_lbl_offline_body)

	_btn_offline_claim = _make_btn("CLAIM", Vector2(0, 28), 9)
	_btn_offline_claim.pressed.connect(_on_claim_offline_pressed)
	vb.add_child(_btn_offline_claim)


func _check_startup_offline_reward() -> void:
	if not SaveManager.had_local_save:
		return
	var elapsed: int = SaveManager.pending_offline_seconds
	if elapsed < OfflineProgress.MIN_OFFLINE_SEC:
		return
	var reward: Dictionary = OfflineProgress.calculate_reward(_state, elapsed)
	if not bool(reward.get("eligible", false)):
		return
	_pending_offline_reward = reward
	if _offline_overlay != null:
		_lbl_offline_body.text = "Away: %s (50%% eff, max 8h)\nEst. Kills: %d\n+%s Gold | +%s EXP | +%s Shd" % [
			OfflineProgress.format_duration(int(reward["elapsed_sec"])),
			int(reward["kills"]),
			(reward["gold"] as BigNumber).format(1),
			(reward["exp"] as BigNumber).format(0),
			(reward["shards"] as BigNumber).format(0),
		]
		_btn_offline_claim.disabled = false
		_offline_overlay.visible = true


func _on_claim_offline_pressed() -> void:
	if _pending_offline_reward.is_empty():
		if _offline_overlay != null:
			_offline_overlay.visible = false
		return
	if SupabaseClient.is_enabled():
		_btn_offline_claim.disabled = true
		SupabaseClient.rpc_claim_offline_reward(_on_rpc_offline_done)
		return
	var lv_up: int = OfflineProgress.apply_reward(_state, _pending_offline_reward)
	SaveManager.pending_offline_seconds = 0
	_pending_offline_reward = {}
	if _offline_overlay != null:
		_offline_overlay.visible = false
	_refresh_all()
	_show_toast("Offline reward claimed!%s" % (" (Lv.+%d)" % lv_up if lv_up > 0 else ""))
	SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "offline_claim")


func _on_rpc_offline_done(res: Dictionary) -> void:
	SaveManager.pending_offline_seconds = 0
	_pending_offline_reward = {}
	if _btn_offline_claim != null:
		_btn_offline_claim.disabled = false
	if _offline_overlay != null:
		_offline_overlay.visible = false
	if not bool(res.get("ok", false)):
		var err: String = str(res.get("error", "ERR"))
		_show_toast("No server offline reward (%s)" % err)
		return
	var lv_up: int = int(res.get("levels_gained", 0))
	_refresh_all()
	_show_toast("Offline reward claimed! (Server%s)" % (", Lv.+%d" % lv_up if lv_up > 0 else ""))


func _build_cloud_popup() -> void:
	var root_ctrl := get_parent() as Control
	if root_ctrl == null:
		return
	_cloud_overlay = ColorRect.new()
	_cloud_overlay.color = Color(0.05, 0.04, 0.09, 0.80)
	_cloud_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cloud_overlay.visible = false
	_cloud_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.add_child.call_deferred(_cloud_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cloud_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(316, 500)
	panel.add_theme_stylebox_override("panel", _style_panel)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	var title := Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49))
	title.text = "SETTINGS, CLOUD & RANK"
	var close_btn := _make_btn("X", Vector2(28, 22), 8)
	close_btn.pressed.connect(_close_cloud_popup)
	hdr.add_child(title)
	hdr.add_child(close_btn)
	vb.add_child(hdr)

	var audio_row := HBoxContainer.new()
	audio_row.add_theme_constant_override("separation", 6)
	_btn_sfx_toggle = _make_btn("SFX: ON", Vector2(0, 24), 8)
	_btn_sfx_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_sfx_toggle.pressed.connect(_on_toggle_sfx)
	_btn_bgm_toggle = _make_btn("BGM: ON", Vector2(0, 24), 8)
	_btn_bgm_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_bgm_toggle.pressed.connect(_on_toggle_bgm)
	audio_row.add_child(_btn_sfx_toggle)
	audio_row.add_child(_btn_bgm_toggle)
	vb.add_child(audio_row)

	var display_row := HBoxContainer.new()
	display_row.add_theme_constant_override("separation", 4)
	_btn_dmg_toggle = _make_btn("DMG NUM: ON", Vector2(0, 24), 7)
	_btn_dmg_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_dmg_toggle.pressed.connect(_on_toggle_damage_numbers)
	_btn_shake_toggle = _make_btn("SHAKE: ON", Vector2(0, 24), 7)
	_btn_shake_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_shake_toggle.pressed.connect(_on_toggle_shake)
	_btn_notation_toggle = _make_btn("NUM: 1.2K", Vector2(0, 24), 7)
	_btn_notation_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_notation_toggle.pressed.connect(_on_toggle_notation)
	display_row.add_child(_btn_dmg_toggle)
	display_row.add_child(_btn_shake_toggle)
	display_row.add_child(_btn_notation_toggle)
	vb.add_child(display_row)

	_lbl_cloud_status = Label.new()
	_lbl_cloud_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_cloud_status.add_theme_font_size_override("font_size", 8)
	_lbl_cloud_status.add_theme_color_override("font_color", Color(0.75, 0.73, 0.84))
	vb.add_child(_lbl_cloud_status)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 4)
	_edit_display_name = LineEdit.new()
	_edit_display_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit_display_name.max_length = 20
	_edit_display_name.placeholder_text = "Display name"
	_edit_display_name.text = str(SupabaseClient.display_name)
	_edit_display_name.add_theme_font_size_override("font_size", 8)
	name_row.add_child(_edit_display_name)
	_btn_cloud_sync = _make_btn("SYNC NOW", Vector2(82, 24), 8)
	_btn_cloud_sync.pressed.connect(_on_cloud_sync_pressed)
	name_row.add_child(_btn_cloud_sync)
	vb.add_child(name_row)

	_lbl_account = Label.new()
	_lbl_account.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_account.add_theme_font_size_override("font_size", 8)
	vb.add_child(_lbl_account)
	_edit_email = LineEdit.new()
	_edit_email.placeholder_text = "Email"
	_edit_email.max_length = 254
	_edit_email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	_edit_email.add_theme_font_size_override("font_size", 8)
	vb.add_child(_edit_email)
	var acc_row := HBoxContainer.new()
	acc_row.add_theme_constant_override("separation", 4)
	_btn_secure = _make_btn("SECURE ACCOUNT", Vector2(0, 24), 7)
	_btn_secure.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_secure.pressed.connect(_on_account_request.bind("link"))
	_btn_signin = _make_btn("SIGN IN (OTHER DEVICE)", Vector2(0, 24), 7)
	_btn_signin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_signin.pressed.connect(_on_account_request.bind("signin"))
	acc_row.add_child(_btn_secure)
	acc_row.add_child(_btn_signin)
	vb.add_child(acc_row)
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 4)
	_edit_code = LineEdit.new()
	_edit_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit_code.placeholder_text = "6-digit code"
	_edit_code.max_length = 10
	_edit_code.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_edit_code.add_theme_font_size_override("font_size", 8)
	code_row.add_child(_edit_code)
	_btn_verify = _make_btn("VERIFY", Vector2(72, 24), 8)
	_btn_verify.pressed.connect(_on_account_verify)
	code_row.add_child(_btn_verify)
	vb.add_child(code_row)

	var lb_hdr := HBoxContainer.new()
	var lb_title := Label.new()
	lb_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lb_title.add_theme_font_size_override("font_size", 9)
	lb_title.add_theme_color_override("font_color", Color(0.44, 0.78, 0.91))
	lb_title.text = "TOP SLAYERS"
	_btn_cloud_refresh = _make_btn("REFRESH", Vector2(72, 22), 8)
	_btn_cloud_refresh.pressed.connect(_on_cloud_refresh_pressed)
	lb_hdr.add_child(lb_title)
	lb_hdr.add_child(_btn_cloud_refresh)
	vb.add_child(lb_hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	_lb_list = VBoxContainer.new()
	_lb_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lb_list.add_theme_constant_override("separation", 3)
	scroll.add_child(_lb_list)

	if root_ctrl.has_method("register_back_handler"):
		root_ctrl.call("register_back_handler", _handle_popup_back)
	_refresh_cloud_popup()


func _handle_popup_back() -> bool:
	if _summon_overlay != null and _summon_overlay.visible:
		_close_summon_popup()
		return true
	if _cloud_overlay != null and _cloud_overlay.visible:
		_close_cloud_popup()
		return true
	if _offline_overlay != null and _offline_overlay.visible:
		# Back collects the reward instead of silently discarding it (the popup
		# cannot be reopened and the next autosave would reset the offline timer).
		if _btn_offline_claim != null and not _btn_offline_claim.disabled:
			_on_claim_offline_pressed()
		return true
	return false


func _open_cloud_popup() -> void:
	if _cloud_overlay == null:
		return
	_cloud_overlay.visible = true
	_edit_display_name.text = str(SupabaseClient.display_name)
	_refresh_cloud_popup()
	if SupabaseClient.is_enabled():
		SupabaseClient.fetch_leaderboard(10)


func _close_cloud_popup() -> void:
	if _cloud_overlay != null:
		_cloud_overlay.visible = false


func _on_cloud_sync_pressed() -> void:
	var raw_name: String = _edit_display_name.text.strip_edges()
	if raw_name.length() >= 2:
		SupabaseClient.set_display_name(raw_name.left(20))
	if not SaveManager.sync_cloud_now():
		_show_toast("LOCAL_ONLY: configure godot/config.gd")
		return
	_refresh_cloud_popup()


func _on_cloud_refresh_pressed() -> void:
	if not SupabaseClient.is_enabled():
		_show_toast("LOCAL_ONLY: configure godot/config.gd")
		return
	SupabaseClient.fetch_leaderboard(10)


func _on_cloud_status_changed(_status: String) -> void:
	_refresh_cloud_popup()


func _on_leaderboard_updated(_entries: Array) -> void:
	_refresh_cloud_popup()


func _on_toggle_sfx() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("toggle_sfx")
	_refresh_cloud_popup()


func _on_toggle_bgm() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("toggle_bgm")
	_refresh_cloud_popup()


func _refresh_cloud_popup() -> void:
	if _cloud_overlay == null:
		return
	var am: Node = get_node_or_null("/root/AudioManager")
	if _btn_sfx_toggle != null and am != null:
		_btn_sfx_toggle.text = "SFX: %s" % ("ON" if bool(am.get("sfx_enabled")) else "OFF")
	if _btn_bgm_toggle != null and am != null:
		_btn_bgm_toggle.text = "BGM: %s" % ("ON" if bool(am.get("bgm_enabled")) else "OFF")
	if _btn_dmg_toggle != null:
		_btn_dmg_toggle.text = "DMG NUM: %s" % ("ON" if GameSettings.damage_numbers else "OFF")
		_btn_shake_toggle.text = "SHAKE: %s" % ("ON" if GameSettings.screen_shake else "OFF")
		_btn_notation_toggle.text = "NUM: %s" % ("1.2e3" if GameSettings.notation == GameSettings.NOTATION_SCIENTIFIC else "1.2K")
	var enabled: bool = SupabaseClient.is_enabled()
	_btn_cloud_sync.disabled = not enabled
	_btn_cloud_refresh.disabled = not enabled
	_edit_display_name.editable = enabled
	if enabled:
		var uid_short: String = SupabaseClient.user_id.left(8) if not SupabaseClient.user_id.is_empty() else "guest"
		_lbl_cloud_status.text = "Status: %s | ID: %s" % [SupabaseClient.status_text, uid_short]
	else:
		_lbl_cloud_status.text = "Mode: LOCAL_ONLY (user://save.json)\nSet godot/config.gd to enable Supabase sync."

	_refresh_account_section(enabled)

	_clear_container(_lb_list)
	var entries: Array = SupabaseClient.leaderboard
	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.add_theme_font_size_override("font_size", 8)
		empty_lbl.add_theme_color_override("font_color", Color(0.65, 0.63, 0.74))
		empty_lbl.text = "No leaderboard entries yet." if enabled else "Leaderboard requires cloud mode."
		_lb_list.add_child(empty_lbl)
		return
	for i in range(entries.size()):
		var entry: Variant = entries[i]
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		var row := _make_card()
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		row.add_child(hb)

		var rank_lbl := Label.new()
		rank_lbl.custom_minimum_size = Vector2(24, 0)
		rank_lbl.add_theme_font_size_override("font_size", 8)
		rank_lbl.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49) if i < 3 else Color(0.85, 0.84, 0.92))
		rank_lbl.text = "#%d" % (i + 1)

		var nm_lbl := Label.new()
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.add_theme_font_size_override("font_size", 8)
		nm_lbl.text = str(d.get("display_name", "Slayer"))

		var st_lbl := Label.new()
		st_lbl.add_theme_font_size_override("font_size", 8)
		st_lbl.add_theme_color_override("font_color", Color(0.44, 0.78, 0.91))
		st_lbl.text = "STG %d | Lv.%d" % [int(d.get("max_stage_reached", 1)), int(d.get("level", 1))]

		hb.add_child(rank_lbl)
		hb.add_child(nm_lbl)
		hb.add_child(st_lbl)
		_lb_list.add_child(row)


func _refresh_account_section(enabled: bool) -> void:
	if _lbl_account == null:
		return
	var anon: bool = bool(SupabaseClient.is_anonymous)
	var email: String = str(SupabaseClient.account_email)
	if not enabled:
		_lbl_account.text = "ACCOUNT: cloud mode required."
	elif _account_flow == "link":
		_lbl_account.text = "ACCOUNT: code sent to your email. Enter it to secure this account."
	elif _account_flow == "signin":
		_lbl_account.text = "ACCOUNT: code sent. Signing in REPLACES this device's progress with the account's cloud save."
	elif not anon and not email.is_empty():
		_lbl_account.text = "ACCOUNT: secured (%s). Use SIGN IN with this email on another device." % _mask_email(email)
	else:
		_lbl_account.text = "ACCOUNT: guest. Secure it with your email to keep your save and play on other devices."
	_lbl_account.add_theme_color_override("font_color", Color(0.56, 0.90, 0.56) if (enabled and not anon) else Color(0.75, 0.73, 0.84))
	var idle: bool = enabled and not _account_busy
	_edit_email.editable = idle
	_btn_secure.disabled = not idle or not anon
	_btn_signin.disabled = not idle
	_edit_code.editable = idle and not _account_flow.is_empty()
	_btn_verify.disabled = not idle or _account_flow.is_empty()


static func _mask_email(email: String) -> String:
	var at: int = email.find("@")
	if at <= 1:
		return email
	return email.left(1) + "***" + email.substr(at)


func _on_account_request(flow: String) -> void:
	var email: String = _edit_email.text.strip_edges()
	_account_busy = true
	_refresh_account_section(SupabaseClient.is_enabled())
	if flow == "link":
		SupabaseClient.request_link_email(email, _on_account_code_sent.bind(flow))
	else:
		SupabaseClient.request_signin_code(email, _on_account_code_sent.bind(flow))


func _on_account_code_sent(res: Dictionary, flow: String) -> void:
	_account_busy = false
	if bool(res.get("ok", false)):
		_account_flow = flow
		_edit_code.text = ""
		_show_toast("Code sent! Check your email.")
	else:
		_show_toast("Account: %s" % str(res.get("error", "ERR")))
	_refresh_account_section(SupabaseClient.is_enabled())


func _on_account_verify() -> void:
	var email: String = _edit_email.text.strip_edges()
	var code: String = _edit_code.text.strip_edges()
	_account_busy = true
	_refresh_account_section(SupabaseClient.is_enabled())
	if _account_flow == "link":
		SupabaseClient.verify_link_email(email, code, _on_account_verified.bind("link"))
	else:
		SupabaseClient.verify_signin_code(email, code, _on_account_verified.bind("signin"))


func _on_account_verified(res: Dictionary, flow: String) -> void:
	_account_busy = false
	if not bool(res.get("ok", false)):
		_show_toast("Code rejected: %s" % str(res.get("error", "ERR")))
		_refresh_account_section(SupabaseClient.is_enabled())
		return
	_account_flow = ""
	_edit_code.text = ""
	if flow == "signin":
		_show_toast("Signed in! Loading your cloud save...")
		SaveManager.load_account_save()
	else:
		_show_toast("Account secured!")
		SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "manual")
	_refresh_cloud_popup()


## "1.055" -> "5.5", "1.01" -> "1": compounding growth shown as a percentage.
func _on_toggle_damage_numbers() -> void:
	GameSettings.damage_numbers = not GameSettings.damage_numbers
	GameSettings.save_to_disk()
	_refresh_cloud_popup()


func _on_toggle_shake() -> void:
	GameSettings.screen_shake = not GameSettings.screen_shake
	GameSettings.save_to_disk()
	_refresh_cloud_popup()


func _on_toggle_notation() -> void:
	var sci: bool = GameSettings.notation == GameSettings.NOTATION_SCIENTIFIC
	GameSettings.set_notation(GameSettings.NOTATION_SUFFIX if sci else GameSettings.NOTATION_SCIENTIFIC)
	GameSettings.save_to_disk()
	# Every number on screen is formatted text: redraw the views that show them.
	_refresh_all()
	_refresh_equip_rows()
	_rebuild_skill_tab()
	_rebuild_quest_tab()
	_refresh_cloud_popup()


func _build_hint_panel() -> void:
	# Fixed-size panel (not a container): an autowrapping Label inside containers
	# sized itself from a zero width first and left the banner far too tall.
	# Every tip fits in two lines at this width.
	var cv: Control = get_node(combat_viewport_path) as Control
	_hint_panel = Panel.new()
	_hint_panel.add_theme_stylebox_override("panel", _style_panel)
	# Below the toast line (y 74..96), above the fighters, so it hides no combat.
	_hint_panel.position = Vector2(8, 100)
	_hint_panel.size = Vector2(344, 62)
	_hint_panel.visible = false
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	cv.add_child(_hint_panel)

	_lbl_hint = Label.new()
	_lbl_hint.position = Vector2(8, 5)
	_lbl_hint.size = Vector2(328, 26)
	_lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_hint.clip_text = true
	_lbl_hint.add_theme_font_size_override("font_size", 8)
	_hint_panel.add_child(_lbl_hint)

	var skip_btn := _make_btn("SKIP TIPS", Vector2(76, 20), 7)
	skip_btn.position = Vector2(192, 36)
	skip_btn.size = Vector2(76, 20)
	skip_btn.pressed.connect(_on_hint_skip_all)
	_hint_panel.add_child(skip_btn)
	var ok_btn := _make_btn("GOT IT", Vector2(64, 20), 7)
	ok_btn.position = Vector2(272, 36)
	ok_btn.size = Vector2(64, 20)
	ok_btn.pressed.connect(_dismiss_hint)
	_hint_panel.add_child(ok_btn)


func _hint_blocked() -> bool:
	if _summon_overlay != null and _summon_overlay.visible:
		return true
	if _offline_overlay != null and _offline_overlay.visible:
		return true
	if _cloud_overlay != null and _cloud_overlay.visible:
		return true
	return _combat != null and _combat.is_boss_like_mode()


func _maybe_show_hint() -> void:
	if _hint_panel == null or _state == null or HintSystem.all_seen(_state) or _hint_blocked():
		return
	var id: String = HintSystem.next_hint(_state)
	if id.is_empty():
		return
	var hint: Dictionary = HintSystem.get_hint(id)
	_hint_id = id
	_lbl_hint.text = "TIP: " + str(hint.get("text", ""))
	_hint_panel.visible = true
	_set_hint_target(_hint_target_control(str(hint.get("target", ""))))


func _hint_target_control(target: String) -> Control:
	if target == "boss":
		return _btn_boss
	if target.begins_with("tab:"):
		return _tab_buttons.get(target.substr(4), null) as Control
	return null


func _set_hint_target(ctrl: Control) -> void:
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	if _hint_target != null and is_instance_valid(_hint_target):
		_hint_target.self_modulate = Color.WHITE
	_hint_target = ctrl
	if ctrl == null:
		return
	# self_modulate, because the BOSS button already uses modulate for its state.
	_hint_tween = create_tween().set_loops()
	_hint_tween.tween_property(ctrl, "self_modulate", Color(1.0, 0.85, 0.35), 0.45)
	_hint_tween.tween_property(ctrl, "self_modulate", Color.WHITE, 0.45)


func _dismiss_hint() -> void:
	if _hint_id.is_empty():
		return
	HintSystem.mark_seen(_state, _hint_id)
	_hint_id = ""
	_hint_check_timer = HINT_START_DELAY_SEC
	if _hint_panel != null:
		_hint_panel.visible = false
	_set_hint_target(null)
	SaveManager.save_game()


func _on_hint_skip_all() -> void:
	HintSystem.skip_all(_state)
	_dismiss_hint()


## The player did what the tip asks: count it as read.
func _complete_hint_for(target: String) -> void:
	if _hint_id.is_empty():
		return
	if str(HintSystem.get_hint(_hint_id).get("target", "")) == target:
		_dismiss_hint()


func _pct_label(growth: float) -> String:
	var pct: float = (growth - 1.0) * 100.0
	return ("%.0f" % pct) if is_equal_approx(pct, roundf(pct)) else ("%.1f" % pct)
