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
var active_tab: String = "hero"
var _toast_timer: float = 0.0
var _save_flash_timer: float = 0.0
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
var btn_boss: Button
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
var tab_buttons: Dictionary = {}
var tab_pages: Dictionary = {}

# One server call at a time, shared by summon, combine and daily claims
var rpc_in_flight: bool = false

var _lbl_footer: Label
var _btn_rank: Button

# Tabs, popups and banners. Each builds and refreshes its own widgets.
var _kit := UiKit.new()
var hero_tab := HeroTab.new()
var equip_tab := EquipTab.new()
var skill_tab := SkillTab.new()
var summon_tab := SummonTab.new()
var quest_tab := QuestTab.new()
var offline_popup := OfflinePopup.new()
var settings_popup := SettingsPopup.new()
var hint_banner := HintBanner.new()
var summon_popup := SummonPopup.new()
var ascend_popup := AscendPopup.new()
var bestiary_popup := BestiaryPopup.new()
var rift_popup := RiftPopup.new()
var kill_streak := KillStreak.new()


func _ready() -> void:
	_state = SaveManager.state
	GameSettings.load_from_disk()
	_lock_tex = load("res://assets/sprites/ui/icon_lock.png") as Texture2D
	_cache_nodes()
	_create_parts()
	hero_tab.build()
	equip_tab.build()
	skill_tab.rebuild()
	summon_tab.build()
	quest_tab.rebuild()
	offline_popup.build()
	settings_popup.build()
	hint_banner.build()
	summon_popup.build()
	ascend_popup.build()
	bestiary_popup.build()
	rift_popup.build()
	kill_streak.build()
	var root_ctrl: Node = get_parent()
	if root_ctrl != null and root_ctrl.has_method("register_back_handler"):
		root_ctrl.call("register_back_handler", _handle_popup_back)
	_connect_signals()

	if _combat != null:
		var cv: Control = combat_viewport()
		_combat.bind_parallax(
			cv.get_node("ParallaxMountains") as TextureRect,
			cv.get_node("ParallaxTrees") as TextureRect,
			cv.get_node("ParallaxGround") as TextureRect,
			cv.get_node("Sky") as TextureRect,
			cv.get_node("Ambience") as BackdropAmbience
		)
		_combat.initialize(_state, true)

	_select_tab("hero")
	refresh_all()
	offline_popup.check_startup_reward.call_deferred()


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
			update_footer()


func _cache_nodes() -> void:
	var cv: Control = combat_viewport()
	var bp: Control = get_node(bottom_panel_path) as Control
	_combat = cv.get_node("CombatLoop") as CombatLoop

	_lbl_gold = cv.get_node("TopHUD/GoldChip/Row/Val") as Label
	_lbl_diamonds = cv.get_node("TopHUD/DiamondChip/Row/Val") as Label
	_lbl_shards = cv.get_node("TopHUD/ShardChip/Row/Val") as Label
	_btn_auto = cv.get_node("TopHUD/AutoBtn") as Button
	btn_boss = cv.get_node("TopHUD/BossBtn") as Button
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
		tab_buttons[t] = btn
		btn.pressed.connect(_select_tab.bind(t))
		tab_pages[t] = bp.get_node("Body/TabScroll/TabStack/Page_" + t) as Control

	_lbl_footer = bp.get_node("Body/Footer/Label") as Label
	_btn_rank = bp.get_node("Body/Footer/RankBtn") as Button


func _create_parts() -> void:
	for part: HudPart in [hero_tab, equip_tab, skill_tab, summon_tab, quest_tab, offline_popup, settings_popup, hint_banner, summon_popup, ascend_popup, bestiary_popup, rift_popup, kill_streak]:
		part.setup(self)
		add_child(part)


func _connect_signals() -> void:
	btn_boss.pressed.connect(_on_boss_pressed)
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
	EventBus.stats_changed.connect(hero_tab.refresh)
	EventBus.stats_changed.connect(refresh_tab_badges)
	EventBus.stats_changed.connect(update_footer)
	EventBus.equipment_changed.connect(on_equipment_changed)
	EventBus.skills_changed.connect(on_skills_changed)
	EventBus.quests_changed.connect(_on_quests_changed)
	EventBus.toast_message.connect(show_toast)
	EventBus.mob_killed.connect(kill_streak.on_mob_killed)
	EventBus.save_completed.connect(_on_save_completed)
	EventBus.cloud_status_changed.connect(settings_popup.on_cloud_status_changed)
	EventBus.leaderboard_updated.connect(settings_popup.on_leaderboard_updated)
	_btn_rank.pressed.connect(settings_popup.open)


func play_sfx(sfx_name: String) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", sfx_name)


func _select_tab(tab_name: String) -> void:
	active_tab = tab_name
	hint_banner.complete_for("tab:" + tab_name)
	play_sfx("click")
	for t in TAB_NAMES:
		var is_active: bool = (t == tab_name)
		var btn: Button = tab_buttons[t] as Button
		btn.add_theme_stylebox_override("normal", _kit.style_tab_active if is_active else _kit.style_tab_inactive)
		btn.add_theme_stylebox_override("hover", _kit.style_tab_active if is_active else _kit.style_tab_inactive)
		(tab_pages[t] as Control).visible = is_active
	if tab_name == "equip":
		equip_tab.refresh()
	elif tab_name == "skill":
		skill_tab.rebuild()
	elif tab_name == "quest":
		quest_tab.rebuild()


func _on_skill_slot_gui_input(event: InputEvent, slot_idx: int) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var unlocked_slots: int = StatCalc.unlocked_skill_slots(_state)
	if slot_idx >= unlocked_slots:
		show_toast(Loc.t("Slot #%d unlocks at Stage %d") % [slot_idx + 1, StatCalc.slot_unlock_stage(slot_idx)])
		return
	skill_tab.selected_slot = slot_idx
	_refresh_skill_bar_icons()
	_select_tab("skill")


func _on_boss_pressed() -> void:
	hint_banner.complete_for("boss")
	if _combat != null:
		_combat.request_boss()


func _on_auto_pressed() -> void:
	hint_banner.complete_for("boss")
	if _combat != null:
		_combat.set_auto_boss(not _state.auto_boss)
	_refresh_auto_button()


func _on_currency_changed() -> void:
	refresh_currencies()
	hero_tab.refresh()
	summon_tab.refresh_buttons()
	if not _state.shards.eq(_last_shards):
		_last_shards = _state.shards.clone()
		if active_tab == "equip":
			equip_tab.refresh()


func on_equipment_changed() -> void:
	hero_tab.refresh()
	if active_tab == "equip":
		equip_tab.refresh()
	refresh_tab_badges()
	update_footer()


func on_skills_changed() -> void:
	_refresh_skill_bar_icons()
	skill_tab.rebuild()
	update_footer()


func _on_quests_changed() -> void:
	refresh_tab_badges()
	if active_tab == "quest":
		quest_tab.refresh()


func refresh_all() -> void:
	refresh_currencies()
	_refresh_auto_button()
	hero_tab.refresh()
	_refresh_skill_bar_icons()
	summon_tab.refresh_buttons()
	refresh_tab_badges()
	_on_stage_changed(_state.stage, GameData.get_zone_name(_state.stage))
	_on_wave_changed(_state.wave_kills, StatCalc.stage_wave_quota(_state.stage))
	_on_exp_changed(_state.level, _state.exp, StatCalc.level_exp_req(_state.level))
	_on_vitals_changed(_state.hero_hp, StatCalc.max_hp(_state), _state.hero_mp, StatCalc.max_mp(_state))
	update_footer()


func refresh_currencies() -> void:
	_lbl_gold.text = _state.gold.format(1)
	_lbl_diamonds.text = _state.diamonds.format(0)
	_lbl_shards.text = _state.shards.format(0)


func _refresh_auto_button() -> void:
	_btn_auto.text = "AUTO" if _state.auto_boss else "MAN"
	_btn_auto.modulate = Color(0.56, 0.90, 0.56) if _state.auto_boss else Color(0.75, 0.72, 0.85)


func refresh_tab_badges() -> void:
	if tab_buttons.is_empty():
		return
	(tab_buttons["hero"] as Button).text = _tab_label("hero", _state.growth_points > 0 or AscensionSystem.count_affordable(_state) > 0)
	(tab_buttons["equip"] as Button).text = _tab_label("equip", EquipSystem.can_any_batch_combine(_state))
	var q_ready: int = QuestSystem.count_claimable(_state) + DailySystem.count_claimable(_state, DailySystem.now_unix())
	if BestiarySystem.claimable_dia(_state) > 0:
		q_ready += 1
	(tab_buttons["quest"] as Button).text = _tab_label("quest", q_ready > 0)


func _tab_label(tab_name: String, has_badge: bool) -> String:
	return Loc.t(str(TAB_LABELS[tab_name])) + ("*" if has_badge else "")


## Composed texts are translated when they are written, so write them again.
func on_language_changed() -> void:
	hero_tab.build()
	equip_tab.build()
	skill_tab.rebuild()
	summon_tab.on_language_changed()
	quest_tab.rebuild()
	hint_banner.refresh_text()
	refresh_all()


func _refresh_skill_bar_icons() -> void:
	var unlocked_slots: int = StatCalc.unlocked_skill_slots(_state)
	for i in range(GameState.MAX_SKILL_SLOTS):
		var icon: TextureRect = _skill_icons[i]
		var lbl: Label = _skill_overlays[i]
		var panel: PanelContainer = _skill_slot_panels[i]
		panel.modulate = Color(1.0, 0.96, 0.76) if i == skill_tab.selected_slot and i < unlocked_slots else Color.WHITE

		if i >= unlocked_slots:
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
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
			# 32 px icons drawn 1:1; stretching them to the slot blurs the pixels.
			icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			icon.texture = load(p) as Texture2D if (not p.is_empty() and ResourceLoader.exists(p)) else null
			icon.modulate = Color.WHITE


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
	update_footer()
	var el: String = GameData.get_zone_element(stage)
	if _lbl_zone_element != null:
		_lbl_zone_element.text = el.to_upper()
		_lbl_zone_element.add_theme_color_override("font_color", GameData.get_element_color(el))
	if el != _zone_element:
		_zone_element = el
		if tab_pages.has("skill"):
			skill_tab.rebuild()
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_stage_bgm"):
		am.call("play_stage_bgm", stage)


func _on_wave_changed(kills: int, quota: int) -> void:
	if _combat != null and _combat.is_boss_like_mode():
		return
	var r: float = clampf(float(kills) / maxf(1.0, float(quota)), 0.0, 1.0)
	_bar_wave_fill.color = Color(0.31, 0.53, 0.31, 1.0)
	_bar_wave_fill.anchor_right = r
	_lbl_wave.text = Loc.t("WAVE %d / %d") % [kills, quota]
	# Dim until the wave quota is full, green while an early tap is waiting.
	if kills >= quota:
		btn_boss.modulate = Color(1.0, 0.92, 0.52)
	elif _combat != null and _combat.boss_queued:
		btn_boss.modulate = Color(0.56, 1.0, 0.56)
	else:
		btn_boss.modulate = Color(0.62, 0.6, 0.72)


func _on_mode_changed(new_mode: String) -> void:
	var busy_boss: bool = (new_mode != CombatLoop.MODE_FARMING)
	btn_boss.disabled = busy_boss
	hero_tab.set_trial_busy(busy_boss)
	if new_mode == CombatLoop.MODE_FARMING:
		btn_boss.text = "BOSS"
		_on_wave_changed(_state.wave_kills, StatCalc.stage_wave_quota(_state.stage))


func _on_boss_timer_changed(remaining: float, _total: float) -> void:
	if _combat != null and _combat.is_boss_like_mode():
		btn_boss.text = "%.0fs" % ceil(remaining)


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
	if progress == CombatLoop.SKILL_SEALED:
		lbl.text = "SEAL"
		lbl.add_theme_color_override("font_color", Color(0.93, 0.45, 0.45))
		icon.modulate = Color(0.35, 0.35, 0.42)
	elif progress < 0.0:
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


func show_toast(text: String) -> void:
	if _lbl_toast == null:
		return
	_lbl_toast.text = text
	_lbl_toast.visible = true
	_lbl_toast.modulate.a = 1.0
	_toast_timer = 1.8


func _on_save_completed() -> void:
	_save_flash_timer = 1.2
	update_footer()


func update_footer() -> void:
	if _lbl_footer == null:
		return
	var buff_bonus: float = _combat.get_active_buff_atk_bonus() if _combat != null else 0.0
	var dps: String = StatCalc.estimated_dps(_state, buff_bonus).format(1)
	var saved_tag: String = Loc.t(" | Saved") if _save_flash_timer > 0.0 else ""
	_lbl_footer.text = "%s | DPS %s | STG %d%s" % [Loc.t(SaveManager.mode_label), dps, _state.stage, saved_tag]
	if _combat != null and not _combat.is_boss_like_mode():
		btn_boss.text = "BOSS"


## Open popups in the order Back should close them.
func _popups() -> Array[HudPopup]:
	return [summon_popup, ascend_popup, bestiary_popup, rift_popup, settings_popup, offline_popup]


func is_popup_open() -> bool:
	for p in _popups():
		if p.is_open():
			return true
	return false


func _handle_popup_back() -> bool:
	for p in _popups():
		if p.is_open():
			p.on_back()
			return true
	return false


func combat_viewport() -> Control:
	return get_node(combat_viewport_path) as Control
