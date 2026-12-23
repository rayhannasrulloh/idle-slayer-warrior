class_name StatCalc
extends RefCounted
## Pure balance & scaling formulas implementing `docs/BALANCE_DESIGN.md`.
## Uses multiplicative damage buckets and BigNumber for overflow safety.

const BASE_ATK: float = 500.0
const BASE_HP: float = 250.0
const BASE_MP: float = 100.0
const BASE_MP_REGEN: float = 6.0
const BASE_HP_REGEN: float = 5.0
const BASE_CRIT_RATE: float = 0.05
const BASE_CRIT_MULT: float = 1.5
const BASE_ATTACK_SPEED: float = 1.4
const MAX_ATTACK_SPEED: float = 4.0

## Pacing levers (v0.3.0), tuned with `tests/balance_sim.gd` +
## `scripts/balance_check.py` against the promotion pacing targets.
## Each ATK enhance level adds +10 flat ATK and multiplies base ATK by
## ATK_ENHANCE_GROWTH; each HP level adds +80 and multiplies by
## HP_ENHANCE_GROWTH. Compounding is what lets gold keep pace with the
## exponential mob curve; ATK_COST_BASE sets how long each wall takes.
## Mob HP base keeps the v0.2 ratio to BASE_ATK (42:15), so Stage 1 feels
## the same. Gold/EXP formulas are mirrored server-side and stay untouched.
const ATK_ENHANCE_GROWTH: float = 1.055
const HP_ENHANCE_GROWTH: float = 1.01
const ATK_COST_BASE: float = 25000.0
const MOB_HP_BASE: float = 1400.0
const MOB_HP_GROWTH: float = 1.307
const MOB_ATK_GROWTH: float = 1.035

## Elemental affinities (v0.3.0). Only skill hits carry an element; basic
## attacks are neutral. Each element counters exactly one other element:
## Ember melts Frost, Frost grounds Storm, Storm scatters Gale, Gale smothers Ember.
const ELEMENTS: PackedStringArray = ["Ember", "Frost", "Storm", "Gale"]
const ELEMENT_BEATS := { "Ember": "Frost", "Frost": "Storm", "Storm": "Gale", "Gale": "Ember" }
const ELEMENT_COUNTER_MULT: float = 1.5
const ELEMENT_SAME_MULT: float = 0.75
const HEAL_RATIO_CAP: float = 0.60


static func base_atk(state: GameState) -> BigNumber:
	var lv: int = state.get_enhance_level("atk")
	var str_pts: int = state.get_growth_alloc("str")
	var level_bonus: float = float(state.level - 1) * 5.0
	var flat: float = BASE_ATK + level_bonus + float(str_pts) * 5.0 + float(lv) * 10.0
	return BigNumber.from_float(flat).mul(BigNumber.pow_base(ATK_ENHANCE_GROWTH, float(lv)))


static func max_hp(state: GameState) -> float:
	var lv: int = state.get_enhance_level("hp")
	var hp_pts: int = state.get_growth_alloc("hp")
	return (BASE_HP + float(state.level - 1) * 30.0 + float(hp_pts) * 30.0 + float(lv) * 80.0) * pow(HP_ENHANCE_GROWTH, float(lv)) * promotion_mult(state) * ascension_mult(state, "power")


static func max_mp(_state: GameState) -> float:
	return BASE_MP


static func hp_regen(state: GameState) -> float:
	var lv: int = state.get_enhance_level("regen")
	var vit_pts: int = state.get_growth_alloc("vit")
	return BASE_HP_REGEN + float(vit_pts) * 5.0 + float(lv) * 6.0


static func mp_regen(state: GameState) -> float:
	var bonus: float = 0.0
	for sid in state.get_unlocked_active_skills():
		var def: Dictionary = GameData.get_skill(sid)
		if def.has("mp_regen_bonus"):
			bonus += float(def["mp_regen_bonus"]) + float(maxi(1, state.get_skill_level(sid)) - 1) * 0.02
	return BASE_MP_REGEN * (1.0 + bonus)


## Fraction of Max HP restored by a healing skill, at most HEAL_RATIO_CAP.
static func skill_heal_ratio(state: GameState, skill_id: String) -> float:
	var def: Dictionary = GameData.get_skill(skill_id)
	return minf(HEAL_RATIO_CAP, float(def.get("heal_ratio", 0.0)) + float(maxi(1, state.get_skill_level(skill_id)) - 1) * 0.01)


## Value of the equipped weapon's trait if it has this effect, else 0.
static func weapon_trait(state: GameState, effect: String) -> float:
	var t: Dictionary = GameData.get_weapon_trait(state.equipped_weapon_id)
	return float(t.get("value", 0.0)) if str(t.get("effect", "")) == effect else 0.0


static func crit_rate(state: GameState) -> float:
	var lv: int = state.get_enhance_level("crit_rate")
	return clampf(BASE_CRIT_RATE + float(lv) * 0.001, 0.0, 1.0)


static func crit_mult(state: GameState) -> float:
	var lv: int = state.get_enhance_level("crit_dmg")
	var cri_pts: int = state.get_growth_alloc("cri")
	return BASE_CRIT_MULT + float(lv) * 0.02 + float(cri_pts) * 0.002


static func execute_rate(state: GameState) -> float:
	if state.max_stage_reached < 20:
		return 0.0
	var lv: int = state.get_enhance_level("execute_rate")
	return clampf(float(lv) * 0.001, 0.0, 0.5)


static func execute_mult(state: GameState) -> float:
	var lv: int = state.get_enhance_level("execute_dmg")
	return 2.0 + float(lv) * 0.05


static func gold_bonus_mult(state: GameState) -> float:
	return (1.0 + float(state.get_growth_alloc("luk")) * 0.005) * promotion_gold_bonus_mult(state) * ascension_mult(state, "gold")


static func exp_bonus_mult(state: GameState) -> float:
	return promotion_exp_bonus_mult(state) * ascension_mult(state, "exp")


static func shard_bonus_mult(state: GameState) -> float:
	return (1.0 + float(state.get_growth_alloc("luk")) * 0.005) * ascension_mult(state, "shards")


## AscensionMultiplier bucket: 1.0 until the player owns Ember nodes.
## "power" covers ATK and Max HP, like a promotion: ATK alone lets the hero climb
## into stages where mobs kill them.
static func ascension_mult(state: GameState, effect: String) -> float:
	return 1.0 + AscensionSystem.effect_total(state, effect)


static func promotion_mult(state: GameState) -> float:
	var p: Dictionary = GameData.get_promotion(state.promotion_rank)
	return maxf(1.0, float(p.get("stat_mult", 1.0)))


static func promotion_exp_bonus_mult(state: GameState) -> float:
	var p: Dictionary = GameData.get_promotion(state.promotion_rank)
	return 1.0 + maxf(0.0, float(p.get("exp_bonus", 0.0)))


static func promotion_gold_bonus_mult(state: GameState) -> float:
	var p: Dictionary = GameData.get_promotion(state.promotion_rank)
	return 1.0 + maxf(0.0, float(p.get("gold_bonus", 0.0)))


static func promo_trial_hp(rank_idx: int) -> BigNumber:
	var p: Dictionary = GameData.get_promotion(rank_idx)
	return boss_hp(int(p.get("rec_stage", 15)))


static func promo_trial_atk(rank_idx: int) -> float:
	var p: Dictionary = GameData.get_promotion(rank_idx)
	return boss_atk(int(p.get("rec_stage", 15)))


static func unlocked_skill_slots(state: GameState) -> int:
	var s: int = state.max_stage_reached
	var count: int = 3
	if s >= 2:
		count += 1
	if s >= 4:
		count += 1
	if s >= 7:
		count += 1
	return clampi(count, 3, GameState.MAX_SKILL_SLOTS)


static func slot_unlock_stage(slot_idx: int) -> int:
	match slot_idx:
		3: return 2
		4: return 4
		5: return 7
		_: return 1


static func attack_speed(state: GameState) -> float:
	var spd_bonus: float = weapon_trait(state, "atk_speed")
	for sid in state.get_unlocked_active_skills():
		var def: Dictionary = GameData.get_skill(sid)
		if str(def.get("trigger_type", "")) == "PASSIVE" and def.has("atk_spd_bonus"):
			var slv: int = maxi(1, state.get_skill_level(sid))
			spd_bonus += float(def.get("atk_spd_bonus", 0.0)) + float(slv - 1) * 0.02
	return clampf(BASE_ATTACK_SPEED * (1.0 + spd_bonus), 0.5, MAX_ATTACK_SPEED)


static func skill_total_atk_mult(state: GameState, active_buff_atk_bonus: float = 0.0) -> float:
	var bonus: float = active_buff_atk_bonus
	for sid in state.get_unlocked_active_skills():
		var def: Dictionary = GameData.get_skill(sid)
		if str(def.get("trigger_type", "")) == "PASSIVE" and def.has("total_atk_bonus"):
			var slv: int = maxi(1, state.get_skill_level(sid))
			bonus += float(def.get("total_atk_bonus", 0.0)) + float(slv - 1) * 0.05
	return 1.0 + bonus


static func skill_coeff_effective(state: GameState, skill_id: String) -> float:
	var def: Dictionary = GameData.get_skill(skill_id)
	var base_coeff: float = float(def.get("coeff", 0.0))
	var slv: int = maxi(1, state.get_skill_level(skill_id))
	return base_coeff * (1.0 + float(slv - 1) * 0.15)


## ElementMultiplier bucket: x1.5 when the attack counters the target's element,
## x0.75 against the same element, x1.0 otherwise (or when either side is neutral).
static func element_mult(attack_element: String, target_element: String) -> float:
	if attack_element.is_empty() or target_element.is_empty():
		return 1.0
	if str(ELEMENT_BEATS.get(attack_element, "")) == target_element:
		return ELEMENT_COUNTER_MULT
	if attack_element == target_element:
		return ELEMENT_SAME_MULT
	return 1.0


## The attack element that counters `target_element` ("" if unknown).
static func counter_element_for(target_element: String) -> String:
	for el in ELEMENT_BEATS.keys():
		if str(ELEMENT_BEATS[el]) == target_element:
			return str(el)
	return ""


static func weapon_equipped_bonus(state: GameState, wid: String) -> float:
	var w: Dictionary = GameData.get_weapon(wid)
	var base_val: float = float(w.get("equipped_atk_bonus", 0.0))
	var wlv: int = state.get_weapon_level(wid)
	return base_val * (1.0 + float(wlv) * 0.05)


static func weapon_owned_bonus(state: GameState, wid: String) -> float:
	var w: Dictionary = GameData.get_weapon(wid)
	var base_val: float = float(w.get("owned_atk_bonus", 0.0))
	var wlv: int = state.get_weapon_level(wid)
	return base_val * (1.0 + float(wlv) * 0.02)


static func equip_atk_multiplier(state: GameState) -> float:
	var equipped_bonus: float = weapon_equipped_bonus(state, state.equipped_weapon_id)
	var owned_bonus: float = 0.0
	for w in GameData.get_weapons():
		var wid: String = str(w.get("id", ""))
		if state.is_weapon_unlocked(wid):
			owned_bonus += weapon_owned_bonus(state, wid)
	return 1.0 + equipped_bonus + owned_bonus


static func compute_damage(
	base_atk_val: BigNumber,
	equip_mult: float,
	skill_total_mult: float,
	promo_mult: float,
	crit_multiplier: float,
	execute_multiplier: float,
	skill_coeff: float,
	asc_mult: float = 1.0
) -> BigNumber:
	var combined: float = equip_mult * skill_total_mult * promo_mult * crit_multiplier * execute_multiplier * skill_coeff * asc_mult
	return base_atk_val.mul_float(combined)


static func roll_hit_damage(
	state: GameState,
	skill_coeff: float,
	rng: RandomNumberGenerator = null,
	active_buff_atk_bonus: float = 0.0
) -> Dictionary:
	var r_crit: float = rng.randf() if rng != null else randf()
	var is_crit: bool = r_crit < crit_rate(state)
	var is_exec: bool = false
	var c_mult: float = crit_mult(state) if is_crit else 1.0
	var e_mult: float = 1.0
	var ex_rate: float = execute_rate(state)
	if ex_rate > 0.0:
		var r_exec: float = rng.randf() if rng != null else randf()
		if r_exec < ex_rate:
			is_exec = true
			e_mult = execute_mult(state)
	var dmg: BigNumber = compute_damage(
		base_atk(state),
		equip_atk_multiplier(state),
		skill_total_atk_mult(state, active_buff_atk_bonus),
		promotion_mult(state),
		c_mult,
		e_mult,
		skill_coeff,
		ascension_mult(state, "power")
	)
	return {
		"damage": dmg,
		"is_crit": is_crit,
		"is_execute": is_exec,
	}


static func estimated_dps(state: GameState, active_buff_atk_bonus: float = 0.0) -> BigNumber:
	var avg_crit: float = 1.0 + crit_rate(state) * (crit_mult(state) - 1.0)
	var avg_exec: float = 1.0 + execute_rate(state) * (execute_mult(state) - 1.0)
	var per_hit: BigNumber = compute_damage(
		base_atk(state),
		equip_atk_multiplier(state),
		skill_total_atk_mult(state, active_buff_atk_bonus),
		promotion_mult(state),
		avg_crit,
		avg_exec,
		1.0,
		ascension_mult(state, "power")
	)
	return per_hit.mul_float(attack_speed(state))


static func enhance_cost(stat_key: String, current_lv: int) -> BigNumber:
	var lv: int = maxi(0, current_lv)
	match stat_key:
		"atk":
			var step_mult: float = 1.0 + floor(float(lv) / 5000.0) * 0.25
			return BigNumber.from_float(ATK_COST_BASE).mul(BigNumber.pow_base(1.065, float(lv))).mul_float(step_mult).floor_val()
		"hp":
			var step_mult: float = 1.0 + floor(float(lv) / 5000.0) * 0.25
			return BigNumber.from_float(10.0).mul(BigNumber.pow_base(1.058, float(lv))).mul_float(step_mult).floor_val()
		"regen":
			return BigNumber.from_float(15.0).mul(BigNumber.pow_base(1.07, float(lv))).floor_val()
		"crit_rate":
			return BigNumber.from_float(50.0).mul(BigNumber.pow_base(1.035, float(lv))).floor_val()
		"crit_dmg":
			return BigNumber.from_float(40.0).mul(BigNumber.pow_base(1.055, float(lv))).floor_val()
		"execute_rate":
			return BigNumber.from_float(250.0).mul(BigNumber.pow_base(1.12, float(lv))).floor_val()
		"execute_dmg":
			return BigNumber.from_float(200.0).mul(BigNumber.pow_base(1.09, float(lv))).floor_val()
		_:
			return BigNumber.from_float(10.0)


static func weapon_enhance_cost(current_lv: int) -> BigNumber:
	var lv: int = maxi(0, current_lv)
	return BigNumber.from_float(2.0).mul(BigNumber.pow_base(1.06, float(lv))).floor_val()


static func stage_wave_quota(stage: int) -> int:
	var s: int = maxi(1, stage)
	return clampi(5 + int(floor(float(s - 1) / 15.0)), 5, 14)


## Includes the zone's toughness (`hp_mult` in stages.json), so stage bosses and
## promotion trials (both derived from mob_hp) inherit it too.
static func mob_hp(stage: int, hp_mult: float = 1.0) -> BigNumber:
	var s: int = maxi(1, stage)
	var zone_mult: float = GameData.get_zone_hp_mult(s)
	return BigNumber.from_float(MOB_HP_BASE).mul(BigNumber.pow_base(MOB_HP_GROWTH, float(s - 1))).mul_float(hp_mult * zone_mult).floor_val()


static func mob_atk(stage: int, atk_mult: float = 1.0) -> float:
	var s: int = maxi(1, stage)
	return (9.0 + float(s - 1) * 4.5) * pow(MOB_ATK_GROWTH, float(s - 1)) * atk_mult


static func mob_gold(stage: int, gold_mult: float = 1.0) -> BigNumber:
	var s: int = maxi(1, stage)
	var area_boost: float = 1.0 if s <= 50 else pow(1.25, floor(float(s - 50) / 20.0))
	return BigNumber.from_float(8.0).mul(BigNumber.pow_base(1.19, float(s - 1))).mul_float(gold_mult * area_boost).floor_val()


static func mob_exp(stage: int, exp_mult: float = 1.0) -> BigNumber:
	var s: int = maxi(1, stage)
	return BigNumber.from_float(14.0).mul(BigNumber.pow_base(1.16, float(s - 1))).mul_float(exp_mult).floor_val()


static func boss_hp(stage: int) -> BigNumber:
	var s: int = maxi(1, stage)
	var mult: float = 32.0 if (s % 10 == 0) else 20.0
	return mob_hp(s, 1.0).mul_float(mult).floor_val()


static func boss_atk(stage: int) -> float:
	return mob_atk(stage, 1.85)


static func boss_gold(stage: int) -> BigNumber:
	return mob_gold(stage, 12.0).floor_val()


static func boss_exp(stage: int) -> BigNumber:
	return mob_exp(stage, 10.0).floor_val()


static func level_exp_req(level: int) -> BigNumber:
	var lv: int = maxi(1, level)
	return BigNumber.from_float(45.0).mul(BigNumber.pow_base(1.22, float(lv - 1))).floor_val()
