class_name QuestSystem
extends RefCounted
## Lightweight milestone quest evaluator & claim handler backed by `res://data/quests.json`.


static func get_metric_value(state: GameState, metric: String) -> int:
	match metric:
		"total_kills": return state.total_kills
		"bosses_defeated": return state.bosses_defeated
		"max_stage_reached": return state.max_stage_reached
		"enhance_total": return state.get_total_enhance_levels()
		"weapon_summons": return state.weapon_summons
		"skill_summons": return state.skill_summons
		"combines_done": return state.combines_done
		"level": return state.level
		"promotion_rank": return state.promotion_rank
		"ascensions": return state.ascensions
		"bestiary_tiers": return BestiarySystem.total_tiers(state)
		"rift_record": return state.rift_record
		_: return 0


static func is_claimed(state: GameState, quest_id: String) -> bool:
	return state.claimed_quests.has(quest_id)


static func is_claimable(state: GameState, quest_def: Dictionary) -> bool:
	var qid: String = str(quest_def.get("id", ""))
	if qid.is_empty() or is_claimed(state, qid):
		return false
	var cur: int = get_metric_value(state, str(quest_def.get("metric", "")))
	return cur >= int(quest_def.get("target", 1))


static func count_claimable(state: GameState) -> int:
	var total: int = 0
	for q in GameData.get_quests():
		if is_claimable(state, q):
			total += 1
	return total


static func claim_quest(state: GameState, quest_id: String) -> Dictionary:
	var def: Dictionary = GameData.get_quest(quest_id)
	if def.is_empty() or not is_claimable(state, def):
		return { "ok": false, "reward_type": "", "reward_amount": 0 }

	state.claimed_quests.append(quest_id)
	var r_type: String = str(def.get("reward_type", "diamonds"))
	var r_amt: float = float(def.get("reward_amount", 0))
	match r_type:
		"diamonds": state.add_diamonds(BigNumber.from_float(r_amt))
		"gold": state.add_gold(BigNumber.from_float(r_amt))
		"shards": state.add_shards(BigNumber.from_float(r_amt))
	return { "ok": true, "reward_type": r_type, "reward_amount": int(r_amt) }
