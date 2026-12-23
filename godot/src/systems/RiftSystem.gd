class_name RiftSystem
extends RefCounted
## Weekly Rift (`rift.json`): one layered boss with one special rule per week,
## reset Monday 00:00 WIB. The rule follows from the week number alone. In
## LOCAL_ONLY mode the device clock gives the week; in cloud mode
## `rpc_rift_result` decides on the server date and pays every tier once.

const WEEK_SEC: int = 604800
## 1970-01-01 was a Thursday; the first Monday came 4 days later.
const FIRST_MONDAY_SEC: int = 345600

## Server week minus device week, learned from the server's answers.
static var week_offset: int = 0


static func week_index(unix_time: int) -> int:
	var shifted: int = unix_time + GameData.get_daily_utc_offset_hours() * 3600 - FIRST_MONDAY_SEC
	return floori(float(shifted) / float(WEEK_SEC))


static func current_week(now: int) -> int:
	return week_index(now) + week_offset


static func seconds_left(now: int) -> int:
	var shifted: int = now + GameData.get_daily_utc_offset_hours() * 3600 - FIRST_MONDAY_SEC
	return WEEK_SEC - posmod(shifted, WEEK_SEC)


static func rule_for(week: int) -> Dictionary:
	var rules: Array = GameData.get_rift().get("rules", [])
	return {} if rules.is_empty() else rules[posmod(week, rules.size())]


static func is_unlocked(state: GameState) -> bool:
	return state.max_stage_reached >= unlock_stage()


static func unlock_stage() -> int:
	return int(GameData.get_rift().get("unlock_stage", 30))


static func max_layers() -> int:
	return int(GameData.get_rift().get("max_layers", 10))


## Starts a new week. Offline, a device clock that moved back does not reopen an
## older week; in cloud mode (`allow_back`) the server's week always wins.
static func ensure_week(state: GameState, now: int, allow_back: bool) -> bool:
	var week: int = current_week(now)
	if week == state.rift_week or (week < state.rift_week and not allow_back):
		return false
	state.rift_week = week
	state.rift_best = 0
	state.rift_tiers = 0
	return true


## HP of a layer (1 = first), scaled to the player's lifetime best stage. Every
## 10th stage has a tougher stage boss; the Rift ignores that spike.
static func layer_hp(state: GameState, layer: int) -> BigNumber:
	var d: Dictionary = GameData.get_rift()
	var mult: float = 20.0 * float(d.get("hp_base", 0.25)) * pow(float(d.get("hp_growth", 1.4)), float(layer - 1))
	return StatCalc.mob_hp(state.max_stage_reached).mul_float(mult).floor_val()


static func layer_atk(state: GameState, layer: int) -> float:
	return StatCalc.boss_atk(state.max_stage_reached) * pow(float(GameData.get_rift().get("atk_growth", 1.1)), float(layer - 1))


static func tiers_for(layers: int) -> int:
	var n: int = 0
	for t in GameData.get_rift().get("tiers", []):
		if layers >= int((t as Dictionary).get("layers", 0)):
			n += 1
	return n


## Keeps the best result of the week the attempt was started in.
static func record_result(state: GameState, week: int, layers: int) -> void:
	if week != state.rift_week:
		return
	state.rift_best = maxi(state.rift_best, clampi(layers, 0, max_layers()))
	state.rift_record = maxi(state.rift_record, state.rift_best)


static func unpaid_dia(state: GameState) -> int:
	var defs: Array = GameData.get_rift().get("tiers", [])
	var total: int = 0
	for i in range(state.rift_tiers, tiers_for(state.rift_best)):
		total += int((defs[i] as Dictionary).get("reward_dia", 0))
	return total


## LOCAL_ONLY payout. Cloud mode uses rpc_rift_result.
static func claim_local(state: GameState) -> int:
	var total: int = unpaid_dia(state)
	if total > 0:
		state.rift_tiers = tiers_for(state.rift_best)
		state.add_diamonds(BigNumber.from_float(float(total)))
	return total


## Takes over the server's week, best result and paid tiers, also when it refused
## a result because the week had changed.
static func adopt_server(state: GameState, resp: Dictionary, now: int) -> void:
	if not resp.has("week"):
		return
	week_offset = int(resp["week"]) - week_index(now)
	ensure_week(state, now, true)
	state.rift_best = clampi(int(resp.get("best", state.rift_best)), 0, max_layers())
	state.rift_tiers = clampi(int(resp.get("tiers", state.rift_tiers)), 0, (GameData.get_rift().get("tiers", []) as Array).size())
	state.rift_record = maxi(state.rift_record, state.rift_best)
	state.add_diamonds(BigNumber.from_float(float(maxi(0, int(resp.get("reward_dia", 0))))))
