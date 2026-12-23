class_name SummonSystem
extends RefCounted
## Diamond-funded Weapon & Skill summon gacha (1x and 10x pulls).

const WEAPON_COST_1: int = 10
const WEAPON_COST_10: int = 90
const SKILL_COST_1: int = 15
const SKILL_COST_10: int = 135

const WEAPON_WEIGHTS: Array = [
	{ "id": "common_4",    "weight": 30.0  },
	{ "id": "common_3",    "weight": 15.0  },
	{ "id": "common_2",    "weight": 9.0   },
	{ "id": "common_1",    "weight": 6.0   },
	{ "id": "uncommon_4",  "weight": 12.5  },
	{ "id": "uncommon_3",  "weight": 6.25  },
	{ "id": "uncommon_2",  "weight": 3.75  },
	{ "id": "uncommon_1",  "weight": 2.5   },
	{ "id": "rare_4",      "weight": 5.0   },
	{ "id": "rare_3",      "weight": 2.5   },
	{ "id": "rare_2",      "weight": 1.5   },
	{ "id": "rare_1",      "weight": 1.0   },
	{ "id": "epic_4",      "weight": 1.9   },
	{ "id": "epic_3",      "weight": 0.95  },
	{ "id": "epic_2",      "weight": 0.57  },
	{ "id": "epic_1",      "weight": 0.38  },
	{ "id": "legendary_4", "weight": 0.5   },
	{ "id": "legendary_3", "weight": 0.25  },
	{ "id": "legendary_2", "weight": 0.15  },
	{ "id": "legendary_1", "weight": 0.1   },
	{ "id": "mythic_4",    "weight": 0.1   },
	{ "id": "mythic_3",    "weight": 0.05  },
	{ "id": "mythic_2",    "weight": 0.03  },
	{ "id": "mythic_1",    "weight": 0.02  },
]

## Which skill list rpc_summon rolls on: 2 = all 14 skills (0010_skills_v040.sql).
const SKILL_POOL: int = 2

const SKILL_RARITY_WEIGHTS: Dictionary = {
	"Common":    30.0,
	"Uncommon":  20.0,
	"Rare":      12.0,
	"Epic":      5.0,
	"Legendary": 2.0,
}


static func get_weapon_cost(count: int) -> BigNumber:
	return BigNumber.from_float(float(WEAPON_COST_10 if count == 10 else WEAPON_COST_1 * count))


static func get_skill_cost(count: int) -> BigNumber:
	return BigNumber.from_float(float(SKILL_COST_10 if count == 10 else SKILL_COST_1 * count))


static func summon_weapons(state: GameState, count: int, rng: RandomNumberGenerator = null) -> Dictionary:
	var n: int = maxi(1, count)
	var cost: BigNumber = get_weapon_cost(n)
	if state.diamonds.lt(cost):
		return { "ok": false, "results": {}, "cost": cost }

	state.diamonds = state.diamonds.sub_clamped(cost)
	var total_weight: float = 0.0
	for entry in WEAPON_WEIGHTS:
		total_weight += float(entry["weight"])

	var results: Dictionary = {}
	for _i in range(n):
		var roll: float = (rng.randf() if rng != null else randf()) * total_weight
		var accum: float = 0.0
		var picked: String = "common_4"
		for entry in WEAPON_WEIGHTS:
			accum += float(entry["weight"])
			if roll <= accum:
				picked = str(entry["id"])
				break
		state.add_weapon_copies(picked, 1)
		results[picked] = int(results.get(picked, 0)) + 1

	state.weapon_summons += n
	DailySystem.record(state, "summons", n)
	return { "ok": true, "results": results, "cost": cost }


static func summon_skills(state: GameState, count: int, rng: RandomNumberGenerator = null) -> Dictionary:
	var n: int = maxi(1, count)
	var cost: BigNumber = get_skill_cost(n)
	if state.diamonds.lt(cost):
		return { "ok": false, "results": {}, "cost": cost }

	var skills: Array = GameData.get_skills()
	if skills.is_empty():
		return { "ok": false, "results": {}, "cost": cost }

	state.diamonds = state.diamonds.sub_clamped(cost)
	var total_weight: float = 0.0
	for sk in skills:
		total_weight += float(SKILL_RARITY_WEIGHTS.get(str(sk.get("rarity", "Common")), 10.0))

	var results: Dictionary = {}
	var overflow_shards: int = 0
	for _i in range(n):
		var roll: float = (rng.randf() if rng != null else randf()) * total_weight
		var accum: float = 0.0
		var picked: String = str(skills[0].get("id", "ember_arc"))
		for sk in skills:
			accum += float(SKILL_RARITY_WEIGHTS.get(str(sk.get("rarity", "Common")), 10.0))
			if roll <= accum:
				picked = str(sk.get("id", picked))
				break
		if not state.add_skill_copy(picked):
			overflow_shards += GameState.SKILL_OVERFLOW_SHARDS
		results[picked] = int(results.get(picked, 0)) + 1

	state.skill_summons += n
	DailySystem.record(state, "summons", n)
	return { "ok": true, "results": results, "cost": cost, "overflow_shards": overflow_shards }
