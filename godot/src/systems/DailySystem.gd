class_name DailySystem
extends RefCounted
## Daily missions and login streak (v0.3.0). Days roll over at 00:00 WIB (UTC+7,
## `dailies.json` `reset_utc_offset_hours`). In LOCAL_ONLY mode the device clock
## decides the day; in cloud mode `rpc_claim_daily` decides on the server date,
## so moving the device clock cannot claim the same reward twice.

const METRICS: PackedStringArray = ["kills", "skills", "boss_fights", "enhance", "summons"]
const LOGIN_ID: String = "login"


static func day_key(unix_time: int) -> String:
	var shifted: int = unix_time + GameData.get_daily_utc_offset_hours() * 3600
	return Time.get_date_string_from_unix_time(shifted)


static func now_unix() -> int:
	return int(Time.get_unix_time_from_system())


## Starts a new daily cycle when the WIB date changed. Returns true on rollover.
static func ensure_day(state: GameState, now: int) -> bool:
	var today: String = day_key(now)
	if state.daily_day == today:
		return false
	state.daily_day = today
	state.daily_progress = {}
	for m in METRICS:
		state.daily_progress[m] = 0
	state.daily_claimed = []
	return true


static func record(state: GameState, metric: String, amount: int = 1) -> void:
	if amount <= 0 or not METRICS.has(metric):
		return
	state.daily_progress[metric] = int(state.daily_progress.get(metric, 0)) + amount


static func get_progress(state: GameState, metric: String) -> int:
	return int(state.daily_progress.get(metric, 0))


static func is_claimed(state: GameState, id: String) -> bool:
	return state.daily_claimed.has(id)


static func is_claimable(state: GameState, mission: Dictionary) -> bool:
	var id: String = str(mission.get("id", ""))
	if id.is_empty() or is_claimed(state, id):
		return false
	return get_progress(state, str(mission.get("metric", ""))) >= int(mission.get("target", 1))


static func count_claimable(state: GameState, now: int) -> int:
	var n: int = 0
	for m in GameData.get_daily_missions():
		if is_claimable(state, m):
			n += 1
	if bool(login_status(state, now).get("claimable", false)):
		n += 1
	return n


## Marks a mission as claimed without paying (server said ALREADY_CLAIMED).
static func mark_claimed(state: GameState, id: String) -> void:
	if not state.daily_claimed.has(id):
		state.daily_claimed.append(id)


## LOCAL_ONLY claim of a mission (device clock). Cloud mode uses rpc_claim_daily.
static func claim_mission(state: GameState, id: String) -> Dictionary:
	var mission: Dictionary = GameData.get_daily_mission(id)
	if mission.is_empty() or not is_claimable(state, mission):
		return { "ok": false, "error": "NOT_CLAIMABLE" }
	var reward: int = int(mission.get("reward_dia", 0))
	state.add_diamonds(BigNumber.from_float(float(reward)))
	mark_claimed(state, id)
	return { "ok": true, "id": id, "reward_dia": reward }


static func streak_reward(streak: int) -> int:
	var rewards: Array = GameData.get_streak_rewards()
	if rewards.is_empty() or streak <= 0:
		return 0
	return int(rewards[(streak - 1) % rewards.size()])


## What claiming the login reward now would give. The streak continues when the
## last claim was yesterday (WIB) and restarts at 1 after a missed day.
static func login_status(state: GameState, now: int) -> Dictionary:
	var today: String = day_key(now)
	var yesterday: String = day_key(now - 86400)
	if state.login_last_day == today:
		return { "claimable": false, "streak": state.login_streak, "reward_dia": 0 }
	var next_streak: int = state.login_streak + 1 if state.login_last_day == yesterday else 1
	return { "claimable": true, "streak": next_streak, "reward_dia": streak_reward(next_streak) }


static func claim_login(state: GameState, now: int) -> Dictionary:
	var status: Dictionary = login_status(state, now)
	if not bool(status.get("claimable", false)):
		return { "ok": false, "error": "ALREADY_CLAIMED" }
	return apply_login_claim(state, int(status["streak"]), int(status["reward_dia"]), now)


## Applies a login claim (local, or the server's streak/reward in cloud mode).
static func apply_login_claim(state: GameState, streak: int, reward: int, now: int) -> Dictionary:
	state.login_streak = maxi(1, streak)
	state.login_last_day = day_key(now)
	state.add_diamonds(BigNumber.from_float(float(maxi(0, reward))))
	return { "ok": true, "id": LOGIN_ID, "streak": state.login_streak, "reward_dia": reward }
