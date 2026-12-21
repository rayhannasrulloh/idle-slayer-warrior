class_name EquipSystem
extends RefCounted
## Weapon equip, Shard enhancement (Lv.0..200), 5->1 combine, and cascading Batch Combine.
##
## Collection rule: once a weapon is unlocked it stays collected forever. It can be
## equipped and keeps its owned ATK bonus even with 0 copies; copies are only
## combine material. Combining auto-equips a newly forged weapon only when it
## outranks the weapon currently equipped.

const COMBINE_RATIO: int = 5
const MAX_WEAPON_LEVEL: int = 200


static func equip_weapon(state: GameState, wid: String) -> bool:
	if not state.is_weapon_unlocked(wid):
		return false
	if GameData.get_weapon_index(wid) < 0:
		return false
	state.equipped_weapon_id = wid
	return true


static func can_enhance(state: GameState, wid: String) -> bool:
	if not state.is_weapon_unlocked(wid):
		return false
	var lv: int = state.get_weapon_level(wid)
	if lv >= MAX_WEAPON_LEVEL:
		return false
	return state.shards.gte(StatCalc.weapon_enhance_cost(lv))


static func enhance_weapon(state: GameState, wid: String) -> bool:
	if not can_enhance(state, wid):
		return false
	var lv: int = state.get_weapon_level(wid)
	var cost: BigNumber = StatCalc.weapon_enhance_cost(lv)
	state.shards = state.shards.sub_clamped(cost)
	state.weapon_levels[wid] = lv + 1
	return true


static func can_combine(state: GameState, wid: String) -> bool:
	var weapons: Array = GameData.get_weapons()
	var idx: int = GameData.get_weapon_index(wid)
	if idx < 0 or idx >= weapons.size() - 1:
		return false
	return state.get_weapon_count(wid) >= COMBINE_RATIO


static func combine_weapon(state: GameState, wid: String) -> Dictionary:
	var weapons: Array = GameData.get_weapons()
	var idx: int = GameData.get_weapon_index(wid)
	if idx < 0 or idx >= weapons.size() - 1:
		return { "ok": false, "combined": 0, "to_id": "", "auto_equipped": false }
	var count: int = state.get_weapon_count(wid)
	if count < COMBINE_RATIO:
		return { "ok": false, "combined": 0, "to_id": "", "auto_equipped": false }

	var next_id: String = str(weapons[idx + 1].get("id", ""))
	state.owned_weapons[wid] = count - COMBINE_RATIO
	state.unlock_weapon(wid)
	state.add_weapon_copies(next_id, 1)
	state.combines_done += 1

	var auto_equipped: bool = false
	if idx + 1 > GameData.get_weapon_index(state.equipped_weapon_id):
		state.equipped_weapon_id = next_id
		auto_equipped = true
	return { "ok": true, "combined": 1, "to_id": next_id, "auto_equipped": auto_equipped }


static func can_any_batch_combine(state: GameState) -> bool:
	var weapons: Array = GameData.get_weapons()
	for i in range(weapons.size() - 1):
		var wid: String = str(weapons[i].get("id", ""))
		if state.get_weapon_count(wid) >= COMBINE_RATIO:
			return true
	return false


static func batch_combine(state: GameState) -> Dictionary:
	var weapons: Array = GameData.get_weapons()
	var total_combines: int = 0
	var gained: Dictionary = {}
	var auto_equipped_id: String = ""
	var prev_equipped: String = state.equipped_weapon_id

	for i in range(weapons.size() - 1):
		var wid: String = str(weapons[i].get("id", ""))
		var next_id: String = str(weapons[i + 1].get("id", ""))
		var count: int = state.get_weapon_count(wid)
		var batches: int = int(count / COMBINE_RATIO)
		if batches <= 0:
			continue
		state.owned_weapons[wid] = count - batches * COMBINE_RATIO
		state.unlock_weapon(wid)
		state.add_weapon_copies(next_id, batches)
		total_combines += batches
		state.combines_done += batches
		gained[next_id] = int(gained.get(next_id, 0)) + batches

	if total_combines > 0:
		# Auto-equip the best newly forged weapon, only if it outranks the equipped one.
		var best_idx: int = -1
		for gid in gained.keys():
			best_idx = maxi(best_idx, GameData.get_weapon_index(str(gid)))
		if best_idx > GameData.get_weapon_index(prev_equipped):
			auto_equipped_id = str(weapons[best_idx].get("id", ""))
			state.equipped_weapon_id = auto_equipped_id

	return {
		"total_combines": total_combines,
		"gained": gained,
		"auto_equipped_id": auto_equipped_id,
	}
