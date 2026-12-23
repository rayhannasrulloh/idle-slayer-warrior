extends SceneTree
## Headless balance simulator (roadmap v0.3.0, M1).
##
## Plays a scripted "regular player" through the real game code: the real
## CombatLoop runs farming, stage bosses and promotion trials; the real
## StatCalc / GameState / SummonSystem / EquipSystem / QuestSystem /
## OfflineProgress handle every reward and purchase. Only the time spent
## stuck behind a boss is compressed: the loop farms a short real sample and
## the measured per-second rewards are extrapolated (fast-forward).
##
## Run:
##   godot --headless --path godot -s res://tests/balance_sim.gd
##   godot --headless --path godot -s res://tests/balance_sim.gd -- --check
## `--check` exits with code 1 if a promotion lands outside the pacing
## tolerance (CI gate). `--days=N` and `--seed=N` override the defaults.
## `--ascend=S` plays the Ascension profile (first Ascension at Stage S) and
## `--stop-at-mythril` ends the run once the last promotion target is measured.
##
## Player profile (calendar time counted from install at 08:00, day 1):
##   day 1: a 4 h onboarding session 08:00-12:00, then 17:00 and 21:00
##   day 2+: four 30 min check-ins at 08:00, 12:30, 17:00 and 21:00
##   (about 2 h of play a day); every session first claims the offline
##   reward, which the game caps at 8 h.
## In-session policy: auto-boss off; challenge the boss once the wave is
## full and the hero got stronger since the last failure (or 5 min passed);
## spend gold greedily (DPS per gold, or boss survivability per gold when
## the boss would out-damage the hero); 10x summons alternating weapon/skill;
## batch-combine; equip the best weapon and skills; enhance the equipped
## weapon with shards; claim every quest.

const DT: float = 0.05
const SAMPLE_SEC: float = 10.0
const FF_SEC: float = 240.0
const FF_LONG_SEC: float = 900.0
const LONG_STUCK_SEC: float = 1800.0
const RETRY_AFTER_SEC: float = 600.0
const INSTALL_HOUR: float = 8.0
## Unix time of calendar second 0: 2026-01-01 08:00 WIB, so daily missions and
## the login streak roll over at the simulated 00:00 WIB.
const SIM_EPOCH_UNIX: int = 1767229200
const RIFT_RETRY_GAIN: float = 1.5
const RETRY_POWER_GAIN: float = 1.10
const DEFAULT_DAYS: int = 35
## Ascension profile (`--ascend=S`): the first Ascension at Stage S, each later
## one ASCEND_STEP stages past the previous. 0 = never ascend.
const ASCEND_STEP: int = 10
## How the scripted player values Ember effects, as DPS-equivalent weight per
## unit of ln(multiplier). Gold turns into power at about the 0.85th power.
const EMBER_WEIGHTS := { "power": 1.0, "boss_dmg": 0.9, "gold": 0.85, "exp": 0.15, "shards": 0.1 }
const DEFAULT_SEED: int = 20261221
const BOSS_ATTACK_INTERVAL: float = 1.75
const MAX_STAGE_REPORT: int = 200
const DAY1_SESSIONS: Array = [[8.0, 12.0], [17.0, 17.5], [21.0, 21.5]]
const DAILY_SESSIONS: Array = [[8.0, 8.5], [12.5, 13.0], [17.0, 17.5], [21.0, 21.5]]

## Pacing targets (calendar hours since install) from docs/ROADMAP_v0.3.0.md §5.
## Mythril's 3-4 weeks is centred on 24.5 days. Copper is the onboarding
## promotion: the starter diamonds and quests carry every run to Stage 15 in
## about 4 minutes, so its target was revised from 30 min (M1 findings).
const PACING_TARGETS: Array = [
	{ "rank": 1, "name": "Copper",  "hours": 4.0 / 60.0 },
	{ "rank": 2, "name": "Iron",    "hours": 3.0 },
	{ "rank": 3, "name": "Bronze",  "hours": 24.0 },
	{ "rank": 4, "name": "Silver",  "hours": 96.0 },
	{ "rank": 5, "name": "Gold",    "hours": 240.0 },
	{ "rank": 6, "name": "Mythril", "hours": 588.0 },
]
const TOLERANCE: float = 0.25
## Targets of the Ascension profile (docs/ROADMAP_v0.4.0.md §6.2): the promotions
## above, except that prestige brings Mythril forward to about 18 days.
const ASCEND_MYTHRIL_HOURS: float = 432.0
const FIRST_ASCENSION_HOURS: float = 96.0
## Calendar time to reach the old best stage again / time the first run took.
const REGAIN_RATIO: float = 0.25

## Always equipped once owned; the other slots go to the best damage set.
const SKILL_CORE: Array[String] = ["iron_resolve", "gale_tempo", "last_stand"]
const OFFENSE_KEYS: Array[String] = ["atk", "crit_rate", "crit_dmg", "execute_rate", "execute_dmg"]
const DEFENSE_KEYS: Array[String] = ["hp", "regen"]

var st: GameState
var loop: Node2D
var rng := RandomNumberGenerator.new()
var mode_farming: String
var mode_boss: String
var mode_promo: String

var cal_sec: float = 0.0       # calendar time since install
var active_sec: float = 0.0    # time spent in sessions
var stage_first_cal: Dictionary = {}     # stage -> calendar sec
var stage_first_active: Dictionary = {}  # stage -> active sec
var boss_attempts: Dictionary = {}       # stage -> int
var boss_wins: Dictionary = {}
var boss_deaths: Dictionary = {}         # failed by hero death
var promo_cal: Dictionary = {}           # rank -> calendar sec
var promo_attempts: Dictionary = {}
var farm_deaths: Dictionary = {}         # stage -> hero deaths while farming
var last_fail_time: float = -1e9
var last_fail_power: float = 0.0
var last_promo_fail_time: float = -1e9
var last_promo_fail_power: float = 0.0
var pull_toggle: int = 0
var rift_log: Array = []                 # {cal, week, layers, stage}
var rift_power: float = 0.0
var skills_for_element: String = ""      # zone the current loadout was picked for
var pacing_targets: Array = PACING_TARGETS.duplicate(true)
var fight_kind: String = ""             # "boss" / "promo" while a fight is open
var fight_stage: int = 0
var fight_rank: int = 0
var stage_since_active: float = 0.0
var ff_sec_total: float = 0.0
var check_mode: bool = false
var ascend_at: int = 0
var ascend_step: int = ASCEND_STEP
var last_ascend_stage: int = 0
var ascension_log: Array = []            # {cal, active, stage, embers, regain_cal, regain_active}
var day_stage: Array = []                # max stage at the end of each day
var stop_at_mythril: bool = false
var trace_mode: bool = false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Loc.apply(Loc.ENGLISH)  # _on_toast reads the English text on any machine
	var t0: int = Time.get_ticks_msec()
	var days: int = DEFAULT_DAYS
	var sim_seed: int = DEFAULT_SEED
	for a in OS.get_cmdline_user_args():
		if a == "--check":
			check_mode = true
		elif a == "--trace":
			trace_mode = true
		elif a.begins_with("--days="):
			days = int(a.substr(7))
		elif a.begins_with("--ascend="):
			ascend_at = int(a.substr(9))
		elif a.begins_with("--ascend-step="):
			ascend_step = int(a.substr(14))
		elif a == "--stop-at-mythril":
			stop_at_mythril = true
		elif a.begins_with("--seed="):
			sim_seed = int(a.substr(7))
	rng.seed = sim_seed
	if ascend_at > 0:
		(pacing_targets.back() as Dictionary)["hours"] = ASCEND_MYTHRIL_HOURS

	var bus: Node = root.get_node("EventBus")
	bus.connect("toast_message", _on_toast)
	bus.connect("rift_finished", _on_rift_finished)

	st = GameState.create_default()
	st.reset()
	st.auto_boss = false
	var loop_script: GDScript = load("res://src/combat/CombatLoop.gd") as GDScript
	var consts: Dictionary = loop_script.get_script_constant_map()
	mode_farming = str(consts["MODE_FARMING"])
	mode_boss = str(consts["MODE_BOSS"])
	mode_promo = str(consts["MODE_PROMO_TRIAL"])
	loop = loop_script.new()
	root.add_child(loop)
	await process_frame
	loop.call("initialize", st, false)
	(loop.get("rng") as RandomNumberGenerator).seed = sim_seed + 1
	stage_first_cal[1] = 0.0
	stage_first_active[1] = 0.0

	for day in range(days):
		var sessions: Array = DAY1_SESSIONS if day == 0 else DAILY_SESSIONS
		for s in sessions:
			var start_cal: float = float(day) * 86400.0 + (float(s[0]) - INSTALL_HOUR) * 3600.0
			_offline_claim(start_cal - cal_sec)
			cal_sec = start_cal
			_play_session((float(s[1]) - float(s[0])) * 3600.0)
		day_stage.append(st.max_stage_reached)
		if st.promotion_rank >= PACING_TARGETS.size() and (stop_at_mythril or st.max_stage_reached >= MAX_STAGE_REPORT):
			break

	var elapsed_ms: int = Time.get_ticks_msec() - t0
	var ok: bool = _report(days, sim_seed, elapsed_ms)
	quit(1 if (check_mode and not ok) else 0)


# --- Session & offline ---------------------------------------------------------

func _offline_claim(gap_sec: float) -> void:
	if gap_sec <= 0.0:
		return
	var reward: Dictionary = OfflineProgress.calculate_reward(st, int(gap_sec))
	var lv: int = OfflineProgress.apply_reward(st, reward, int(cal_sec + gap_sec))
	if lv > 0:
		_allocate_growth()


func _play_session(duration: float) -> void:
	var end_active: float = active_sec + duration
	st.hero_hp = StatCalc.max_hp(st)
	loop.call("_enter_farming", true)
	while active_sec < end_active:
		_policy()
		if _is_stuck():
			var chunk: float = FF_LONG_SEC if active_sec - stage_since_active > LONG_STUCK_SEC else FF_SEC
			_fast_forward(minf(chunk, end_active - active_sec))
		else:
			_run_real(minf(5.0, end_active - active_sec))


func _run_real(seconds: float) -> void:
	var steps: int = int(ceil(seconds / DT))
	for _i in range(steps):
		var prev_stage: int = st.stage
		var prev_level: int = st.level
		var boss_ctrl: Object = loop.get("boss_ctrl")
		var time_left: float = float(boss_ctrl.get("time_remaining"))
		loop.call("step", DT)
		_advance_clock(DT)
		if st.level != prev_level:
			_allocate_growth()
		# Victory bumps stage/rank at once; the mode only returns to farming after
		# the transition, so a fight still open when farming resumes was lost.
		if fight_kind == "boss" and st.stage > fight_stage:
			_on_boss_end(fight_stage, true, false)
		elif fight_kind == "promo" and st.promotion_rank >= fight_rank:
			_on_promo_end(true)
		elif not fight_kind.is_empty() and str(loop.get("mode")) == mode_farming:
			if fight_kind == "boss":
				_on_boss_end(fight_stage, false, time_left > DT * 1.5)
			elif fight_kind == "rift":
				fight_kind = ""
			else:
				_on_promo_end(false)
		if st.stage > prev_stage:
			stage_since_active = active_sec
			_note_regain()
			if not stage_first_cal.has(st.stage):
				stage_first_cal[st.stage] = cal_sec
				stage_first_active[st.stage] = active_sec
				if trace_mode:
					_trace_stage()


func _advance_clock(seconds: float) -> void:
	cal_sec += seconds
	active_sec += seconds


## Measure real farming rewards for SAMPLE_SEC, then grant them for the rest of
## the chunk without stepping the loop. Only used while the next boss and trial
## are gated, so the loop would just keep farming the same stage anyway.
func _fast_forward(chunk: float) -> void:
	var g0: BigNumber = st.gold
	var e_lv0: int = st.level
	var e0: BigNumber = st.exp
	var sh0: BigNumber = st.shards
	var k0: int = st.total_kills
	var b0: Dictionary = st.bestiary.duplicate()
	var dk0: int = DailySystem.get_progress(st, "kills")
	var ds0: int = DailySystem.get_progress(st, "skills")
	var sample: float = minf(SAMPLE_SEC, chunk)
	_run_real(sample)
	if str(loop.get("mode")) != mode_farming or st.level != e_lv0:
		return
	var rest: float = chunk - sample
	if rest <= 0.0:
		return
	var factor: float = rest / sample
	st.add_gold(st.gold.sub_clamped(g0).mul_float(factor).floor_val())
	st.add_shards(st.shards.sub_clamped(sh0).mul_float(factor).floor_val())
	st.total_kills += int(float(st.total_kills - k0) * factor)
	for id in st.bestiary.keys():
		BestiarySystem.record_kill(st, str(id), int(float(int(st.bestiary[id]) - int(b0.get(id, 0))) * factor))
	DailySystem.record(st, "kills", int(float(DailySystem.get_progress(st, "kills") - dk0) * factor))
	DailySystem.record(st, "skills", int(float(DailySystem.get_progress(st, "skills") - ds0) * factor))
	if st.add_exp(st.exp.sub_clamped(e0).mul_float(factor).floor_val()) > 0:
		_allocate_growth()
	_advance_clock(rest)
	ff_sec_total += rest


# --- Boss / trial bookkeeping ------------------------------------------------------

func _power() -> float:
	return StatCalc.estimated_dps(st).to_float() * _ehp30()


func _on_boss_end(stage: int, won: bool, died: bool) -> void:
	fight_kind = ""
	boss_attempts[stage] = int(boss_attempts.get(stage, 0)) + 1
	if won:
		boss_wins[stage] = int(boss_wins.get(stage, 0)) + 1
		last_fail_time = -1e9
	else:
		if died:
			boss_deaths[stage] = int(boss_deaths.get(stage, 0)) + 1
		last_fail_time = active_sec
		last_fail_power = _power()


func _on_promo_end(won: bool) -> void:
	fight_kind = ""
	var rank: int = fight_rank
	promo_attempts[rank] = int(promo_attempts.get(rank, 0)) + 1
	if won:
		promo_cal[st.promotion_rank] = cal_sec
		last_promo_fail_time = -1e9
	else:
		last_promo_fail_time = active_sec
		last_promo_fail_power = _power()


func _on_toast(msg: String) -> void:
	if msg.begins_with("Recovered!"):
		farm_deaths[st.stage] = int(farm_deaths.get(st.stage, 0)) + 1


func _boss_allowed() -> bool:
	if active_sec - last_fail_time >= RETRY_AFTER_SEC:
		return true
	return _power() >= last_fail_power * RETRY_POWER_GAIN


func _promo_allowed() -> bool:
	if not st.has_next_promotion():
		return false
	var nxt: Dictionary = st.get_next_promotion_def()
	if st.max_stage_reached < int(nxt.get("rec_stage", 15)):
		return false
	if active_sec - last_promo_fail_time >= RETRY_AFTER_SEC:
		return true
	return _power() >= last_promo_fail_power * RETRY_POWER_GAIN


func _is_stuck() -> bool:
	if str(loop.get("mode")) != mode_farming or float(loop.get("_transition_timer")) > 0.0:
		return false
	if not bool(loop.call("is_wave_cleared")):
		return false
	return not _boss_allowed() and not _promo_allowed()


# --- Player policy -----------------------------------------------------------------

func _policy() -> void:
	_claim_quests()
	_spend_diamonds()
	if skills_for_element != GameData.get_zone_element(st.stage) and str(loop.get("mode")) == mode_farming:
		_equip_skills()
		loop.call("refresh_skills")
	_spend_shards()
	_spend_gold()
	if str(loop.get("mode")) != mode_farming or float(loop.get("_transition_timer")) > 0.0:
		return
	if _promo_allowed():
		if bool(loop.call("start_promotion_trial")):
			fight_kind = "promo"
			fight_rank = st.promotion_rank + 1
	elif _wants_rift():
		_start_rift()
	elif _wants_ascend():
		_ascend()
	elif bool(loop.call("is_wave_cleared")) and _boss_allowed():
		if bool(loop.call("start_boss_fight")):
			fight_kind = "boss"
			fight_stage = st.stage


## Tries the Rift once a week, and again whenever the hero got clearly stronger
## while reward tiers are still open.
func _wants_rift() -> bool:
	if not RiftSystem.is_unlocked(st):
		return false
	if RiftSystem.ensure_week(st, SIM_EPOCH_UNIX + int(cal_sec), true):
		rift_power = 0.0
	if st.rift_tiers >= (GameData.get_rift().get("tiers", []) as Array).size():
		return false
	return _power() >= rift_power * RIFT_RETRY_GAIN


func _start_rift() -> void:
	rift_power = _power()
	var rule: Dictionary = RiftSystem.rule_for(st.rift_week)
	_equip_skills(str(GameData.get_enemy(str(rule["boss"])).get("element", "")), str(rule.get("only_element", "")))
	loop.call("refresh_skills")
	skills_for_element = ""  # back to the zone loadout afterwards
	if bool(loop.call("start_rift", SIM_EPOCH_UNIX + int(cal_sec))):
		fight_kind = "rift"


func _on_rift_finished(week: int, layers: int) -> void:
	RiftSystem.record_result(st, week, layers)
	RiftSystem.claim_local(st)
	rift_log.append({ "cal": cal_sec, "week": week, "layers": layers, "stage": st.max_stage_reached })


func _wants_ascend() -> bool:
	if ascend_at <= 0 or not AscensionSystem.can_ascend(st):
		return false
	return st.stage >= (ascend_at if last_ascend_stage == 0 else last_ascend_stage + ascend_step)


func _ascend() -> void:
	last_ascend_stage = st.stage
	var res: Dictionary = AscensionSystem.ascend(st)
	ascension_log.append({ "cal": cal_sec, "active": active_sec, "stage": last_ascend_stage, "embers": int(res["embers_gained"]) })
	_spend_embers()
	# A start-stage node bought just now applies to this run too.
	st.stage = maxi(st.stage, AscensionSystem.start_stage(st))
	st.hero_hp = StatCalc.max_hp(st)
	last_fail_time = -1e9
	stage_since_active = active_sec
	loop.call("_enter_farming", true)
	if trace_mode:
		print("ASCEND #%d at stage %d, %s, +%d embers, nodes %s" % [st.ascensions, last_ascend_stage, _fmt_time(cal_sec), int(res["embers_gained"]), str(st.ember_nodes)])


func _note_regain() -> void:
	if ascension_log.is_empty():
		return
	var last: Dictionary = ascension_log.back()
	if st.stage >= int(last["stage"]) and not last.has("regain_cal"):
		last["regain_cal"] = cal_sec - float(last["cal"])
		last["regain_active"] = active_sec - float(last["active"])


## Buys the best value per Ember. Long Stride saves about the time of 5 easy
## stages per level and Banked Coals adds offline income; both get flat scores.
func _spend_embers() -> void:
	while true:
		var best: String = ""
		var best_score: float = 0.0
		for n in GameData.get_ember_nodes():
			var def: Dictionary = n
			var id: String = str(def["id"])
			if not AscensionSystem.can_buy(st, id):
				continue
			var eff: String = str(def["effect"])
			var gain: float = 0.05
			if EMBER_WEIGHTS.has(eff):
				var cur: float = StatCalc.ascension_mult(st, eff)
				gain = log((cur + float(def["per_level"])) / cur) * float(EMBER_WEIGHTS[eff])
			var score: float = gain / float(AscensionSystem.node_cost(st, id))
			if score > best_score:
				best_score = score
				best = id
		if best.is_empty() or not AscensionSystem.buy_node(st, best):
			return


func _claim_quests() -> void:
	for q in GameData.get_quests():
		var qd: Dictionary = q
		if QuestSystem.is_claimable(st, qd):
			QuestSystem.claim_quest(st, str(qd.get("id", "")))
	BestiarySystem.claim_all(st)
	# A regular player also collects the login streak and finished dailies.
	var now: int = SIM_EPOCH_UNIX + int(cal_sec)
	DailySystem.ensure_day(st, now)
	DailySystem.claim_login(st, now)
	for m in GameData.get_daily_missions():
		DailySystem.claim_mission(st, str((m as Dictionary).get("id", "")))


func _spend_diamonds() -> void:
	var changed: bool = false
	while true:
		var want_skill: bool = (pull_toggle % 2) == 1
		var res: Dictionary
		if want_skill and st.diamonds.gte(SummonSystem.get_skill_cost(10)):
			res = SummonSystem.summon_skills(st, 10, rng)
		elif not want_skill and st.diamonds.gte(SummonSystem.get_weapon_cost(10)):
			res = SummonSystem.summon_weapons(st, 10, rng)
		else:
			break
		if not bool(res.get("ok", false)):
			break
		pull_toggle += 1
		changed = true
	if not changed:
		return
	EquipSystem.batch_combine(st)
	var best: String = st.equipped_weapon_id
	for w in GameData.get_weapons():
		var wid: String = str((w as Dictionary).get("id", ""))
		if st.is_weapon_unlocked(wid) and GameData.get_weapon_index(wid) > GameData.get_weapon_index(best):
			best = wid
	if best != st.equipped_weapon_id:
		EquipSystem.equip_weapon(st, best)
	_equip_skills()
	loop.call("refresh_equipment")
	loop.call("refresh_skills")


## `element` is what the target is made of; `only` limits the picks (Rift oaths).
func _equip_skills(element: String = "", only: String = "") -> void:
	var el: String = element if not element.is_empty() else GameData.get_zone_element(st.stage)
	var slots: int = StatCalc.unlocked_skill_slots(st)
	var picks: Array[String] = []
	for sid in SKILL_CORE:
		if picks.size() < slots and st.is_skill_unlocked(sid):
			picks.append(sid)
	picks.append_array(_best_damage_set(slots - picks.size(), el, only))
	for i in range(slots):
		st.set_skill_in_slot(i, "")
	for i in range(picks.size()):
		st.set_skill_in_slot(i, picks[i])
	skills_for_element = el


## What a player who reads the skill cards would pick: the set with the most
## boss damage in this zone, counting the element table and the MP budget.
func _best_damage_set(size: int, el: String, only: String) -> Array[String]:
	var spd: float = StatCalc.attack_speed(st)
	var ids: Array[String] = []
	var dps := PackedFloat64Array()
	var mp_use := PackedFloat64Array()
	var mp_gain := PackedFloat64Array()
	var brand := PackedFloat64Array()
	for sk in GameData.get_skills():
		var def: Dictionary = sk
		var sid: String = str(def.get("id", ""))
		if not st.is_skill_unlocked(sid) or (float(def.get("coeff", 0.0)) <= 0.0 and not def.has("mp_regen_bonus")):
			continue
		if not only.is_empty() and str(def["element"]) != only and float(def.get("coeff", 0.0)) > 0.0:
			continue
		var cycle: float = float(def["cooldown"]) if float(def["cooldown"]) > 0.0 else maxf(0.1, float(def["req_strikes"]) / spd)
		ids.append(sid)
		dps.append(StatCalc.skill_coeff_effective(st, sid) * StatCalc.element_mult(str(def["element"]), el) / cycle)
		mp_use.append(float(def["mp_cost"]) / cycle)
		mp_gain.append((float(def["mp_regen_bonus"]) + float(st.get_skill_level(sid) - 1) * 0.02) if def.has("mp_regen_bonus") else 0.0)
		brand.append(float(def.get("brand_bonus", 0.0)) * float(def["duration"]) / cycle)
	var want: int = mini(size, ids.size())
	var best_mask: int = 0
	var best_dps: float = -1.0
	for mask in range(1, 1 << ids.size()):
		var n: int = 0
		var m: int = mask
		while m != 0:
			m &= m - 1
			n += 1
		if n != want:
			continue
		var sum_dps: float = 0.0
		var use: float = 0.8  # Last Stand
		var gain: float = 1.0
		var mark: float = 1.0
		for i in range(ids.size()):
			if mask & (1 << i):
				sum_dps += dps[i]
				use += mp_use[i]
				gain += mp_gain[i]
				mark += brand[i]
		var total: float = (spd + sum_dps * minf(1.0, StatCalc.BASE_MP_REGEN * gain / use)) * mark
		if total > best_dps:
			best_dps = total
			best_mask = mask
	var best: Array[String] = []
	for i in range(ids.size()):
		if best_mask & (1 << i):
			best.append(ids[i])
	return best


func _spend_shards() -> void:
	var guard: int = 0
	while EquipSystem.can_enhance(st, st.equipped_weapon_id) and guard < 500:
		if not EquipSystem.enhance_weapon(st, st.equipped_weapon_id):
			break
		guard += 1


## Boss damage the hero must absorb during the expected fight against the
## next gate (stage boss, or the promotion trial when one is due). Skills add
## roughly SKILL_DPS_FACTOR on top of basic-attack DPS, and a fight lasts at
## most the boss time limit.
const SKILL_DPS_FACTOR: float = 3.0

func _gate_atk_hp() -> Array:
	var atk: float = StatCalc.boss_atk(st.stage)
	var hp: float = StatCalc.boss_hp(st.stage).to_float()
	if st.has_next_promotion():
		var nxt: Dictionary = st.get_next_promotion_def()
		if st.max_stage_reached >= int(nxt.get("rec_stage", 15)):
			atk = maxf(atk, StatCalc.promo_trial_atk(st.promotion_rank + 1))
			hp = maxf(hp, StatCalc.promo_trial_hp(st.promotion_rank + 1).to_float())
	return [atk, hp]


func _fight_sec() -> float:
	var g: Array = _gate_atk_hp()
	var dps: float = maxf(1.0, StatCalc.estimated_dps(st).to_float() * SKILL_DPS_FACTOR)
	return clampf(float(g[1]) / dps, 3.0, GameData.get_boss_time_limit())


func _incoming_30s() -> float:
	return float(_gate_atk_hp()[0]) / BOSS_ATTACK_INTERVAL * _fight_sec()


func _ehp30() -> float:
	return StatCalc.max_hp(st) + StatCalc.hp_regen(st) * _fight_sec()


func _needs_defense() -> bool:
	return _ehp30() < _incoming_30s() * 1.15


func _gain_per_gold(key: String, defense: bool, before: float) -> float:
	if (key == "execute_rate" or key == "execute_dmg") and st.max_stage_reached < 20:
		return -1.0
	var lv: int = st.get_enhance_level(key)
	if key == "crit_rate" and lv >= GameState.CRIT_RATE_MAX_LEVEL:
		return -1.0
	if key == "execute_rate" and lv >= GameState.EXECUTE_RATE_MAX_LEVEL:
		return -1.0
	st.enhance_levels[key] = lv + 1
	var after: float = _ehp30() if defense else StatCalc.estimated_dps(st).to_float()
	st.enhance_levels[key] = lv
	var cost: float = maxf(1.0, StatCalc.enhance_cost(key, lv).to_float())
	return (after - before) / maxf(1e-9, before) / cost


## Ascension profile only: _needs_defense() looks at bosses, so after a reset the
## player kept dying to mobs while HP levels cost a millionth of their Gold. Buy
## HP while it is pocket change, until a full pack needs a minute to kill the hero.
## The profile without Ascension keeps its old policy, and with it its tuning.
const PACK_SIZE: float = 7.0
const MOB_ATTACK_INTERVAL: float = 1.4
const PACK_MOB_ATK: float = 0.48
const SAFE_FARM_SEC: float = 60.0

func _buy_cheap_hp() -> void:
	var pack_dps: float = StatCalc.mob_atk(st.stage, PACK_MOB_ATK) * PACK_SIZE / MOB_ATTACK_INTERVAL
	while StatCalc.max_hp(st) < pack_dps * SAFE_FARM_SEC:
		if StatCalc.enhance_cost("hp", st.get_enhance_level("hp")).gt(st.gold.mul_float(0.01)) or not st.try_buy_enhance("hp"):
			return


func _spend_gold() -> void:
	if ascend_at > 0:
		_buy_cheap_hp()
	for _i in range(400):
		var defense: bool = _needs_defense()
		var keys: Array[String] = DEFENSE_KEYS if defense else OFFENSE_KEYS
		var best_key: String = ""
		var best_score: float = 0.0
		var before: float = _ehp30() if defense else StatCalc.estimated_dps(st).to_float()
		for k in keys:
			var s: float = _gain_per_gold(k, defense, before)
			if s > best_score:
				best_score = s
				best_key = k
		if best_key.is_empty() or not st.try_buy_enhance(best_key):
			return


func _allocate_growth() -> void:
	while st.growth_points > 0:
		var key: String = "hp" if _needs_defense() else "str"
		if not st.allocate_growth(key):
			return


func _trace_stage() -> void:
	var dps: float = StatCalc.estimated_dps(st).to_float()
	var bhp: float = StatCalc.boss_hp(st.stage).to_float()
	print("T s=%d act=%s lv=%d rank=%d dps=%s boss_hp=%s ttk=%.1fs ehp30=%s in30=%s gold=%s dia=%s wpn=%s atkLv=%d hpLv=%d" % [
		st.stage, _fmt_time(active_sec), st.level, st.promotion_rank, _n(dps), _n(bhp), bhp / maxf(1.0, dps),
		_n(_ehp30()), _n(_incoming_30s()), st.gold.format(1), st.diamonds.format(0), st.equipped_weapon_id,
		st.get_enhance_level("atk"), st.get_enhance_level("hp")])


func _n(x: float) -> String:
	return BigNumber.from_float(x).format(2)


## Hero deaths: share of lost boss fights that ended in death (the rest timed
## out), and farming deaths per active hour.
func _survival_stats() -> Dictionary:
	var tries: int = 0
	var wins: int = 0
	var deaths: int = 0
	for k in boss_attempts.keys():
		tries += int(boss_attempts[k])
		wins += int(boss_wins.get(k, 0))
		deaths += int(boss_deaths.get(k, 0))
	var farm: int = 0
	for k in farm_deaths.keys():
		farm += int(farm_deaths[k])
	return {
		"boss_tries": tries,
		"boss_losses": tries - wins,
		"boss_death_losses": deaths,
		"death_share": float(deaths) / float(maxi(1, tries - wins)),
		"farm_deaths_per_hour": float(farm) / maxf(1.0, active_sec / 3600.0),
	}


# --- Report --------------------------------------------------------------------------

func _fmt_time(sec: float) -> String:
	var h: float = sec / 3600.0
	if h < 1.0:
		return "%dm" % int(round(sec / 60.0))
	if h < 48.0:
		return "%.1fh" % h
	return "%.1fd" % (h / 24.0)


func _report(days: int, sim_seed: int, elapsed_ms: int) -> bool:
	print("")
	print("=== IDLE SLAYER WARRIOR balance sim v%s (seed %d, %d days) ===" % [ProjectSettings.get_setting("application/config/version", "?"), sim_seed, days])
	print("final: stage %d (max %d), level %d, rank %d, active %s, calendar %s, fast-forwarded %s, cpu %.1fs" % [
		st.stage, st.max_stage_reached, st.level, st.promotion_rank,
		_fmt_time(active_sec), _fmt_time(cal_sec), _fmt_time(ff_sec_total), float(elapsed_ms) / 1000.0])
	print("enhance: %s | growth: %s | weapon: %s Lv.%d" % [str(st.enhance_levels), str(st.growth_alloc), st.equipped_weapon_id, st.get_weapon_level(st.equipped_weapon_id)])
	print("")
	print("stage | reached (cal) | active | boss win/try | died | farm deaths")
	for s in range(1, MAX_STAGE_REPORT + 1):
		var show: bool = s <= 10 or s % 5 == 0 or not stage_first_cal.has(s + 1)
		if not show:
			continue
		if not stage_first_cal.has(s):
			break
		print("%5d | %13s | %6s | %5d/%-5d | %4d | %d" % [
			s, _fmt_time(float(stage_first_cal[s])), _fmt_time(float(stage_first_active[s])),
			int(boss_wins.get(s, 0)), int(boss_attempts.get(s, 0)), int(boss_deaths.get(s, 0)), int(farm_deaths.get(s, 0))])
	print("")
	print("promotion | target | actual | tries | verdict (±%d%%)" % int(TOLERANCE * 100.0))
	var all_ok: bool = true
	for t in pacing_targets:
		var td: Dictionary = t
		var rank: int = int(td["rank"])
		var target_sec: float = float(td["hours"]) * 3600.0
		var verdict: String
		var actual: String = "-"
		if promo_cal.has(rank):
			var got: float = float(promo_cal[rank])
			actual = _fmt_time(got)
			var ratio: float = got / target_sec
			if ratio < 1.0 - TOLERANCE:
				verdict = "TOO FAST (x%.2f)" % ratio
			elif ratio > 1.0 + TOLERANCE:
				verdict = "TOO SLOW (x%.2f)" % ratio
			else:
				verdict = "OK (x%.2f)" % ratio
		else:
			verdict = "NOT REACHED"
		if not verdict.begins_with("OK"):
			all_ok = false
		print("%-9s | %6s | %6s | %5d | %s" % [str(td["name"]), _fmt_time(target_sec), actual, int(promo_attempts.get(rank, 0)), verdict])
	print("")
	print("PACING: %s" % ("PASS" if all_ok else "FAIL"))
	var promo_hours: Dictionary = {}
	for t in pacing_targets:
		var r: int = int((t as Dictionary)["rank"])
		promo_hours[str(r)] = (float(promo_cal[r]) / 3600.0) if promo_cal.has(r) else null
	var stage_hours: Dictionary = {}
	for sk in stage_first_cal.keys():
		if int(sk) % 5 == 0:
			stage_hours[str(sk)] = float(stage_first_cal[sk]) / 3600.0
	print("BALANCE_JSON " + JSON.stringify({
		"seed": sim_seed,
		"days": days,
		"max_stage": st.max_stage_reached,
		"cpu_sec": float(elapsed_ms) / 1000.0,
		"promo_hours": promo_hours,
		"stage_hours": stage_hours,
		"targets": pacing_targets,
		"ascension_targets": { "first_hours": FIRST_ASCENSION_HOURS, "regain_ratio": REGAIN_RATIO } if ascend_at > 0 else {},
		"tolerance": TOLERANCE,
		"survival": _survival_stats(),
		"ascensions": ascension_log,
		"day_stage": day_stage,
		"rifts": rift_log,
		"bestiary": st.bestiary,
		"ember_nodes": st.ember_nodes,
	}))
	return all_ok
