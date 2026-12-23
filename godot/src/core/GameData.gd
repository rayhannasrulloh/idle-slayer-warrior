class_name GameData
extends RefCounted
## Lightweight static loader for original JSON definitions under `res://data/`.

static var _enemies: Dictionary = {}
static var _weapons: Array = []
static var _skills: Array = []
static var _zones: Array = []
static var _quests: Array = []
static var _promotions: Array = []
static var _boss_time_limit: float = 30.0
static var _loop_after_stage: int = 200
static var _loop_length: int = 50
static var _daily_missions: Array = []
static var _streak_rewards: Array = []
static var _daily_utc_offset_hours: int = 7
static var _weapon_traits: Dictionary = {}  # weapon id -> trait
static var _ember_nodes: Array = []
static var _bestiary: Dictionary = {}
static var _rift: Dictionary = {}
static var _ascension_unlock_stage: int = 100
static var _ember_base: float = 10.0
static var _ember_growth: float = 1.02
static var _loaded: bool = false

const ELEMENT_COLORS := { "Ember": "#f27c3d", "Frost": "#70c7e8", "Storm": "#fce47e", "Gale": "#8ec763" }


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var e_data: Variant = _load_json("res://data/enemies.json")
	if e_data is Dictionary:
		_enemies = e_data.get("enemies", {})
	var w_data: Variant = _load_json("res://data/weapons.json")
	if w_data is Dictionary:
		_weapons = w_data.get("weapons", [])
		var by_rarity: Dictionary = w_data.get("traits", {})
		for w in _weapons:
			_weapon_traits[str(w.get("id", ""))] = by_rarity.get(str(w.get("rarity", "")), {})
	var s_data: Variant = _load_json("res://data/skills.json")
	if s_data is Dictionary:
		_skills = s_data.get("skills", [])
	var q_data: Variant = _load_json("res://data/quests.json")
	if q_data is Dictionary:
		_quests = q_data.get("quests", [])
	var p_data: Variant = _load_json("res://data/promotions.json")
	if p_data is Dictionary:
		_promotions = p_data.get("promotions", [])
	var d_data: Variant = _load_json("res://data/dailies.json")
	if d_data is Dictionary:
		_daily_missions = d_data.get("missions", [])
		_streak_rewards = d_data.get("streak_rewards", [])
		_daily_utc_offset_hours = int(d_data.get("reset_utc_offset_hours", 7))
	var a_data: Variant = _load_json("res://data/ascension.json")
	if a_data is Dictionary:
		_ember_nodes = a_data.get("nodes", [])
		_ascension_unlock_stage = int(a_data.get("unlock_stage", 100))
		_ember_base = float(a_data.get("ember_base", 10.0))
		_ember_growth = float(a_data.get("ember_growth", 1.02))
	var b_data: Variant = _load_json("res://data/bestiary.json")
	if b_data is Dictionary:
		_bestiary = b_data
	var r_data: Variant = _load_json("res://data/rift.json")
	if r_data is Dictionary:
		_rift = r_data
	var st_data: Variant = _load_json("res://data/stages.json")
	if st_data is Dictionary:
		_zones = st_data.get("zones", [])
		_boss_time_limit = float(st_data.get("boss_time_limit", 30.0))
		_loop_after_stage = int(st_data.get("loop_after_stage", 200))
		_loop_length = maxi(1, int(st_data.get("loop_length", 50)))


static func _load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_warning("GameData missing: %s" % path)
		return null
	var text: String = FileAccess.get_file_as_string(path)
	return JSON.parse_string(text)


static func get_enemy(id: String) -> Dictionary:
	ensure_loaded()
	return _enemies.get(id, {})


static func get_zones() -> Array:
	ensure_loaded()
	return _zones


static func get_weapons() -> Array:
	ensure_loaded()
	return _weapons


static func get_weapon(id: String) -> Dictionary:
	ensure_loaded()
	for w in _weapons:
		if w.get("id", "") == id:
			return w
	# Unknown IDs return {} instead of silently masquerading as the first weapon.
	return {}


static func has_weapon(id: String) -> bool:
	return get_weapon_index(id) >= 0


static func get_skills() -> Array:
	ensure_loaded()
	return _skills


static func get_skill(id: String) -> Dictionary:
	ensure_loaded()
	for s in _skills:
		if s.get("id", "") == id:
			return s
	return {}


static func get_daily_missions() -> Array:
	ensure_loaded()
	return _daily_missions


static func get_daily_mission(id: String) -> Dictionary:
	ensure_loaded()
	for m in _daily_missions:
		if str(m.get("id", "")) == id:
			return m
	return {}


## The one small effect shared by every grade of a weapon's rarity line.
static func get_weapon_trait(weapon_id: String) -> Dictionary:
	ensure_loaded()
	return _weapon_traits.get(weapon_id, {})


static func get_bestiary_tiers(is_boss: bool) -> Array:
	ensure_loaded()
	return _bestiary.get("boss_tiers" if is_boss else "mob_tiers", [])


static func get_rift() -> Dictionary:
	ensure_loaded()
	return _rift


static func get_ember_nodes() -> Array:
	ensure_loaded()
	return _ember_nodes


static func get_ember_node(id: String) -> Dictionary:
	ensure_loaded()
	for n in _ember_nodes:
		if str(n.get("id", "")) == id:
			return n
	return {}


static func get_ascension_unlock_stage() -> int:
	ensure_loaded()
	return _ascension_unlock_stage


static func get_ember_base() -> float:
	ensure_loaded()
	return _ember_base


static func get_ember_growth() -> float:
	ensure_loaded()
	return _ember_growth


static func get_streak_rewards() -> Array:
	ensure_loaded()
	return _streak_rewards


static func get_daily_utc_offset_hours() -> int:
	ensure_loaded()
	return _daily_utc_offset_hours


static func get_quests() -> Array:
	ensure_loaded()
	return _quests


static func get_quest(id: String) -> Dictionary:
	ensure_loaded()
	for q in _quests:
		if q.get("id", "") == id:
			return q
	return {}


static func get_promotions() -> Array:
	ensure_loaded()
	return _promotions


static func get_promotion(rank_idx: int) -> Dictionary:
	ensure_loaded()
	if _promotions.is_empty():
		return {
			"rank": 0,
			"id": "wood",
			"name": "Wood",
			"rec_stage": 1,
			"stat_mult": 1.0,
			"exp_bonus": 0.0,
			"gold_bonus": 0.0,
			"trial_reward_dia": 0,
			"color": "#b5b1c9",
		}
	var clamped: int = clampi(rank_idx, 0, _promotions.size() - 1)
	return _promotions[clamped] as Dictionary


static func get_weapon_index(id: String) -> int:
	ensure_loaded()
	for i in range(_weapons.size()):
		if str(_weapons[i].get("id", "")) == id:
			return i
	return -1


static func get_zone_for_stage(stage: int) -> Dictionary:
	ensure_loaded()
	for z in _zones:
		if stage >= int(z.get("from_stage", 1)) and stage <= int(z.get("to_stage", 9999)):
			return z
	return _zones[0] if not _zones.is_empty() else {
		"name": "SUNLIT MEADOW",
		"enemies": ["slime"],
		"boss": "stone_warden",
	}


## Display name for a stage's zone. Past `loop_after_stage` the last zone
## repeats with a "+N" suffix (+1 for 201-250, +2 for 251-300, ...).
static func get_zone_name(stage: int) -> String:
	var zone: Dictionary = get_zone_for_stage(stage)
	var zone_name: String = str(zone.get("name", "SUNLIT MEADOW"))
	var loop_n: int = get_zone_loop(stage)
	return zone_name if loop_n <= 0 else "%s +%d" % [zone_name, loop_n]


## Zone element shown on the banner; the zone boss shares it.
static func get_zone_element(stage: int) -> String:
	return str(get_zone_for_stage(stage).get("element", ""))


## Zone toughness: extra HP for zones built around an element counter (v0.3.0).
static func get_zone_hp_mult(stage: int) -> float:
	return maxf(0.1, float(get_zone_for_stage(stage).get("hp_mult", 1.0)))


static func get_enemy_element(enemy_id: String) -> String:
	return str(get_enemy(enemy_id).get("element", ""))


static func get_element_color(element: String) -> Color:
	return Color.from_string(str(ELEMENT_COLORS.get(element, "#b5b1c9")), Color.WHITE)


static func get_zone_loop(stage: int) -> int:
	ensure_loaded()
	if stage <= _loop_after_stage:
		return 0
	return int(floor(float(stage - _loop_after_stage - 1) / float(_loop_length))) + 1


## Boss sprite for a promotion trial: the boss of the zone holding the rank's
## recommended stage.
static func get_trial_boss_id(rank_idx: int) -> String:
	var p: Dictionary = get_promotion(rank_idx)
	var zone: Dictionary = get_zone_for_stage(int(p.get("rec_stage", 15)))
	return str(zone.get("boss", "stone_warden"))


static func get_boss_time_limit() -> float:
	ensure_loaded()
	return _boss_time_limit
