class_name CombatLoop
extends Node2D
## Core idle RPG combat loop (`FARMING` <-> `BOSS_FIGHT`) with pooled enemies,
## pooled grayscale VFX, pooled floating damage numbers, and 3 starter skills.
## Designed to run both live in Godot and deterministically in headless tests via `step(delta)`.

const GROUND_Y: float = 240.0
const HERO_X: float = 82.0
const HERO_ATTACK_RANGE: float = 90.0
const SPAWN_X_MIN: float = 300.0
const SPAWN_X_MAX: float = 352.0
## v0.3.2 tempo: bigger packs that arrive sooner. The hero used to spend most of
## farming walking toward a lone mob (measured 52-78% of the time).
const MAX_ALIVE: int = 7
const SPAWN_INTERVAL: float = 0.28
## Basic attacks cleave: every living mob within this distance behind the target
## takes CLEAVE_MULT of the hit, so packs fall together.
const CLEAVE_REACH: float = 30.0
const CLEAVE_MULT: float = 0.6
const KILL_STREAK_WINDOW: float = 2.5
## Packs kill several times faster than the old single file, so each farm mob is
## worth less and hits softer. These scale the inputs of the frozen mob_gold /
## mob_exp formulas (like an enemy's gold_mult); bosses and offline are untouched.
## Tuned on the 16-seed balance gate.
const PACK_REWARD_SCALE: float = 0.25
const PACK_ATK_SCALE: float = 0.40
const MODE_FARMING: String = "FARMING"
const MODE_BOSS: String = "BOSS_FIGHT"
const MODE_PROMO_TRIAL: String = "PROMO_TRIAL"
const MODE_RIFT: String = "RIFT"
## `progress` value of skill_state_changed for a skill the Rift rule forbids.
const SKILL_SEALED: float = -2.0
const SHARD_DROP_CHANCE: float = 0.025
const BOSS_WEAPON_DROP_CHANCE: float = 0.05

var state: GameState = null
var mode: String = MODE_FARMING
var auto_save_on_events: bool = true
var rng := RandomNumberGenerator.new()

var hero: HeroController
var enemy_pool: EnemyPool
var vfx_pool: VfxPool
var dmg_pool: DamageTextPool
var boss_ctrl := BossController.new()

var _parallax_sky: TextureRect = null
var _parallax_mtn: TextureRect = null
var _parallax_trees: TextureRect = null
var _parallax_ground: TextureRect = null
var _ambience: BackdropAmbience = null
var _current_bg_id: String = ""
var _bg_tex_cache: Dictionary = {}
var _scroll_dist: float = 0.0
var _shake_timer: float = 0.0
var _base_pos: Vector2 = Vector2.ZERO

var _attack_timer: float = 0.25
var _spawn_timer: float = 0.25
var _transition_timer: float = 0.0
var _skill_runtime: Array[Dictionary] = []
var _active_buffs: Dictionary = {} # skill_id -> remaining seconds
var _emit_accum: float = 0.0
var _initialized: bool = false
var _kills_this_session: int = 0
var _skills_cast_count: Dictionary = {}
var _promo_target_rank: int = -1
var boss_queued: bool = false  # BOSS was tapped before the wave was cleared
var kill_streak: int = 0
var rift_rule: Dictionary = {}  # the active rule; empty outside the Rift
var rift_layers: int = 0        # layers broken in the current or last attempt
var _rift_week: int = 0
var _streak_timer: float = 0.0


func _ready() -> void:
	_base_pos = position
	if not _initialized:
		initialize(SaveManager.state)


func initialize(target_state: GameState, enable_saves: bool = true) -> void:
	state = target_state
	auto_save_on_events = enable_saves
	rng.randomize()

	if hero == null:
		hero = HeroController.new()
		hero.position = Vector2(HERO_X, GROUND_Y)
		add_child(hero)
	if enemy_pool == null:
		enemy_pool = EnemyPool.new()
		add_child(enemy_pool)
	if vfx_pool == null:
		vfx_pool = VfxPool.new()
		add_child(vfx_pool)
	if dmg_pool == null:
		dmg_pool = DamageTextPool.new()
		dmg_pool.size = Vector2(360, 290)
		add_child(dmg_pool)

	enemy_pool.ensure_initialized()
	vfx_pool.ensure_initialized()
	dmg_pool.ensure_initialized()
	hero.set_weapon(state.equipped_weapon_id)

	var max_hp_val: float = StatCalc.max_hp(state)
	var max_mp_val: float = StatCalc.max_mp(state)
	if state.hero_hp <= 0.0 or state.hero_hp > max_hp_val:
		state.hero_hp = max_hp_val
	state.hero_mp = clampf(state.hero_mp, 0.0, max_mp_val)

	boss_queued = false
	_init_skill_runtime()
	_initialized = true
	if not EventBus.state_reloaded.is_connected(_on_state_reloaded):
		EventBus.state_reloaded.connect(_on_state_reloaded)
	_apply_zone_biome(state.stage)
	_enter_farming(false)
	_emit_full_ui_sync()


func _on_state_reloaded() -> void:
	# The whole GameState was replaced (cloud save won): rebuild weapon, skills,
	# biome and wave from the new data instead of continuing the stale fight.
	if state == null:
		return
	_promo_target_rank = -1
	_transition_timer = 0.0
	initialize(state, auto_save_on_events)


func bind_parallax(mtn: TextureRect, trees: TextureRect, ground: TextureRect, sky: TextureRect = null, ambience: BackdropAmbience = null) -> void:
	_ambience = ambience
	_parallax_sky = sky
	_parallax_mtn = mtn
	_parallax_trees = trees
	_parallax_ground = ground
	if state != null:
		_apply_zone_biome(state.stage)


func _apply_zone_biome(stage_num: int) -> void:
	var zone: Dictionary = GameData.get_zone_for_stage(stage_num)
	var bg_id: String = str(zone.get("bg", "bg_meadow"))
	if bg_id == _current_bg_id:
		return
	if _parallax_sky == null and _parallax_mtn == null and _parallax_trees == null and _parallax_ground == null:
		_current_bg_id = bg_id
		return
	_current_bg_id = bg_id
	var prefix: String = "res://assets/sprites/backgrounds/%s_" % bg_id
	_set_tex_if_exists(_parallax_sky, prefix + "sky.png")
	_set_tex_if_exists(_parallax_mtn, prefix + "far_mountains.png")
	_set_tex_if_exists(_parallax_trees, prefix + "mid_trees.png")
	_set_tex_if_exists(_parallax_ground, prefix + "ground.png")
	if _ambience != null:
		_ambience.set_zone(bg_id)


func _set_tex_if_exists(rect: TextureRect, path: String) -> void:
	if rect == null:
		return
	if _bg_tex_cache.has(path):
		rect.texture = _bg_tex_cache[path] as Texture2D
		return
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_bg_tex_cache[path] = tex
		rect.texture = tex


func _play_sfx(sfx_name: String) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", sfx_name)


func _init_skill_runtime() -> void:
	_skill_runtime.clear()
	_active_buffs.clear()
	var unlocked_slots: int = StatCalc.unlocked_skill_slots(state)
	for i in range(mini(unlocked_slots, state.active_skill_ids.size())):
		var sid: String = state.active_skill_ids[i]
		if sid.is_empty() or not state.is_skill_unlocked(sid):
			continue
		var def: Dictionary = GameData.get_skill(sid)
		if def.is_empty():
			continue
		var ttype: String = str(def.get("trigger_type", "ACTIVE_CD"))
		var is_strike: bool = (ttype == "ACTIVE_STRIKE")
		var is_passive: bool = (ttype == "PASSIVE")
		_skill_runtime.append({
			"slot": i,
			"id": sid,
			"def": def,
			"trigger_type": ttype,
			"is_strike": is_strike,
			"is_passive": is_passive,
			"strikes": 0,
			"req_strikes": int(def.get("req_strikes", 6)),
			"cd_remaining": 0.5 if (not is_strike and not is_passive) else 0.0,
			"cooldown": float(def.get("cooldown", 5.0)),
			"duration": float(def.get("duration", 0.0)),
			"mp_cost": float(def.get("mp_cost", 10.0)),
			"max_targets": int(def.get("max_targets", 0)),
			"vfx": str(def.get("vfx", "slash")),
			"tint": Color.from_string(str(def.get("tint", "#f27c3d")), Color.WHITE),
		})


func refresh_skills() -> void:
	_init_skill_runtime()
	EventBus.skills_changed.emit()
	EventBus.stats_changed.emit()
	_emit_tick_ui()


func get_active_buff_atk_bonus() -> float:
	if state == null:
		return 0.0
	var bonus: float = 0.0
	var max_hp_val: float = maxf(1.0, StatCalc.max_hp(state))
	var missing_ratio: float = clampf(1.0 - (state.hero_hp / max_hp_val), 0.0, 1.0)
	for sid in _active_buffs.keys():
		if float(_active_buffs[sid]) <= 0.0:
			continue
		var def: Dictionary = GameData.get_skill(str(sid))
		if def.has("buff_atk_base"):
			var slv: int = maxi(1, state.get_skill_level(str(sid)))
			bonus += float(def.get("buff_atk_base", 0.0)) + float(def.get("buff_atk_missing_hp", 0.0)) * missing_ratio + float(slv - 1) * 0.04
	return bonus


func is_buff_active(skill_id: String) -> bool:
	return float(_active_buffs.get(skill_id, 0.0)) > 0.0


func _process(delta: float) -> void:
	if not _initialized:
		return
	step(minf(delta, 0.05))


func step(delta: float) -> void:
	if state == null:
		return

	# Subtle hit/boss impact shake
	if _shake_timer > 0.0:
		_shake_timer -= delta
		# Always draw the offsets so the RNG stream (and so every seeded run) is the
		# same whether or not the player turned screen shake off.
		var shake := Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-1.5, 1.5))
		position = _base_pos + (shake if GameSettings.screen_shake and not GameSettings.reduce_motion else Vector2.ZERO)
	else:
		position = _base_pos

	if _streak_timer > 0.0:
		_streak_timer -= delta
		if _streak_timer <= 0.0:
			kill_streak = 0

	# Passive HP / MP regen
	var max_hp_val: float = StatCalc.max_hp(state)
	var max_mp_val: float = StatCalc.max_mp(state)
	state.hero_hp = minf(max_hp_val, state.hero_hp + StatCalc.hp_regen(state) * delta)
	state.hero_mp = minf(max_mp_val, state.hero_mp + StatCalc.mp_regen(state) * float(rift_rule.get("mp_regen_mult", 1.0)) * delta)

	# Cooldown timers on CD-triggered & duration-buff skills
	for sk in _skill_runtime:
		if not bool(sk["is_strike"]) and not bool(sk["is_passive"]) and float(sk["cd_remaining"]) > 0.0:
			sk["cd_remaining"] = maxf(0.0, float(sk["cd_remaining"]) - delta)

	# Tick active duration buffs
	var expired_buffs: Array[String] = []
	for sid in _active_buffs.keys():
		var rem: float = maxf(0.0, float(_active_buffs[sid]) - delta)
		if rem <= 0.0:
			expired_buffs.append(str(sid))
		else:
			_active_buffs[sid] = rem
	for sid in expired_buffs:
		_active_buffs.erase(sid)

	if _transition_timer > 0.0:
		_transition_timer -= delta
		for actor in enemy_pool.get_all_active():
			actor.step(delta, HERO_X)
		vfx_pool.step(delta)
		dmg_pool.step(delta)
		hero.step(delta, true)
		_scroll_parallax(delta, 72.0)
		if _transition_timer <= 0.0:
			_enter_farming(true)
		return

	# Spawn wave mobs in FARMING mode
	var living: Array[EnemyActor] = enemy_pool.get_active_living()
	if mode == MODE_FARMING:
		_spawn_timer -= delta
		# Always a full pack: capping at the kills left in the wave dropped farming
		# after a cleared wave (the usual state at a boss wall) to one mob at a time.
		if living.size() < MAX_ALIVE and _spawn_timer <= 0.0:
			_spawn_farm_enemy()
			_spawn_timer = SPAWN_INTERVAL
			living = enemy_pool.get_active_living()

	# Check whether enemies are in hero strike range
	var front_enemy: EnemyActor = living[0] if not living.is_empty() else null
	var engaged: bool = front_enemy != null and (front_enemy.position.x - HERO_X) <= HERO_ATTACK_RANGE
	if not engaged:
		_scroll_parallax(delta, 64.0)

	# Update enemies & accumulate melee damage against hero
	var incoming_dmg: float = 0.0
	for actor in enemy_pool.get_all_active():
		incoming_dmg += actor.step(delta, HERO_X)
		if actor.is_ready_for_release():
			enemy_pool.release(actor)

	if incoming_dmg > 0.0:
		state.hero_hp = maxf(0.0, state.hero_hp - incoming_dmg)
		hero.play_hit()
		if GameSettings.damage_numbers:
			dmg_pool.spawn_text(Vector2(HERO_X, GROUND_Y - 38.0), "-%s" % BigNumber.from_float(roundf(incoming_dmg)).format(1), Color(0.88, 0.32, 0.36), 9)
		if state.hero_hp <= 0.0:
			_handle_hero_defeat()
			return

	# Hero auto-attack & active skill casting when engaged
	if engaged:
		_try_cast_ready_skill(living)
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_attack_timer = 1.0 / StatCalc.attack_speed(state)
			_perform_basic_attack(front_enemy)

	# Boss / Promotion trial timer & victory/timeout check
	if is_boss_like_mode():
		var outcome: String = boss_ctrl.tick(delta)
		if outcome == "VICTORY":
			if mode == MODE_PROMO_TRIAL:
				_handle_promo_victory()
			elif mode == MODE_RIFT:
				_advance_rift()
			else:
				_handle_boss_victory()
		elif outcome == "TIMEOUT":
			_handle_boss_timeout()

	hero.step(delta, not engaged)
	vfx_pool.step(delta)
	dmg_pool.step(delta)

	_emit_accum += delta
	if _emit_accum >= 0.08:
		_emit_accum = 0.0
		_emit_tick_ui()


func is_boss_like_mode() -> bool:
	return mode == MODE_BOSS or mode == MODE_PROMO_TRIAL or mode == MODE_RIFT


func is_wave_cleared() -> bool:
	return state != null and state.wave_kills >= StatCalc.stage_wave_quota(state.stage)


## The BOSS button. An early tap is remembered and the fight starts as soon as
## the wave is cleared; tapping again takes it back.
func request_boss() -> void:
	if state == null or is_boss_like_mode():
		return
	if is_wave_cleared():
		start_boss_fight()
		return
	boss_queued = not boss_queued
	var quota: int = StatCalc.stage_wave_quota(state.stage)
	if boss_queued:
		EventBus.toast_message.emit(Loc.t("Boss fight after this wave (%d/%d)") % [state.wave_kills, quota])
	else:
		EventBus.toast_message.emit("Boss fight cancelled")
	EventBus.wave_progress_changed.emit(state.wave_kills, quota)


## The stage boss unlocks once the wave quota is cleared (manual and auto alike).
## wave_kills stays full after a failed attempt, so retrying is immediate.
func start_boss_fight() -> bool:
	if is_boss_like_mode() or not is_wave_cleared():
		return false
	boss_queued = false
	enemy_pool.release_all()
	mode = MODE_BOSS
	_promo_target_rank = -1
	_transition_timer = 0.0
	var zone: Dictionary = GameData.get_zone_for_stage(state.stage)
	var boss_id: String = str(zone.get("boss", "stone_warden"))
	var b_hp: BigNumber = StatCalc.boss_hp(state.stage)
	var b_atk: float = StatCalc.boss_atk(state.stage)
	var b_gold: BigNumber = StatCalc.boss_gold(state.stage)
	var b_exp: BigNumber = StatCalc.boss_exp(state.stage)
	var actor: EnemyActor = enemy_pool.spawn(boss_id, b_hp, b_atk, b_gold, b_exp, Vector2(288.0, GROUND_Y))
	if actor == null:
		mode = MODE_FARMING
		return false
	boss_ctrl.start(actor, GameData.get_boss_time_limit())
	state.hero_hp = StatCalc.max_hp(state)
	DailySystem.record(state, "boss_fights")
	EventBus.mode_changed.emit(mode)
	EventBus.boss_hp_changed.emit(actor.hp, actor.max_hp, actor.enemy_name)
	EventBus.boss_timer_changed.emit(boss_ctrl.time_remaining, boss_ctrl.time_limit)
	EventBus.toast_message.emit("BOSS: %s!" % actor.enemy_name)
	_play_sfx("boss_horn")
	return true


func start_promotion_trial() -> bool:
	if is_boss_like_mode() or state == null or not state.has_next_promotion():
		return false
	var next_def: Dictionary = state.get_next_promotion_def()
	var next_rank: int = int(next_def.get("rank", state.promotion_rank + 1))
	var rank_name: String = str(next_def.get("name", "Next"))
	boss_queued = false
	enemy_pool.release_all()
	mode = MODE_PROMO_TRIAL
	_promo_target_rank = next_rank
	_transition_timer = 0.0
	var b_hp: BigNumber = StatCalc.promo_trial_hp(next_rank)
	var b_atk: float = StatCalc.promo_trial_atk(next_rank)
	var actor: EnemyActor = enemy_pool.spawn(GameData.get_trial_boss_id(next_rank), b_hp, b_atk, BigNumber.zero(), BigNumber.zero(), Vector2(288.0, GROUND_Y))
	if actor == null:
		mode = MODE_FARMING
		_promo_target_rank = -1
		return false
	actor.enemy_name = Loc.t("%s TRIAL") % rank_name.to_upper()
	boss_ctrl.start(actor, GameData.get_boss_time_limit())
	state.hero_hp = StatCalc.max_hp(state)
	EventBus.mode_changed.emit(mode)
	EventBus.boss_hp_changed.emit(actor.hp, actor.max_hp, actor.enemy_name)
	EventBus.boss_timer_changed.emit(boss_ctrl.time_remaining, boss_ctrl.time_limit)
	EventBus.toast_message.emit(Loc.t("PROMO TRIAL: %s!") % rank_name.to_upper())
	_play_sfx("boss_horn")
	return true


## Weekly Rift: one timer for the whole attempt, and a stronger layer rises as
## soon as one breaks. `now` picks the week's rule.
func start_rift(now: int) -> bool:
	if is_boss_like_mode() or state == null or not RiftSystem.is_unlocked(state) or _transition_timer > 0.0:
		return false
	_rift_week = RiftSystem.current_week(now)
	rift_rule = RiftSystem.rule_for(_rift_week)
	rift_layers = 0
	_promo_target_rank = -1
	boss_queued = false
	mode = MODE_RIFT
	if not _spawn_rift_layer(288.0):
		_enter_farming(false)
		return false
	boss_ctrl.start(boss_ctrl.active_boss, float(GameData.get_rift().get("time_limit", 45.0)))
	state.hero_hp = StatCalc.max_hp(state)
	state.hero_mp = StatCalc.max_mp(state)
	EventBus.mode_changed.emit(mode)
	_emit_tick_ui()
	EventBus.toast_message.emit("RIFT: %s!" % str(rift_rule.get("name", "")).to_upper())
	_play_sfx("boss_horn")
	return true


func _spawn_rift_layer(x: float) -> bool:
	enemy_pool.release_all()
	var layer: int = rift_layers + 1
	var actor: EnemyActor = enemy_pool.spawn(str(rift_rule.get("boss", "stone_warden")), RiftSystem.layer_hp(state, layer), RiftSystem.layer_atk(state, layer), BigNumber.zero(), BigNumber.zero(), Vector2(x, GROUND_Y))
	if actor == null:
		return false
	actor.enemy_name = Loc.t("LAYER %d") % layer
	actor.attack_interval /= float(rift_rule.get("foe_haste", 1.0))
	boss_ctrl.active_boss = actor
	boss_ctrl.boss_name = actor.enemy_name
	return true


## A Rift oath seals every castable skill of another element.
func _is_sealed(sk: Dictionary) -> bool:
	return rift_rule.has("only_element") and str((sk["def"] as Dictionary).get("element", "")) != str(rift_rule["only_element"])


func _advance_rift() -> void:
	rift_layers += 1
	var pos: Vector2 = boss_ctrl.active_boss.position
	vfx_pool.play("aura", pos + Vector2(0, -20.0), Color(0.91, 0.42, 0.89), 1.3)
	dmg_pool.spawn_text(pos + Vector2(0, -56), Loc.t("LAYER %d BROKEN") % rift_layers, Color(0.99, 0.89, 0.49), 12)
	_play_sfx("boss_clear")
	if rift_layers >= RiftSystem.max_layers() or not _spawn_rift_layer(pos.x):
		_finish_rift()


func _finish_rift() -> void:
	boss_ctrl.clear()
	EventBus.toast_message.emit((Loc.t("RIFT CLOSED: %d layer broken") if rift_layers == 1 else Loc.t("RIFT CLOSED: %d layers broken")) % rift_layers)
	EventBus.rift_finished.emit(_rift_week, rift_layers)
	_enter_farming(true)


func set_auto_boss(enabled: bool) -> void:
	state.auto_boss = enabled
	if auto_save_on_events:
		SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "auto")
	if enabled and mode == MODE_FARMING and state.wave_kills >= StatCalc.stage_wave_quota(state.stage):
		start_boss_fight()


func refresh_equipment() -> void:
	if hero != null:
		hero.set_weapon(state.equipped_weapon_id)
	EventBus.equipment_changed.emit()
	EventBus.stats_changed.emit()


func get_skill_cast_count(skill_id: String) -> int:
	return int(_skills_cast_count.get(skill_id, 0))


func _enter_farming(heal_hero: bool) -> void:
	mode = MODE_FARMING
	rift_rule = {}
	boss_ctrl.clear()
	enemy_pool.release_all()
	_spawn_timer = 0.05
	if heal_hero:
		state.hero_hp = StatCalc.max_hp(state)
	EventBus.mode_changed.emit(mode)
	EventBus.wave_progress_changed.emit(state.wave_kills, StatCalc.stage_wave_quota(state.stage))


func _spawn_farm_enemy() -> void:
	var zone: Dictionary = GameData.get_zone_for_stage(state.stage)
	var pool_ids: Array = zone.get("enemies", ["slime"])
	var eid: String = str(pool_ids[rng.randi_range(0, pool_ids.size() - 1)])
	var def: Dictionary = GameData.get_enemy(eid)
	var hp_val: BigNumber = StatCalc.mob_hp(state.stage, float(def.get("hp_mult", 1.0)))
	var atk_val: float = StatCalc.mob_atk(state.stage, float(def.get("atk_mult", 1.0)) * PACK_ATK_SCALE)
	var gold_val: BigNumber = StatCalc.mob_gold(state.stage, float(def.get("gold_mult", 1.0)) * PACK_REWARD_SCALE)
	var exp_val: BigNumber = StatCalc.mob_exp(state.stage, float(def.get("exp_mult", 1.0)) * PACK_REWARD_SCALE)
	var sx: float = rng.randf_range(SPAWN_X_MIN, SPAWN_X_MAX)
	enemy_pool.spawn(eid, hp_val, atk_val, gold_val, exp_val, Vector2(sx, GROUND_Y))


func _perform_basic_attack(target: EnemyActor) -> void:
	if target == null or not target.alive:
		return
	hero.play_attack()
	var res: Dictionary = StatCalc.roll_hit_damage(state, 1.0, rng, get_active_buff_atk_bonus())
	var dmg: BigNumber = res["damage"] as BigNumber
	if rift_rule.has("basic_mult"):
		dmg = dmg.mul_float(float(rift_rule["basic_mult"]))
	var is_crit: bool = bool(res["is_crit"])
	var is_exec: bool = bool(res["is_execute"])
	var target_x: float = target.position.x
	_apply_damage_to_enemy(target, dmg, is_crit, false, is_exec)
	vfx_pool.play("slash", target.get_hit_center() + Vector2(-8, 0), Color(1.0, 0.96, 0.85, 0.9) if not is_crit else Color(1.0, 0.78, 0.35, 1.0), 0.9 if not is_crit else 1.2)
	# Cleave reuses this swing's roll: no extra RNG draws per neighbour.
	var cleave_dmg: BigNumber = dmg.mul_float(CLEAVE_MULT + StatCalc.weapon_trait(state, "cleave_dmg")).floor_val()
	if not cleave_dmg.is_zero():
		var reach: float = CLEAVE_REACH + StatCalc.weapon_trait(state, "cleave_reach")
		for other in enemy_pool.get_active_living():
			if other == target or other.is_boss or not other.alive:
				continue
			if other.position.x - target_x <= reach:
				_apply_damage_to_enemy(other, cleave_dmg, false, false, false)
	_play_sfx("crit" if (is_crit or is_exec) else "hit")
	if is_crit or is_exec:
		_shake_timer = 0.08

	# Advance strike-triggered skills
	for sk in _skill_runtime:
		if bool(sk["is_strike"]):
			sk["strikes"] = mini(int(sk["req_strikes"]), int(sk["strikes"]) + 1)


func _try_cast_ready_skill(living: Array[EnemyActor]) -> void:
	if living.is_empty():
		return
	for sk in _skill_runtime:
		if bool(sk["is_passive"]):
			continue
		if _is_sealed(sk):
			continue
		var cost: float = float(sk["mp_cost"])
		if state.hero_mp < cost:
			continue
		var ready: bool = false
		if bool(sk["is_strike"]):
			ready = int(sk["strikes"]) >= int(sk["req_strikes"])
		else:
			ready = float(sk["cd_remaining"]) <= 0.0
		if not ready:
			continue
		# A heal waits until it is needed instead of being wasted at full HP.
		var hp_gate: float = float((sk["def"] as Dictionary).get("use_below_hp", 1.0))
		if hp_gate < 1.0 and state.hero_hp >= StatCalc.max_hp(state) * hp_gate:
			continue

		# Consume trigger + MP
		state.hero_mp = maxf(0.0, state.hero_mp - cost)
		if bool(sk["is_strike"]):
			sk["strikes"] = 0
		else:
			sk["cd_remaining"] = float(sk["cooldown"])

		var sid: String = str(sk["id"])
		var def: Dictionary = sk["def"] as Dictionary
		var ttype: String = str(sk["trigger_type"])
		_skills_cast_count[sid] = get_skill_cast_count(sid) + 1
		DailySystem.record(state, "skills")
		hero.play_cast()
		_play_sfx("skill")

		if ttype == "BUFF_DURATION":
			var dur: float = float(sk["duration"])
			_active_buffs[sid] = dur
			vfx_pool.play("aura", Vector2(HERO_X, GROUND_Y - 12.0), sk["tint"] as Color, 1.15)
			EventBus.toast_message.emit("%s!" % str(def.get("name", sid)))
			_shake_timer = 0.09
			return

		if def.has("heal_ratio"):
			var max_hp_val: float = StatCalc.max_hp(state)
			var heal: float = max_hp_val * StatCalc.skill_heal_ratio(state, sid)
			state.hero_hp = minf(max_hp_val, state.hero_hp + heal)
			vfx_pool.play("aura", Vector2(HERO_X, GROUND_Y - 12.0), sk["tint"] as Color, 1.15)
			dmg_pool.spawn_text(Vector2(HERO_X, GROUND_Y - 46.0), "+%s HP" % BigNumber.from_float(roundf(heal)).format(1), Color(0.56, 0.90, 0.56), 10)
			return

		if def.has("cd_reduce_ratio"):
			var ratio: float = float(def.get("cd_reduce_ratio", 0.25))
			for other in _skill_runtime:
				if str(other["id"]) == sid or bool(other["is_passive"]):
					continue
				if bool(other["is_strike"]):
					var req: int = int(other["req_strikes"])
					var boost: int = maxi(1, int(ceil(float(req) * ratio)))
					other["strikes"] = mini(req, int(other["strikes"]) + boost)
				else:
					other["cd_remaining"] = maxf(0.0, float(other["cd_remaining"]) * (1.0 - ratio))
			vfx_pool.play("aura", Vector2(HERO_X, GROUND_Y - 12.0), sk["tint"] as Color, 1.1)
			dmg_pool.spawn_text(Vector2(HERO_X, GROUND_Y - 46.0), "-%d%% CD" % int(round(ratio * 100.0)), Color(0.44, 0.78, 0.91), 9)
			_shake_timer = 0.08
			return

		if sid == "cinder_burst":
			vfx_pool.play("aura", Vector2(HERO_X, GROUND_Y - 12.0), sk["tint"] as Color, 1.15)
			_shake_timer = 0.16
		else:
			_shake_timer = 0.09

		var eff_coeff: float = StatCalc.skill_coeff_effective(state, sid)
		var buff_bonus: float = get_active_buff_atk_bonus()
		var chill_sec: float = float(def.get("chill_sec", 0.0))
		var brand_bonus: float = float(def.get("brand_bonus", 0.0))
		var trait_mult: float = (1.0 + StatCalc.weapon_trait(state, "skill_dmg")) * float(rift_rule.get("skill_mult", 1.0))
		var max_t: int = mini(living.size(), int(sk["max_targets"]))
		for i in range(max_t):
			var target: EnemyActor = living[i]
			if target == null or not target.alive:
				continue
			var res: Dictionary = StatCalc.roll_hit_damage(state, eff_coeff, rng, buff_bonus)
			var el_mult: float = StatCalc.element_mult(str(def.get("element", "")), str(target.def.get("element", "")))
			if el_mult > 1.0:
				el_mult += StatCalc.weapon_trait(state, "counter_dmg")
			var skill_dmg: BigNumber = res["damage"] as BigNumber
			if el_mult * trait_mult != 1.0:
				skill_dmg = skill_dmg.mul_float(el_mult * trait_mult)
			_apply_damage_to_enemy(target, skill_dmg, bool(res["is_crit"]), true, bool(res["is_execute"]), el_mult)
			if chill_sec > 0.0:
				target.chill(chill_sec)
			if brand_bonus > 0.0:
				target.apply_brand(brand_bonus, float(sk["duration"]))
			vfx_pool.play(str(sk["vfx"]), target.get_hit_center(), sk["tint"] as Color, 1.1)
		return


func _apply_damage_to_enemy(target: EnemyActor, dmg: BigNumber, is_crit: bool, is_skill: bool, is_exec: bool = false, el_mult: float = 1.0) -> void:
	if target.is_boss:
		var boss_mult: float = StatCalc.ascension_mult(state, "boss_dmg") * (1.0 + StatCalc.weapon_trait(state, "boss_dmg"))
		if boss_mult != 1.0:
			dmg = dmg.mul_float(boss_mult)
	if target.brand_mult != 1.0:
		dmg = dmg.mul_float(target.brand_mult)
	var killed: bool = target.take_damage(dmg)
	var col: Color = Color(0.96, 0.97, 1.0)
	var sz: int = 10
	var prefix: String = ""
	if is_exec:
		col = Color(0.91, 0.42, 0.89)
		sz = 13
		prefix = Loc.t("EXEC ")
	elif is_skill:
		col = Color(0.988, 0.894, 0.494)
		sz = 12
		prefix = "!" if is_crit else ""
		if el_mult > 1.0:
			sz = 13
			prefix = Loc.t("WEAK ") + prefix
		elif el_mult < 1.0:
			col = Color(0.62, 0.6, 0.72)
			prefix = Loc.t("RESIST ") + prefix
	elif is_crit:
		col = Color(0.95, 0.49, 0.24)
		sz = 12
		prefix = Loc.t("CRIT ")
	if GameSettings.damage_numbers:
		dmg_pool.spawn_text(target.get_hit_center(), prefix + dmg.format(1), col, sz)

	if killed and not target.is_boss:
		_on_mob_killed(target)
	elif target.is_boss:
		EventBus.boss_hp_changed.emit(target.hp, target.max_hp, target.enemy_name)


func _on_mob_killed(actor: EnemyActor) -> void:
	var prev_unlocked: int = StatCalc.unlocked_skill_slots(state)
	var gold_gain: BigNumber = actor.gold_reward.mul_float(StatCalc.gold_bonus_mult(state)).floor_val()
	var exp_gain: BigNumber = actor.exp_reward.mul_float(StatCalc.exp_bonus_mult(state)).floor_val()
	state.add_gold(gold_gain)
	var lv_up: int = state.add_exp(exp_gain)
	state.total_kills += 1
	BestiarySystem.record_kill(state, str(actor.def.get("id", "")))
	_kills_this_session += 1
	DailySystem.record(state, "kills")
	var quota: int = StatCalc.stage_wave_quota(state.stage)
	state.wave_kills = mini(quota, state.wave_kills + 1)

	dmg_pool.spawn_text(actor.position + Vector2(0, -28), "+%s G" % gold_gain.format(1), Color(0.90, 0.66, 0.21), 9)
	_play_sfx("die")
	kill_streak += 1
	_streak_timer = KILL_STREAK_WINDOW
	EventBus.mob_killed.emit(kill_streak)
	_roll_stage_drop(actor.position, false)
	if lv_up > 0:
		state.hero_hp = StatCalc.max_hp(state)
		vfx_pool.play("aura", Vector2(HERO_X, GROUND_Y - 12.0), Color(0.99, 0.89, 0.49), 1.1)
		EventBus.toast_message.emit(Loc.t("LEVEL UP! Lv.%d (+%d PTS)") % [state.level, lv_up * GameState.GROWTH_POINTS_PER_LEVEL])
		EventBus.stats_changed.emit()
		_play_sfx("level_up")

	EventBus.currency_changed.emit()
	EventBus.exp_changed.emit(state.level, state.exp, StatCalc.level_exp_req(state.level))
	EventBus.wave_progress_changed.emit(state.wave_kills, quota)
	EventBus.quests_changed.emit()
	if StatCalc.unlocked_skill_slots(state) != prev_unlocked:
		refresh_skills()

	if mode == MODE_FARMING and (state.auto_boss or boss_queued) and state.wave_kills >= quota:
		start_boss_fight()


func _handle_boss_victory() -> void:
	var prev_unlocked: int = StatCalc.unlocked_skill_slots(state)
	var boss: EnemyActor = boss_ctrl.active_boss
	# Diamonds are paid once per stage, or every Ascension would repeat ~2,000 of them.
	var first_clear: bool = state.stage >= state.max_stage_reached
	if boss != null:
		var gold_gain: BigNumber = boss.gold_reward.mul_float(StatCalc.gold_bonus_mult(state)).floor_val()
		var shard_gain: BigNumber = BigNumber.from_float(1.0 + floor(float(state.stage) / 5.0)).mul_float(StatCalc.shard_bonus_mult(state)).floor_val()
		if shard_gain.lt(BigNumber.one()):
			shard_gain = BigNumber.one()
		state.add_gold(gold_gain)
		state.add_shards(shard_gain)
		BestiarySystem.record_kill(state, str(boss.def.get("id", "")))
		if first_clear:
			state.add_diamonds(BigNumber.from_float(20.0))
		var exp_gain: BigNumber = boss.exp_reward.mul_float(StatCalc.exp_bonus_mult(state)).floor_val()
		var lv_up: int = state.add_exp(exp_gain)
		if lv_up > 0:
			EventBus.stats_changed.emit()
		dmg_pool.spawn_text(boss.position + Vector2(0, -56), "+%s G" % gold_gain.format(1), Color(0.99, 0.89, 0.49), 12)
	state.bosses_defeated += 1
	state.stage += 1
	state.max_stage_reached = maxi(state.max_stage_reached, state.stage)
	state.wave_kills = 0
	state.hero_hp = StatCalc.max_hp(state)
	boss_ctrl.clear()
	_transition_timer = 0.6
	_apply_zone_biome(state.stage)
	_play_sfx("boss_clear")
	_roll_stage_drop(Vector2(240.0, GROUND_Y - 24.0), true)

	EventBus.toast_message.emit((Loc.t("BOSS CLEARED! Stage %d (+20 Dia)") if first_clear else Loc.t("BOSS CLEARED! Stage %d")) % state.stage)
	EventBus.stage_changed.emit(state.stage, GameData.get_zone_name(state.stage))
	EventBus.currency_changed.emit()
	EventBus.exp_changed.emit(state.level, state.exp, StatCalc.level_exp_req(state.level))
	EventBus.wave_progress_changed.emit(0, StatCalc.stage_wave_quota(state.stage))
	EventBus.quests_changed.emit()
	if StatCalc.unlocked_skill_slots(state) != prev_unlocked:
		refresh_skills()
	if auto_save_on_events:
		SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "boss_clear")


func _handle_promo_victory() -> void:
	var target_rank: int = _promo_target_rank
	_promo_target_rank = -1
	boss_ctrl.clear()
	if target_rank > state.promotion_rank:
		state.promotion_rank = target_rank
	var pdef: Dictionary = GameData.get_promotion(state.promotion_rank)
	var dia_reward: float = float(pdef.get("trial_reward_dia", 50))
	if dia_reward > 0.0:
		state.add_diamonds(BigNumber.from_float(dia_reward))
	state.hero_hp = StatCalc.max_hp(state)
	_transition_timer = 0.6
	vfx_pool.play("aura", Vector2(HERO_X, GROUND_Y - 12.0), Color.from_string(str(pdef.get("color", "#fce47e")), Color.WHITE), 1.3)
	EventBus.toast_message.emit(Loc.t("PROMOTED: %s! (%dx +%d Dia)") % [str(pdef.get("name", "")).to_upper(), int(round(float(pdef.get("stat_mult", 1.0)))), int(round(dia_reward))])
	EventBus.currency_changed.emit()
	EventBus.stats_changed.emit()
	EventBus.quests_changed.emit()
	_play_sfx("boss_clear")
	if auto_save_on_events:
		SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "promotion")


func _roll_stage_drop(pos: Vector2, is_boss_bonus: bool) -> String:
	var zone: Dictionary = GameData.get_zone_for_stage(state.stage)
	var weap_chance: float = BOSS_WEAPON_DROP_CHANCE if is_boss_bonus else clampf(0.001 + float(state.stage) * 0.0001, 0.001, 0.005)
	if rng.randf() < weap_chance:
		var pool: Array = zone.get("drop_weapons", ["common_4"])
		if not pool.is_empty():
			var drop_id: String = str(pool[rng.randi_range(0, pool.size() - 1)])
			state.add_weapon_copies(drop_id, 1)
			var wdef: Dictionary = GameData.get_weapon(drop_id)
			var wname: String = str(wdef.get("name", drop_id))
			dmg_pool.spawn_text(pos + Vector2(0, -18), Loc.t("DROP: %s!") % wname, Color(0.99, 0.89, 0.49), 9)
			EventBus.toast_message.emit(Loc.t("DROP: %s!") % wname)
			EventBus.equipment_changed.emit()
			_play_sfx("summon")
			return drop_id
	if not is_boss_bonus and rng.randf() < SHARD_DROP_CHANCE:
		var sh_val: BigNumber = BigNumber.from_float(1.0 + floor(float(state.stage) / 15.0)).mul_float(StatCalc.shard_bonus_mult(state)).floor_val()
		if sh_val.lt(BigNumber.one()):
			sh_val = BigNumber.one()
		state.add_shards(sh_val)
		dmg_pool.spawn_text(pos + Vector2(0, -14), "+%s SHD" % sh_val.format(0), Color(0.91, 0.42, 0.89), 9)
	return ""


func _handle_boss_timeout() -> void:
	if mode == MODE_RIFT:
		_finish_rift()
		return
	var was_promo: bool = (mode == MODE_PROMO_TRIAL)
	_promo_target_rank = -1
	boss_ctrl.clear()
	EventBus.toast_message.emit("Trial failed! Grow stronger & retry." if was_promo else "Time up! Returning to farm...")
	_enter_farming(true)


func _handle_hero_defeat() -> void:
	if mode == MODE_RIFT:
		_finish_rift()
		return
	if mode == MODE_PROMO_TRIAL:
		_promo_target_rank = -1
		boss_ctrl.clear()
		EventBus.toast_message.emit("Trial failed! Grow stronger & retry.")
	elif mode == MODE_BOSS:
		boss_ctrl.clear()
		EventBus.toast_message.emit("Defeated! Upgrade & retry boss.")
	else:
		boss_queued = false  # do not walk a hero who just fell into a boss
		EventBus.toast_message.emit("Recovered! Back to battle.")
	_enter_farming(true)


func _scroll_parallax(delta: float, base_speed: float) -> void:
	_scroll_dist += delta * base_speed
	if _ambience != null:
		_ambience.scroll(delta * base_speed)
	if _parallax_mtn != null:
		_parallax_mtn.position.x = -floorf(fmod(_scroll_dist * 0.16, 360.0))
	if _parallax_trees != null:
		_parallax_trees.position.x = -floorf(fmod(_scroll_dist * 0.42, 360.0))
	if _parallax_ground != null:
		_parallax_ground.position.x = -floorf(fmod(_scroll_dist, 360.0))


func _emit_full_ui_sync() -> void:
	EventBus.currency_changed.emit()
	EventBus.stage_changed.emit(state.stage, GameData.get_zone_name(state.stage))
	EventBus.wave_progress_changed.emit(state.wave_kills, StatCalc.stage_wave_quota(state.stage))
	EventBus.mode_changed.emit(mode)
	EventBus.exp_changed.emit(state.level, state.exp, StatCalc.level_exp_req(state.level))
	EventBus.stats_changed.emit()
	_emit_tick_ui()


func _emit_tick_ui() -> void:
	EventBus.vitals_changed.emit(state.hero_hp, StatCalc.max_hp(state), state.hero_mp, StatCalc.max_mp(state))
	if is_boss_like_mode() and boss_ctrl.active_boss != null:
		EventBus.boss_timer_changed.emit(boss_ctrl.time_remaining, boss_ctrl.time_limit)
		EventBus.boss_hp_changed.emit(boss_ctrl.active_boss.hp, boss_ctrl.active_boss.max_hp, boss_ctrl.boss_name)
	var by_slot: Dictionary = {}
	for sk in _skill_runtime:
		by_slot[int(sk["slot"])] = sk
	for slot_idx in range(GameState.MAX_SKILL_SLOTS):
		if not by_slot.has(slot_idx):
			EventBus.skill_state_changed.emit(slot_idx, 0.0, 0.0, false, false)
			continue
		var sk: Dictionary = by_slot[slot_idx]
		if bool(sk["is_passive"]):
			EventBus.skill_state_changed.emit(slot_idx, -1.0, 0.0, false, true)
			continue
		if _is_sealed(sk):
			EventBus.skill_state_changed.emit(slot_idx, SKILL_SEALED, 0.0, false, false)
			continue
		var is_strike: bool = bool(sk["is_strike"])
		var progress: float = float(sk["strikes"]) if is_strike else float(sk["cd_remaining"])
		var max_val: float = float(sk["req_strikes"]) if is_strike else float(sk["cooldown"])
		var ready: bool = (progress >= max_val) if is_strike else (progress <= 0.0)
		EventBus.skill_state_changed.emit(slot_idx, progress, max_val, is_strike, ready)
