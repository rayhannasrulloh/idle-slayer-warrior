class_name GameState
extends RefCounted
## Pure serializable player state container (BigNumber-safe for offline/cloud saves).

const SAVE_VERSION: int = 6
const DEFAULT_WEAPON_ID: String = "common_4"
const LEGACY_WEAPON_MAP := {
	"common": "common_4",
	"uncommon": "uncommon_4",
	"rare": "rare_4",
	"epic": "epic_4",
	"legendary": "legendary_4",
	"mythic": "mythic_4",
}
const ENHANCE_KEYS: PackedStringArray = ["atk", "hp", "regen", "crit_rate", "crit_dmg", "execute_rate", "execute_dmg"]
const GROWTH_KEYS: PackedStringArray = ["str", "hp", "vit", "cri", "luk"]
const MAX_SKILL_SLOTS: int = 6
const SKILL_PRESET_COUNT: int = 3
const GROWTH_POINTS_PER_LEVEL: int = 3
const STARTER_SKILLS: Array[String] = ["ember_arc", "frost_lance", "cinder_burst"]
## Crit Rate reaches 100% at Lv.950 (5% base + 0.1%/lv); Execute Rate reaches 50% at Lv.500.
const CRIT_RATE_MAX_LEVEL: int = 950
const EXECUTE_RATE_MAX_LEVEL: int = 500
## Skills cap at Lv.50; each duplicate summoned past the cap converts into Shards.
const MAX_SKILL_LEVEL: int = 50
const SKILL_OVERFLOW_SHARDS: int = 5

var gold: BigNumber = BigNumber.from_float(0.0)
var diamonds: BigNumber = BigNumber.from_float(100.0)
var shards: BigNumber = BigNumber.from_float(0.0)

var level: int = 1
var exp: BigNumber = BigNumber.zero()
var stage: int = 1
var max_stage_reached: int = 1
var wave_kills: int = 0
var auto_boss: bool = false
var promotion_rank: int = 0

var enhance_levels: Dictionary = {}
var growth_points: int = 0
var growth_alloc: Dictionary = {}

var equipped_weapon_id: String = DEFAULT_WEAPON_ID
var owned_weapons: Dictionary = { "common_4": 1 }
var unlocked_weapons: Array[String] = ["common_4"]
var weapon_levels: Dictionary = {}

var skill_levels: Dictionary = {}
var skill_presets: Array = []
var active_skill_preset: int = 0
var active_skill_ids: Array[String] = []

var weapon_summons: int = 0
var skill_summons: int = 0
var combines_done: int = 0
var claimed_quests: Array[String] = []

var hero_hp: float = 250.0
var hero_mp: float = 100.0
var total_kills: int = 0
var bosses_defeated: int = 0
var last_save_unix: int = 0
var last_offline_claim_unix: int = 0

# Daily missions & login streak (v5). `daily_day` is the WIB date (YYYY-MM-DD)
# the progress belongs to; DailySystem.ensure_day() resets it on rollover.
var daily_day: String = ""
var daily_progress: Dictionary = {}
var daily_claimed: Array[String] = []
var login_streak: int = 0
var login_last_day: String = ""

# First-session tips already shown or skipped (HintSystem ids). Read by
# presence, so older v5 saves simply start with none seen.
var hints_seen: Array[String] = []

# Ascension (v6, AscensionSystem). In cloud mode the server's ledger owns these
# three; the client only adopts what rpc_ascend and rpc_buy_ember_node return.
var ascensions: int = 0
var embers: int = 0
var ember_nodes: Dictionary = {}

# Bestiary and Weekly Rift. Read by presence, so older v6 saves start empty.
var bestiary: Dictionary = {}          # enemy id -> lifetime kills
var bestiary_claimed: Dictionary = {}  # enemy id -> reward tiers paid
var rift_week: int = 0
var rift_best: int = 0                 # layers broken this week
var rift_tiers: int = 0                # reward tiers paid this week
var rift_record: int = 0               # most layers ever


func _init() -> void:
	_init_defaults()


static func create_default() -> GameState:
	return GameState.new()


func _init_defaults() -> void:
	enhance_levels = {}
	for k in ENHANCE_KEYS:
		enhance_levels[k] = 0
	growth_points = 0
	growth_alloc = {}
	for g in GROWTH_KEYS:
		growth_alloc[g] = 0

	equipped_weapon_id = DEFAULT_WEAPON_ID
	owned_weapons = { "common_4": 1 }
	unlocked_weapons = ["common_4"]
	weapon_levels = {}

	skill_levels = {}
	for sid in STARTER_SKILLS:
		skill_levels[sid] = 1
	skill_presets = []
	for _p in range(SKILL_PRESET_COUNT):
		var preset: Array[String] = []
		for i in range(MAX_SKILL_SLOTS):
			preset.append(STARTER_SKILLS[i] if i < STARTER_SKILLS.size() else "")
		skill_presets.append(preset)
	active_skill_preset = 0
	_sync_active_skills_from_preset()

	weapon_summons = 0
	skill_summons = 0
	combines_done = 0
	claimed_quests = []
	promotion_rank = 0
	daily_day = ""
	daily_progress = {}
	daily_claimed = []
	login_streak = 0
	login_last_day = ""
	hints_seen = []
	ascensions = 0
	embers = 0
	ember_nodes = {}
	bestiary = {}
	bestiary_claimed = {}
	rift_week = 0
	rift_best = 0
	rift_tiers = 0
	rift_record = 0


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
	_init_defaults()
	hero_hp = StatCalc.max_hp(self)
	hero_mp = StatCalc.max_mp(self)
	total_kills = 0
	bosses_defeated = 0
	last_save_unix = 0
	last_offline_claim_unix = 0


func get_promotion_def() -> Dictionary:
	return GameData.get_promotion(promotion_rank)


func has_next_promotion() -> bool:
	return promotion_rank < GameData.get_promotions().size() - 1


func get_next_promotion_def() -> Dictionary:
	if not has_next_promotion():
		return {}
	return GameData.get_promotion(promotion_rank + 1)


func _sync_active_skills_from_preset() -> void:
	active_skill_ids.clear()
	var preset: Array = skill_presets[clampi(active_skill_preset, 0, SKILL_PRESET_COUNT - 1)]
	for i in range(MAX_SKILL_SLOTS):
		active_skill_ids.append(str(preset[i]) if i < preset.size() else "")


func get_enhance_level(stat_key: String) -> int:
	return int(enhance_levels.get(stat_key, 0))


func get_total_enhance_levels() -> int:
	var total: int = 0
	for k in ENHANCE_KEYS:
		total += get_enhance_level(k)
	return total


func get_growth_alloc(key: String) -> int:
	return int(growth_alloc.get(key, 0))


func get_weapon_count(wid: String) -> int:
	return int(owned_weapons.get(wid, 0))


func get_weapon_level(wid: String) -> int:
	return int(weapon_levels.get(wid, 0))


func is_weapon_unlocked(wid: String) -> bool:
	return unlocked_weapons.has(wid) or get_weapon_count(wid) > 0


func unlock_weapon(wid: String) -> void:
	if not unlocked_weapons.has(wid):
		unlocked_weapons.append(wid)


func add_weapon_copies(wid: String, amount: int) -> void:
	if amount <= 0:
		return
	owned_weapons[wid] = get_weapon_count(wid) + amount
	unlock_weapon(wid)


func get_skill_level(sid: String) -> int:
	return int(skill_levels.get(sid, 0))


func is_skill_unlocked(sid: String) -> bool:
	return get_skill_level(sid) > 0


## Adds one summoned copy of a skill. Returns true when it unlocked or leveled the
## skill, false when the skill was already max level and the copy became Shards.
func add_skill_copy(sid: String) -> bool:
	var cur: int = get_skill_level(sid)
	if cur >= MAX_SKILL_LEVEL:
		add_shards(BigNumber.from_float(float(SKILL_OVERFLOW_SHARDS)))
		return false
	skill_levels[sid] = cur + 1
	return true


func unlock_or_level_skill(sid: String) -> int:
	add_skill_copy(sid)
	return get_skill_level(sid)


func get_unlocked_active_skills() -> Array[String]:
	var out: Array[String] = []
	var slots: int = StatCalc.unlocked_skill_slots(self)
	for i in range(mini(slots, active_skill_ids.size())):
		var sid: String = active_skill_ids[i]
		if not sid.is_empty() and is_skill_unlocked(sid):
			out.append(sid)
	return out


func switch_skill_preset(preset_idx: int) -> bool:
	var idx: int = clampi(preset_idx, 0, SKILL_PRESET_COUNT - 1)
	if idx == active_skill_preset:
		return false
	active_skill_preset = idx
	_sync_active_skills_from_preset()
	return true


func set_skill_in_slot(slot_idx: int, skill_id: String) -> bool:
	if slot_idx < 0 or slot_idx >= StatCalc.unlocked_skill_slots(self):
		return false
	if not skill_id.is_empty() and not is_skill_unlocked(skill_id):
		return false
	var preset: Array = skill_presets[active_skill_preset]
	if not skill_id.is_empty():
		var existing: int = preset.find(skill_id)
		if existing != -1 and existing != slot_idx:
			preset[existing] = preset[slot_idx]
	preset[slot_idx] = skill_id
	_sync_active_skills_from_preset()
	return true


## First unlocked slot of the active preset without a usable skill, or -1.
func first_empty_skill_slot() -> int:
	for i in range(StatCalc.unlocked_skill_slots(self)):
		var sid: String = active_skill_ids[i] if i < active_skill_ids.size() else ""
		if sid.is_empty() or not is_skill_unlocked(sid):
			return i
	return -1


## Puts a skill in the first empty slot. Never replaces an equipped skill.
func equip_skill(skill_id: String) -> bool:
	if skill_id.is_empty() or get_unlocked_active_skills().has(skill_id):
		return false
	return set_skill_in_slot(first_empty_skill_slot(), skill_id)


func add_gold(amount: BigNumber) -> void:
	gold = gold.add(amount)


func add_diamonds(amount: BigNumber) -> void:
	diamonds = diamonds.add(amount)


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
	if levels_gained > 0:
		growth_points += levels_gained * GROWTH_POINTS_PER_LEVEL
	return levels_gained


func allocate_growth(key: String) -> bool:
	if not GROWTH_KEYS.has(key) or growth_points <= 0:
		return false
	growth_points -= 1
	growth_alloc[key] = get_growth_alloc(key) + 1
	if key == "hp":
		hero_hp = minf(StatCalc.max_hp(self), hero_hp + 30.0)
	return true


func try_buy_enhance(stat_key: String) -> bool:
	if not ENHANCE_KEYS.has(stat_key):
		return false
	if (stat_key == "execute_rate" or stat_key == "execute_dmg") and max_stage_reached < 20:
		return false
	var cur_lv: int = get_enhance_level(stat_key)
	if stat_key == "crit_rate" and cur_lv >= CRIT_RATE_MAX_LEVEL:
		return false
	if stat_key == "execute_rate" and cur_lv >= EXECUTE_RATE_MAX_LEVEL:
		return false
	var cost: BigNumber = StatCalc.enhance_cost(stat_key, cur_lv)
	if gold.lt(cost):
		return false
	gold = gold.sub_clamped(cost)
	enhance_levels[stat_key] = cur_lv + 1
	DailySystem.record(self, "enhance")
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
		"promotion_rank": promotion_rank,
		"enhance_levels": enhance_levels.duplicate(true),
		"growth_points": growth_points,
		"growth_alloc": growth_alloc.duplicate(true),
		"equipped_weapon_id": equipped_weapon_id,
		"owned_weapons": owned_weapons.duplicate(true),
		"unlocked_weapons": unlocked_weapons.duplicate(),
		"weapon_levels": weapon_levels.duplicate(true),
		"skill_levels": skill_levels.duplicate(true),
		"skill_presets": skill_presets.duplicate(true),
		"active_skill_preset": active_skill_preset,
		"active_skill_ids": active_skill_ids.duplicate(),
		"weapon_summons": weapon_summons,
		"skill_summons": skill_summons,
		"combines_done": combines_done,
		"claimed_quests": claimed_quests.duplicate(),
		"hero_hp": hero_hp,
		"hero_mp": hero_mp,
		"total_kills": total_kills,
		"bosses_defeated": bosses_defeated,
		"last_save_unix": int(Time.get_unix_time_from_system()),
		"last_offline_claim_unix": last_offline_claim_unix,
		"daily_day": daily_day,
		"daily_progress": daily_progress.duplicate(true),
		"daily_claimed": daily_claimed.duplicate(),
		"login_streak": login_streak,
		"login_last_day": login_last_day,
		"hints_seen": hints_seen.duplicate(),
		"ascensions": ascensions,
		"embers": embers,
		"ember_nodes": ember_nodes.duplicate(),
		"bestiary": bestiary.duplicate(),
		"bestiary_claimed": bestiary_claimed.duplicate(),
		"rift_week": rift_week,
		"rift_best": rift_best,
		"rift_tiers": rift_tiers,
		"rift_record": rift_record,
	}


## Replaces the Ember tree; unknown nodes are dropped and levels are clamped.
func set_ember_nodes(raw: Variant) -> void:
	ember_nodes = {}
	if not (raw is Dictionary):
		return
	for n in GameData.get_ember_nodes():
		var def: Dictionary = n
		var id: String = str(def.get("id", ""))
		var lv: int = clampi(int((raw as Dictionary).get(id, 0)), 0, int(def.get("max_level", 0)))
		if lv > 0:
			ember_nodes[id] = lv


static func migrate_weapon_id(wid: String) -> String:
	return str(LEGACY_WEAPON_MAP.get(wid, wid))


func apply_dict(data: Dictionary) -> void:
	_init_defaults()
	gold = BigNumber.from_dict(data.get("gold", {"m": 0.0, "e": 0}))
	diamonds = BigNumber.from_dict(data.get("diamonds", {"m": 1.0, "e": 2}))
	shards = BigNumber.from_dict(data.get("shards", {"m": 0.0, "e": 0}))
	level = maxi(1, int(data.get("level", 1)))
	exp = BigNumber.from_dict(data.get("exp", {"m": 0.0, "e": 0}))
	stage = maxi(1, int(data.get("stage", 1)))
	max_stage_reached = maxi(stage, int(data.get("max_stage_reached", stage)))
	wave_kills = maxi(0, int(data.get("wave_kills", 0)))
	auto_boss = bool(data.get("auto_boss", false))
	var max_rank: int = maxi(0, GameData.get_promotions().size() - 1)
	promotion_rank = clampi(int(data.get("promotion_rank", 0)), 0, max_rank)

	var saved_enh: Variant = data.get("enhance_levels", {})
	if saved_enh is Dictionary:
		for k in ENHANCE_KEYS:
			enhance_levels[k] = maxi(0, int(saved_enh.get(k, 0)))

	var saved_alloc: Variant = data.get("growth_alloc", {})
	var spent_pts: int = 0
	if saved_alloc is Dictionary:
		for g in GROWTH_KEYS:
			var v: int = maxi(0, int(saved_alloc.get(g, 0)))
			growth_alloc[g] = v
			spent_pts += v
	var expected_total_pts: int = (level - 1) * GROWTH_POINTS_PER_LEVEL
	var saved_pts: int = maxi(0, int(data.get("growth_points", 0)))
	growth_points = maxi(saved_pts, maxi(0, expected_total_pts - spent_pts))

	# Unknown weapon IDs (corrupt or tampered saves) are dropped; equipped falls back to default.
	equipped_weapon_id = migrate_weapon_id(str(data.get("equipped_weapon_id", DEFAULT_WEAPON_ID)))
	if not GameData.has_weapon(equipped_weapon_id):
		equipped_weapon_id = DEFAULT_WEAPON_ID
	var saved_owned: Variant = data.get("owned_weapons", {})
	if saved_owned is Dictionary and not saved_owned.is_empty():
		owned_weapons = {}
		for wid in saved_owned.keys():
			var m_id: String = migrate_weapon_id(str(wid))
			if not GameData.has_weapon(m_id):
				continue
			owned_weapons[m_id] = int(owned_weapons.get(m_id, 0)) + maxi(0, int(saved_owned[wid]))
	if owned_weapons.is_empty():
		owned_weapons = { DEFAULT_WEAPON_ID: 1 }

	unlocked_weapons = []
	var saved_unlocked: Variant = data.get("unlocked_weapons", [])
	if saved_unlocked is Array:
		for wid in saved_unlocked:
			var u_id: String = migrate_weapon_id(str(wid))
			if GameData.has_weapon(u_id):
				unlock_weapon(u_id)
	for wid in owned_weapons.keys():
		if int(owned_weapons[wid]) > 0:
			unlock_weapon(str(wid))
	if not is_weapon_unlocked(equipped_weapon_id):
		unlock_weapon(equipped_weapon_id)

	var saved_wlv: Variant = data.get("weapon_levels", {})
	weapon_levels = {}
	if saved_wlv is Dictionary:
		for wid in saved_wlv.keys():
			var m_id: String = migrate_weapon_id(str(wid))
			if not GameData.has_weapon(m_id):
				continue
			weapon_levels[m_id] = maxi(int(weapon_levels.get(m_id, 0)), clampi(int(saved_wlv[wid]), 0, 200))

	skill_levels = {}
	var saved_slv: Variant = data.get("skill_levels", {})
	if saved_slv is Dictionary and not saved_slv.is_empty():
		for sid in saved_slv.keys():
			var lv: int = clampi(int(saved_slv[sid]), 0, MAX_SKILL_LEVEL)
			if lv > 0:
				skill_levels[str(sid)] = lv
	for sid in STARTER_SKILLS:
		if get_skill_level(sid) <= 0:
			skill_levels[sid] = 1

	var saved_presets: Variant = data.get("skill_presets", [])
	if saved_presets is Array and saved_presets.size() == SKILL_PRESET_COUNT:
		skill_presets = []
		for p in saved_presets:
			var typed_p: Array[String] = []
			if p is Array:
				for i in range(MAX_SKILL_SLOTS):
					var sid: String = str(p[i]) if i < p.size() else ""
					typed_p.append(sid if (sid.is_empty() or is_skill_unlocked(sid)) else "")
			else:
				for _i in range(MAX_SKILL_SLOTS):
					typed_p.append("")
			skill_presets.append(typed_p)
	else:
		# Migrate v1 active_skill_ids into preset 0
		var saved_skills: Variant = data.get("active_skill_ids", [])
		if saved_skills is Array and not saved_skills.is_empty():
			var p0: Array = skill_presets[0]
			for i in range(MAX_SKILL_SLOTS):
				var sid: String = str(saved_skills[i]) if i < saved_skills.size() else ""
				p0[i] = sid if (sid.is_empty() or is_skill_unlocked(sid)) else ""
	active_skill_preset = clampi(int(data.get("active_skill_preset", 0)), 0, SKILL_PRESET_COUNT - 1)
	_sync_active_skills_from_preset()

	weapon_summons = maxi(0, int(data.get("weapon_summons", 0)))
	skill_summons = maxi(0, int(data.get("skill_summons", 0)))
	combines_done = maxi(0, int(data.get("combines_done", 0)))
	claimed_quests = []
	var saved_claims: Variant = data.get("claimed_quests", [])
	if saved_claims is Array:
		for qid in saved_claims:
			claimed_quests.append(str(qid))

	# v6 fields; read before Max HP, which they raise.
	ascensions = maxi(0, int(data.get("ascensions", 0)))
	embers = maxi(0, int(data.get("embers", 0)))
	set_ember_nodes(data.get("ember_nodes", {}))

	var max_hp_val: float = StatCalc.max_hp(self)
	var max_mp_val: float = StatCalc.max_mp(self)
	hero_hp = clampf(float(data.get("hero_hp", max_hp_val)), 1.0, max_hp_val)
	hero_mp = clampf(float(data.get("hero_mp", max_mp_val)), 0.0, max_mp_val)
	total_kills = maxi(0, int(data.get("total_kills", 0)))
	bosses_defeated = maxi(0, int(data.get("bosses_defeated", 0)))
	last_save_unix = int(data.get("last_save_unix", 0))
	last_offline_claim_unix = maxi(0, int(data.get("last_offline_claim_unix", 0)))

	# v5 fields; read by presence (server RPCs may stamp an older "version").
	daily_day = str(data.get("daily_day", ""))
	var saved_dp: Variant = data.get("daily_progress", {})
	if saved_dp is Dictionary:
		for m in DailySystem.METRICS:
			daily_progress[m] = maxi(0, int(saved_dp.get(m, 0)))
	var saved_dc: Variant = data.get("daily_claimed", [])
	if saved_dc is Array:
		for id in saved_dc:
			if not daily_claimed.has(str(id)):
				daily_claimed.append(str(id))
	login_streak = maxi(0, int(data.get("login_streak", 0)))
	login_last_day = str(data.get("login_last_day", ""))
	var saved_hints: Variant = data.get("hints_seen", [])
	if saved_hints is Array:
		for hid in saved_hints:
			if not hints_seen.has(str(hid)):
				hints_seen.append(str(hid))

	bestiary = _read_counts(data.get("bestiary", {}))
	bestiary_claimed = _read_counts(data.get("bestiary_claimed", {}))
	if not data.has("bestiary"):
		BestiarySystem.credit_past_bosses(self)
	rift_week = maxi(0, int(data.get("rift_week", 0)))
	rift_best = maxi(0, int(data.get("rift_best", 0)))
	rift_tiers = maxi(0, int(data.get("rift_tiers", 0)))
	rift_record = maxi(rift_best, int(data.get("rift_record", 0)))


## Positive counts per known enemy id; everything else in the save is dropped.
static func _read_counts(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if raw is Dictionary:
		for key in (raw as Dictionary).keys():
			var n: int = int(raw[key])
			if n > 0 and not GameData.get_enemy(str(key)).is_empty():
				out[str(key)] = n
	return out
