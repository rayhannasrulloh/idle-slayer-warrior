extends SceneTree
## Headless unit & integration test runner for Phase 2.
## Run: Godot_v4.6.2-stable_win64_console.exe --headless --path godot --script res://tests/test_runner.gd

var _passed: int = 0
var _failed: int = 0
var _save_mgr_script: GDScript
var _combat_loop_script: GDScript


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
	print("=== IDLE SLAYER WARRIOR — Phase 2 Headless Tests ===")
	_save_mgr_script = load("res://src/core/SaveManager.gd") as GDScript
	_combat_loop_script = load("res://src/combat/CombatLoop.gd") as GDScript
	_test_bignumber()
	_test_stat_calc()
	_test_save_manager()
	await _test_combat_loop_and_pools()
	print("=== Results: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_bignumber() -> void:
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
	st.gold = BigNumber.from_float(100.0)
	var c0 := StatCalc.enhance_cost("atk", 0)
	_assert(st.try_buy_enhance("atk"), "buy ATK lv 0->1 succeeds with 100 G")
	_assert_eq(st.get_enhance_level("atk"), 1, "ATK level incremented to 1")
	_assert(st.gold.eq(BigNumber.from_float(100.0).sub_clamped(c0)), "Gold deducted properly")

	# Stage scaling monotonic growth
	_assert(StatCalc.mob_hp(10).gt(StatCalc.mob_hp(1)), "Stage 10 mob HP > Stage 1")
	_assert(StatCalc.boss_hp(10).gt(StatCalc.mob_hp(10).mul_float(25.0)), "Stage 10 boss is gear-check spike")
	_assert(StatCalc.stage_wave_quota(120) >= 12, "Wave quota ramps to >= 12 by Stage 120")


func _test_save_manager() -> void:
	print("[3/4] Testing SaveManager...")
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
	s1.equipped_weapon_id = "rare"
	s1.owned_weapons = { "common": 3, "rare": 1 }
	_assert(_save_mgr_script.call("save_to_path", s1, path), "save_to_path succeeds")

	var s2 := GameState.create_default()
	_assert(_save_mgr_script.call("load_from_path", s2, path), "load_from_path succeeds")
	_assert(s2.gold.eq(s1.gold), "BigNumber gold (4.25e36) round-trips intact")
	_assert_eq(s2.stage, 7, "stage persists")
	_assert_eq(s2.wave_kills, 3, "wave_kills persists")
	_assert_eq(s2.auto_boss, true, "auto_boss persists")
	_assert_eq(s2.get_enhance_level("atk"), 14, "enhance_levels persist")
	_assert_eq(s2.equipped_weapon_id, "rare", "equipped_weapon_id persists")
	_assert_eq(int(s2.owned_weapons.get("common", 0)), 3, "owned_weapons persist")

	# Corrupt JSON fallback
	var bad := FileAccess.open(path, FileAccess.WRITE)
	bad.store_string("{not valid json!!!")
	bad = null
	var s3 := GameState.create_default()
	_assert(not _save_mgr_script.call("load_from_path", s3, path), "corrupt JSON safely returns false")

	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_path)


func _test_combat_loop_and_pools() -> void:
	print("[4/4] Testing CombatLoop, Object Pools, 3 Skills, Boss Progression...")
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

	# Verify all 3 starter skills fired!
	_assert(int(loop.call("get_skill_cast_count", "ember_arc")) >= 1, "Ember Arc (ACTIVE_STRIKE) fired")
	_assert(int(loop.call("get_skill_cast_count", "frost_lance")) >= 1, "Frost Lance (ACTIVE_CD 5s) fired")
	_assert(int(loop.call("get_skill_cast_count", "cinder_burst")) >= 1, "Cinder Burst (ACTIVE_CD 10s) fired")

	# Verify zero pool growth (no per-hit instantiate/queue_free!)
	_assert_eq(loop.get("enemy_pool").get_pool_capacity(), enemy_cap, "EnemyPool capacity unchanged")
	_assert_eq(loop.get("vfx_pool").get_pool_capacity(), vfx_cap, "VfxPool capacity unchanged")
	_assert_eq(loop.get("dmg_pool").get_pool_capacity(), dmg_cap, "DamageTextPool capacity unchanged")

	# Verify boss timeout gracefully falls back to FARMING
	st.stage = 30
	st.enhance_levels["atk"] = 0
	loop.call("initialize", st, false)
	_assert(bool(loop.call("start_boss_fight")), "start_boss_fight enters BOSS_FIGHT")
	_assert_eq(str(loop.get("mode")), mode_boss, "mode is BOSS_FIGHT")
	for _t in range(700): # 35s > 30s boss limit
		loop.call("step", 0.05)
		if str(loop.get("mode")) == mode_farming:
			break
	_assert_eq(str(loop.get("mode")), mode_farming, "boss timeout/defeat returns cleanly to FARMING")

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
