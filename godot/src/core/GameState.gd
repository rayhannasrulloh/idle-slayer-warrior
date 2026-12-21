class_name GameState
extends RefCounted
## Pure serializable player state container (BigNumber-safe for offline/cloud saves).

const SAVE_VERSION: int = 1
const ENHANCE_KEYS: PackedStringArray = ["atk", "hp", "regen", "crit_rate", "crit_dmg"]

var gold: BigNumber = BigNumber.from_float(0.0)
var diamonds: BigNumber = BigNumber.from_float(100.0)
var shards: BigNumber = BigNumber.from_float(0.0)

var level: int = 1
var exp: BigNumber = BigNumber.zero()
var stage: int = 1
var max_stage_reached: int = 1
var wave_kills: int = 0
var auto_boss: bool = false

var enhance_levels: Dictionary = {
	"atk": 0,
	"hp": 0,
	"regen": 0,
	"crit_rate": 0,
	"crit_dmg": 0,
}

var equipped_weapon_id: String = "common"
var owned_weapons: Dictionary = { "common": 1 }
var active_skill_ids: Array[String] = ["ember_arc", "frost_lance", "cinder_burst"]

var hero_hp: float = 250.0
var hero_mp: float = 100.0
var total_kills: int = 0
var bosses_defeated: int = 0
var last_save_unix: int = 0


static func create_default() -> GameState:
	return GameState.new()


func reset() -> void:
	gold = BigNumber.zero()
	diamonds = BigNumber.from_float(100.0)
	shards = BigNumber.zero()
	level = 1
	exp = BigNumber.zero()
	stage = 1
	max_stage_reached = 1
	wave_kills = 0
	auto_boss = false
	enhance_levels = {
		"atk": 0,
		"hp": 0,
		"regen": 0,
		"crit_rate": 0,
		"crit_dmg": 0,
	}
	equipped_weapon_id = "common"
	owned_weapons = { "common": 1 }
	active_skill_ids = ["ember_arc", "frost_lance", "cinder_burst"]
	hero_hp = StatCalc.max_hp(self)
	hero_mp = StatCalc.max_mp(self)
	total_kills = 0
	bosses_defeated = 0
	last_save_unix = 0


func get_enhance_level(stat_key: String) -> int:
	return int(enhance_levels.get(stat_key, 0))


func add_gold(amount: BigNumber) -> void:
	gold = gold.add(amount)


func add_shards(amount: BigNumber) -> void:
	shards = shards.add(amount)


func add_exp(amount: BigNumber) -> int:
	exp = exp.add(amount)
	var levels_gained: int = 0
	var req: BigNumber = StatCalc.level_exp_req(level)
	while exp.gte(req):
		exp = exp.sub_clamped(req)
		level += 1
		levels_gained += 1
		req = StatCalc.level_exp_req(level)
	return levels_gained


func try_buy_enhance(stat_key: String) -> bool:
	if not ENHANCE_KEYS.has(stat_key):
		return false
	var cur_lv: int = get_enhance_level(stat_key)
	if stat_key == "crit_rate" and cur_lv >= 1000:
		return false
	var cost: BigNumber = StatCalc.enhance_cost(stat_key, cur_lv)
	if gold.lt(cost):
		return false
	gold = gold.sub_clamped(cost)
	enhance_levels[stat_key] = cur_lv + 1
	if stat_key == "hp":
		hero_hp = minf(StatCalc.max_hp(self), hero_hp + 80.0)
	return true


func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"gold": gold.to_dict(),
		"diamonds": diamonds.to_dict(),
		"shards": shards.to_dict(),
		"level": level,
		"exp": exp.to_dict(),
		"stage": stage,
		"max_stage_reached": max_stage_reached,
		"wave_kills": wave_kills,
		"auto_boss": auto_boss,
		"enhance_levels": enhance_levels.duplicate(true),
		"equipped_weapon_id": equipped_weapon_id,
		"owned_weapons": owned_weapons.duplicate(true),
		"active_skill_ids": active_skill_ids.duplicate(),
		"hero_hp": hero_hp,
		"hero_mp": hero_mp,
		"total_kills": total_kills,
		"bosses_defeated": bosses_defeated,
		"last_save_unix": int(Time.get_unix_time_from_system()),
	}


func apply_dict(data: Dictionary) -> void:
	gold = BigNumber.from_dict(data.get("gold", {"m": 0.0, "e": 0}))
	diamonds = BigNumber.from_dict(data.get("diamonds", {"m": 1.0, "e": 2}))
	shards = BigNumber.from_dict(data.get("shards", {"m": 0.0, "e": 0}))
	level = maxi(1, int(data.get("level", 1)))
	exp = BigNumber.from_dict(data.get("exp", {"m": 0.0, "e": 0}))
	stage = maxi(1, int(data.get("stage", 1)))
	max_stage_reached = maxi(stage, int(data.get("max_stage_reached", stage)))
	wave_kills = maxi(0, int(data.get("wave_kills", 0)))
	auto_boss = bool(data.get("auto_boss", false))

	var saved_enh: Variant = data.get("enhance_levels", {})
	if saved_enh is Dictionary:
		for k in ENHANCE_KEYS:
			enhance_levels[k] = maxi(0, int(saved_enh.get(k, 0)))

	equipped_weapon_id = str(data.get("equipped_weapon_id", "common"))
	var saved_owned: Variant = data.get("owned_weapons", {})
	if saved_owned is Dictionary and not saved_owned.is_empty():
		owned_weapons = saved_owned.duplicate(true)
	else:
		owned_weapons = { "common": 1 }

	var saved_skills: Variant = data.get("active_skill_ids", [])
	if saved_skills is Array and not saved_skills.is_empty():
		var typed_skills: Array[String] = []
		for s in saved_skills:
			typed_skills.append(str(s))
		active_skill_ids = typed_skills

	var max_hp_val: float = StatCalc.max_hp(self)
	var max_mp_val: float = StatCalc.max_mp(self)
	hero_hp = clampf(float(data.get("hero_hp", max_hp_val)), 1.0, max_hp_val)
	hero_mp = clampf(float(data.get("hero_mp", max_mp_val)), 0.0, max_mp_val)
	total_kills = maxi(0, int(data.get("total_kills", 0)))
	bosses_defeated = maxi(0, int(data.get("bosses_defeated", 0)))
	last_save_unix = int(data.get("last_save_unix", 0))
