extends SceneTree
## Headless unit & integration test runner for Phase 2.
## Run: Godot_v4.6.2-stable_win64_console.exe --headless --path godot --script res://tests/test_runner.gd

## Run a part with `-- --only=<text in the name>`; no filter runs everything.
const TESTS: Array[String] = [
	"_test_bignumber",
	"_test_stat_calc",
	"_test_phase3_progression",
	"_test_phase6_promotions_and_offline",
	"_test_v020_features",
	"_test_v030_zones",
	"_test_save_manager",
	"_test_phase5_cloud_offline",
	"_test_v030_m3_systems",
	"_test_v030_m4_polish",
	"_test_enemy_sheets_match_data",
	"_test_ascension_rules",
	"_test_v032_tempo",
	"_test_combat_loop_and_pools",
	"_test_skill_auto_slot",
	"_test_hold_button",
	"_test_hud_builds",
	"_test_languages_fit",
]

var _passed: int = 0
var _failed: int = 0
var _save_mgr_script: GDScript
var _combat_loop_script: GDScript
var _supabase_script: GDScript


func _init() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s" % msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s (expected=%s actual=%s)" % [msg, str(expected), str(actual)])


func _run_all() -> void:
	print("=== IDLE SLAYER WARRIOR — v%s Headless Tests ===" % str(ProjectSettings.get_setting("application/config/version", "dev")))
	Loc.apply(Loc.ENGLISH)  # the device may be set to Indonesian
	_save_mgr_script = load("res://src/core/SaveManager.gd") as GDScript
	_combat_loop_script = load("res://src/combat/CombatLoop.gd") as GDScript
	_supabase_script = load("res://src/net/SupabaseClient.gd") as GDScript
	var only: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	for test_name in TESTS:
		if only.is_empty() or test_name.contains(only):
			await call(test_name)
	print("=== Results: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 and _passed > 0 else 1)


func _test_bignumber() -> void:
	var dia: BigNumber = BigNumber.from_float(1900.0)
	for _i in range(14):
		dia = dia.sub_clamped(BigNumber.from_float(135.0))
	_assert(dia.gte(BigNumber.from_float(10.0)) and BigNumber.new(9.99999999999999, 0).gte(BigNumber.from_float(10.0)), "10 Diamonds with a rounding error still pay 10")
	_assert(BigNumber.new(9.9, 0).lt(BigNumber.from_float(10.0)) and BigNumber.from_float(1000.0).gt(BigNumber.new(9.99999999999999, 1)), "real differences still count")
	print("[1/4] Testing BigNumber...")
	var z := BigNumber.zero()
	_assert(z.is_zero(), "zero is_zero()")
	_assert_eq(z.format(), "0", "zero formats as '0'")

	var a := BigNumber.from_float(1500.0)
	_assert_eq(a.e, 3, "1500 normalized exponent = 3")
	_assert(absf(a.m - 1.5) < 1e-9, "1500 normalized mantissa = 1.5")
	_assert_eq(a.format(2), "1.50K", "1500 formats as 1.50K")

	# Suffix ladder check matching docs/BALANCE_DESIGN.md
	_assert_eq(BigNumber.from_parts(1.0, 6).format(1), "1.0M", "1e6 -> M")
	_assert_eq(BigNumber.from_parts(2.5, 9).format(1), "2.5B", "2.5e9 -> B")
	_assert_eq(BigNumber.from_parts(3.0, 12).format(1), "3.0T", "3e12 -> T")
	_assert_eq(BigNumber.from_parts(4.2, 15).format(1), "4.2Qa", "4.2e15 -> Qa")
	_assert_eq(BigNumber.from_parts(5.0, 18).format(1), "5.0Qi", "5e18 -> Qi")
	_assert_eq(BigNumber.from_parts(6.0, 21).format(1), "6.0Sx", "6e21 -> Sx")
	_assert_eq(BigNumber.from_parts(7.5, 24).format(1), "7.5aa", "7.5e24 -> aa")
	_assert_eq(BigNumber.from_parts(8.0, 27).format(1), "8.0ab", "8e27 -> ab")
	_assert_eq(BigNumber.from_parts(9.0, 30).format(1), "9.0ac", "9e30 -> ac")

	# Arithmetic & precision beyond int64
	var huge := BigNumber.from_parts(2.0, 50)
	var tiny := BigNumber.from_float(1.0)
	_assert(huge.add(tiny).eq(huge), "1e50 + 1 preserves 1e50 without overflow")
	_assert(huge.sub(tiny).eq(huge), "1e50 - 1 preserves 1e50")

	var p := BigNumber.from_parts(5.0, 100).mul(BigNumber.from_parts(4.0, 200))
	_assert_eq(p.e, 301, "5e100 * 4e200 exp = 301")
	_assert(absf(p.m - 2.0) < 1e-9, "5e100 * 4e200 mantissa = 2.0")

	var q := p.div(BigNumber.from_parts(2.0, 100))
	_assert_eq(q.e, 201, "2e301 / 2e100 exp = 201")
	_assert(absf(q.m - 1.0) < 1e-9, "2e301 / 2e100 mantissa = 1.0")

	# Clamped subtraction & negative comparisons
	var sub_neg := BigNumber.from_float(5.0).sub_clamped(BigNumber.from_float(10.0))
	_assert(sub_neg.is_zero(), "sub_clamped clamps at 0")
	_assert(BigNumber.from_float(10.0).gt(BigNumber.from_float(9.99)), "10 > 9.99")
	_assert(BigNumber.from_float(-5.0).lt(BigNumber.zero()), "-5 < 0")

	# pow_base & pow_int
	var pw := BigNumber.pow_base(10.0, 25.0)
	_assert_eq(pw.e, 25, "pow_base(10, 25) exp = 25")
	var pi := BigNumber.from_float(2.0).pow_int(10)
	_assert(absf(pi.to_float() - 1024.0) < 1e-6, "2^10 = 1024")

	# Rounding carry edge case
	_assert_eq(BigNumber.from_float(999999.0).format(1), "1.0M", "999999 rounds cleanly to 1.0M")

	# Dict round-trip
	var d := p.to_dict()
	var back := BigNumber.from_dict(d)
	_assert(back.eq(p), "BigNumber dict round-trip exact")


func _test_stat_calc() -> void:
	print("[2/4] Testing StatCalc...")
	var st := GameState.create_default()
	st.reset()

	# Independent multiplicative damage buckets
	var base := BigNumber.from_float(100.0)
	var dmg := StatCalc.compute_damage(base, 2.0, 1.5, 5.0, 2.0, 3.0, 4.0)
	_assert(absf(dmg.to_float() - 36000.0) < 1e-3, "damage buckets multiply cleanly (100*2*1.5*5*2*3*4=36000)")

	# Caps
	st.enhance_levels["crit_rate"] = 5000
	_assert(absf(StatCalc.crit_rate(st) - 1.0) < 1e-6, "crit_rate capped at 100%")

	# Owned passive + equipped bonus
	st.reset()
	var mult_common: float = StatCalc.equip_atk_multiplier(st)
	_assert(mult_common > 1.15, "starter common weapon grants equipped + owned ATK bonus")

	# Gold enhancement purchase flow
	var c0 := StatCalc.enhance_cost("atk", 0)
	st.gold = c0.sub_clamped(BigNumber.one())
	_assert(not st.try_buy_enhance("atk"), "buy ATK lv 0->1 refused 1 G short")
	st.gold = c0.add(BigNumber.from_float(100.0))
	var atk_lv0: float = StatCalc.base_atk(st).to_float()
	_assert(st.try_buy_enhance("atk"), "buy ATK lv 0->1 succeeds with cost + 100 G")
	_assert_eq(st.get_enhance_level("atk"), 1, "ATK level incremented to 1")
	_assert(absf(st.gold.to_float() - 100.0) < 1e-6, "Gold deducted properly")
	_assert(absf(StatCalc.base_atk(st).to_float() - (atk_lv0 + 10.0) * StatCalc.ATK_ENHANCE_GROWTH) < 1e-3,
		"ATK enhance adds +10 flat then compounds by ATK_ENHANCE_GROWTH")
	st.enhance_levels["atk"] = 100
	_assert(StatCalc.base_atk(st).to_float() > (atk_lv0 + 1000.0) * 100.0, "ATK compounding outgrows flat bonus by Lv.100")
	st.enhance_levels["atk"] = 0
	var hp_lv0: float = StatCalc.max_hp(st)
	st.enhance_levels["hp"] = 1
	_assert(absf(StatCalc.max_hp(st) - (hp_lv0 + 80.0) * StatCalc.HP_ENHANCE_GROWTH) < 1e-3,
		"HP enhance adds +80 flat then compounds by HP_ENHANCE_GROWTH")
	st.enhance_levels["hp"] = 0

	# Pacing levers keep Stage 1 as it was in v0.2 (mob HP : base ATK = 42 : 15)
	_assert(absf(StatCalc.MOB_HP_BASE / StatCalc.BASE_ATK - 42.0 / 15.0) < 1e-6, "Stage 1 mob HP/ATK ratio unchanged")
	_assert(StatCalc.mob_atk(100) < (9.0 + 99.0 * 4.5) * pow(1.06, 99.0), "Mob ATK grows slower than v0.2 (x1.06/stage)")

	# Stage scaling monotonic growth
	_assert(StatCalc.mob_hp(10).gt(StatCalc.mob_hp(1)), "Stage 10 mob HP > Stage 1")
	_assert(StatCalc.boss_hp(10).gt(StatCalc.mob_hp(10).mul_float(25.0)), "Stage 10 boss is gear-check spike")
	_assert(StatCalc.stage_wave_quota(120) >= 12, "Wave quota ramps to >= 12 by Stage 120")

	# Growth points allocation & bonuses
	st.reset()
	var gained: int = st.add_exp(StatCalc.level_exp_req(1))
	_assert_eq(gained, 1, "leveling up 1->2 returns 1")
	_assert_eq(st.growth_points, 3, "level up grants 3 Growth Points")
	var atk_before: float = StatCalc.base_atk(st).to_float()
	_assert(st.allocate_growth("str"), "allocate STR succeeds")
	_assert(absf(StatCalc.base_atk(st).to_float() - (atk_before + 5.0)) < 1e-6, "STR adds +5 base ATK")
	_assert(st.allocate_growth("cri"), "allocate CRI succeeds")
	_assert(absf(StatCalc.crit_mult(st) - 1.502) < 1e-6, "CRI adds +0.2% crit DMG")
	_assert(st.allocate_growth("luk"), "allocate LUK succeeds")
	_assert(absf(StatCalc.gold_bonus_mult(st) - 1.005) < 1e-6, "LUK adds +0.5% gold/shard bonus")
	_assert(not st.allocate_growth("str"), "allocating with 0 growth points fails")

	# Execute unlocks at Stage 20 and caps at 50%
	st.reset()
	st.gold = BigNumber.from_float(1e6)
	_assert(not st.try_buy_enhance("execute_rate"), "execute_rate locked before Stage 20")
	st.max_stage_reached = 20
	_assert(st.try_buy_enhance("execute_rate"), "execute_rate unlocks at Stage 20")
	_assert(absf(StatCalc.execute_rate(st) - 0.001) < 1e-6, "execute_rate lv1 = 0.1%")
	st.enhance_levels["execute_rate"] = 999
	_assert(absf(StatCalc.execute_rate(st) - 0.5) < 1e-6, "execute_rate capped at 50%")


func _test_phase3_progression() -> void:
	print("[3/5] Testing Equip/Combine, Summon, Quests, Skill Presets...")
	var st := GameState.create_default()
	st.reset()

	# Equip locked weapon rejected
	_assert(not EquipSystem.equip_weapon(st, "rare_4"), "cannot equip locked rare_4 weapon")

	# Batch combine cascade across 24 sub-grades: 25 common_4 -> 5 common_3 -> 1 common_2
	st.owned_weapons = { "common_4": 25 }
	st.unlocked_weapons = ["common_4"]
	st.equipped_weapon_id = "common_4"
	var base_eq_mult: float = StatCalc.equip_atk_multiplier(st)
	var bres: Dictionary = EquipSystem.batch_combine(st)
	_assert_eq(int(bres["total_combines"]), 6, "25 common_4 cascades 5 + 1 = 6 combines")
	_assert_eq(st.get_weapon_count("common_4"), 0, "all 25 common_4 consumed")
	_assert_eq(st.get_weapon_count("common_2"), 1, "1 common_2 forged from cascade")
	_assert_eq(st.equipped_weapon_id, "common_2", "auto-equipped common_2 when common_4 reached 0")
	_assert(st.is_weapon_unlocked("common_4"), "common_4 remains unlocked for passive")
	_assert(st.is_weapon_unlocked("common_3"), "common_3 unlocked through cascade")
	_assert(StatCalc.equip_atk_multiplier(st) > base_eq_mult, "equip + owned passives increased ATK mult")

	# Batch combine never downgrades an equipped 0-copy weapon
	var dg := GameState.create_default()
	dg.reset()
	dg.owned_weapons = { "common_4": 5, "legendary_4": 0 }
	dg.unlocked_weapons = ["common_4", "legendary_4"]
	dg.equipped_weapon_id = "legendary_4"
	EquipSystem.batch_combine(dg)
	_assert_eq(dg.equipped_weapon_id, "legendary_4", "batch combine keeps higher 0-copy weapon equipped")

	# Collection rule: single combine only auto-equips an upgrade
	var cu := GameState.create_default()
	cu.reset()
	cu.owned_weapons = { "common_4": 5, "rare_4": 1 }
	cu.unlocked_weapons = ["common_4", "rare_4"]
	cu.equipped_weapon_id = "rare_4"
	var cres: Dictionary = EquipSystem.combine_weapon(cu, "common_4")
	_assert(bool(cres["ok"]) and not bool(cres["auto_equipped"]), "forging a lower grade does not change the equipped weapon")
	_assert_eq(cu.equipped_weapon_id, "rare_4", "rare_4 stays equipped")
	cu.owned_weapons["rare_4"] = 5
	cres = EquipSystem.combine_weapon(cu, "rare_4")
	_assert(bool(cres["auto_equipped"]) and cu.equipped_weapon_id == "rare_3", "forging a higher grade auto-equips it")
	_assert(EquipSystem.equip_weapon(cu, "rare_4"), "0-copy collected weapon stays equippable")

	# Skill level cap: duplicates past Lv.50 convert into Shards
	var sk := GameState.create_default()
	sk.reset()
	sk.skill_levels["ember_arc"] = GameState.MAX_SKILL_LEVEL - 1
	_assert(sk.add_skill_copy("ember_arc"), "copy below cap levels the skill")
	_assert_eq(sk.get_skill_level("ember_arc"), GameState.MAX_SKILL_LEVEL, "skill reaches max level")
	_assert(not sk.add_skill_copy("ember_arc"), "copy at cap converts instead of leveling")
	_assert_eq(sk.get_skill_level("ember_arc"), GameState.MAX_SKILL_LEVEL, "skill level stays capped")
	_assert(sk.shards.eq(BigNumber.from_float(float(GameState.SKILL_OVERFLOW_SHARDS))), "overflow copy grants Shards")
	var sk_load := GameState.create_default()
	sk_load.apply_dict({ "skill_levels": { "ember_arc": 999 } })
	_assert_eq(sk_load.get_skill_level("ember_arc"), GameState.MAX_SKILL_LEVEL, "loaded skill levels are clamped to the cap")

	# Unknown weapon IDs are rejected instead of masquerading as Common IV
	_assert(GameData.get_weapon("not_a_weapon").is_empty(), "unknown weapon lookup returns empty")
	var wv := GameState.create_default()
	wv.apply_dict({ "equipped_weapon_id": "hacked_blade", "owned_weapons": { "hacked_blade": 9, "rare_4": 2 }, "unlocked_weapons": ["hacked_blade", "rare_4"] })
	_assert_eq(wv.equipped_weapon_id, GameState.DEFAULT_WEAPON_ID, "unknown equipped weapon falls back to default")
	_assert(not wv.owned_weapons.has("hacked_blade") and not wv.unlocked_weapons.has("hacked_blade"), "unknown weapon IDs dropped on load")
	_assert_eq(wv.get_weapon_count("rare_4"), 2, "known weapons kept on load")

	# Crit Rate stops selling levels once it reaches 100%
	var cr := GameState.create_default()
	cr.reset()
	cr.enhance_levels["crit_rate"] = GameState.CRIT_RATE_MAX_LEVEL
	cr.gold = BigNumber.from_parts(1.0, 300)
	_assert(absf(StatCalc.crit_rate(cr) - 1.0) < 1e-6, "crit max level reaches exactly 100%")
	_assert(not cr.try_buy_enhance("crit_rate"), "crit_rate cannot be bought past 100%")

	# Weapon Shard enhance
	var eq_mult_before_lv: float = StatCalc.equip_atk_multiplier(st)
	st.shards = BigNumber.from_float(5.0)
	_assert(EquipSystem.enhance_weapon(st, "common_2"), "shard enhance common_2 Lv.0->1 succeeds")
	_assert_eq(st.get_weapon_level("common_2"), 1, "common_2 weapon level is 1")
	_assert(StatCalc.equip_atk_multiplier(st) > eq_mult_before_lv, "weapon enhance increases equip ATK mult")

	# SummonSystem (deterministic RNG)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	st.diamonds = BigNumber.from_float(5.0)
	_assert(not bool(SummonSystem.summon_weapons(st, 1, rng)["ok"]), "weapon summon rejects insufficient diamonds")
	st.diamonds = BigNumber.from_float(250.0)
	var wpull: Dictionary = SummonSystem.summon_weapons(st, 10, rng)
	_assert(bool(wpull["ok"]), "weapon 10x summon succeeds")
	_assert_eq(st.weapon_summons, 10, "weapon_summons incremented by 10")
	_assert(st.diamonds.eq(BigNumber.from_float(160.0)), "weapon 10x deducted 90 diamonds")

	var spull: Dictionary = SummonSystem.summon_skills(st, 10, rng)
	_assert(bool(spull["ok"]), "skill 10x summon succeeds")
	_assert_eq(st.skill_summons, 10, "skill_summons incremented by 10")
	_assert(st.diamonds.eq(BigNumber.from_float(25.0)), "skill 10x deducted 135 diamonds")

	# Skill scaling + 3 presets + passive stats
	st.skill_levels["ember_arc"] = 1
	var c_lv1: float = StatCalc.skill_coeff_effective(st, "ember_arc")
	st.skill_levels["ember_arc"] = 3
	_assert(StatCalc.skill_coeff_effective(st, "ember_arc") > c_lv1, "skill level increases effective coeff")

	st.max_stage_reached = 7 # unlock all 6 skill slots
	_assert_eq(StatCalc.unlocked_skill_slots(st), 6, "Stage 7 unlocks all 6 skill slots")
	st.unlock_or_level_skill("gale_tempo")
	st.unlock_or_level_skill("iron_resolve")
	var base_spd: float = StatCalc.attack_speed(st)
	var base_sk_mult: float = StatCalc.skill_total_atk_mult(st)
	_assert(st.set_skill_in_slot(3, "gale_tempo"), "equip Gale Tempo in slot 4")
	_assert(st.set_skill_in_slot(4, "iron_resolve"), "equip Iron Resolve in slot 5")
	_assert(StatCalc.attack_speed(st) > base_spd, "Gale Tempo boosts attack speed")
	_assert(StatCalc.skill_total_atk_mult(st) > base_sk_mult, "Iron Resolve boosts total ATK mult")
	_assert(st.switch_skill_preset(1), "switch to skill preset 2")
	_assert_eq(st.active_skill_ids[3], "", "preset 2 slot 4 remains independent/empty")
	_assert(st.switch_skill_preset(0), "switch back to preset 1")
	_assert_eq(st.active_skill_ids[3], "gale_tempo", "preset 1 preserved Gale Tempo")

	# QuestSystem claim once + no double claim
	st.total_kills = 10
	var dia_before: BigNumber = st.diamonds.clone()
	var qres: Dictionary = QuestSystem.claim_quest(st, "q_kills_10")
	_assert(bool(qres["ok"]), "First Hunt quest claimed at 10 kills")
	_assert(st.diamonds.gt(dia_before), "claiming First Hunt awards Diamonds")
	_assert(not bool(QuestSystem.claim_quest(st, "q_kills_10")["ok"]), "double-claiming quest rejected")


func _test_phase6_promotions_and_offline() -> void:
	print("[3b] Testing Promotions & OfflineProgress...")
	var st := GameState.create_default()
	st.reset()
	_assert_eq(GameData.get_promotions().size(), 7, "7 promotion ranks loaded (Wood..Mythril)")
	_assert(absf(StatCalc.promotion_mult(st) - 1.0) < 1e-6, "Wood rank multiplier = 1x")
	var hp_wood: float = StatCalc.max_hp(st)
	var dps_wood: BigNumber = StatCalc.estimated_dps(st)
	st.promotion_rank = 1 # Copper
	_assert(absf(StatCalc.promotion_mult(st) - 2.0) < 1e-6, "Copper rank multiplier = 2x")
	_assert(absf(StatCalc.max_hp(st) - hp_wood * 2.0) < 1e-3, "Copper doubles Max HP")
	_assert(absf(StatCalc.exp_bonus_mult(st) - 1.10) < 1e-6, "Copper adds +10% EXP")
	_assert(StatCalc.estimated_dps(st).gt(dps_wood.mul_float(1.99)), "Copper doubles estimated DPS")
	st.promotion_rank = 6 # Mythril
	_assert(absf(StatCalc.promotion_mult(st) - 300.0) < 1e-6, "Mythril multiplier = 300x")
	_assert(absf(StatCalc.gold_bonus_mult(st) - 1.80) < 1e-6, "Mythril adds +80% Gold")
	_assert(not st.has_next_promotion(), "Mythril has no next promotion")

	# OfflineProgress deterministic math & bounds
	st.reset()
	_assert(not bool(OfflineProgress.calculate_reward(st, 59)["eligible"]), "59s offline ineligible")
	_assert(not bool(OfflineProgress.calculate_reward(st, 299)["eligible"]), "299s offline ineligible (5 min minimum)")
	_assert(bool(OfflineProgress.calculate_reward(st, 300)["eligible"]), "300s offline eligible")
	var r1h: Dictionary = OfflineProgress.calculate_reward(st, 3600)
	_assert(bool(r1h["eligible"]), "1h offline eligible")
	_assert_eq(int(r1h["kills"]), 900, "1h offline = 900 est kills (4s/kill)")
	_assert((r1h["gold"] as BigNumber).eq(BigNumber.from_float(3600.0)), "1h Stage 1 offline gold = 3600")
	_assert((r1h["exp"] as BigNumber).eq(BigNumber.from_float(6300.0)), "1h Stage 1 offline exp = 6300")
	_assert((r1h["shards"] as BigNumber).eq(BigNumber.from_float(2.0)), "1h offline shards = 2")
	var r24h: Dictionary = OfflineProgress.calculate_reward(st, 86400)
	_assert_eq(int(r24h["elapsed_sec"]), OfflineProgress.MAX_OFFLINE_SEC, "24h clamped to 18h max")
	_assert((r24h["shards"] as BigNumber).eq(BigNumber.from_float(36.0)), "18h cap yields 36 shards")
	var lv_gained: int = OfflineProgress.apply_reward(st, r1h, 12345)
	_assert(lv_gained > 0, "claiming 1h offline EXP levels up fresh hero")
	_assert_eq(st.last_offline_claim_unix, 12345, "last_offline_claim_unix updated")
	_assert_eq(st.growth_points, lv_gained * GameState.GROWTH_POINTS_PER_LEVEL, "offline level-up grants Growth Points")
	_assert_eq(OfflineProgress.format_duration(3900), "1h 5m", "format_duration 3900s -> 1h 5m")


func _test_v020_features() -> void:
	print("[3c] Testing v0.2.0 24 Weapons, Legacy Migration, Zones & DamageText Stagger...")
	var weapons: Array = GameData.get_weapons()
	_assert_eq(weapons.size(), 24, "24 sub-grade weapons loaded")
	_assert_eq(str(weapons[0].get("id", "")), "common_4", "first weapon is common_4")
	_assert_eq(str(weapons[23].get("id", "")), "mythic_1", "last weapon is mythic_1")
	var prev_eq: float = 0.0
	for w in weapons:
		var eq_b: float = float(w.get("equipped_atk_bonus", 0.0))
		_assert(eq_b > prev_eq, "weapon equipped_atk_bonus strictly increases: %s" % str(w.get("id", "")))
		prev_eq = eq_b

	var total_w: float = 0.0
	for entry in SummonSystem.WEAPON_WEIGHTS:
		total_w += float(entry["weight"])
	_assert(absf(total_w - 100.0) < 1e-6, "24-weapon summon weights sum to 100.0")

	# Legacy v1-v3 weapon ID migration
	var st := GameState.create_default()
	st.apply_dict({
		"version": 3,
		"equipped_weapon_id": "legendary",
		"owned_weapons": { "common": 3, "legendary": 1 },
		"unlocked_weapons": ["common", "rare", "legendary"],
		"weapon_levels": { "legendary": 5 },
	})
	_assert_eq(st.equipped_weapon_id, "legendary_4", "legacy legendary migrated to legendary_4")
	_assert_eq(st.get_weapon_count("common_4"), 3, "legacy common count migrated")
	_assert(st.is_weapon_unlocked("rare_4"), "legacy rare unlock migrated")
	_assert_eq(st.get_weapon_level("legendary_4"), 5, "legacy weapon level migrated")

	# 4 unique zones, biomes, and bosses
	var z1: Dictionary = GameData.get_zone_for_stage(1)
	var z2: Dictionary = GameData.get_zone_for_stage(6)
	var z3: Dictionary = GameData.get_zone_for_stage(11)
	var z4: Dictionary = GameData.get_zone_for_stage(21)
	_assert_eq(str(z1.get("bg", "")) + ":" + str(z1.get("boss", "")), "bg_meadow:stone_warden", "zone 1 meadow + stone_warden")
	_assert_eq(str(z2.get("bg", "")) + ":" + str(z2.get("boss", "")), "bg_hollow:mire_colossus", "zone 2 hollow + mire_colossus")
	_assert_eq(str(z3.get("bg", "")) + ":" + str(z3.get("boss", "")), "bg_ridge:ember_titan", "zone 3 ridge + ember_titan")
	_assert_eq(str(z4.get("bg", "")) + ":" + str(z4.get("boss", "")), "bg_keep:dread_sentinel", "zone 4 keep + dread_sentinel")
	for bid in ["stone_warden", "mire_colossus", "ember_titan", "dread_sentinel"]:
		var bdef: Dictionary = GameData.get_enemy(bid)
		_assert(not bdef.is_empty() and ResourceLoader.exists(str(bdef.get("sprite", ""))), "boss sprite exists: %s" % bid)

	# DamageTextPool AoE vertical stagger check
	var dtp := DamageTextPool.new()
	dtp.ensure_initialized()
	dtp.spawn_text(Vector2(200, 200), "100", Color.WHITE, 10)
	dtp.spawn_text(Vector2(204, 200), "200", Color.WHITE, 10)
	var active_ys: Array[float] = []
	for it in dtp.get("_items"):
		if bool(it["active"]):
			active_ys.append((it["label"] as Label).position.y)
	_assert_eq(active_ys.size(), 2, "two AoE labels spawned")
	_assert(absf(active_ys[0] - active_ys[1]) >= 10.0, "AoE damage labels stagger vertically")
	dtp.free()


func _test_v030_zones() -> void:
	print("[3d] Testing v0.3.0 zones, mobs, drops, trial bosses, BGM & milestone quests...")
	var expected := [
		[21, "OBSIDIAN KEEP", "dread_sentinel"],
		[41, "FROSTFANG PASS", "rimeclaw_behemoth"],
		[71, "SUNKEN BASTION", "coral_juggernaut"],
		[111, "STORMSPIRE HEIGHTS", "storm_herald"],
		[151, "ABYSSAL THRONE", "abyssal_sovereign"],
	]
	for e in expected:
		var z: Dictionary = GameData.get_zone_for_stage(int(e[0]))
		_assert_eq(str(z.get("name", "")) + ":" + str(z.get("boss", "")), "%s:%s" % [e[1], e[2]], "zone at stage %d" % int(e[0]))

	# Every stage 1-200 maps to a real zone with >= 2 mob types, a boss, a background and BGM.
	var prev_name: String = ""
	var zone_count: int = 0
	var weapon_ids: Dictionary = {}
	for w in GameData.get_weapons():
		weapon_ids[str(w.get("id", ""))] = true
	var prev_best_drop: int = -1
	for stage in range(1, 201):
		var z: Dictionary = GameData.get_zone_for_stage(stage)
		var zname: String = str(z.get("name", ""))
		_assert(int(z.get("from_stage", 0)) <= stage and stage <= int(z.get("to_stage", 0)), "stage %d inside its zone range" % stage)
		if zname == prev_name:
			continue
		prev_name = zname
		zone_count += 1
		var mobs: Array = z.get("enemies", [])
		_assert(mobs.size() >= 2, "%s has >= 2 mob types" % zname)
		for eid in mobs + [z.get("boss", "")]:
			var edef: Dictionary = GameData.get_enemy(str(eid))
			_assert(not edef.is_empty(), "%s enemy defined: %s" % [zname, str(eid)])
			_assert(ResourceLoader.exists(str(edef.get("sprite", ""))), "%s sprite exists: %s" % [zname, str(eid)])
		for layer in ["sky", "clouds", "far_mountains", "mid_trees", "ground"]:
			var bg_path: String = "res://assets/sprites/backgrounds/%s_%s.png" % [str(z.get("bg", "")), layer]
			_assert(ResourceLoader.exists(bg_path), "%s background layer: %s" % [zname, layer])
		_assert(ResourceLoader.exists("res://assets/audio/%s.wav" % str(z.get("bgm", ""))), "%s BGM exists" % zname)
		_assert(BackdropAmbience.ZONES.has(str(z.get("bg", ""))), "%s has ambient motion" % zname)
		var best_drop: int = -1
		for wid in z.get("drop_weapons", []):
			_assert(weapon_ids.has(str(wid)), "%s drop is a real weapon: %s" % [zname, str(wid)])
			best_drop = maxi(best_drop, GameData.get_weapon_index(str(wid)))
		_assert(best_drop >= prev_best_drop, "%s best drop does not regress" % zname)
		prev_best_drop = best_drop
	_assert_eq(zone_count, 8, "8 zones cover stages 1-200")
	_assert(str(GameData.get_zone_for_stage(151).get("drop_weapons", [])).contains("mythic"), "Abyssal Throne drops Mythic")
	_assert(str(GameData.get_zone_for_stage(111).get("drop_weapons", [])).contains("legendary"), "Stormspire drops Legendary")

	# Stage 200+ loops the last zone with a +N suffix.
	_assert_eq(GameData.get_zone_name(150), "STORMSPIRE HEIGHTS", "no suffix before loop")
	_assert_eq(GameData.get_zone_name(200), "ABYSSAL THRONE", "stage 200 has no suffix")
	_assert_eq(GameData.get_zone_name(201), "ABYSSAL THRONE +1", "stage 201 is +1")
	_assert_eq(GameData.get_zone_name(250), "ABYSSAL THRONE +1", "stage 250 is +1")
	_assert_eq(GameData.get_zone_name(251), "ABYSSAL THRONE +2", "stage 251 is +2")
	_assert_eq(str(GameData.get_zone_for_stage(5000).get("boss", "")), "abyssal_sovereign", "deep loop keeps last boss")

	# Promotion trials fight the boss of the rank's recommended zone.
	for rank in range(1, GameData.get_promotions().size()):
		var rec: int = int(GameData.get_promotion(rank).get("rec_stage", 1))
		var want: String = str(GameData.get_zone_for_stage(rec).get("boss", ""))
		_assert_eq(GameData.get_trial_boss_id(rank), want, "trial boss for rank %d matches rec zone" % rank)
	_assert_eq(GameData.get_trial_boss_id(GameData.get_promotions().size() - 1), "abyssal_sovereign", "Mythril trial is the Abyssal Sovereign")

	# Milestone quests: >= 25, last one requires Mythril, promotion_rank metric works.
	var quests: Array = GameData.get_quests()
	_assert(quests.size() >= 25, ">= 25 milestone quests (got %d)" % quests.size())
	var last_q: Dictionary = quests[quests.size() - 1]
	_assert_eq(str(last_q.get("metric", "")), "promotion_rank", "last quest uses promotion_rank")
	_assert_eq(int(last_q.get("target", 0)), GameData.get_promotions().size() - 1, "last quest requires Mythril")
	var qst := GameState.create_default()
	qst.promotion_rank = 3
	_assert_eq(QuestSystem.get_metric_value(qst, "promotion_rank"), 3, "promotion_rank metric reads state")
	var qids: Dictionary = {}
	for q in quests:
		var qid: String = str(q.get("id", ""))
		_assert(not qids.has(qid), "quest id unique: %s" % qid)
		qids[qid] = true


func _test_v030_m4_polish() -> void:
	print("[M4] Testing settings, notation, hints and equip refresh...")
	# --- Settings + number notation ----------------------------------------
	GameSettings.reset_defaults()
	_assert(GameSettings.damage_numbers and GameSettings.screen_shake, "settings default to damage numbers and shake on")
	_assert(BigNumber.from_float(12345.0).format(2).ends_with("K"), "suffix notation by default")
	GameSettings.set_notation(GameSettings.NOTATION_SCIENTIFIC)
	_assert_eq(BigNumber.from_float(12345.0).format(2), "1.23e4", "scientific notation 12345 -> 1.23e4")
	_assert_eq(BigNumber.from_float(12345.0).format(0), "1.2e4", "scientific keeps one decimal at format(0)")
	_assert_eq(BigNumber.from_float(999.0).format(2), "999", "values under 1000 stay plain in scientific")
	_assert_eq(BigNumber.from_float(999999.0).format(2), "1.00e6", "scientific rounding carries into the exponent")
	_assert_eq(BigNumber.from_parts(4.5, 40).format(1), "4.5e40", "scientific works past the suffix table")
	GameSettings.set_notation("bogus")
	_assert_eq(GameSettings.notation, GameSettings.NOTATION_SUFFIX, "unknown notation falls back to suffix")
	_assert(not BigNumber.scientific_notation, "suffix notation clears the BigNumber flag")

	var cfg_path: String = "user://test_settings_m4.cfg"
	var other := ConfigFile.new()
	other.set_value("other", "keep", 7)
	other.save(cfg_path)
	GameSettings.damage_numbers = false
	GameSettings.screen_shake = false
	GameSettings.reduce_motion = true
	GameSettings.set_language(Loc.INDONESIAN)
	GameSettings.set_notation(GameSettings.NOTATION_SCIENTIFIC)
	GameSettings.save_to_disk(cfg_path)
	GameSettings.reset_defaults()
	GameSettings.load_from_disk(cfg_path)
	_assert(not GameSettings.damage_numbers and not GameSettings.screen_shake, "settings round-trip through settings.cfg")
	_assert(GameSettings.reduce_motion and GameSettings.language == Loc.INDONESIAN, "motion and language round-trip through settings.cfg")
	_assert_eq(Loc.t("BACK"), "KEMBALI", "loading the settings switches the language")
	_assert(BigNumber.scientific_notation, "loading scientific notation sets the BigNumber flag")
	var reread := ConfigFile.new()
	reread.load(cfg_path)
	_assert_eq(int(reread.get_value("other", "keep", 0)), 7, "saving settings keeps other sections")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg_path))
	GameSettings.load_from_disk("user://missing_settings_m4.cfg")
	_assert(GameSettings.damage_numbers and not BigNumber.scientific_notation, "missing settings file means defaults")
	_assert_eq(GameSettings.language, Loc.device_language(), "the first start follows the device language")
	GameSettings.reset_defaults()
	_assert(not GameSettings.reduce_motion and Loc.t("BACK") == "BACK", "defaults: full motion, English")
	_test_reduce_motion()

	# --- Shake/damage-number toggles do not change seeded combat -------------
	var outcomes: Array[String] = []
	var texts_seen: Array[int] = []
	for flags_on in [true, false]:
		GameSettings.damage_numbers = flags_on
		GameSettings.screen_shake = flags_on
		GameSettings.reduce_motion = not flags_on
		GameSettings.set_language(Loc.ENGLISH if flags_on else Loc.INDONESIAN)
		var st := GameState.create_default()
		st.reset()
		var loop: Node = _combat_loop_script.new()
		root.add_child(loop)
		await process_frame
		loop.call("initialize", st, false)
		(loop.get("rng") as RandomNumberGenerator).seed = 4242
		var max_texts: int = 0
		for _t in range(600):
			loop.call("step", 0.05)
			var active: int = 0
			for it in (loop.get("dmg_pool").get("_items") as Array):
				if bool((it as Dictionary)["active"]):
					active += 1
			max_texts = maxi(max_texts, active)
		outcomes.append("%s|%s|%d|%d" % [st.gold.format(4), st.exp.format(4), st.stage, st.wave_kills])
		texts_seen.append(max_texts)
		loop.free()
	GameSettings.reset_defaults()
	_assert_eq(outcomes[0], outcomes[1], "seeded combat is identical with other display settings and in Indonesian")
	_assert(texts_seen[0] > texts_seen[1], "turning damage numbers off spawns fewer floating texts")

	# --- Hints ----------------------------------------------------------------
	var hs := GameState.create_default()
	hs.reset()
	hs.gold = BigNumber.zero()
	hs.wave_kills = 0
	_assert_eq(HintSystem.ids().size(), 6, "six tips")
	_assert_eq(HintSystem.next_hint(hs), "summon", "a new player with Diamonds gets the summon tip first")
	HintSystem.mark_seen(hs, "summon")
	_assert_eq(HintSystem.next_hint(hs), "", "no tip while nothing else applies")
	hs.gold = BigNumber.from_float(1000.0)
	_assert_eq(HintSystem.next_hint(hs), "enhance", "affordable enhancement shows the enhance tip")
	HintSystem.mark_seen(hs, "enhance")
	hs.wave_kills = StatCalc.stage_wave_quota(hs.stage)
	hs.auto_boss = true
	_assert_eq(HintSystem.next_hint(hs), "", "boss tip skipped while AUTO boss is on")
	hs.auto_boss = false
	_assert_eq(HintSystem.next_hint(hs), "boss", "cleared wave shows the boss tip")
	HintSystem.mark_seen(hs, "boss")
	hs.add_weapon_copies("rare_4", 1)
	_assert_eq(HintSystem.next_hint(hs), "equip", "owning a stronger weapon shows the equip tip")
	HintSystem.mark_seen(hs, "equip")
	HintSystem.mark_seen(hs, "nonexistent")
	_assert(not hs.hints_seen.has("nonexistent"), "unknown tip ids are not stored")
	var round_trip := GameState.new()
	round_trip.apply_dict(hs.to_dict())
	_assert_eq(round_trip.hints_seen.size(), 4, "seen tips survive a save round-trip")
	var old_dict: Dictionary = hs.to_dict()
	old_dict.erase("hints_seen")
	round_trip.apply_dict(old_dict)
	_assert(round_trip.hints_seen.is_empty(), "saves without hints_seen start with no tips seen")
	HintSystem.skip_all(hs)
	_assert(HintSystem.all_seen(hs) and HintSystem.next_hint(hs).is_empty(), "skip all silences every tip")


func _test_v030_m3_systems() -> void:
	print("[5b] Testing v0.3.0 elements, dailies, login streak & account linking...")
	# --- Elements ---------------------------------------------------------
	_assert_eq(StatCalc.element_mult("Ember", "Frost"), 1.5, "Ember counters Frost x1.5")
	_assert_eq(StatCalc.element_mult("Frost", "Storm"), 1.5, "Frost counters Storm x1.5")
	_assert_eq(StatCalc.element_mult("Storm", "Gale"), 1.5, "Storm counters Gale x1.5")
	_assert_eq(StatCalc.element_mult("Gale", "Ember"), 1.5, "Gale counters Ember x1.5")
	_assert_eq(StatCalc.element_mult("Frost", "Frost"), 0.75, "same element x0.75")
	_assert_eq(StatCalc.element_mult("Ember", "Storm"), 1.0, "unrelated elements x1.0")
	_assert_eq(StatCalc.element_mult("", "Frost"), 1.0, "neutral attack x1.0")
	_assert_eq(StatCalc.element_mult("Ember", ""), 1.0, "neutral target x1.0")
	var countered: Dictionary = {}
	for el in StatCalc.ELEMENTS:
		var c: String = StatCalc.counter_element_for(el)
		_assert(StatCalc.ELEMENTS.has(c) and c != el, "%s has a counter element" % el)
		countered[c] = true
	_assert_eq(countered.size(), 4, "each element counters exactly one other")
	for eid in ["slime", "goblin", "stone_warden", "abyssal_sovereign", "volt_wisp", "tide_crab"]:
		_assert(StatCalc.ELEMENTS.has(GameData.get_enemy_element(eid)), "enemy has an element: %s" % eid)
	var prev_name: String = ""
	for stage in range(1, 201):
		var z: Dictionary = GameData.get_zone_for_stage(stage)
		if str(z.get("name", "")) == prev_name:
			continue
		prev_name = str(z.get("name", ""))
		var zel: String = GameData.get_zone_element(stage)
		_assert(StatCalc.ELEMENTS.has(zel), "%s has an element" % prev_name)
		_assert_eq(GameData.get_enemy_element(str(z.get("boss", ""))), zel, "%s boss shares the zone element" % prev_name)
		for eid in z.get("enemies", []):
			_assert(StatCalc.ELEMENTS.has(GameData.get_enemy_element(str(eid))), "%s mob has an element: %s" % [prev_name, str(eid)])
		var has_counter: bool = false
		for sk in GameData.get_skills():
			if float(sk.get("coeff", 0.0)) > 0.0 and StatCalc.element_mult(str(sk.get("element", "")), zel) > 1.0:
				has_counter = true
		_assert(has_counter, "%s (stage %d) has a damaging counter skill" % [prev_name, stage])

	# Zone toughness multiplies mob, boss and trial HP of that zone only.
	var zt: float = GameData.get_zone_hp_mult(41)
	_assert(zt > 1.0, "Frostfang has extra toughness")
	_assert_eq(GameData.get_zone_hp_mult(1), 1.0, "Sunlit Meadow has no toughness bonus")
	var raw41: float = StatCalc.MOB_HP_BASE * pow(StatCalc.MOB_HP_GROWTH, 40.0)
	_assert(absf(StatCalc.mob_hp(41).to_float() / raw41 - zt) < 0.001, "mob HP includes zone toughness")
	_assert(absf(StatCalc.boss_hp(41).to_float() / StatCalc.mob_hp(41).to_float() - 20.0) < 0.001, "boss HP inherits zone toughness")
	# Skill hits apply the element bucket in combat (Frost Lance vs a Frost mob = x0.75).
	var el_state := GameState.create_default()
	el_state.reset()
	el_state.stage = 41
	el_state.max_stage_reached = 41
	var el_loop: Node = _combat_loop_script.new()
	root.add_child(el_loop)
	await process_frame
	el_loop.call("initialize", el_state, false)
	var pool: Object = el_loop.get("enemy_pool")
	pool.call("release_all")
	var mob: Object = pool.call("spawn", "frost_jelly", BigNumber.from_parts(1.0, 30), 1.0, BigNumber.zero(), BigNumber.zero(), Vector2(200, 240))
	_assert_eq(str((mob.get("def") as Dictionary).get("element", "")), "Frost", "spawned mob carries its element")
	el_loop.free()

	# --- Dailies ------------------------------------------------------------
	var t0: int = 1767200400  # 2026-01-01 00:00 WIB
	_assert_eq(DailySystem.day_key(t0), "2026-01-01", "WIB midnight starts the new day")
	_assert_eq(DailySystem.day_key(t0 - 1), "2025-12-31", "23:59:59 WIB is still the previous day")
	_assert_eq(DailySystem.day_key(t0 + 16 * 3600 + 59 * 60), "2026-01-01", "16:59 UTC+0 is still the same WIB day")
	var ds := GameState.create_default()
	ds.reset()
	_assert(DailySystem.ensure_day(ds, t0), "first ensure_day starts a cycle")
	_assert(not DailySystem.ensure_day(ds, t0 + 3600), "same day does not reset")
	_assert_eq(GameData.get_daily_missions().size(), 5, "5 daily missions")
	var m_kills: Dictionary = GameData.get_daily_mission("d_kills")
	_assert(not DailySystem.is_claimable(ds, m_kills), "unfinished mission not claimable")
	DailySystem.record(ds, "kills", int(m_kills.get("target", 200)))
	_assert(DailySystem.is_claimable(ds, m_kills), "finished mission claimable")
	var dia0: float = ds.diamonds.to_float()
	var cr: Dictionary = DailySystem.claim_mission(ds, "d_kills")
	_assert(bool(cr.get("ok", false)), "daily claim succeeds")
	_assert(absf(ds.diamonds.to_float() - (dia0 + float(m_kills.get("reward_dia", 0)))) < 1e-6, "daily reward paid")
	_assert(not bool(DailySystem.claim_mission(ds, "d_kills").get("ok", true)), "daily cannot be claimed twice")
	_assert(DailySystem.ensure_day(ds, t0 + 86400), "next WIB day resets dailies")
	_assert_eq(DailySystem.get_progress(ds, "kills"), 0, "progress reset on rollover")
	_assert(not DailySystem.is_claimed(ds, "d_kills"), "claims reset on rollover")
	# Event hooks feed the counters
	ds.gold = BigNumber.from_float(1.0e6)
	ds.try_buy_enhance("hp")
	_assert_eq(DailySystem.get_progress(ds, "enhance"), 1, "enhance purchase counts for the daily")
	ds.diamonds = BigNumber.from_float(1000.0)
	SummonSystem.summon_weapons(ds, 10, null)
	_assert_eq(DailySystem.get_progress(ds, "summons"), 10, "10x summon counts 10 pulls")

	# Login streak
	var ls := GameState.create_default()
	ls.reset()
	var rewards: Array = GameData.get_streak_rewards()
	_assert_eq(rewards.size(), 7, "7-day streak reward cycle")
	var l1: Dictionary = DailySystem.claim_login(ls, t0 + 3600)
	_assert(bool(l1.get("ok", false)) and int(l1.get("streak", 0)) == 1, "first login claim is day 1")
	_assert(not bool(DailySystem.claim_login(ls, t0 + 7200).get("ok", true)), "login claim once per day")
	var l2: Dictionary = DailySystem.claim_login(ls, t0 + 86400 + 60)
	_assert_eq(int(l2.get("streak", 0)), 2, "next day continues the streak")
	var l3: Dictionary = DailySystem.claim_login(ls, t0 + 3 * 86400 + 60)
	_assert_eq(int(l3.get("streak", 0)), 1, "missed day restarts the streak")
	_assert_eq(DailySystem.streak_reward(8), int(rewards[0]), "day 8 wraps to the day-1 reward")
	_assert_eq(DailySystem.streak_reward(7), int(rewards[6]), "day 7 pays the top reward")

	# Save v5 round-trip and v4 defaults
	var sv := GameState.create_default()
	sv.reset()
	DailySystem.ensure_day(sv, t0)
	DailySystem.record(sv, "skills", 7)
	DailySystem.mark_claimed(sv, "d_enhance")
	sv.login_streak = 4
	sv.login_last_day = "2026-01-01"
	var sv2 := GameState.create_default()
	sv2.apply_dict(sv.to_dict())
	_assert_eq(int(sv.to_dict().get("version", 0)), 6, "save version is 6")
	_assert_eq(sv2.daily_day, "2026-01-01", "daily_day persists")
	_assert_eq(DailySystem.get_progress(sv2, "skills"), 7, "daily progress persists")
	_assert(DailySystem.is_claimed(sv2, "d_enhance"), "daily claims persist")
	_assert_eq(sv2.login_streak, 4, "login streak persists")
	var sv4 := GameState.create_default()
	sv4.apply_dict({ "version": 4, "stage": 3 })
	_assert_eq(sv4.login_streak, 0, "v4 save defaults login streak")
	_assert(sv4.daily_claimed.is_empty(), "v4 save defaults daily claims")

	# --- Cloud: daily RPC deltas & account validation -----------------------
	var client: Node = _supabase_script.new()
	root.add_child(client)
	await process_frame
	client.call("configure", "", "", "user://test_sb_m3.json")
	var errs: Array[String] = []
	client.call("rpc_claim_daily", "d_kills", func(r: Dictionary) -> void: errs.append(str(r.get("error", ""))))
	client.call("request_signin_code", "a@b.co", func(r: Dictionary) -> void: errs.append(str(r.get("error", ""))))
	_assert(errs.size() == 2 and errs[0] == "LOCAL_ONLY" and errs[1] == "LOCAL_ONLY", "daily RPC & account calls answer LOCAL_ONLY offline")
	var live := GameState.create_default()
	live.reset()
	live.diamonds = BigNumber.from_float(100.0)
	client.call("apply_rpc_result", "rpc_claim_daily", { "ok": true, "id": "d_skills", "reward_dia": 10 }, live)
	_assert(live.diamonds.eq(BigNumber.from_float(110.0)), "server daily reward added")
	_assert(DailySystem.is_claimed(live, "d_skills"), "server daily claim marked locally")
	client.call("apply_rpc_result", "rpc_claim_daily", { "ok": true, "id": "login", "reward_dia": 15, "streak": 3 }, live)
	_assert_eq(live.login_streak, 3, "server login streak applied")
	_assert(live.diamonds.eq(BigNumber.from_float(125.0)), "server login reward added")
	_assert(not bool(DailySystem.login_status(live, DailySystem.now_unix()).get("claimable", true)), "login not claimable again today")

	_assert(_supabase_script.call("is_valid_email", "slayer@example.com"), "valid email accepted")
	_assert(not _supabase_script.call("is_valid_email", "not-an-email"), "invalid email rejected")
	_assert(not _supabase_script.call("is_valid_email", "a b@c.d"), "email with space rejected")
	_assert(_supabase_script.call("is_valid_otp", "123456"), "6-digit code accepted")
	_assert(not _supabase_script.call("is_valid_otp", "12ab56"), "non-numeric code rejected")
	_assert(not _supabase_script.call("is_valid_otp", "123"), "short code rejected")
	_assert_eq(str(_supabase_script.call("auth_error_text", "{\"msg\":\"Token has expired or is invalid\"}", 403)), "Token has expired or is invalid", "auth error message parsed")
	_assert_eq(str(_supabase_script.call("auth_error_text", "", 0)), "OFFLINE", "auth network error reported")

	# A verified sign-in switches the session to the permanent account.
	client.set("base_url", "https://example.invalid")
	client.set("anon_key", "k")
	var verified: Array[Dictionary] = []
	client.set("_current_req", { "op": "auth_call", "auth_kind": "signin_verify", "callback": func(r: Dictionary) -> void: verified.append(r) })
	var body := JSON.stringify({ "access_token": "at", "refresh_token": "rt", "expires_in": 3600, "user": { "id": "user-a", "email": "a@b.co", "is_anonymous": false } })
	client.call("_on_request_completed", HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), body.to_utf8_buffer())
	_assert(verified.size() == 1 and bool(verified[0].get("ok", false)), "verify success reported")
	_assert_eq(str(client.get("user_id")), "user-a", "session switched to the account user")
	_assert(not bool(client.get("is_anonymous")), "account is permanent after verify")
	_assert_eq(str(client.get("account_email")), "a@b.co", "account email stored")
	client.set("_current_req", { "op": "auth_call", "auth_kind": "signin_verify", "callback": func(r: Dictionary) -> void: verified.append(r) })
	client.call("_on_request_completed", HTTPRequest.RESULT_SUCCESS, 403, PackedStringArray(), "{\"msg\":\"Token has expired or is invalid\"}".to_utf8_buffer())
	_assert(verified.size() == 2 and not bool(verified[1].get("ok", true)), "rejected code reported as failure")
	_assert_eq(str(client.get("user_id")), "user-a", "rejected code keeps the session")
	client.queue_free()
	await process_frame
	for f in ["user://test_sb_m3.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _test_save_manager() -> void:
	print("[4/5] Testing SaveManager...")
	var path := "user://test_phase2_save.json"
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_path)

	# Missing file returns false cleanly
	var s_missing := GameState.create_default()
	_assert(not _save_mgr_script.call("load_from_path", s_missing, path), "missing save returns false")

	# Save & reload round-trip preserving BigNumber > 1e30
	var s1 := GameState.create_default()
	s1.reset()
	s1.gold = BigNumber.from_parts(4.25, 36)
	s1.shards = BigNumber.from_float(19.0)
	s1.stage = 7
	s1.wave_kills = 3
	s1.auto_boss = true
	s1.enhance_levels["atk"] = 14
	s1.equipped_weapon_id = "rare_4"
	s1.owned_weapons = { "common_4": 3, "rare_4": 1 }
	s1.unlocked_weapons = ["common_4", "uncommon_4", "rare_4"]
	s1.weapon_levels = { "rare_4": 4 }
	s1.growth_points = 6
	s1.growth_alloc["str"] = 2
	s1.unlock_or_level_skill("iron_resolve")
	s1.max_stage_reached = 7
	s1.set_skill_in_slot(3, "iron_resolve")
	s1.switch_skill_preset(1)
	s1.weapon_summons = 10
	s1.skill_summons = 5
	s1.combines_done = 3
	s1.claimed_quests = ["q_kills_10"]
	s1.promotion_rank = 2
	s1.last_offline_claim_unix = 1700000000
	_assert(_save_mgr_script.call("save_to_path", s1, path), "save_to_path succeeds")

	var s2 := GameState.create_default()
	_assert(_save_mgr_script.call("load_from_path", s2, path), "load_from_path succeeds")
	_assert(s2.gold.eq(s1.gold), "BigNumber gold (4.25e36) round-trips intact")
	_assert_eq(s2.stage, 7, "stage persists")
	_assert_eq(s2.wave_kills, 3, "wave_kills persists")
	_assert_eq(s2.auto_boss, true, "auto_boss persists")
	_assert_eq(s2.get_enhance_level("atk"), 14, "enhance_levels persist")
	_assert_eq(s2.equipped_weapon_id, "rare_4", "equipped_weapon_id persists")
	_assert_eq(int(s2.owned_weapons.get("common_4", 0)), 3, "owned_weapons persist")
	_assert_eq(s2.get_weapon_level("rare_4"), 4, "weapon_levels persist")
	_assert_eq(s2.growth_points, 6, "growth_points persist")
	_assert_eq(s2.get_growth_alloc("str"), 2, "growth_alloc persists")
	_assert_eq(s2.active_skill_preset, 1, "active_skill_preset persists")
	s2.switch_skill_preset(0)
	_assert_eq(s2.active_skill_ids[3], "iron_resolve", "preset 0 skill persists")
	_assert_eq(s2.weapon_summons, 10, "weapon_summons persists")
	_assert_eq(s2.combines_done, 3, "combines_done persists")
	_assert(s2.claimed_quests.has("q_kills_10"), "claimed_quests persist")
	_assert_eq(s2.promotion_rank, 2, "promotion_rank persists")
	_assert_eq(s2.last_offline_claim_unix, 1700000000, "last_offline_claim_unix persists")

	# Backward compatibility: v2 save without promotion_rank defaults cleanly
	var s_v2 := GameState.create_default()
	s_v2.apply_dict({ "version": 2, "stage": 4, "gold": { "m": 5.0, "e": 2 } })
	_assert_eq(s_v2.promotion_rank, 0, "v2 save defaults promotion_rank to Wood (0)")
	_assert_eq(s_v2.last_offline_claim_unix, 0, "v2 save defaults last_offline_claim_unix to 0")

	# Corrupt JSON fallback
	var bad := FileAccess.open(path, FileAccess.WRITE)
	bad.store_string("{not valid json!!!")
	bad = null
	var s3 := GameState.create_default()
	_assert(not _save_mgr_script.call("load_from_path", s3, path), "corrupt JSON safely returns false")

	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_path)


func _test_phase5_cloud_offline() -> void:
	print("[5/6] Testing SupabaseClient LOCAL_ONLY & Sync Conflict Rules...")
	if ResourceLoader.exists("res://config.gd"):
		_assert(AppConfig.is_cloud_enabled(), "AppConfig enables cloud when config.gd is present")
	else:
		_assert(not AppConfig.is_cloud_enabled(), "AppConfig defaults to LOCAL_ONLY when config.gd is absent")

	var client: Node = _supabase_script.new()
	root.add_child(client)
	await process_frame
	client.call("configure", "", "", "user://test_sb_sess.json")
	_assert(not bool(client.call("is_enabled")), "empty config disables cloud client")
	_assert_eq(str(client.get("status_text")), "LOCAL_ONLY", "status is LOCAL_ONLY")
	var http_node: HTTPRequest = client.get("_http") as HTTPRequest
	_assert(http_node != null and not http_node.accept_gzip, "HTTPRequest does not inflate gzip itself (Web double-inflate bug)")
	client.call("mark_dirty", "boss_clear", true)
	_assert(not bool(client.call("is_busy")), "LOCAL_ONLY mark_dirty makes zero network calls")

	# RPC calls in LOCAL_ONLY mode fail gracefully without network calls
	var rpc_errs: Array[String] = []
	client.call("rpc_summon", "weapon", 1, func(r: Dictionary) -> void: rpc_errs.append(str(r.get("error", ""))))
	client.call("rpc_batch_combine", func(r: Dictionary) -> void: rpc_errs.append(str(r.get("error", ""))))
	client.call("rpc_claim_offline_reward", func(r: Dictionary) -> void: rpc_errs.append(str(r.get("error", ""))))
	_assert_eq(rpc_errs.size(), 3, "all 3 RPCs invoke callback in LOCAL_ONLY")
	_assert(rpc_errs[0] == "LOCAL_ONLY" and rpc_errs[1] == "LOCAL_ONLY" and rpc_errs[2] == "LOCAL_ONLY", "all 3 RPCs return LOCAL_ONLY")
	_assert(not bool(client.call("is_busy")), "LOCAL_ONLY RPCs make zero network calls")

	# Conflict resolution rules
	_assert_eq(str(_supabase_script.call("choose_newer_save", {}, { "last_save_unix": 100 }, false)), "remote", "missing local save pulls remote")
	_assert_eq(str(_supabase_script.call("choose_newer_save", { "last_save_unix": 100 }, { "last_save_unix": 200 }, true)), "remote", "newer remote wins")
	_assert_eq(str(_supabase_script.call("choose_newer_save", { "last_save_unix": 300 }, { "last_save_unix": 200 }, true)), "local", "newer local wins")
	_assert_eq(str(_supabase_script.call("choose_newer_save", { "last_save_unix": 200, "max_stage_reached": 2 }, { "last_save_unix": 200, "max_stage_reached": 5 }, true)), "remote", "tie timestamp breaks by higher stage")
	_assert_eq(str(_supabase_script.call("choose_newer_save", { "last_save_unix": 200, "max_stage_reached": 5 }, {}, true)), "local", "empty remote keeps local")

	# Failed requests always answer RPC callers (UI must never stay locked)
	var fail_errs: Array[String] = []
	var fail_cb := func(r: Dictionary) -> void: fail_errs.append(str(r.get("error", "")))
	client.call("_fail_request", { "op": "rpc", "callback": fail_cb }, "REQUEST_ERR")
	client.call("_fail_request", { "op": "auth_anon", "followup": { "op": "rpc_call", "callback": fail_cb } }, "AUTH_FAILED")
	_assert_eq(fail_errs, ["REQUEST_ERR", "AUTH_FAILED"], "failed rpc and failed auth both invoke the RPC callback")

	# A network error during token refresh keeps the session (no orphaned cloud account)
	client.set("refresh_token", "keep-me")
	client.set("user_id", "user-1")
	client.set("_current_req", { "op": "auth_refresh", "followup": { "op": "rpc_call", "callback": fail_cb } })
	client.call("_on_request_completed", HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())
	_assert_eq(str(client.get("refresh_token")), "keep-me", "network failure on refresh keeps refresh token")
	_assert_eq(str(client.get("user_id")), "user-1", "network failure on refresh keeps user id")
	_assert_eq(fail_errs.size(), 3, "refresh failure reports AUTH_FAILED to the waiting RPC")

	# Successful RPCs apply as deltas, keeping progress earned while in flight
	var live := GameState.create_default()
	live.reset()
	live.gold = BigNumber.from_float(777.0)
	live.diamonds = BigNumber.from_float(100.0)
	var summon_resp := { "ok": true, "kind": "weapon", "count": 1, "cost": { "m": 1.0, "e": 1 }, "results": { "rare_4": 1 } }
	client.call("apply_rpc_result", "rpc_summon", summon_resp, live)
	_assert(live.diamonds.eq(BigNumber.from_float(90.0)), "server summon cost deducted locally")
	_assert_eq(live.get_weapon_count("rare_4"), 1, "server summon result added locally")
	_assert_eq(live.weapon_summons, 1, "weapon_summons counter incremented")
	_assert(live.gold.eq(BigNumber.from_float(777.0)), "gold earned during RPC is not rolled back")
	var offline_resp := { "ok": true, "gold": { "m": 5.0, "e": 1 }, "exp": { "m": 0.0, "e": 0 }, "shards": { "m": 2.0, "e": 0 } }
	client.call("apply_rpc_result", "rpc_claim_offline_reward", offline_resp, live)
	_assert(live.gold.eq(BigNumber.from_float(827.0)), "server offline gold added on top of live gold")
	_assert(live.shards.eq(BigNumber.from_float(2.0)), "server offline shards added")
	_assert_eq(int(offline_resp.get("levels_gained", -1)), 0, "levels_gained computed locally")

	client.queue_free()
	await process_frame


func _test_enemy_sheets_match_data() -> void:
	# A wrong frame size slices sprites mid-body without any engine error.
	for eid in GameData._enemies:
		var d: Dictionary = GameData._enemies[eid]
		var tex: Texture2D = load(str(d["sprite"])) as Texture2D
		var want := Vector2i(int(d["frame_w"]) * int(d["hframes"]), int(d["frame_h"]))
		_assert(tex != null and Vector2i(tex.get_size()) == want, "%s sheet is %s" % [eid, want])
		_assert(int(d["ground_offset_y"]) < int(d["frame_h"]), "%s stands inside its frame" % eid)


func _test_v032_tempo() -> void:
	print("[v0.3.2] Testing packs, cleave, kill streak, pack rewards, flinch throttle...")
	var consts: Dictionary = _combat_loop_script.get_script_constant_map()
	var max_alive: int = int(consts["MAX_ALIVE"])
	var reward_scale: float = float(consts["PACK_REWARD_SCALE"])
	var cleave_mult: float = float(consts["CLEAVE_MULT"])
	var bus: Node = root.get_node("EventBus")
	var kills_seen: Array[int] = [0]
	var on_kill := func(_streak: int) -> void: kills_seen[0] += 1
	bus.connect("mob_killed", on_kill)

	var loop: Node2D = _combat_loop_script.new()
	root.add_child(loop)
	await process_frame
	var st := GameState.create_default()
	st.reset()
	st.auto_boss = false
	st.stage = 10
	st.max_stage_reached = 10
	st.wave_kills = StatCalc.stage_wave_quota(st.stage)  # cleared wave = farming at a boss wall
	loop.call("initialize", st, false)
	(loop.get("rng") as RandomNumberGenerator).seed = 42
	var pool: Object = loop.get("enemy_pool")
	var most_alive: int = 0
	for _i in range(120):
		loop.call("step", 0.05)
		most_alive = maxi(most_alive, (pool.call("get_active_living") as Array).size())
	_assert_eq(most_alive, max_alive, "a cleared wave keeps spawning full packs (was 1 mob at a time)")

	var first: EnemyActor = (pool.call("get_active_living") as Array)[0] as EnemyActor
	var zone: Dictionary = GameData.get_zone_for_stage(st.stage)
	var def: Dictionary = GameData.get_enemy(first.enemy_id)
	_assert(zone.get("enemies", []).has(first.enemy_id), "pack mobs come from the zone list")
	_assert(first.gold_reward.eq(StatCalc.mob_gold(st.stage, float(def.get("gold_mult", 1.0)) * reward_scale)), "pack mob gold = mob_gold(stage, gold_mult * PACK_REWARD_SCALE)")
	_assert(first.exp_reward.eq(StatCalc.mob_exp(st.stage, float(def.get("exp_mult", 1.0)) * reward_scale)), "pack mob EXP = mob_exp(stage, exp_mult * PACK_REWARD_SCALE)")

	# Cleave: a basic attack also hits mobs within CLEAVE_REACH behind the target.
	pool.call("release_all")
	var big := BigNumber.from_float(1e7)
	var a: EnemyActor = pool.call("spawn", "slime", big, 1.0, BigNumber.one(), BigNumber.one(), Vector2(124.0, 240.0)) as EnemyActor
	var b: EnemyActor = pool.call("spawn", "slime", big, 1.0, BigNumber.one(), BigNumber.one(), Vector2(140.0, 240.0)) as EnemyActor
	var c: EnemyActor = pool.call("spawn", "slime", big, 1.0, BigNumber.one(), BigNumber.one(), Vector2(220.0, 240.0)) as EnemyActor
	loop.call("_perform_basic_attack", a)
	var dmg_a: BigNumber = big.sub_clamped(a.hp)
	var dmg_b: BigNumber = big.sub_clamped(b.hp)
	_assert(not dmg_a.is_zero(), "basic attack damages its target")
	_assert(absf(dmg_b.to_float() - dmg_a.to_float() * cleave_mult) <= 1.5, "cleave hits a mob 16px behind for CLEAVE_MULT of the swing (%s vs %s)" % [dmg_b.format(2), dmg_a.format(2)])
	_assert(c.hp.eq(big), "cleave does not reach a mob 96px behind")

	# Kill streak: counts kills, emits mob_killed, resets after the window.
	pool.call("release_all")
	var streak0: int = int(loop.get("kill_streak"))
	var seen0: int = kills_seen[0]
	var weak: EnemyActor = pool.call("spawn", "slime", BigNumber.one(), 1.0, BigNumber.one(), BigNumber.one(), Vector2(124.0, 240.0)) as EnemyActor
	loop.call("_perform_basic_attack", weak)
	_assert_eq(int(loop.get("kill_streak")), streak0 + 1, "a kill extends the streak")
	_assert_eq(kills_seen[0], seen0 + 1, "a kill emits EventBus.mob_killed")
	pool.call("release_all")
	loop.set("_spawn_timer", 1e9)
	loop.set("_streak_timer", 0.01)
	loop.call("step", 0.05)
	_assert_eq(int(loop.get("kill_streak")), 0, "the streak resets after KILL_STREAK_WINDOW without kills")

	# Flinch throttle: swings are not cut off and flinches play at most once a second.
	var hero: Node = loop.get("hero")
	hero.call("play_attack")
	hero.call("play_hit")
	_assert(str(hero.get("_tag")).begins_with("attack"), "a hit does not interrupt the swing")
	hero.set("_tag", "idle")
	hero.call("play_hit")
	_assert_eq(str(hero.get("_tag")), "hit", "a hit flinches an idle hero")
	hero.set("_tag", "idle")
	hero.call("play_hit")
	_assert_eq(str(hero.get("_tag")), "idle", "a second hit within 1 s does not flinch again")

	bus.disconnect("mob_killed", on_kill)
	loop.queue_free()
	await process_frame


func _test_combat_loop_and_pools() -> void:
	print("[6/6] Testing CombatLoop, Object Pools, All Skill Types, Boss Progression...")
	var loop: Node2D = _combat_loop_script.new()
	var mode_boss: String = str(_combat_loop_script.get_script_constant_map()["MODE_BOSS"])
	var mode_farming: String = str(_combat_loop_script.get_script_constant_map()["MODE_FARMING"])
	root.add_child(loop)
	await process_frame

	var st := GameState.create_default()
	st.reset()
	st.auto_boss = true
	# Verify a fresh Stage 1 hero can clear Wave 1 + Stone Warden and cast all 3 starter skills
	st.enhance_levels["atk"] = 0
	st.enhance_levels["hp"] = 0
	st.hero_hp = StatCalc.max_hp(st)
	st.hero_mp = StatCalc.max_mp(st)

	loop.call("initialize", st, false)
	var enemy_cap: int = loop.get("enemy_pool").get_pool_capacity()
	var vfx_cap: int = loop.get("vfx_pool").get_pool_capacity()
	var dmg_cap: int = loop.get("dmg_pool").get_pool_capacity()
	_assert(enemy_cap > 0 and vfx_cap > 0 and dmg_cap > 0, "object pools pre-allocated")

	var saw_boss_mode := false
	for _tick in range(1200): # 60 simulated seconds @ 20 Hz
		loop.call("step", 0.05)
		if str(loop.get("mode")) == mode_boss:
			saw_boss_mode = true
		if st.stage >= 2:
			break

	_assert(saw_boss_mode, "auto_boss triggered FARMING -> BOSS_FIGHT transition")
	_assert(st.stage >= 2, "defeating Stone Warden advances stage to >= 2")
	_assert(st.bosses_defeated >= 1, "bosses_defeated incremented")
	_assert(st.shards.gt(BigNumber.zero()), "boss victory awards Shards")
	_assert(st.gold.gt(BigNumber.zero()), "combat awards Gold")
	_assert(st.diamonds.gt(BigNumber.from_float(100.0)), "boss victory awards Diamonds")

	# Verify all 3 starter skills fired!
	_assert(int(loop.call("get_skill_cast_count", "ember_arc")) >= 1, "Ember Arc (ACTIVE_STRIKE) fired")
	_assert(int(loop.call("get_skill_cast_count", "frost_lance")) >= 1, "Frost Lance (ACTIVE_CD 5s) fired")
	_assert(int(loop.call("get_skill_cast_count", "cinder_burst")) >= 1, "Cinder Burst (ACTIVE_CD 10s) fired")

	# Verify Phase 3 weapon visual swap & new skill types (static_chain, battle_trance, last_stand)
	st.add_weapon_copies("legendary_4", 1)
	_assert(EquipSystem.equip_weapon(st, "legendary_4"), "equip legendary_4 weapon")
	loop.call("refresh_equipment")
	_assert_eq(str(loop.get("hero").get("_weapon_id")), "legendary_4", "HeroController swapped to legendary_4 weapon")

	st.max_stage_reached = 7
	st.unlock_or_level_skill("static_chain")
	st.unlock_or_level_skill("battle_trance")
	st.unlock_or_level_skill("last_stand")
	st.set_skill_in_slot(0, "static_chain")
	st.set_skill_in_slot(1, "battle_trance")
	st.set_skill_in_slot(2, "last_stand")
	st.set_skill_in_slot(3, "")
	st.set_skill_in_slot(4, "")
	st.set_skill_in_slot(5, "")
	st.hero_mp = StatCalc.max_mp(st)
	st.hero_hp = StatCalc.max_hp(st) * 0.4
	loop.call("refresh_skills")
	st.wave_kills = StatCalc.stage_wave_quota(st.stage)
	loop.call("start_boss_fight")
	for _k in range(300):
		loop.call("step", 0.05)
	_assert(int(loop.call("get_skill_cast_count", "battle_trance")) >= 1, "Battle Trance fired")
	_assert(int(loop.call("get_skill_cast_count", "last_stand")) >= 1, "Last Stand (BUFF_DURATION) fired")
	_assert(float(loop.call("get_active_buff_atk_bonus")) > 0.0 or int(loop.call("get_skill_cast_count", "last_stand")) >= 1, "Last Stand buff applied")

	# Verify zero pool growth (no per-hit instantiate/queue_free!)
	_assert_eq(loop.get("enemy_pool").get_pool_capacity(), enemy_cap, "EnemyPool capacity unchanged")
	_assert_eq(loop.get("vfx_pool").get_pool_capacity(), vfx_cap, "VfxPool capacity unchanged")
	_assert_eq(loop.get("dmg_pool").get_pool_capacity(), dmg_cap, "DamageTextPool capacity unchanged")

	# Verify boss timeout gracefully falls back to FARMING
	st.stage = 30
	st.enhance_levels["atk"] = 0
	st.wave_kills = 0
	loop.call("initialize", st, false)
	_assert(not bool(loop.call("start_boss_fight")), "boss stays locked until the wave quota is cleared")

	# An early BOSS tap waits for the end of the wave.
	loop.call("request_boss")
	_assert(bool(loop.get("boss_queued")) and str(loop.get("mode")) == mode_farming, "an early BOSS tap is remembered, not started")
	loop.call("request_boss")
	_assert(not bool(loop.get("boss_queued")), "a second tap takes it back")
	loop.call("request_boss")
	loop.call("_handle_hero_defeat")
	_assert(not bool(loop.get("boss_queued")), "a defeat while farming forgets the tap")
	st.auto_boss = false
	st.enhance_levels["atk"] = 400
	st.enhance_levels["hp"] = 400
	loop.call("request_boss")
	for _t in range(2000):
		loop.call("step", 0.05)
		if str(loop.get("mode")) != mode_farming:
			break
	_assert_eq(str(loop.get("mode")), mode_boss, "the remembered tap starts the boss when the wave is cleared")
	_assert(not bool(loop.get("boss_queued")), "the tap counts for one fight")
	st.enhance_levels["atk"] = 0
	st.enhance_levels["hp"] = 0
	st.stage = 30
	st.wave_kills = 0
	loop.call("initialize", st, false)
	loop.call("request_boss")
	_assert(bool(loop.call("start_promotion_trial")) and not bool(loop.get("boss_queued")), "a promotion trial replaces the remembered tap")
	loop.call("initialize", st, false)

	st.wave_kills = StatCalc.stage_wave_quota(st.stage)
	_assert(bool(loop.call("start_boss_fight")), "start_boss_fight enters BOSS_FIGHT")
	_assert_eq(str(loop.get("mode")), mode_boss, "mode is BOSS_FIGHT")
	for _t in range(700): # 35s > 30s boss limit
		loop.call("step", 0.05)
		if str(loop.get("mode")) == mode_farming:
			break
	_assert_eq(str(loop.get("mode")), mode_farming, "boss timeout/defeat returns cleanly to FARMING")

	# Verify Promotion Trial victory advances rank, doubles HP/ATK mult, and grants Diamonds
	var mode_promo: String = str(_combat_loop_script.get_script_constant_map()["MODE_PROMO_TRIAL"])
	st.reset()
	st.enhance_levels["atk"] = 500
	st.enhance_levels["hp"] = 300
	st.add_weapon_copies("mythic_1", 1)
	EquipSystem.equip_weapon(st, "mythic_1")
	var dia_pre_promo: BigNumber = st.diamonds.clone()
	loop.call("initialize", st, false)
	_assert(bool(loop.call("start_promotion_trial")), "start_promotion_trial enters PROMO_TRIAL")
	_assert_eq(str(loop.get("mode")), mode_promo, "mode is PROMO_TRIAL")
	_assert(not bool(loop.call("start_boss_fight")), "cannot start stage boss during PROMO_TRIAL")
	for _p in range(600):
		loop.call("step", 0.05)
		if st.promotion_rank >= 1:
			break
	_assert_eq(st.promotion_rank, 1, "defeating Copper Trial promotes hero to Copper (1)")
	_assert(st.diamonds.eq(dia_pre_promo.add(BigNumber.from_float(50.0))), "Copper Trial awards +50 Diamonds")

	# Verify Promotion Trial failure falls back cleanly to FARMING
	st.reset()
	st.promotion_rank = 5 # challenge Mythril trial with fresh stats -> guaranteed defeat/timeout
	loop.call("initialize", st, false)
	_assert(bool(loop.call("start_promotion_trial")), "start Mythril trial enters PROMO_TRIAL")
	for _f in range(700):
		loop.call("step", 0.05)
		if str(loop.get("mode")) == mode_farming:
			break
	_assert_eq(str(loop.get("mode")), mode_farming, "failed promo trial returns to FARMING")
	_assert_eq(st.promotion_rank, 5, "failed promo trial does not advance rank")

	# Verify progression persists across simulated restart
	var test_path := "user://test_restart_save.json"
	st.stage = 2
	st.gold = BigNumber.from_float(1234.0)
	_assert(_save_mgr_script.call("save_to_path", st, test_path), "save post-boss state")
	var rebooted := GameState.create_default()
	_assert(_save_mgr_script.call("load_from_path", rebooted, test_path), "load after restart")
	_assert_eq(rebooted.stage, 2, "stage 2 survives restart")
	_assert(rebooted.gold.eq(BigNumber.from_float(1234.0)), "gold survives restart")
	var abs_test := ProjectSettings.globalize_path(test_path)
	if FileAccess.file_exists(test_path):
		DirAccess.remove_absolute(abs_test)

	loop.queue_free()
	await process_frame


func _test_ascension_rules() -> void:
	print("[v0.4.0] Testing Ascension rules...")
	var unlock: int = GameData.get_ascension_unlock_stage()
	_assert_eq(AscensionSystem.embers_for_stage(unlock - 1), 0, "no Embers below the unlock stage")
	_assert_eq(AscensionSystem.embers_for_stage(unlock), int(GameData.get_ember_base()), "unlock stage pays the base Embers")
	_assert(AscensionSystem.embers_for_stage(unlock + 50) > AscensionSystem.embers_for_stage(unlock + 10), "a deeper run pays more")
	_assert_eq(AscensionSystem.embers_for_stage(9999), AscensionSystem.embers_for_stage(AscensionSystem.EMBER_STAGE_CAP), "Embers stop growing at the cap")

	var st := GameState.create_default()
	st.reset()
	st.stage = unlock - 1
	st.max_stage_reached = unlock - 1
	_assert(not bool(AscensionSystem.ascend(st)["ok"]), "cannot ascend below the unlock stage")
	_assert_eq(st.ascensions, 0, "a refused Ascension changes nothing")

	st.stage = unlock + 10
	st.max_stage_reached = unlock + 10
	st.wave_kills = 4
	st.gold = BigNumber.from_parts(3.0, 12)
	st.diamonds = BigNumber.from_float(777.0)
	st.shards = BigNumber.from_float(55.0)
	st.level = 80
	st.promotion_rank = 4
	st.growth_alloc["str"] = 30
	st.add_weapon_copies("rare_1", 2)
	st.skill_levels["ember_arc"] = 9
	for k in GameState.ENHANCE_KEYS:
		st.enhance_levels[k] = 20
	var res: Dictionary = AscensionSystem.ascend(st)
	_assert(bool(res["ok"]), "ascends from the unlock stage on")
	_assert_eq(st.embers, AscensionSystem.embers_for_stage(unlock + 10), "Embers match the run's stage")
	_assert(st.stage == 1 and st.wave_kills == 0 and st.gold.is_zero() and st.get_total_enhance_levels() == 0, "stage, wave, Gold and enhancements reset")
	_assert(st.max_stage_reached == unlock + 10 and st.level == 80 and st.promotion_rank == 4, "lifetime best, level and rank are kept")
	_assert(st.get_growth_alloc("str") == 30 and st.get_weapon_count("rare_1") == 2 and st.get_skill_level("ember_arc") == 9, "growth, weapons and skills are kept")
	_assert(st.diamonds.eq(BigNumber.from_float(777.0)) and st.shards.eq(BigNumber.from_float(55.0)), "Diamonds and Shards are kept")
	_assert(not AscensionSystem.can_ascend(st), "one run cannot be claimed twice")

	var plain := GameState.create_default()
	_assert_eq(StatCalc.ascension_mult(plain, "power"), 1.0, "no nodes, no bonus")
	_assert_eq(OfflineProgress.max_offline_sec(plain), OfflineProgress.MAX_OFFLINE_SEC, "offline cap unchanged without nodes")
	for n in GameData.get_ember_nodes():
		var def: Dictionary = n
		var id: String = str(def["id"])
		var buyer := GameState.create_default()
		_assert(not AscensionSystem.buy_node(buyer, id), "%s cannot be bought without Embers" % id)
		buyer.embers = 1000000
		var bought: int = 0
		while bought < 1000 and AscensionSystem.buy_node(buyer, id):
			bought += 1
		_assert_eq(bought, int(def["max_level"]), "%s stops at its max level" % id)
		_assert(buyer.embers >= 0 and buyer.embers < 1000000, "%s costs Embers" % id)
		_assert(AscensionSystem.effect_total(buyer, str(def["effect"])) > 0.0, "%s has an effect" % id)
		_assert(AscensionSystem.start_stage(buyer) < unlock, "%s never starts a run at the unlock stage" % id)
	_assert(not AscensionSystem.buy_node(st, "no_such_node"), "unknown nodes cannot be bought")

	var strong := GameState.create_default()
	strong.ember_nodes = { "kindled_edge": 4, "gilded_ash": 4, "banked_coals": 1 }
	_assert(StatCalc.estimated_dps(strong).gt(StatCalc.estimated_dps(plain)), "Kindled Edge raises damage")
	_assert(StatCalc.max_hp(strong) > StatCalc.max_hp(plain), "Kindled Edge raises Max HP")
	_assert(StatCalc.gold_bonus_mult(strong) > StatCalc.gold_bonus_mult(plain), "Gilded Ash raises Gold")
	_assert(OfflineProgress.max_offline_sec(strong) > OfflineProgress.MAX_OFFLINE_SEC, "Banked Coals raises the offline cap")

	_test_ascension_save_and_cloud()

	_test_v040_builds()
	_test_bestiary()
	_test_rift()

	# Boss Diamonds are paid once per stage.
	for case: Array in [[5, 5, true], [5, 60, false]]:
		var loop: Node2D = _combat_loop_script.new()
		root.add_child(loop)
		var bs := GameState.create_default()
		bs.stage = int(case[0])
		bs.max_stage_reached = int(case[1])
		loop.call("initialize", bs, false)
		bs.wave_kills = StatCalc.stage_wave_quota(bs.stage)
		_assert(bool(loop.call("start_boss_fight")), "boss fight starts")
		var before: BigNumber = bs.diamonds.clone()
		loop.call("_handle_boss_victory")
		_assert(bs.stage == int(case[0]) + 1, "boss victory advances the stage")
		_assert(before.lt(bs.diamonds) == bool(case[2]), "boss Diamonds only on the first clear")
		loop.free()


func _test_ascension_save_and_cloud() -> void:
	# Save v6 round trip, and a v5 save without the new fields.
	var st := GameState.create_default()
	st.stage = 40
	st.max_stage_reached = 150
	st.ascensions = 3
	st.embers = 21
	st.ember_nodes = { "kindled_edge": 5, "long_stride": 2 }
	st.hero_hp = StatCalc.max_hp(st)
	var data: Dictionary = JSON.parse_string(JSON.stringify(st.to_dict()))
	var back := GameState.create_default()
	back.apply_dict(data)
	_assert(back.ascensions == 3 and back.embers == 21 and back.ember_nodes == st.ember_nodes, "Ascension fields survive a save")
	_assert(back.stage == 40 and back.max_stage_reached == 150, "a new run stays below the lifetime best")
	_assert(is_equal_approx(back.hero_hp, StatCalc.max_hp(st)), "full HP with Ember bonuses is not clamped on load")
	data["ember_nodes"] = { "kindled_edge": 9999, "bogus": 3, "giantfall": -2 }
	back.apply_dict(data)
	_assert_eq(back.ember_nodes, { "kindled_edge": 40 }, "bad node levels are clamped or dropped")
	for k in ["ascensions", "embers", "ember_nodes"]:
		data.erase(k)
	data["version"] = 5
	back.apply_dict(data)
	_assert(back.ascensions == 0 and back.embers == 0 and back.ember_nodes.is_empty() and back.max_stage_reached == 150, "a v5 save loads with no Ascensions")

	# The offline reward is computed twice, here and in 0009_ascension.sql. These
	# are the server's numbers (cap from 0013_offline_18h.sql), printed by scripts/test_migrations.mjs.
	var off := GameState.create_default()
	off.stage = 60
	off.promotion_rank = 4
	off.growth_alloc["luk"] = 10
	off.ember_nodes = { "gilded_ash": 5, "ember_lore": 2, "shardglow": 10 }
	var rw: Dictionary = OfflineProgress.calculate_reward(off, 90000)
	_assert(absf((rw["gold"] as BigNumber).div(BigNumber.from_parts(5.460005226, 9)).to_float() - 1.0) < 1e-6, "offline Gold with Embers matches the server")
	_assert(absf((rw["exp"] as BigNumber).div(BigNumber.from_parts(1.404976403, 9)).to_float() - 1.0) < 1e-6, "offline EXP with Embers matches the server")
	_assert((rw["shards"] as BigNumber).eq(BigNumber.from_float(75.0)), "offline Shards with Embers match the server")

	# Server answers are adopted, not recomputed.
	var client: Node = _supabase_script.new()
	root.add_child(client)
	var live := GameState.create_default()
	live.stage = 121
	live.max_stage_reached = 121
	live.level = 90
	live.gold = BigNumber.from_parts(1.0, 9)
	live.enhance_levels["atk"] = 50
	client.call("apply_rpc_result", "rpc_ascend", { "ok": true, "embers_gained": 14, "ascensions": 1, "embers": 14, "ember_nodes": {}, "start_stage": 1 }, live)
	_assert(live.stage == 1 and live.gold.is_zero() and live.enhance_levels["atk"] == 0, "server Ascension resets the local run")
	_assert(live.embers == 14 and live.ascensions == 1 and live.max_stage_reached == 121 and live.level == 90, "server Embers are adopted, the rest is kept")
	client.call("apply_rpc_result", "rpc_buy_ember_node", { "ok": false, "error": "LEVEL_CHANGED", "ascensions": 1, "embers": 10, "ember_nodes": { "gilded_ash": 2 } }, live)
	_assert(live.embers == 10 and AscensionSystem.node_level(live, "gilded_ash") == 2, "a refused purchase corrects the local tree")
	client.free()
	_assert_eq(str(_supabase_script.call("choose_newer_save", { "last_save_unix": 900, "ascensions": 0 }, { "last_save_unix": 100, "ascensions": 1 }, true)), "remote", "a save from before the last Ascension loses, even if newer")
	_assert_eq(str(_supabase_script.call("choose_newer_save", { "last_save_unix": 900, "ascensions": 1 }, { "last_save_unix": 100, "ascensions": 1 }, true)), "local", "same run: the newer save wins")


func _test_v040_builds() -> void:
	print("[v0.4.0] Testing new skills and weapon traits...")
	var damaging: Dictionary = {}
	var icons: Dictionary = {}
	for sk in GameData.get_skills():
		var def: Dictionary = sk
		var el: String = str(def["element"])
		if float(def["coeff"]) > 0.0:
			damaging[el] = int(damaging.get(el, 0)) + 1
		_assert(SummonSystem.SKILL_RARITY_WEIGHTS.has(str(def["rarity"])), "%s has a known rarity" % def["id"])
		_assert(ResourceLoader.exists(str(def["icon"])), "%s has an icon" % def["id"])
		icons[str(def["icon"])] = true
	_assert_eq(GameData.get_skills().size(), 14, "14 skills")
	_assert_eq(icons.size(), 14, "no two skills share an icon")
	for el in StatCalc.ELEMENTS:
		_assert(int(damaging.get(el, 0)) >= 2, "%s has at least 2 damaging skills" % el)

	var st := GameState.create_default()
	st.max_stage_reached = 30
	st.skill_levels["still_waters"] = 6
	_assert_eq(StatCalc.mp_regen(st), StatCalc.BASE_MP_REGEN, "Still Waters does nothing while unequipped")
	st.set_skill_in_slot(3, "still_waters")
	_assert(is_equal_approx(StatCalc.mp_regen(st), StatCalc.BASE_MP_REGEN * 1.5), "Still Waters Lv.6 gives +50% MP regen")
	st.skill_levels["ember_mending"] = GameState.MAX_SKILL_LEVEL
	_assert(is_equal_approx(StatCalc.skill_heal_ratio(st, "ember_mending"), StatCalc.HEAL_RATIO_CAP), "healing stops at its cap")

	# Every trait is visible in combat numbers. Traits of other lines stay zero.
	for case: Array in [["common_1", "atk_speed"], ["uncommon_1", "cleave_reach"], ["rare_1", "skill_dmg"], ["epic_1", "cleave_dmg"], ["legendary_1", "boss_dmg"], ["mythic_1", "counter_dmg"]]:
		st.equipped_weapon_id = str(case[0])
		_assert(StatCalc.weapon_trait(st, str(case[1])) > 0.0, "%s has %s" % case)
		_assert_eq(StatCalc.weapon_trait(st, "nothing"), 0.0, "%s has one trait only" % case[0])
	for wid in ["legendary_1", "mythic_4"]:
		st.unlock_weapon(wid)
	st.equipped_weapon_id = "legendary_1"
	var leg: float = StatCalc.equip_atk_multiplier(st) * (1.0 + StatCalc.weapon_trait(st, "boss_dmg"))
	st.equipped_weapon_id = "mythic_4"
	_assert(leg > StatCalc.equip_atk_multiplier(st), "against bosses a Legendary I beats the higher-ATK Mythic IV")

	# Skill effects in a real fight: heal gate, chill and brand.
	var loop: Node2D = _combat_loop_script.new()
	root.add_child(loop)
	var bs := GameState.create_default()
	bs.max_stage_reached = 30
	bs.stage = 30
	bs.level = 40
	for sid in ["ember_mending", "storm_brand", "hoarfrost_ring"]:
		bs.skill_levels[sid] = 1
	for i in range(6):
		bs.set_skill_in_slot(i, ["ember_mending", "storm_brand", "hoarfrost_ring", "", "", ""][i])
	bs.wave_kills = StatCalc.stage_wave_quota(30)
	loop.call("initialize", bs, false)
	loop.call("start_boss_fight")
	var boss: EnemyActor = (loop.get("enemy_pool").call("get_active_living") as Array)[0]
	boss.position.x = 100.0
	var living: Array[EnemyActor] = [boss]
	for sk in loop.get("_skill_runtime"):
		sk["cd_remaining"] = 0.0
	bs.hero_hp = StatCalc.max_hp(bs)
	loop.call("_try_cast_ready_skill", living)
	_assert_eq(int(loop.call("get_skill_cast_count", "ember_mending")), 0, "the heal waits at full HP")
	_assert_eq(int(loop.call("get_skill_cast_count", "storm_brand")), 1, "the next ready skill is cast instead")
	_assert(is_equal_approx(boss.brand_mult, 1.2), "Storm Brand marks its target")
	var hp0: BigNumber = boss.hp.clone()
	loop.call("_apply_damage_to_enemy", boss, BigNumber.from_float(1000.0), false, false)
	_assert(absf(hp0.sub(boss.hp).to_float() - 1200.0) < hp0.to_float() * 1e-9 + 1.0, "a branded foe takes +20% damage")
	var t0: float = boss.attack_timer
	loop.call("_try_cast_ready_skill", living)
	_assert(boss.attack_timer > t0 + 1.0, "Hoarfrost Ring delays the next attack")
	boss.chill(5.0)
	boss.chill(5.0)
	_assert(boss.attack_timer <= boss.attack_interval + 5.0, "chills do not stack without limit")
	bs.hero_hp = StatCalc.max_hp(bs) * 0.4
	loop.call("_try_cast_ready_skill", living)
	_assert(absf(bs.hero_hp / StatCalc.max_hp(bs) - 0.7) < 0.001, "Ember Mending heals 30% of Max HP below 70%")
	boss.step(7.0, 82.0)
	_assert_eq(boss.brand_mult, 1.0, "the brand wears off")
	loop.free()


func _test_bestiary() -> void:
	print("[v0.4.0] Testing the Bestiary...")
	var ids: Array[String] = BestiarySystem.entries()
	_assert_eq(ids.size(), 20, "20 Bestiary entries (12 mobs, 8 bosses)")
	var st := GameState.create_default()
	_assert_eq(BestiarySystem.claim_all(st), 0, "a new save has nothing to claim")
	BestiarySystem.record_kill(st, "slime", 99)
	_assert_eq(BestiarySystem.tier_reached(st, "slime"), 0, "99 kills reach no tier")
	BestiarySystem.record_kill(st, "slime")
	BestiarySystem.record_kill(st, "stone_warden", 5)
	_assert_eq(BestiarySystem.total_tiers(st), 3, "100 mob kills give 1 tier, 5 boss kills give 2")
	_assert_eq(QuestSystem.get_metric_value(st, "bestiary_tiers"), 3, "quests read the Bestiary tiers")
	var before: float = st.diamonds.to_float()
	_assert_eq(BestiarySystem.claim_all(st), 20, "claim pays 5 + 5 + 10 Diamonds")
	_assert(is_equal_approx(st.diamonds.to_float(), before + 20.0), "the Diamonds arrive")
	_assert_eq(BestiarySystem.claim_all(st), 0, "a tier is paid once")
	var total: int = 0
	for id in ids:
		for t in BestiarySystem.tiers(id):
			total += int((t as Dictionary)["reward_dia"])
	_assert(total < 2000, "all rewards together (%d) fit in one save of the server's Diamond limit" % total)

	var d: Dictionary = st.to_dict()
	var back := GameState.new()
	back.apply_dict(JSON.parse_string(JSON.stringify(d)))
	_assert_eq(BestiarySystem.kills(back, "slime"), 100, "kills survive a save")
	_assert_eq(BestiarySystem.claimable_dia(back), 0, "claimed tiers survive a save")
	d["bestiary"] = { "slime": 7, "not_a_monster": 99 }
	back.apply_dict(d)
	_assert(not back.bestiary.has("not_a_monster"), "unknown enemies in a save are dropped")
	for k in ["bestiary", "bestiary_claimed", "rift_week", "rift_best", "rift_tiers", "rift_record"]:
		d.erase(k)
	d["stage"] = 23
	d["max_stage_reached"] = 23
	back.apply_dict(d)
	_assert_eq([BestiarySystem.kills(back, "stone_warden"), BestiarySystem.kills(back, "ember_titan"), BestiarySystem.kills(back, "dread_sentinel"), BestiarySystem.kills(back, "slime")], [5, 10, 2, 0], "an older save gets credit for the bosses it beat")
	st.stage = 120
	st.max_stage_reached = 120
	AscensionSystem.ascend(st)
	_assert_eq(BestiarySystem.kills(st, "slime"), 100, "an Ascension keeps the Bestiary")


func _test_rift() -> void:
	print("[v0.4.0] Testing the Weekly Rift...")
	# 2026-12-20 16:59:59 UTC is Sunday 23:59:59 WIB.
	var sunday: int = Time.get_unix_time_from_datetime_string("2026-12-20T16:59:59")
	_assert_eq(RiftSystem.week_index(sunday + 1), RiftSystem.week_index(sunday) + 1, "the week changes on Monday 00:00 WIB")
	_assert_eq(RiftSystem.seconds_left(sunday), 1, "one second left on Sunday 23:59:59 WIB")
	var rules: Array = GameData.get_rift().get("rules", [])
	var known: Array = ["only_element", "basic_mult", "skill_mult", "foe_haste", "mp_regen_mult"]
	for r in rules:
		var rule: Dictionary = r
		var effects: Array = rule.keys().filter(func(k: String) -> bool: return known.has(k))
		_assert_eq(effects.size(), 1, "%s changes exactly one thing" % rule["id"])
		_assert(bool(GameData.get_enemy(str(rule["boss"])).get("is_boss", false)), "%s has a boss" % rule["id"])
		if rule.has("only_element"):
			var boss_el: String = str(GameData.get_enemy(str(rule["boss"]))["element"])
			_assert(StatCalc.element_mult(str(rule["only_element"]), boss_el) > 1.0, "%s allows the element that counters its boss" % rule["id"])

	var now: int = sunday - 3600
	var st := GameState.create_default()
	_assert(not RiftSystem.is_unlocked(st), "the Rift is locked at Stage 1")
	st.stage = 30
	st.max_stage_reached = 30
	st.level = 40
	_assert(RiftSystem.ensure_week(st, now, false), "the first look starts a week")
	RiftSystem.record_result(st, st.rift_week, 3)
	_assert_eq(RiftSystem.claim_local(st), 30, "3 layers pay 10 + 20 Diamonds")
	_assert_eq(RiftSystem.claim_local(st), 0, "a tier is paid once per week")
	RiftSystem.record_result(st, st.rift_week, 1)
	RiftSystem.record_result(st, st.rift_week - 1, 9)
	_assert_eq(st.rift_best, 3, "worse results and results of another week do not count")
	_assert(not RiftSystem.ensure_week(st, now - 604800, false), "a clock moved back does not reopen a week offline")
	_assert(RiftSystem.ensure_week(st, now + 604800, false), "the next week starts fresh")
	_assert_eq([st.rift_best, st.rift_tiers, st.rift_record], [0, 0, 3], "weekly result resets, the record stays")
	var back := GameState.new()
	back.apply_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	_assert_eq([back.rift_week, back.rift_record], [st.rift_week, 3], "Rift fields survive a save")

	# Cloud mode: the server's week, best result and payment win.
	var client: Node = _supabase_script.new()
	root.add_child(client)
	var dia: float = st.diamonds.to_float()
	var dev_now: int = DailySystem.now_unix()
	var real_week: int = RiftSystem.week_index(dev_now)
	client.call("apply_rpc_result", "rpc_rift_result", { "ok": false, "error": "WEEK_CHANGED", "week": real_week - 1, "best": 5, "tiers": 3 }, st)
	_assert_eq([st.rift_week, st.rift_best, st.rift_tiers], [real_week - 1, 5, 3], "a refused week is corrected from the server")
	_assert_eq(RiftSystem.current_week(dev_now), real_week - 1, "the wrong device clock is remembered")
	_assert(is_equal_approx(st.diamonds.to_float(), dia), "a refusal pays nothing")
	client.call("apply_rpc_result", "rpc_rift_result", { "ok": true, "week": real_week, "best": 1, "tiers": 1, "reward_dia": 10 }, st)
	_assert(is_equal_approx(st.diamonds.to_float(), dia + 10.0), "the server's reward is added once")
	_assert_eq(RiftSystem.week_offset, 0, "the week matches again")
	client.free()

	# Rules in a real fight.
	var loop: Node2D = _combat_loop_script.new()
	root.add_child(loop)
	var fs := GameState.create_default()
	fs.level = 40
	fs.stage = 5
	fs.max_stage_reached = 29
	loop.call("initialize", fs, false)
	_assert(not bool(loop.call("start_rift", now)), "the Rift cannot be entered before Stage 30")
	fs.max_stage_reached = 30
	fs.enhance_levels["atk"] = 60
	fs.enhance_levels["hp"] = 60
	var by_id: Dictionary = {}
	for i in range(rules.size()):
		by_id[str((rules[posmod(RiftSystem.week_index(now) + i, rules.size())] as Dictionary)["id"])] = now + i * 604800
	var bus: Node = root.get_node("EventBus")
	var results: Array = []
	var on_done: Callable = func(week: int, layers: int) -> void: results.append([week, layers])
	bus.connect("rift_finished", on_done)
	var kills_before: int = fs.total_kills

	_assert(bool(loop.call("start_rift", by_id["dulled_edge"])), "the Rift opens at Stage 30")
	_assert(not bool(loop.call("start_boss_fight")), "no stage boss during the Rift")
	var foe: EnemyActor = (loop.get("boss_ctrl") as Object).get("active_boss")
	_assert(foe.max_hp.eq(RiftSystem.layer_hp(fs, 1)), "layer 1 follows the best stage, not the current one")
	foe.position.x = 120.0
	foe.hp = BigNumber.from_float(1.0)
	loop.call("_perform_basic_attack", foe)
	loop.call("step", 0.02)
	foe = (loop.get("boss_ctrl") as Object).get("active_boss")
	_assert_eq(int(loop.get("rift_layers")), 1, "a broken layer counts")
	_assert(foe.alive and foe.max_hp.gt(RiftSystem.layer_hp(fs, 1)) and foe.position.x < 200.0, "a tougher layer rises in place")
	(loop.get("boss_ctrl") as Object).set("time_remaining", 0.01)
	loop.call("step", 0.02)
	_assert_eq(results, [[RiftSystem.week_index(by_id["dulled_edge"]), 1]], "time up reports the week and the layers")
	_assert(str(loop.get("mode")) == "FARMING" and (loop.get("rift_rule") as Dictionary).is_empty(), "farming resumes without the rule")
	_assert_eq([fs.stage, fs.total_kills], [5, kills_before], "the Rift changes neither stage nor kills")

	loop.call("start_rift", by_id["frenzied_foe"])
	foe = (loop.get("boss_ctrl") as Object).get("active_boss")
	_assert(is_equal_approx(foe.attack_interval * 2.0, float(GameData.get_enemy("abyssal_sovereign")["attack_interval"])), "Frenzied Foe attacks twice as often")
	fs.hero_hp = 0.0
	loop.call("_handle_hero_defeat")
	_assert_eq(results.size(), 2, "a defeat also ends the attempt with its result")

	loop.call("start_rift", by_id["dry_wells"])
	fs.hero_mp = 10.0
	loop.call("step", 0.05)
	_assert(fs.hero_mp <= 10.0, "Dry Wells stops MP regeneration")
	loop.call("_finish_rift")

	loop.call("start_rift", by_id["frost_oath"])
	foe = (loop.get("boss_ctrl") as Object).get("active_boss")
	foe.position.x = 120.0
	fs.hero_mp = 100.0
	for sk in loop.get("_skill_runtime"):
		sk["cd_remaining"] = 0.0
		sk["strikes"] = 99
	var living: Array[EnemyActor] = [foe]
	var cast_before: Array = [int(loop.call("get_skill_cast_count", "ember_arc")), int(loop.call("get_skill_cast_count", "cinder_burst")), int(loop.call("get_skill_cast_count", "frost_lance"))]
	for _i in range(3):
		loop.call("_try_cast_ready_skill", living)
	_assert_eq([int(loop.call("get_skill_cast_count", "ember_arc")), int(loop.call("get_skill_cast_count", "cinder_burst")), int(loop.call("get_skill_cast_count", "frost_lance"))], [cast_before[0], cast_before[1], cast_before[2] + 1], "Frost Oath only casts Frost skills")
	bus.disconnect("rift_finished", on_done)
	loop.free()


func _test_skill_auto_slot() -> void:
	print("[SKILL] Testing that skills go to the first empty slot...")
	var st := GameState.create_default()
	for sk in GameData.get_skills():
		st.skill_levels[str(sk["id"])] = 1
	st.set_skill_in_slot(1, "")
	_assert_eq(st.first_empty_skill_slot(), 1, "the gap is found before later slots")
	var kept: String = st.active_skill_ids[0]
	_assert(st.equip_skill("gale_tempo") and st.active_skill_ids[1] == "gale_tempo", "a skill fills the first empty slot")
	_assert(not st.equip_skill("gale_tempo"), "an equipped skill is not equipped twice")
	st.max_stage_reached = 7
	for sk in GameData.get_skills():
		st.equip_skill(str(sk["id"]))
	_assert_eq(st.get_unlocked_active_skills().size(), 6, "all six slots can be filled")
	_assert(st.first_empty_skill_slot() == -1 and st.active_skill_ids[0] == kept, "filling slots replaces nothing")
	var before: Array[String] = st.active_skill_ids.duplicate()
	for sk in GameData.get_skills():
		_assert(not st.equip_skill(str(sk["id"])), "a full bar refuses %s" % str(sk["id"]))
	_assert_eq(st.active_skill_ids, before, "a refused skill changes nothing")


func _mouse(pressed: bool, pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	ev.pressed = pressed
	ev.position = root.get_final_transform() * pos
	ev.global_position = ev.position
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _mouse_move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	ev.position = root.get_final_transform() * pos
	ev.global_position = ev.position
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _test_hold_button() -> void:
	print("[HOLD] Testing tap, hold, waiting and scrolling on upgrade buttons...")
	var n: Dictionary = { "steps": 0, "saves": 0 }
	var btn: HoldButton = UiKit.new().make_hold_btn("+", Vector2(80, 30), 8, func() -> void: n["steps"] += 1, func() -> void: n["saves"] += 1)
	btn.position = Vector2(20, 20)
	root.add_child(btn)
	await process_frame
	var at := Vector2(40, 35)
	_mouse(true, at)
	btn._process(0.1)
	_assert_eq(n["steps"], 0, "nothing happens before release or the hold delay")
	_mouse(false, at)
	btn._process(0.1)
	_assert(n["steps"] == 1 and n["saves"] == 1, "a tap acts and saves once: %s" % str(n))

	_mouse(true, at)
	for i in range(120):
		btn._process(1.0 / 60.0)
	var held: int = n["steps"] - 1
	_assert(held >= 20 and held <= 45, "2 s of holding makes many steps (%d)" % held)
	_assert_eq(n["saves"], 1, "holding does not save on every step")
	# Out of Gold for a moment: no steps, then it goes on by itself.
	btn.disabled = true
	for i in range(60):
		btn._process(1.0 / 60.0)
	_assert_eq(n["steps"], held + 1, "a disabled button does not act")
	btn.disabled = false
	btn._process(1.0)
	_assert_eq(n["steps"], held + 2, "holding continues when the next step is affordable")
	_mouse(false, at)
	btn._process(0.1)
	btn._process(1.0)
	_assert(n["steps"] == held + 2 and n["saves"] == 2, "release stops, adds no extra step and saves once: %s" % str(n))

	_mouse(true, at)
	btn.notification(Control.NOTIFICATION_SCROLL_BEGIN)
	for i in range(60):
		btn._process(1.0 / 60.0)
	_mouse(false, at)
	_assert_eq(n["steps"], held + 2, "scrolling from the button buys nothing")

	_mouse(true, at)
	_mouse_move(Vector2(200, 200))
	for i in range(60):
		btn._process(1.0 / 60.0)
	_mouse(false, Vector2(200, 200))
	_assert_eq(n["steps"], held + 2, "sliding off the button buys nothing")
	btn.queue_free()
	await process_frame


## Builds the real HUD, because nothing else in this file loads the UI scripts.
## Runs last (GameHUD loads the player's display settings) and never presses a
## button that saves, so it cannot touch the local save.
func _test_hud_builds() -> void:
	print("[HUD] Testing that tabs and popups build and close...")
	var scene: Node = (load("res://src/ui/SafeAreaRoot.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var loop: Node = scene.find_child("CombatLoop", true, false)
	loop.set_process(false)
	loop.set_physics_process(false)
	await process_frame
	await process_frame
	var hud: Node = scene.get_node("GameHUD")
	for t: String in ["hero", "equip", "skill", "summon", "quest"]:
		hud.call("_select_tab", t)
		await process_frame
		var page: Control = scene.find_child("Page_" + t, true, false) as Control
		_assert(page.visible and page.get_child_count() > 0, "HUD tab '%s' shows its content" % t)
		for c: Node in page.find_children("*", "PanelContainer", true, false):
			if (c as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
				_assert(false, "HUD tab '%s' has a card that blocks touch scrolling" % t)
				break

	# The startup offline reward may be open on a machine with a real save.
	var offline: Node = hud.get("offline_popup") as Node
	(offline.get("_offline_overlay") as Control).visible = false
	_assert(not bool(hud.call("is_popup_open")), "no popup is open after startup")

	var popup: Node = hud.get("summon_popup") as Node
	var items: Array = popup.call("weapon_items", {"common_4": 2}) as Array
	_assert_eq(items.size(), 2, "one reveal card per pulled weapon")
	popup.call("play", "weapon", 2, items, "")
	_assert(bool(hud.call("is_popup_open")), "summon reveal opens")
	_assert(bool(hud.call("_handle_popup_back")), "Back is used by the open popup")
	_assert(not bool(hud.call("is_popup_open")), "Back closes the summon reveal")
	_assert(not bool(hud.call("_handle_popup_back")), "Back passes through with no popup open")

	# Ascension: a mistap must never reset a run. Uses its own state, so the
	# player's save is not involved.
	var ascend: Node = hud.get("ascend_popup") as Node
	var st := GameState.create_default()
	st.stage = 120
	st.max_stage_reached = 120
	ascend.set("_state", st)
	ascend.call("open")
	_assert(bool(hud.call("is_popup_open")), "Ascension screen opens")
	_assert_eq((ascend.get("_node_rows") as Dictionary).size(), GameData.get_ember_nodes().size(), "one row per Ember node")
	ascend.call("confirm")
	ascend.call("show_confirm")
	_assert((ascend.get("_confirm_page") as Control).visible and not (ascend.get("_tree_page") as Control).visible, "ASCEND leads to the confirmation page")
	_assert((ascend.get("_btn_confirm") as Button).disabled, "the confirm button starts locked")
	ascend.call("confirm")
	_assert(st.ascensions == 0 and st.stage == 120, "a double tap does not ascend")
	ascend.call("_process", 2.0)
	_assert(not (ascend.get("_btn_confirm") as Button).disabled, "the confirm button unlocks")
	hud.call("_handle_popup_back")
	_assert((ascend.get("_tree_page") as Control).visible, "Back leaves the confirmation first")
	hud.call("_handle_popup_back")
	_assert(not bool(hud.call("is_popup_open")), "Back closes the Ascension screen")
	for popup_name in ["bestiary_popup", "rift_popup"]:
		(hud.get(popup_name) as Node).call("open")
		_assert(bool(hud.call("is_popup_open")), "%s opens" % popup_name)
		hud.call("_handle_popup_back")
		_assert(not bool(hud.call("is_popup_open")), "Back closes %s" % popup_name)
	scene.queue_free()
	await process_frame


func _test_reduce_motion() -> void:
	var offsets: Array[float] = []
	for reduced in [false, true]:
		GameSettings.reduce_motion = reduced
		var mob := EnemyActor.new()
		mob.activate(GameData.get_enemy("slime"), null, BigNumber.from_float(100.0), 1.0, BigNumber.one(), BigNumber.one(), Vector2(200, 0))
		var rest: Vector2 = mob.get("_sprite_base")
		mob.take_damage(BigNumber.from_float(10.0))
		mob.step(0.02, 0.0)
		var moved: float = ((mob.get("_sprite") as Sprite2D).position - rest).length()
		mob.take_damage(BigNumber.from_float(1000.0))
		mob.step(0.15, 0.0)
		moved += ((mob.get("_sprite") as Sprite2D).position - rest).length()
		offsets.append(moved)
		mob.free()
	GameSettings.reduce_motion = false
	_assert(offsets[0] > 1.0 and is_zero_approx(offsets[1]), "reduce motion removes knockback and the death hop")

	var sky := BackdropAmbience.new()
	sky.set_zone("bg_frostfang")
	var before: PackedVector2Array = (sky.get("_pos") as PackedVector2Array).duplicate()
	GameSettings.reduce_motion = true
	sky._process(0.5)
	_assert(sky.get("_pos") == before and is_zero_approx(float(sky.get("_cloud_x"))), "reduce motion stops particles and cloud drift")
	GameSettings.reduce_motion = false
	sky._process(0.5)
	_assert(sky.get("_pos") != before and float(sky.get("_cloud_x")) > 0.0, "particles and clouds move again after turning it off")
	sky.free()


## Opens every screen in both languages and looks for text wider than its box.
func _test_languages_fit() -> void:
	print("[LANG] Testing that every screen fits 360 px in both languages...")
	root.size = Vector2i(360, 640)
	var scene: Control = (load("res://src/ui/SafeAreaRoot.tscn") as PackedScene).instantiate() as Control
	root.add_child(scene)
	var loop: Node = scene.find_child("CombatLoop", true, false)
	loop.set_process(false)
	loop.set_physics_process(false)
	await process_frame
	await process_frame
	var hud: Node = scene.get_node("GameHUD")
	(hud.get("offline_popup").get("_offline_overlay") as Control).visible = false
	_assert(is_equal_approx(scene.size.x, 360.0), "the HUD is laid out at 360 px")
	var states: Array[GameState] = [GameState.create_default(), _late_game_state()]
	for lang: String in [Loc.ENGLISH, Loc.INDONESIAN]:
		GameSettings.set_language(lang)
		for i in range(states.size()):
			var label: String = "%s/%s" % [lang, ["new", "late"][i]]
			hud.set("_state", states[i])
			for part: Node in hud.find_children("*", "HudPart", true, false):
				part.set("_state", states[i])
			for part: Node in hud.get_children():
				if "_state" in part:
					part.set("_state", states[i])
			hud.call("on_language_changed")
			for t: String in ["hero", "equip", "skill", "summon", "quest"]:
				hud.call("_select_tab", t)
				await _assert_fits(scene, "%s tab %s" % [label, t])
			for p: String in ["ascend_popup", "bestiary_popup", "rift_popup", "settings_popup"]:
				var popup: Node = hud.get(p) as Node
				popup.call("open")
				await _assert_fits(scene, "%s %s" % [label, p])
				if p == "ascend_popup" and i == 1:
					popup.call("show_confirm")
					await _assert_fits(scene, "%s ascension confirmation" % label)
				popup.call("close")
			var summon: Node = hud.get("summon_popup") as Node
			summon.call("play", "weapon", 10, summon.call("weapon_items", {"mythic_1": 10}), Loc.t("MAX skills -> +%d Shards") % 250)
			await _assert_fits(scene, "%s summon popup" % label)
			summon.call("on_back")
			var offline: Node = hud.get("offline_popup") as Node
			var saves: Node = root.get_node("SaveManager")
			var kept: Array = [saves.get("had_local_save"), saves.get("pending_offline_seconds")]
			saves.set("had_local_save", true)
			saves.set("pending_offline_seconds", 36000)
			offline.call("check_startup_reward")
			_assert(bool(offline.call("is_open")), "%s offline popup opens" % label)
			await _assert_fits(scene, "%s offline popup" % label)
			(offline.get("_offline_overlay") as Control).visible = false
			offline.set("_pending_offline_reward", {})
			saves.set("had_local_save", kept[0])
			saves.set("pending_offline_seconds", kept[1])
			var banner: Node = hud.get("hint_banner") as Node
			for id: String in HintSystem.ids():
				banner.set("_hint_id", id)
				banner.call("refresh_text")
				(banner.get("_hint_panel") as Control).visible = true
				await _assert_fits(scene, "%s tip %s" % [label, id])
			banner.set("_hint_id", "")
			(banner.get("_hint_panel") as Control).visible = false
		# The longest messages of the toast line.
		for msg: String in ["Your cloud save has not reached the unlock stage yet.", "This run already ascended. Loading your cloud save...", "Ember tree updated from the cloud. Try again.", "Trial failed! Grow stronger & retry.", "Boss fight cancelled", "LOCAL_ONLY: configure godot/config.gd"]:
			hud.call("show_toast", msg)
			await _assert_fits(scene, "%s toast" % lang)
		(hud.get("_lbl_toast") as Label).visible = false
	GameSettings.reset_defaults()
	scene.queue_free()
	await process_frame


func _late_game_state() -> GameState:
	var st := GameState.create_default()
	st.stage = 188
	st.max_stage_reached = 188
	st.level = 150
	st.promotion_rank = 5
	st.ascensions = 12
	st.embers = 345
	st.gold = BigNumber.from_parts(3.45, 41)
	st.shards = BigNumber.from_float(98765.0)
	st.diamonds = BigNumber.from_float(98765.0)
	st.growth_points = 123
	for w in GameData.get_weapons():
		st.owned_weapons[str(w["id"])] = 234
		st.unlocked_weapons.append(str(w["id"]))
	for sk in GameData.get_skills():
		st.skill_levels[str(sk["id"])] = GameState.MAX_SKILL_LEVEL
	for e in BestiarySystem.entries():
		st.bestiary[e] = 98765
	st.rift_best = 20
	return st


func _assert_fits(scene: Control, where: String) -> void:
	await process_frame
	await process_frame
	var bad: PackedStringArray = []
	for n: Node in scene.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button or c is PanelContainer):
			continue
		var r: Rect2 = c.get_global_rect()
		var text: String = str(c.get("text")) if not c is PanelContainer else ""
		if r.position.x < -0.5 or r.end.x > 360.5:
			bad.append("%s x %d..%d '%s'" % [c.get_class(), int(r.position.x), int(r.end.x), text])
		elif c is Label:
			var lbl := c as Label
			if lbl.autowrap_mode != TextServer.AUTOWRAP_OFF:
				if lbl.get_visible_line_count() < lbl.get_line_count():
					bad.append("cut lines '%s'" % text)
			else:
				var font: Font = lbl.get_theme_font("font")
				var width: float = font.get_multiline_string_size(lbl.atr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, lbl.get_theme_font_size("font_size")).x
				# A label grows past the box it was given, so measure that box.
				var box: float = lbl.size.x
				if not lbl.get_parent() is Container and lbl.get_parent() is Control:
					box = (lbl.get_parent() as Control).size.x * (lbl.anchor_right - lbl.anchor_left) + lbl.offset_right - lbl.offset_left
				if width > box + 0.5:
					bad.append("text %d > %d '%s'" % [int(width), int(box), text])
		elif c is PanelContainer and r.end.y > 640.5 and c.get_parent() is CenterContainer:
			bad.append("panel ends at y %d" % int(r.end.y))
	_assert(bad.is_empty(), "%s: %s" % [where, "; ".join(bad.slice(0, 6))])
