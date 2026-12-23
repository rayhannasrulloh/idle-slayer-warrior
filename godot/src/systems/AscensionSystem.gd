class_name AscensionSystem
extends RefCounted
## Prestige rules: trade this run's stage and Gold progress for Soul Embers, and
## spend Embers on permanent nodes. Numbers live in `res://data/ascension.json`.
##
## The current stage never goes down inside a run, so `state.stage` is also the
## run's best stage and no separate counter is needed.

## Beyond this stage the Ember formula stops growing, which keeps Embers an int.
const EMBER_STAGE_CAP: int = 1000


static func can_ascend(state: GameState) -> bool:
	return state.stage >= GameData.get_ascension_unlock_stage()


static func embers_for_stage(stage: int) -> int:
	var unlock: int = GameData.get_ascension_unlock_stage()
	if stage < unlock:
		return 0
	var over: float = float(mini(stage, EMBER_STAGE_CAP) - unlock)
	return int(floor(GameData.get_ember_base() * pow(GameData.get_ember_growth(), over)))


## Resets stage, wave, Gold and Gold enhancements. Everything else is kept.
static func ascend(state: GameState) -> Dictionary:
	if not can_ascend(state):
		return { "ok": false, "error": "STAGE_TOO_LOW", "embers_gained": 0 }
	var gained: int = embers_for_stage(state.stage)
	var from_stage: int = state.stage
	state.embers += gained
	state.ascensions += 1
	_start_new_run(state)
	return { "ok": true, "embers_gained": gained, "from_stage": from_stage, "start_stage": state.stage }


## Takes over the server's Ember ledger (rpc_ascend, rpc_buy_ember_node).
static func adopt_ledger(state: GameState, resp: Dictionary) -> void:
	state.ascensions = maxi(0, int(resp.get("ascensions", state.ascensions)))
	state.embers = maxi(0, int(resp.get("embers", state.embers)))
	state.set_ember_nodes(resp.get("ember_nodes", state.ember_nodes))


## The server already paid the Embers: take its ledger and reset the local run.
static func apply_server_ascend(state: GameState, resp: Dictionary) -> void:
	adopt_ledger(state, resp)
	_start_new_run(state)


static func _start_new_run(state: GameState) -> void:
	state.stage = start_stage(state)
	state.wave_kills = 0
	state.gold = BigNumber.zero()
	for k in GameState.ENHANCE_KEYS:
		state.enhance_levels[k] = 0
	state.hero_hp = StatCalc.max_hp(state)
	state.hero_mp = StatCalc.max_mp(state)


static func node_level(state: GameState, node_id: String) -> int:
	return int(state.ember_nodes.get(node_id, 0))


## Cost of the next level, or -1 when the node is unknown or maxed.
static func node_cost(state: GameState, node_id: String) -> int:
	var def: Dictionary = GameData.get_ember_node(node_id)
	var lv: int = node_level(state, node_id)
	if def.is_empty() or lv >= int(def.get("max_level", 0)):
		return -1
	return int(def.get("cost_base", 1)) + int(def.get("cost_step", 0)) * lv


static func count_affordable(state: GameState) -> int:
	var total: int = 0
	for n in GameData.get_ember_nodes():
		if can_buy(state, str((n as Dictionary).get("id", ""))):
			total += 1
	return total


static func can_buy(state: GameState, node_id: String) -> bool:
	var cost: int = node_cost(state, node_id)
	return cost >= 0 and state.embers >= cost


static func buy_node(state: GameState, node_id: String) -> bool:
	if not can_buy(state, node_id):
		return false
	state.embers -= node_cost(state, node_id)
	state.ember_nodes[node_id] = node_level(state, node_id) + 1
	return true


## Sum of `per_level × level` over the nodes with this effect.
static func effect_total(state: GameState, effect: String) -> float:
	if state.ember_nodes.is_empty():
		return 0.0
	var total: float = 0.0
	for n in GameData.get_ember_nodes():
		var def: Dictionary = n
		if str(def.get("effect", "")) == effect:
			total += float(def.get("per_level", 0.0)) * float(node_level(state, str(def.get("id", ""))))
	return total


static func start_stage(state: GameState) -> int:
	return 1 + int(effect_total(state, "start_stage"))
