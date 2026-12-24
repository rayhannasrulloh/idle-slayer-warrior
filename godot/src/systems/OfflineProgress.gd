class_name OfflineProgress
extends RefCounted
## Deterministic offline idle reward calculator (50% efficiency, capped at 12 hours plus Ember nodes).
## Mirrors `public.rpc_claim_offline_reward()` in `supabase/migrations/0009_ascension.sql`.
## 300s minimum: shorter gaps are indistinguishable from the 180s cloud sync cadence.

const MIN_OFFLINE_SEC: int = 300
const MAX_OFFLINE_SEC: int = 43200
const EFFICIENCY: float = 0.50
const SECONDS_PER_KILL: float = 4.0
const SECONDS_PER_SHARD: float = 1800.0


## 12 h, plus the Ember node that extends it.
static func max_offline_sec(state: GameState) -> int:
	return MAX_OFFLINE_SEC + int(AscensionSystem.effect_total(state, "offline_hours") * 3600.0)


static func calculate_reward(state: GameState, elapsed_sec: int) -> Dictionary:
	var clamped_sec: int = clampi(elapsed_sec, 0, max_offline_sec(state))
	if clamped_sec < MIN_OFFLINE_SEC:
		return {
			"eligible": false,
			"elapsed_sec": clamped_sec,
			"kills": 0,
			"gold": BigNumber.zero(),
			"exp": BigNumber.zero(),
			"shards": BigNumber.zero(),
		}

	var est_kills: int = int(floor(float(clamped_sec) / SECONDS_PER_KILL))
	var gold_mult: float = StatCalc.gold_bonus_mult(state) * EFFICIENCY * float(est_kills)
	var exp_mult: float = StatCalc.exp_bonus_mult(state) * EFFICIENCY * float(est_kills)
	var gold_gain: BigNumber = StatCalc.mob_gold(state.stage, gold_mult).floor_val()
	var exp_gain: BigNumber = StatCalc.mob_exp(state.stage, exp_mult).floor_val()
	var raw_shards: float = floor(float(clamped_sec) / SECONDS_PER_SHARD)
	var shard_gain: BigNumber = BigNumber.from_float(raw_shards).mul_float(StatCalc.shard_bonus_mult(state)).floor_val()

	return {
		"eligible": true,
		"elapsed_sec": clamped_sec,
		"kills": est_kills,
		"gold": gold_gain,
		"exp": exp_gain,
		"shards": shard_gain,
	}


static func apply_reward(state: GameState, reward: Dictionary, now_unix: int = -1) -> int:
	if not bool(reward.get("eligible", false)):
		return 0
	state.add_gold(reward["gold"] as BigNumber)
	state.add_shards(reward["shards"] as BigNumber)
	var lv_up: int = state.add_exp(reward["exp"] as BigNumber)
	if lv_up > 0:
		state.hero_hp = StatCalc.max_hp(state)
	state.last_offline_claim_unix = now_unix if now_unix >= 0 else int(Time.get_unix_time_from_system())
	return lv_up


static func format_duration(seconds: int) -> String:
	var s: int = maxi(0, seconds)
	var hrs: int = int(s / 3600)
	var mins: int = int((s % 3600) / 60)
	if hrs > 0:
		return Loc.t("%dh %dm") % [hrs, mins]
	return "%dm" % maxi(1, mins)
