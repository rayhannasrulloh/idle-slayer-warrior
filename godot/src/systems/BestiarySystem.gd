class_name BestiarySystem
extends RefCounted
## One entry per mob and boss with a kill count and three small Diamond rewards
## (`bestiary.json`). Counts are lifetime values: an Ascension keeps them.


## Every enemy that appears in a zone, in the order a player meets them.
static func entries() -> Array[String]:
	var out: Array[String] = []
	for z in GameData.get_zones():
		var zone: Dictionary = z
		for id in zone.get("enemies", []):
			if not out.has(str(id)):
				out.append(str(id))
		if not out.has(str(zone.get("boss", ""))):
			out.append(str(zone.get("boss", "")))
	return out


static func tiers(id: String) -> Array:
	return GameData.get_bestiary_tiers(bool(GameData.get_enemy(id).get("is_boss", false)))


static func kills(state: GameState, id: String) -> int:
	return int(state.bestiary.get(id, 0))


static func record_kill(state: GameState, id: String, amount: int = 1) -> void:
	if amount > 0 and not id.is_empty():
		state.bestiary[id] = kills(state, id) + amount


## Number of tiers whose kill count is reached.
static func tier_reached(state: GameState, id: String) -> int:
	var n: int = 0
	var k: int = kills(state, id)
	for t in tiers(id):
		if k >= int((t as Dictionary).get("kills", 0)):
			n += 1
	return n


static func tier_claimed(state: GameState, id: String) -> int:
	return int(state.bestiary_claimed.get(id, 0))


static func total_tiers(state: GameState) -> int:
	var n: int = 0
	for id in state.bestiary.keys():
		n += tier_reached(state, str(id))
	return n


static func claimable_dia(state: GameState) -> int:
	var total: int = 0
	for key in state.bestiary.keys():
		var id: String = str(key)
		var defs: Array = tiers(id)
		for i in range(tier_claimed(state, id), tier_reached(state, id)):
			total += int((defs[i] as Dictionary).get("reward_dia", 0))
	return total


## Pays every open tier at once. Returns the Diamonds paid.
static func claim_all(state: GameState) -> int:
	var total: int = claimable_dia(state)
	if total <= 0:
		return 0
	for key in state.bestiary.keys():
		var id: String = str(key)
		var reached: int = tier_reached(state, id)
		if reached > tier_claimed(state, id):
			state.bestiary_claimed[id] = reached
	state.add_diamonds(BigNumber.from_float(float(total)))
	return total


## Saves from before v0.4.0 have no counts. Mob kills cannot be split up later,
## but each cleared stage is one known boss kill.
static func credit_past_bosses(state: GameState) -> void:
	for z in GameData.get_zones():
		var zone: Dictionary = z
		var last_cleared: int = mini(state.max_stage_reached - 1, int(zone.get("to_stage", 0)))
		record_kill(state, str(zone.get("boss", "")), last_cleared - int(zone.get("from_stage", 1)) + 1)
