class_name StatCalc
extends RefCounted
## Pure balance & scaling formulas implementing `docs/BALANCE_DESIGN.md`.
## Uses multiplicative damage buckets and BigNumber for overflow safety.

const BASE_ATK: float = 15.0
const BASE_HP: float = 250.0
const BASE_MP: float = 100.0
const BASE_MP_REGEN: float = 6.0
const BASE_HP_REGEN: float = 5.0
const BASE_CRIT_RATE: float = 0.05
const BASE_CRIT_MULT: float = 1.5
const BASE_ATTACK_SPEED: float = 1.4
const MAX_ATTACK_SPEED: float = 4.0


static func base_atk(state: GameState) -> BigNumber:
	var lv: int = state.get_enhance_level("atk")
	var level_bonus: float = float(state.level - 1) * 5.0
	return BigNumber.from_float(BASE_ATK + level_bonus + float(lv) * 10.0)


static func max_hp(state: GameState) -> float:
	var lv: int = state.get_enhance_level("hp")
	return BASE_HP + float(state.level - 1) * 30.0 + float(lv) * 80.0


static func max_mp(_state: GameState) -> float:
	return BASE_MP


static func hp_regen(state: GameState) -> float:
	var lv: int = state.get_enhance_level("regen")
	return BASE_HP_REGEN + float(lv) * 6.0


static func mp_regen(_state: GameState) -> float:
	return BASE_MP_REGEN


static func crit_rate(state: GameState) -> float:
	var lv: int = state.get_enhance_level("crit_rate")
	return clampf(BASE_CRIT_RATE + float(lv) * 0.001, 0.0, 1.0)


static func crit_mult(state: GameState) -> float:
	var lv: int = state.get_enhance_level("crit_dmg")
	return BASE_CRIT_MULT + float(lv) * 0.02


static func execute_rate(_state: GameState) -> float:
	# Unlocked after Stage 20 in Phase 3.
	return 0.0


static func execute_mult(_state: GameState) -> float:
	return 1.0


static func attack_speed(_state: GameState) -> float:
	return clampf(BASE_ATTACK_SPEED, 0.5, MAX_ATTACK_SPEED)


static func equip_atk_multiplier(state: GameState) -> float:
	var equipped_bonus: float = 0.0
	var owned_bonus: float = 0.0
	for w in GameData.get_weapons():
		var wid: String = str(w.get("id", ""))
		if wid == state.equipped_weapon_id:
			equipped_bonus = float(w.get("equipped_atk_bonus", 0.0))
		if int(state.owned_weapons.get(wid, 0)) > 0:
			owned_bonus += float(w.get("owned_atk_bonus", 0.0))
	return 1.0 + equipped_bonus + owned_bonus


static func compute_damage(
	base_atk_val: BigNumber,
	equip_mult: float,
	skill_total_mult: float,
	promo_mult: float,
	crit_multiplier: float,
	execute_multiplier: float,
	skill_coeff: float
) -> BigNumber:
	var combined: float = equip_mult * skill_total_mult * promo_mult * crit_multiplier * execute_multiplier * skill_coeff
	return base_atk_val.mul_float(combined)


static func roll_hit_damage(state: GameState, skill_coeff: float, rng: RandomNumberGenerator = null) -> Dictionary:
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
		1.0,
		1.0,
		c_mult,
		e_mult,
		skill_coeff
	)
	return {
		"damage": dmg,
		"is_crit": is_crit,
		"is_execute": is_exec,
	}


static func estimated_dps(state: GameState) -> BigNumber:
	var avg_crit: float = 1.0 + crit_rate(state) * (crit_mult(state) - 1.0)
	var per_hit: BigNumber = compute_damage(
		base_atk(state),
		equip_atk_multiplier(state),
		1.0,
		1.0,
		avg_crit,
		1.0,
		1.0
	)
	return per_hit.mul_float(attack_speed(state))


static func enhance_cost(stat_key: String, current_lv: int) -> BigNumber:
	var lv: int = maxi(0, current_lv)
	match stat_key:
		"atk":
			var step_mult: float = 1.0 + floor(float(lv) / 5000.0) * 0.25
			return BigNumber.from_float(10.0).mul(BigNumber.pow_base(1.065, float(lv))).mul_float(step_mult).floor_val()
		"hp":
			return BigNumber.from_float(10.0).mul(BigNumber.pow_base(1.058, float(lv))).floor_val()
		"regen":
			return BigNumber.from_float(15.0).mul(BigNumber.pow_base(1.07, float(lv))).floor_val()
		"crit_rate":
			return BigNumber.from_float(50.0).mul(BigNumber.pow_base(1.035, float(lv))).floor_val()
		"crit_dmg":
			return BigNumber.from_float(40.0).mul(BigNumber.pow_base(1.055, float(lv))).floor_val()
		_:
			return BigNumber.from_float(10.0)


static func stage_wave_quota(stage: int) -> int:
	var s: int = maxi(1, stage)
	return clampi(5 + int(floor(float(s - 1) / 15.0)), 5, 14)


static func mob_hp(stage: int, hp_mult: float = 1.0) -> BigNumber:
	var s: int = maxi(1, stage)
	return BigNumber.from_float(42.0).mul(BigNumber.pow_base(1.24, float(s - 1))).mul_float(hp_mult).floor_val()


static func mob_atk(stage: int, atk_mult: float = 1.0) -> float:
	var s: int = maxi(1, stage)
	return (9.0 + float(s - 1) * 4.5) * pow(1.06, float(s - 1)) * atk_mult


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
