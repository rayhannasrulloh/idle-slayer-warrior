class_name HintSystem
extends RefCounted
## First-session tips. Each tip fires once, the first time its situation comes
## up, and is remembered in GameState.hints_seen (so it follows a cloud save).

const HINTS: Array[Dictionary] = [
	{ "id": "enhance", "target": "tab:hero",
		"text": "Spend Gold on enhancements in the HERO tab. Max HP and Regen are cheap early; ATK pays off later." },
	{ "id": "boss", "target": "boss",
		"text": "Wave cleared! Tap BOSS to fight the stage boss and move on, or AUTO to do it every time." },
	{ "id": "summon", "target": "tab:summon",
		"text": "You have Diamonds: pull weapons and skills in the SUMMON tab." },
	{ "id": "equip", "target": "tab:equip",
		"text": "You own a stronger weapon. Equip it in the EQUIP tab; 5 copies forge the next grade." },
	{ "id": "skills", "target": "tab:skill",
		"text": "A skill slot is empty. Pick a skill in the SKILL tab; countering the zone element deals x1.5." },
	{ "id": "ascend", "target": "tab:hero",
		"text": "You can ascend now: open ASCENSION in the HERO tab to trade this run for permanent power." },
]


static func ids() -> PackedStringArray:
	var out: PackedStringArray = []
	for h in HINTS:
		out.append(str(h["id"]))
	return out


static func get_hint(id: String) -> Dictionary:
	for h in HINTS:
		if str(h["id"]) == id:
			return h
	return {}


static func is_seen(state: GameState, id: String) -> bool:
	return state.hints_seen.has(id)


static func mark_seen(state: GameState, id: String) -> void:
	if not get_hint(id).is_empty() and not state.hints_seen.has(id):
		state.hints_seen.append(id)


static func skip_all(state: GameState) -> void:
	for id in ids():
		mark_seen(state, id)


static func all_seen(state: GameState) -> bool:
	for id in ids():
		if not state.hints_seen.has(id):
			return false
	return true


## The first unseen tip whose situation applies right now, or "".
static func next_hint(state: GameState) -> String:
	for h in HINTS:
		var id: String = str(h["id"])
		if not state.hints_seen.has(id) and is_relevant(state, id):
			return id
	return ""


static func is_relevant(state: GameState, id: String) -> bool:
	match id:
		"enhance":
			for key in ["hp", "regen", "atk"]:
				if state.gold.gte(StatCalc.enhance_cost(key, state.get_enhance_level(key))):
					return true
			return false
		"boss":
			return not state.auto_boss and state.wave_kills >= StatCalc.stage_wave_quota(state.stage)
		"summon":
			return state.diamonds.gte(SummonSystem.get_weapon_cost(1))
		"equip":
			return _has_better_weapon(state)
		"skills":
			return _has_idle_skill(state)
		"ascend":
			return state.ascensions == 0 and AscensionSystem.can_ascend(state)
	return false


static func _has_better_weapon(state: GameState) -> bool:
	var cur: float = StatCalc.weapon_equipped_bonus(state, state.equipped_weapon_id)
	for w in GameData.get_weapons():
		var wid: String = str(w.get("id", ""))
		if wid != state.equipped_weapon_id and state.is_weapon_unlocked(wid):
			if StatCalc.weapon_equipped_bonus(state, wid) > cur:
				return true
	return false


static func _has_idle_skill(state: GameState) -> bool:
	var slots: int = StatCalc.unlocked_skill_slots(state)
	var has_empty: bool = false
	for i in range(slots):
		if i >= state.active_skill_ids.size() or str(state.active_skill_ids[i]).is_empty():
			has_empty = true
			break
	if not has_empty:
		return false
	for sk in GameData.get_skills():
		var sid: String = str(sk.get("id", ""))
		if state.get_skill_level(sid) > 0 and not state.active_skill_ids.has(sid):
			return true
	return false
