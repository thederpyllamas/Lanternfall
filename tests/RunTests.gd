class_name RunTests
extends SceneTree

const Enemy = preload("res://scripts/entities/Enemy.gd")
const EconomyManager = preload("res://scripts/core/EconomyManager.gd")
const KeeperSystem = preload("res://scripts/core/KeeperSystem.gd")
const WaveSystem = preload("res://scripts/core/WaveSystem.gd")
const MapSystem = preload("res://scripts/core/MapSystem.gd")
const HeroSystem = preload("res://scripts/core/HeroSystem.gd")
const ModeSystem = preload("res://scripts/core/ModeSystem.gd")
const GameManagerScript = preload("res://scripts/core/GameManager.gd")
const MasteryManager = preload("res://scripts/core/MasteryManager.gd")
const AchievementManager = preload("res://scripts/core/AchievementManager.gd")
const SaveManager = preload("res://scripts/core/SaveManager.gd")
const LanternfallGame = preload("res://scripts/MillRoad.gd")

func _make_skill_runner(hero_catalog_value: Dictionary, enemy_catalog_value: Dictionary):
	var runner = LanternfallGame.new()
	runner.game = GameManagerScript.new()
	runner.game.configure_mode(ModeSystem.get_mode("medium_standard"))
	runner.game.current_wave = 1
	runner.hero_catalog = hero_catalog_value
	runner.enemy_catalog = enemy_catalog_value
	runner.profile = {"progression": {}}
	runner.mastery_manager = MasteryManager.new()
	runner.mastery_manager.load_progress(runner.profile)
	runner.achievement_manager = AchievementManager.new()
	runner.achievement_manager.load_progress(runner.profile)
	runner.mastery_bonuses = {}
	runner.battery_saver = true
	runner.sound_enabled = false
	runner.show_map_select = false
	runner.tutorial_active = false
	runner.result = ""
	runner.running = true
	runner.buff_disrupted_timer = 0.0
	runner.towers = []
	runner.foes = []
	runner.shots = []
	runner.pending = []
	var skill_curve = Curve2D.new()
	skill_curve.add_point(Vector2(-1000, 500))
	skill_curve.add_point(Vector2(6000, 500))
	runner.map_paths = [{"curve": skill_curve, "shadow": false}]
	runner.road = skill_curve
	runner.active_map_data = {"name": "Skill Test Range", "blockers": [], "round_payout_multiplier": 1.0}
	return runner

func _initialize() -> void:
	print("--- LANTERNFALL HEADLESS UNIT TESTS START ---")
	var passed = 0
	var failed = 0
	
	# Test 1: Damage & Armor
	var enemy = Enemy.new()
	enemy.initialize("husk", PackedVector2Array([Vector2.ZERO, Vector2.UP]))
	var initial_hp = enemy.hp
	enemy.take_damage(50, 1) # Armor 3 - 1 = 2 -> 50 - 2 = 48 damage
	if enemy.hp < initial_hp:
		print("PASSED: TestDamage")
		passed += 1
	else:
		print("FAILED: TestDamage")
		failed += 1
	enemy.queue_free()
	
	# Test 2: Economy & Sell
	var sell_val = EconomyManager.get_sell_value(1000, false)
	if sell_val == 700:
		print("PASSED: TestEconomy Sell")
		passed += 1
	else:
		print("FAILED: TestEconomy Sell")
		failed += 1
		
	var champs_sell = EconomyManager.get_sell_value(1000, true)
	if champs_sell == 0:
		print("PASSED: TestEconomy CHIMPS Sell")
		passed += 1
	else:
		print("FAILED: TestEconomy CHIMPS Sell")
		failed += 1

	# Test 3: Keeper catalog and tier data
	var keeper_catalog = KeeperSystem.load_catalog()
	var keeper_data_valid = keeper_catalog.size() == 8
	for keeper_id in keeper_catalog:
		var keeper: Dictionary = keeper_catalog[keeper_id]
		for path_index in range(3):
			var path: Array = keeper.paths["path_%d" % (path_index + 1)]
			if path.size() != 5 or int(path[4].cost) < 8000 or int(path[4].cost) > 35000:
				keeper_data_valid = false
	if keeper_data_valid:
		print("PASSED: TestKeeperCatalog")
		passed += 1
	else:
		print("FAILED: TestKeeperCatalog")
		failed += 1

	# Test 4: Data-driven upgrade effects
	var slinger_stats = KeeperSystem.build_stats(keeper_catalog["slinger"], [0, 2, 0])
	var maxed_slinger_stats = KeeperSystem.build_stats(keeper_catalog["slinger"], [5, 0, 0])
	var bellringer_stats = KeeperSystem.build_stats(keeper_catalog["bellringer"], [1, 0, 0])
	var kiln_base_stats = KeeperSystem.build_stats(keeper_catalog["kiln"], [0, 0, 0])
	if int(slinger_stats.pierce) == 6 and float(maxed_slinger_stats.damage) >= 160.0 and int(maxed_slinger_stats.pierce) >= 4 and float(bellringer_stats.slow_duration) >= 1.5 and float(kiln_base_stats.splash) > 0.0:
		print("PASSED: TestKeeperUpgradeStats")
		passed += 1
	else:
		print("FAILED: TestKeeperUpgradeStats")
		failed += 1

	# Test 5: BTD6-style crosspath restrictions
	var crosspath_valid = KeeperSystem.can_upgrade([0, 0, 0], 0)
	crosspath_valid = crosspath_valid and KeeperSystem.can_upgrade([5, 2, 0], 2) == false
	crosspath_valid = crosspath_valid and KeeperSystem.can_upgrade([3, 2, 0], 0)
	crosspath_valid = crosspath_valid and KeeperSystem.can_upgrade([3, 2, 0], 1) == false
	crosspath_valid = crosspath_valid and KeeperSystem.can_upgrade([3, 2, 0], 2) == false
	crosspath_valid = crosspath_valid and KeeperSystem.can_upgrade([3, 1, 0], 1)
	crosspath_valid = crosspath_valid and KeeperSystem.can_upgrade([2, 1, 0], 0)
	crosspath_valid = crosspath_valid and KeeperSystem.can_upgrade([2, 2, 0], 0)
	if crosspath_valid:
		print("PASSED: TestKeeperCrosspaths")
		passed += 1
	else:
		print("FAILED: TestKeeperCrosspaths")
		failed += 1

	# Test 6: Authored rounds, enemy data, bosses, and freeplay scaling
	var wave_data = WaveSystem.load_wave_data()
	var enemy_data = WaveSystem.load_enemy_catalog()
	var rounds: Array = wave_data.get("rounds", [])
	var wave_data_valid = rounds.size() == 100
	for enemy_id in ["mote", "skitter", "husk", "shade", "splitter", "mender", "stone_colossus", "shadow_shifter", "gale_warden", "void_reaver"]:
		if not enemy_data.has(enemy_id):
			wave_data_valid = false
	wave_data_valid = wave_data_valid and enemy_data.get("splitter", {}).get("children", {}).get("count", 0) == 3
	wave_data_valid = wave_data_valid and enemy_data.get("mender", {}).get("heal_amount", 0) > 0
	for round_index in range(rounds.size()):
		var round_data: Dictionary = rounds[round_index]
		if int(round_data.get("round", 0)) != round_index + 1 or int(round_data.get("coin_payout", 0)) <= 0:
			wave_data_valid = false
		for group_value in round_data.get("groups", []):
			var group: Dictionary = group_value
			if not enemy_data.has(str(group.get("enemy_type", ""))):
				wave_data_valid = false
			if int(group.get("count", 0)) <= 0 or float(group.get("interval", 0.0)) <= 0.0 or float(group.get("health_multiplier", 0.0)) <= 0.0:
				wave_data_valid = false
	var expected_bosses = {
		40: "stone_colossus",
		60: "shadow_shifter",
		80: "gale_warden",
		100: "void_reaver",
		120: "void_reaver"
	}
	for boss_round in expected_bosses:
		var boss_found = false
		for group in WaveSystem.build_round(int(boss_round), wave_data).get("groups", []):
			if bool(group.get("is_boss", false)) and str(group.get("enemy_type", "")) == str(expected_bosses[boss_round]):
				boss_found = true
		if not boss_found:
			wave_data_valid = false
	var round_100 = WaveSystem.build_round(100, wave_data)
	var round_120 = WaveSystem.build_round(120, wave_data)
	var round_100_boss_hp = 0.0
	var round_120_boss_hp = 0.0
	for group in round_100.groups:
		if bool(group.get("is_boss", false)):
			round_100_boss_hp = float(group.health_multiplier)
	for group in round_120.groups:
		if bool(group.get("is_boss", false)):
			round_120_boss_hp = float(group.health_multiplier)
	wave_data_valid = wave_data_valid and round_120_boss_hp > round_100_boss_hp
	var boss_rush_build_mode = ModeSystem.get_mode("boss_rush")
	var boss_rush_config = wave_data.get("boss_rush", {})
	var boss_rush_rounds = boss_rush_config.get("rounds", []) if boss_rush_config is Dictionary else []
	wave_data_valid = wave_data_valid and boss_rush_rounds.size() == 10
	wave_data_valid = wave_data_valid and WaveSystem.build_round(11, wave_data, boss_rush_build_mode).is_empty()
	var first_boss_rush_ok = false
	var last_boss_rush_ok = false
	for boss_rush_index in range(boss_rush_rounds.size()):
		var rush_round = WaveSystem.build_round(boss_rush_index + 1, wave_data, boss_rush_build_mode)
		wave_data_valid = wave_data_valid and int(rush_round.get("round", 0)) == boss_rush_index + 1 and int(rush_round.get("coin_payout", 0)) > 0
		var rush_boss_count = 0
		var rush_escort_count = 0
		for rush_group in rush_round.get("groups", []):
			if not enemy_data.has(str(rush_group.get("enemy_type", ""))):
				wave_data_valid = false
			if int(rush_group.get("count", 0)) <= 0 or float(rush_group.get("interval", 0.0)) <= 0.0 or float(rush_group.get("health_multiplier", 0.0)) <= 0.0:
				wave_data_valid = false
			if bool(rush_group.get("is_boss", false)):
				rush_boss_count += 1
			else:
				rush_escort_count += 1
		wave_data_valid = wave_data_valid and rush_boss_count >= 1 and rush_escort_count >= 1
		if boss_rush_index == 0:
			for rush_group in rush_round.get("groups", []):
				if bool(rush_group.get("is_boss", false)) and str(rush_group.get("enemy_type", "")) == "stone_colossus":
					first_boss_rush_ok = true
		if boss_rush_index == boss_rush_rounds.size() - 1:
			for rush_group in rush_round.get("groups", []):
				if bool(rush_group.get("is_boss", false)) and str(rush_group.get("enemy_type", "")) == "void_reaver" and str(rush_group.get("display_name", "")) == "Void Reaver Ascendant" and float(rush_group.get("speed_multiplier", 1.0)) > 1.0:
					last_boss_rush_ok = true
	wave_data_valid = wave_data_valid and first_boss_rush_ok and last_boss_rush_ok
	if wave_data_valid:
		print("PASSED: TestEnemyRoundsAndBosses")
		passed += 1
	else:
		print("FAILED: TestEnemyRoundsAndBosses")
		failed += 1

	# Test 7: Map roster and playable layout data
	var map_catalog = MapSystem.load_catalog()
	var map_roster = MapSystem.get_roster(map_catalog)
	var map_data_valid = map_roster.size() == 6
	var map_counts = {"Beginner": 0, "Intermediate": 0, "Advanced": 0, "Expert": 0}
	var prior_difficulty_rank = -1
	var difficulty_ranks = {"Beginner": 0, "Intermediate": 1, "Advanced": 2, "Expert": 3}
	for map_id_value in map_roster:
		var map_id = str(map_id_value)
		var map_data = MapSystem.get_map(map_catalog, map_id)
		var difficulty = str(map_data.get("difficulty", ""))
		if not map_counts.has(difficulty):
			map_data_valid = false
		else:
			map_counts[difficulty] = int(map_counts[difficulty]) + 1
			if int(difficulty_ranks[difficulty]) < prior_difficulty_rank:
				map_data_valid = false
			prior_difficulty_rank = int(difficulty_ranks[difficulty])
		if str(map_data.get("name", "")).is_empty() or str(map_data.get("archetype", "")).is_empty():
			map_data_valid = false
		if float(map_data.get("round_payout_multiplier", 0.0)) <= 0.0 or map_data.get("paths", []).is_empty() or map_data.get("buildable_regions", []).is_empty():
			map_data_valid = false
		for region in map_data.get("buildable_regions", []):
			if float(region.get("width", 0.0)) < 48.0 or float(region.get("height", 0.0)) < 48.0:
				map_data_valid = false
				break
		for route in map_data.get("paths", []):
			if route.get("points", []).size() < 2:
				map_data_valid = false
	map_data_valid = map_data_valid and map_counts == {"Beginner": 2, "Intermediate": 1, "Advanced": 1, "Expert": 2}
	map_data_valid = map_data_valid and MapSystem.get_map(map_catalog, "twin_bridges").get("paths", []).size() == 2
	map_data_valid = map_data_valid and MapSystem.get_map(map_catalog, "crosswind_valley").get("paths", [])[1].get("shadow", false)
	map_data_valid = map_data_valid and MapSystem.get_map(map_catalog, "sunken_chapel").get("paths", []).size() >= 3
	map_data_valid = map_data_valid and MapSystem.get_map(map_catalog, "infernal_abyss").get("paths", []).size() >= 3
	if map_data_valid:
		print("PASSED: TestMapRosterAndLayouts")
		passed += 1
	else:
		print("FAILED: TestMapRosterAndLayouts")
		failed += 1

	# Test 8: Save and Load
	var test_data = {"coins": 999, "wave": 42}
	SaveManager.save_game(test_data)
	var loaded = SaveManager.load_game()
	if loaded.get("coins") == 999 and loaded.get("wave") == 42:
		print("PASSED: TestSaves")
		passed += 1
	else:
		print("FAILED: TestSaves")
		failed += 1
		
	# Test 9: Difficulty modes and deterministic Daily Seed
	var modes = ModeSystem.get_modes()
	var mode_data_valid = modes.size() == 16
	var primary_mode = ModeSystem.get_mode("easy_primary_only")
	var chimps_mode = ModeSystem.get_mode("hard_chimps")
	var boss_rush_mode_data = ModeSystem.get_mode("boss_rush")
	mode_data_valid = mode_data_valid and int(ModeSystem.get_mode("easy_standard").lives) == 200
	mode_data_valid = mode_data_valid and int(ModeSystem.get_mode("medium_standard").lives) == 150
	mode_data_valid = mode_data_valid and int(ModeSystem.get_mode("hard_standard").lives) == 100
	mode_data_valid = mode_data_valid and ModeSystem.keeper_allowed(primary_mode, keeper_catalog.slinger)
	mode_data_valid = mode_data_valid and not ModeSystem.keeper_allowed(primary_mode, keeper_catalog.harpooner)
	mode_data_valid = mode_data_valid and bool(chimps_mode.get("no_bonus_income", false)) and not bool(chimps_mode.get("no_income", false)) and bool(chimps_mode.get("no_selling", false)) and bool(chimps_mode.get("no_mastery", false))
	mode_data_valid = mode_data_valid and int(ModeSystem.get_mode("easy_deflation").get("round_limit", 0)) == 40
	mode_data_valid = mode_data_valid and is_equal_approx(float(ModeSystem.get_mode("hard_impoppable").get("cost_multiplier", 1.0)), 1.2)
	mode_data_valid = mode_data_valid and bool(boss_rush_mode_data.get("boss_rush", false)) and int(boss_rush_mode_data.get("coins", 0)) == 1200 and int(boss_rush_mode_data.get("lives", 0)) == 50 and int(boss_rush_mode_data.get("round_limit", 0)) == 10
	var daily_date = {"year": 2027, "month": 1, "day": 2}
	var daily_one = ModeSystem.get_daily(daily_date, map_roster)
	var daily_two = ModeSystem.get_daily(daily_date, map_roster)
	mode_data_valid = mode_data_valid and daily_one.map_id == daily_two.map_id and daily_one.daily_source_mode == daily_two.daily_source_mode
	if mode_data_valid:
		print("PASSED: TestModesAndDailySeed")
		passed += 1
	else:
		print("FAILED: TestModesAndDailySeed")
		failed += 1

	# Test 10: Hero passives and permanent knowledge
	var hero_catalog = HeroSystem.load_catalog()
	var hero_data_valid = hero_catalog.size() == 3
	var passive_levels = [2, 4, 7, 10, 14, 17, 20]
	for hero_id in ["wren", "bram", "ysolde"]:
		var hero: Dictionary = hero_catalog.get(hero_id, {})
		var actual_levels = []
		for passive in hero.get("passives", []):
			actual_levels.append(int(passive.get("level", 0)))
		hero_data_valid = hero_data_valid and actual_levels == passive_levels
		var max_hero_stats = HeroSystem.build_stats(hero, 20)
		hero_data_valid = hero_data_valid and float(max_hero_stats.get("damage", 0.0)) > 0.0 and float(max_hero_stats.get("range", 0.0)) > 0.0
	var mastery = MasteryManager.new()
	mastery.embers = 150
	hero_data_valid = hero_data_valid and mastery.unlock_perk("sharp_edge", 100)
	hero_data_valid = hero_data_valid and is_equal_approx(float(mastery.get_bonuses().get("slinger_damage_mult", 0.0)), 1.1)
	hero_data_valid = hero_data_valid and not mastery.unlock_perk("heavy_impact", 250, true)
	if hero_data_valid:
		print("PASSED: TestHeroesAndKnowledge")
		passed += 1
	else:
		print("FAILED: TestHeroesAndKnowledge")
		failed += 1

	# Test 11: Versioned save defaults and migration
	var migrated = SaveManager._normalize({"version": 1, "settings": {"fps_cap": 60}})
	var save_schema_valid = int(migrated.get("version", 0)) == SaveManager.CURRENT_VERSION
	save_schema_valid = save_schema_valid and int(migrated.get("settings", {}).get("fps_cap", 0)) == 60
	save_schema_valid = save_schema_valid and migrated.get("progression", {}).get("hero_levels", {}).get("wren", 0) == 1
	save_schema_valid = save_schema_valid and (migrated.get("progression", {}).get("field_guide", []) is Array)
	var guide_save_migration = SaveManager._normalize({"version": 2, "progression": {"field_guide": ["mote", "shade", "mote"]}})
	save_schema_valid = save_schema_valid and guide_save_migration.get("progression", {}).get("field_guide", []).size() == 2
	save_schema_valid = save_schema_valid and (migrated.get("progression", {}).get("map_records", {}) is Dictionary)
	var record_migration = SaveManager._normalize({"version": 3, "progression": {"best_rounds": {"mill_road": 60}}})
	var migrated_map_record: Dictionary = record_migration.get("progression", {}).get("map_records", {}).get("mill_road", {})
	save_schema_valid = save_schema_valid and int(migrated_map_record.get("best_rounds", {}).get("medium_standard", 0)) == 60
	save_schema_valid = save_schema_valid and bool(migrated_map_record.get("medals", {}).get("bronze", false)) and bool(migrated_map_record.get("medals", {}).get("silver", false)) and not bool(migrated_map_record.get("medals", {}).get("gold", false))
	save_schema_valid = save_schema_valid and record_migration.get("progression", {}).get("best_rounds", {}).is_empty()
	save_schema_valid = save_schema_valid and (migrated.get("saved_run", {}) is Dictionary) and migrated.get("saved_run", {}).is_empty()
	if save_schema_valid:
		print("PASSED: TestVersionedSaveMigration")
		passed += 1
	else:
		print("FAILED: TestVersionedSaveMigration")
		failed += 1

	# Test 12: Minimum touch target dimensions
	var game_node = LanternfallGame.new()
	var touch_target = game_node._touch_rect(Rect2(10, 20, 108, 62))
	var touch_target_valid = touch_target.size.x >= 88.0 and touch_target.size.y >= 88.0
	game_node.free()
	if touch_target_valid:
		print("PASSED: TestAccessibleTouchTargets")
		passed += 1
	else:
		print("FAILED: TestAccessibleTouchTargets")
		failed += 1

	# Test 13: Shadow lane is protected only through its defined middle segment
	var shadow_game = LanternfallGame.new()
	var shadow_curve = Curve2D.new()
	shadow_curve.add_point(Vector2.ZERO)
	shadow_curve.add_point(Vector2(1000, 0))
	shadow_game.map_paths = [{"curve": shadow_curve, "shadow": true, "shadow_start": 0.32, "shadow_end": 0.68}]
	var shadow_foe = {"shadow_lane": true, "path_index": 0, "d": 500.0}
	var shadow_rules_valid = shadow_game._is_in_shadow_segment(shadow_foe)
	shadow_foe["d"] = 200.0
	shadow_rules_valid = shadow_rules_valid and not shadow_game._is_in_shadow_segment(shadow_foe)
	shadow_foe["d"] = 800.0
	shadow_rules_valid = shadow_rules_valid and not shadow_game._is_in_shadow_segment(shadow_foe)
	shadow_game.free()
	if shadow_rules_valid:
		print("PASSED: TestShadowLaneCoverage")
		passed += 1
	else:
		print("FAILED: TestShadowLaneCoverage")
		failed += 1

	# Test 14: CHIMPS keeps standard cash but blocks bonus income; Deflation blocks all income
	var mode_game = GameManagerScript.new()
	mode_game.configure_mode(ModeSystem.get_mode("hard_chimps"))
	var chimps_start = mode_game.coins
	var standard_income = mode_game.add_coins(50)
	var bonus_income = mode_game.add_coins(50, true)
	var mode_cash_valid = standard_income == 50 and bonus_income == 0 and mode_game.coins == chimps_start + 50
	mode_game.configure_mode(ModeSystem.get_mode("easy_deflation"))
	var deflation_start = mode_game.coins
	standard_income = mode_game.add_coins(50)
	var deflation_refund = mode_game.refund_coins(700)
	mode_cash_valid = mode_cash_valid and standard_income == 0 and deflation_refund == 700 and mode_game.coins == deflation_start + 700
	mode_game.free()
	if mode_cash_valid:
		print("PASSED: TestModeIncomeRules")
		passed += 1
	else:
		print("FAILED: TestModeIncomeRules")
		failed += 1

	# Test 15: Every map provides enough legal, spaced buildable ground for a long run
	var map_runner = LanternfallGame.new()
	map_runner.game = GameManagerScript.new()
	map_runner.game.configure_mode(ModeSystem.get_mode("medium_standard"))
	map_runner.map_catalog = map_catalog
	map_runner.map_roster = map_roster
	map_runner.towers = []
	var map_capacity_valid = true
	for capacity_map_id in map_roster:
		map_runner._configure_map(str(capacity_map_id))
		var possible_positions = []
		for sample_x in range(12, 709, 12):
			for sample_y in range(120, 896, 12):
				var candidate = Vector2(float(sample_x), float(sample_y))
				if not map_runner._legal(candidate):
					continue
				var has_clearance = true
				for existing in possible_positions:
					if existing.distance_to(candidate) < 54.0:
						has_clearance = false
						break
				if has_clearance:
					possible_positions.append(candidate)
		if possible_positions.size() < 60:
			map_capacity_valid = false
	map_runner.game.free()
	map_runner.free()
	if map_capacity_valid:
		print("PASSED: TestMapBuildCapacity")
		passed += 1
	else:
		print("FAILED: TestMapBuildCapacity")
		failed += 1

	# Test 16: Freeplay Splitter children inherit their parent's scaling
	var scaling_runner = LanternfallGame.new()
	scaling_runner.game = GameManagerScript.new()
	scaling_runner.game.configure_mode(ModeSystem.get_mode("endless"))
	scaling_runner.enemy_catalog = enemy_data
	scaling_runner.profile = {"progression": {}}
	scaling_runner.mastery_bonuses = {}
	scaling_runner.towers = []
	var scaling_curve = Curve2D.new()
	scaling_curve.add_point(Vector2(0, 200))
	scaling_curve.add_point(Vector2(1200, 200))
	scaling_runner.map_paths = [{"curve": scaling_curve, "shadow": false}]
	scaling_runner.road = scaling_curve
	scaling_runner.active_map_data = {"name": "Scaling Test", "blockers": [], "round_payout_multiplier": 1.0}
	scaling_runner._spawn_foe({"enemy_type": "splitter", "health_multiplier": 10.0}, 300.0, 0)
	var scaling_valid = scaling_runner.foes.size() == 1
	if scaling_valid:
		scaling_runner._pop_foe(int(scaling_runner.foes[0].id), {})
		scaling_valid = scaling_runner.foes.size() == 3
		for child in scaling_runner.foes:
			scaling_valid = scaling_valid and is_equal_approx(float(child.max_hp), 160.0)
	scaling_runner.game.free()
	scaling_runner.free()
	if scaling_valid:
		print("PASSED: TestSplitterChildScaling")
		passed += 1
	else:
		print("FAILED: TestSplitterChildScaling")
		failed += 1

	# Test 17: Headless simulation smoke test with 500 enemies and 60 keepers
	var bench = LanternfallGame.new()
	bench.game = GameManagerScript.new()
	bench.game.configure_mode(ModeSystem.get_mode("endless"))
	bench.game.current_wave = 1
	bench.keeper_catalog = keeper_catalog
	bench.enemy_catalog = enemy_data
	bench.map_catalog = map_catalog
	bench.profile = {"progression": {}}
	bench.mastery_bonuses = {}
	bench.battery_saver = false
	bench.sound_enabled = false
	bench.buff_disrupted_timer = 0.0
	bench.result = ""
	bench.running = true
	bench.current_round_data = {"coin_payout": 0}
	bench.pending = []
	bench.shots = []
	bench.foes = []
	bench.towers = []
	var bench_curve = Curve2D.new()
	bench_curve.add_point(Vector2(-600, 500))
	bench_curve.add_point(Vector2(6000, 500))
	bench.map_paths = [{"curve": bench_curve, "shadow": false, "shadow_start": 0.32, "shadow_end": 0.68}]
	bench.road = bench_curve
	bench.active_map_data = {"name": "Benchmark Range", "blockers": [], "round_payout_multiplier": 1.0}
	var bench_keeper_ids = ["slinger", "bellringer", "kiln", "harpooner", "beekeeper", "lamplighter", "miller", "stormcaller"]
	for keeper_index in range(60):
		var bench_position = Vector2(70.0 + float(keeper_index % 20) * 34.0, 440.0 + float(int(keeper_index / 20)) * 60.0)
		bench.towers.append(bench._make_tower(bench_keeper_ids[keeper_index % bench_keeper_ids.size()], bench_position))
	for enemy_index in range(500):
		bench._spawn_foe({"enemy_type": "husk", "health_multiplier": 1000000.0, "speed_multiplier": 0.05}, 20.0 + float(enemy_index) * 5.0, 0)
	var bench_started = Time.get_ticks_usec()
	for _bench_tick in range(90):
		bench._tick(1.0 / 30.0)
	var bench_elapsed_ms = float(Time.get_ticks_usec() - bench_started) / 1000.0
	var ms_per_simulation_tick = bench_elapsed_ms / 90.0
	var performance_valid = bench.foes.size() == 500 and bench.towers.size() == 60 and ms_per_simulation_tick <= 40.0
	print("PERFORMANCE: 500 enemies + 60 keepers, %.3f ms per simulation tick" % ms_per_simulation_tick)
	bench.game.free()
	bench.free()
	if performance_valid:
		print("PASSED: TestPerformance500x60")
		passed += 1
	else:
		print("FAILED: TestPerformance500x60")
		failed += 1

	# Test 18: Enemy Field Guide data, encounter discovery, and saved entries
	var guide_ids = ["mote", "skitter", "husk", "shade", "splitter", "mender", "stone_colossus", "shadow_shifter", "gale_warden", "void_reaver"]
	var guide_valid = enemy_data.size() == 10
	for guide_enemy_id in guide_ids:
		var guide_entry: Dictionary = enemy_data.get(guide_enemy_id, {})
		guide_valid = guide_valid and not str(guide_entry.get("name", "")).is_empty()
		guide_valid = guide_valid and not str(guide_entry.get("color", "")).is_empty()
		guide_valid = guide_valid and not str(guide_entry.get("behavior", "")).is_empty()
		guide_valid = guide_valid and not str(guide_entry.get("ability_name", "")).is_empty()
		guide_valid = guide_valid and not str(guide_entry.get("ability_description", "")).is_empty()
		guide_valid = guide_valid and guide_entry.has("hp") and guide_entry.has("speed") and guide_entry.has("armor") and guide_entry.has("stealth")
	var guide_runner = LanternfallGame.new()
	guide_runner.enemy_catalog = enemy_data
	guide_runner.profile = {"progression": {}}
	guide_runner.discovered_enemies = []
	var guide_curve = Curve2D.new()
	guide_curve.add_point(Vector2(0, 200))
	guide_curve.add_point(Vector2(900, 200))
	guide_runner.map_paths = [{"curve": guide_curve, "shadow": false}]
	guide_runner.road = guide_curve
	guide_runner.active_map_data = {"name": "Guide Test", "blockers": [], "round_payout_multiplier": 1.0}
	guide_valid = guide_valid and not guide_runner._enemy_is_discovered("shade")
	guide_runner._spawn_foe({"enemy_type": "shade"}, 20.0, 0)
	guide_valid = guide_valid and guide_runner._enemy_is_discovered("shade")
	guide_valid = guide_valid and guide_runner.profile.get("progression", {}).get("field_guide", []).has("shade")
	guide_runner._spawn_foe({"enemy_type": "shade"}, 40.0, 0)
	guide_valid = guide_valid and guide_runner.discovered_enemies.size() == 1
	guide_valid = guide_valid and not guide_runner._enemy_is_discovered("void_reaver")
	guide_runner.free()
	if guide_valid:
		print("PASSED: TestEnemyFieldGuide")
		passed += 1
	else:
		print("FAILED: TestEnemyFieldGuide")
		failed += 1

	# Test 19: Hero active skills, cooldowns, pause/restart/removal guards
	var active_skill_valid = true
	var skill_effects = []
	for active_hero_id in ["wren", "bram", "ysolde"]:
		var active_definition: Dictionary = hero_catalog.get(active_hero_id, {}).get("active_skill", {})
		active_skill_valid = active_skill_valid and not active_definition.is_empty()
		active_skill_valid = active_skill_valid and not str(active_definition.get("name", "")).is_empty()
		active_skill_valid = active_skill_valid and not str(active_definition.get("description", "")).is_empty()
		active_skill_valid = active_skill_valid and float(active_definition.get("cooldown", 0.0)) > 0.0
		skill_effects.append(str(active_definition.get("effect", "")))
	active_skill_valid = active_skill_valid and skill_effects[0] != skill_effects[1] and skill_effects[1] != skill_effects[2] and skill_effects[0] != skill_effects[2]

	var wren_runner = _make_skill_runner(hero_catalog, enemy_data)
	var skill_wren = wren_runner._make_hero("wren", Vector2(200, 450))
	wren_runner.towers.append(skill_wren)
	for target_distance in [1000.0, 1050.0]:
		wren_runner._spawn_foe({"enemy_type": "husk", "health_multiplier": 100.0, "speed_multiplier": 0.0}, float(target_distance), 0)
	var wren_start_hp = [float(wren_runner.foes[0].hp), float(wren_runner.foes[1].hp)]
	active_skill_valid = active_skill_valid and wren_runner._activate_hero_skill(skill_wren)
	active_skill_valid = active_skill_valid and wren_runner.achievement_manager.used_hero_skills.has("wren")
	active_skill_valid = active_skill_valid and float(wren_runner.foes[0].hp) < wren_start_hp[0] and float(wren_runner.foes[1].hp) < wren_start_hp[1]
	active_skill_valid = active_skill_valid and float(skill_wren.skill_cooldown_remaining) > 0.0 and float(skill_wren.skill_flash_timer) > 0.0
	active_skill_valid = active_skill_valid and wren_runner.banner.contains("Flare Volley")
	var wren_cooldown_after_use = float(skill_wren.skill_cooldown_remaining)
	active_skill_valid = active_skill_valid and not wren_runner._activate_hero_skill(skill_wren)
	active_skill_valid = active_skill_valid and is_equal_approx(float(skill_wren.skill_cooldown_remaining), wren_cooldown_after_use)
	wren_runner._update_hero_skills(1.0)
	active_skill_valid = active_skill_valid and float(skill_wren.skill_cooldown_remaining) < wren_cooldown_after_use
	wren_runner.game.is_paused = true
	var paused_cooldown = float(skill_wren.skill_cooldown_remaining)
	active_skill_valid = active_skill_valid and not wren_runner._activate_hero_skill(skill_wren)
	active_skill_valid = active_skill_valid and is_equal_approx(float(skill_wren.skill_cooldown_remaining), paused_cooldown)
	wren_runner.game.is_paused = false
	wren_runner._update_hero_skills(float(skill_wren.skill_cooldown_remaining))
	active_skill_valid = active_skill_valid and float(skill_wren.skill_cooldown_remaining) <= 0.0
	wren_runner.running = false
	active_skill_valid = active_skill_valid and not wren_runner._activate_hero_skill(skill_wren)
	wren_runner.running = true
	wren_runner.towers.clear()
	active_skill_valid = active_skill_valid and not wren_runner._activate_hero_skill(skill_wren)
	wren_runner.towers.append(wren_runner._make_hero("wren", Vector2(200, 450)))
	active_skill_valid = active_skill_valid and float(wren_runner.towers[0].skill_cooldown_remaining) <= 0.0
	wren_runner.game.free()
	wren_runner.free()

	var bram_runner = _make_skill_runner(hero_catalog, enemy_data)
	var skill_bram = bram_runner._make_hero("bram", Vector2(100, 450))
	bram_runner.towers.append(skill_bram)
	for target_distance in [1000.0, 1040.0]:
		bram_runner._spawn_foe({"enemy_type": "husk", "health_multiplier": 100.0, "speed_multiplier": 0.0}, float(target_distance), 0)
	var bram_start_hp = [float(bram_runner.foes[0].hp), float(bram_runner.foes[1].hp)]
	active_skill_valid = active_skill_valid and bram_runner._activate_hero_skill(skill_bram)
	active_skill_valid = active_skill_valid and bram_runner.achievement_manager.used_hero_skills.has("bram")
	for stun_index in range(bram_runner.foes.size()):
		var stunned_foe: Dictionary = bram_runner.foes[stun_index]
		active_skill_valid = active_skill_valid and float(stunned_foe.hp) < bram_start_hp[stun_index]
		active_skill_valid = active_skill_valid and float(stunned_foe.slow_factor) <= 0.0 and float(stunned_foe.slow_timer) > 0.0
	active_skill_valid = active_skill_valid and float(skill_bram.skill_cooldown_remaining) > 0.0
	bram_runner.game.free()
	bram_runner.free()

	var ysolde_runner = _make_skill_runner(hero_catalog, enemy_data)
	var skill_ysolde = ysolde_runner._make_hero("ysolde", Vector2(100, 450))
	ysolde_runner.towers.append(skill_ysolde)
	ysolde_runner._spawn_foe({"enemy_type": "husk", "health_multiplier": 100.0, "speed_multiplier": 0.0}, 4000.0, 0)
	var ysolde_start_hp = float(ysolde_runner.foes[0].hp)
	active_skill_valid = active_skill_valid and ysolde_runner._activate_hero_skill(skill_ysolde)
	active_skill_valid = active_skill_valid and ysolde_runner.achievement_manager.used_hero_skills.has("ysolde")
	active_skill_valid = active_skill_valid and float(ysolde_runner.foes[0].hp) < ysolde_start_hp
	active_skill_valid = active_skill_valid and float(ysolde_runner.foes[0].slow_factor) <= 0.0 and float(ysolde_runner.foes[0].slow_timer) > 0.0
	active_skill_valid = active_skill_valid and float(skill_ysolde.skill_cooldown_remaining) > 0.0
	ysolde_runner.game.free()
	ysolde_runner.free()
	if active_skill_valid:
		print("PASSED: TestHeroActiveSkills")
		passed += 1
	else:
		print("FAILED: TestHeroActiveSkills")
		failed += 1

	# Test 20: Per-map/per-mode records, medals, and filter coverage
	var record_runner = LanternfallGame.new()
	record_runner.mode_list = modes
	var record_progression = {"map_records": {}}
	var records_valid = true
	record_runner._merge_map_record(record_progression, "mill_road", "medium_standard", 40)
	record_runner._merge_map_record(record_progression, "mill_road", "daily_seed", 18)
	record_runner._merge_map_record(record_progression, "mill_road", "boss_rush", 10)
	var mill_record: Dictionary = record_progression.get("map_records", {}).get("mill_road", {})
	records_valid = records_valid and int(mill_record.get("best_rounds", {}).get("medium_standard", 0)) == 40
	records_valid = records_valid and int(mill_record.get("best_rounds", {}).get("daily_seed", 0)) == 18
	records_valid = records_valid and int(mill_record.get("best_rounds", {}).get("boss_rush", 0)) == 10
	records_valid = records_valid and bool(mill_record.get("medals", {}).get("bronze", false))
	records_valid = records_valid and not bool(mill_record.get("medals", {}).get("silver", false))
	record_runner._merge_map_record(record_progression, "mill_road", "medium_standard", 30)
	mill_record = record_progression.get("map_records", {}).get("mill_road", {})
	records_valid = records_valid and int(mill_record.get("best_rounds", {}).get("medium_standard", 0)) == 40
	record_runner._merge_map_record(record_progression, "mill_road", "daily_seed", 100)
	mill_record = record_progression.get("map_records", {}).get("mill_road", {})
	records_valid = records_valid and int(mill_record.get("best_rounds", {}).get("medium_standard", 0)) == 40
	records_valid = records_valid and int(mill_record.get("best_rounds", {}).get("daily_seed", 0)) == 100
	records_valid = records_valid and bool(mill_record.get("medals", {}).get("gold", false))
	record_runner._merge_map_record(record_progression, "meadow_glade", "easy_standard", 25)
	var meadow_record: Dictionary = record_progression.get("map_records", {}).get("meadow_glade", {})
	records_valid = records_valid and int(meadow_record.get("best_rounds", {}).get("easy_standard", 0)) == 25
	records_valid = records_valid and not meadow_record.get("best_rounds", {}).has("medium_standard")
	var record_filter_ids = {}
	for filter_id in ["all", "standard", "special", "daily", "endless"]:
		for filter_mode_id in record_runner._record_mode_ids_for_filter(filter_id):
			record_filter_ids[str(filter_mode_id)] = true
	records_valid = records_valid and record_filter_ids.size() == 16
	records_valid = records_valid and record_runner._record_mode_ids_for_filter("standard").size() == 3
	records_valid = records_valid and record_runner._record_mode_ids_for_filter("special").size() == 11
	records_valid = records_valid and record_runner._record_mode_ids_for_filter("daily").size() == 1
	records_valid = records_valid and record_runner._record_mode_ids_for_filter("endless").size() == 1
	records_valid = records_valid and record_runner.profile.is_empty()
	records_valid = records_valid and SaveManager._normalize({"progression": {"map_records": record_progression.get("map_records", {})}}).get("progression", {}).get("map_records", {}).get("mill_road", {}).get("best_rounds", {}).get("daily_seed", 0) == 100
	record_runner.profile = {"progression": {}}
	record_runner.run_map_id = "mill_road"
	record_runner.game = GameManagerScript.new()
	record_runner.game.configure_mode(ModeSystem.get_mode("medium_standard"))
	record_runner._record_run_result(37)
	record_runner.game.configure_mode(ModeSystem.get_mode("daily_seed"))
	record_runner._record_run_result(12)
	record_runner.game.configure_mode(ModeSystem.get_mode("boss_rush"))
	record_runner._record_run_result(8)
	var run_record: Dictionary = record_runner.profile.get("progression", {}).get("map_records", {}).get("mill_road", {})
	records_valid = records_valid and int(run_record.get("best_rounds", {}).get("medium_standard", 0)) == 37
	records_valid = records_valid and int(run_record.get("best_rounds", {}).get("daily_seed", 0)) == 12
	records_valid = records_valid and int(run_record.get("best_rounds", {}).get("boss_rush", 0)) == 8
	record_runner.game.free()
	record_runner.free()
	if records_valid:
		print("PASSED: TestMapRecordsAndMedals")
		passed += 1
	else:
		print("FAILED: TestMapRecordsAndMedals")
		failed += 1

	# Test 21: Safe-point snapshot save, replacement, restore, and record isolation
	var saved_runner = _make_skill_runner(hero_catalog, enemy_data)
	saved_runner.keeper_catalog = keeper_catalog
	saved_runner.map_catalog = map_catalog
	saved_runner.map_roster = map_roster
	saved_runner.profile = {
		"progression": {
			"map_records": {
				"mill_road": {
					"best_rounds": {"medium_standard": 40},
					"medals": {"bronze": true, "silver": false, "gold": false}
				}
			}
		},
		"saved_run": {}
	}
	saved_runner.run_map_id = "mill_road"
	saved_runner.run_mode_config = ModeSystem.get_mode("medium_standard")
	saved_runner.mastery_bonuses = {"slinger_damage_mult": 1.1, "hero_xp_multiplier": 1.15}
	saved_runner.automatic = true
	saved_runner.game.coins = 777
	saved_runner.game.lives = 123
	saved_runner.game.current_wave = 14
	saved_runner.tower_serial = 0
	var saved_keeper = saved_runner._make_tower("slinger", Vector2(140, 260))
	saved_keeper.path_levels = [2, 1, 0]
	saved_keeper.spent = 1234
	saved_keeper.pops = 45
	saved_keeper.mode = 2
	saved_keeper.stats = KeeperSystem.build_stats(keeper_catalog["slinger"], saved_keeper.path_levels, saved_runner.mastery_bonuses)
	saved_runner.towers.append(saved_keeper)
	var saved_hero = saved_runner._make_hero("wren", Vector2(260, 360))
	saved_hero.hero_level = 5
	saved_hero.hero_xp = 42
	saved_hero.stats = HeroSystem.build_stats(hero_catalog["wren"], 5, saved_runner.mastery_bonuses)
	saved_hero.skill_cooldown_remaining = 7.5
	saved_hero.skill_cooldown_max = 24.0
	saved_runner.towers.append(saved_hero)
	saved_runner.tower_serial = int(saved_hero.uid)
	saved_runner._save_safe_point()
	var safe_point: Dictionary = saved_runner._saved_run_data()
	var safe_point_valid = saved_runner._saved_run_is_valid(safe_point)
	safe_point_valid = safe_point_valid and str(safe_point.get("map_id", "")) == "mill_road"
	safe_point_valid = safe_point_valid and str(safe_point.get("mode_config", {}).get("id", "")) == "medium_standard"
	safe_point_valid = safe_point_valid and int(safe_point.get("round", 0)) == 14
	safe_point_valid = safe_point_valid and int(safe_point.get("coins", 0)) == 777 and int(safe_point.get("lives", 0)) == 123
	safe_point_valid = safe_point_valid and bool(safe_point.get("automatic", false))
	safe_point_valid = safe_point_valid and is_equal_approx(float(safe_point.get("mastery_bonuses", {}).get("slinger_damage_mult", 0.0)), 1.1)
	var saved_tower_list: Array = safe_point.get("towers", [])
	safe_point_valid = safe_point_valid and saved_tower_list.size() == 2
	var saved_keeper_snapshot: Dictionary = saved_tower_list[0] if saved_tower_list.size() > 0 else {}
	var saved_hero_snapshot: Dictionary = saved_tower_list[1] if saved_tower_list.size() > 1 else {}
	safe_point_valid = safe_point_valid and saved_keeper_snapshot.get("path_levels", []) == [2, 1, 0]
	safe_point_valid = safe_point_valid and int(saved_keeper_snapshot.get("spent", 0)) == 1234 and int(saved_keeper_snapshot.get("pops", 0)) == 45 and int(saved_keeper_snapshot.get("mode", 0)) == 2
	safe_point_valid = safe_point_valid and int(saved_hero_snapshot.get("hero_level", 0)) == 5 and int(saved_hero_snapshot.get("hero_xp", 0)) == 42
	safe_point_valid = safe_point_valid and is_equal_approx(float(saved_hero_snapshot.get("skill_cooldown_remaining", 0.0)), 7.5)
	safe_point_valid = safe_point_valid and int(saved_runner.profile.get("progression", {}).get("map_records", {}).get("mill_road", {}).get("best_rounds", {}).get("medium_standard", 0)) == 40
	saved_runner.game.current_wave = 15
	saved_runner.game.coins = 888
	saved_runner._save_safe_point()
	safe_point = saved_runner._saved_run_data()
	safe_point_valid = safe_point_valid and int(safe_point.get("round", 0)) == 15 and int(safe_point.get("coins", 0)) == 888
	saved_runner.game.coins = 1
	saved_runner.game.lives = 1
	saved_runner.game.current_wave = 0
	saved_runner.mastery_bonuses = {}
	saved_runner.towers.clear()
	saved_runner.tower_serial = 0
	saved_runner.automatic = false
	saved_runner.selected = saved_keeper
	safe_point_valid = safe_point_valid and saved_runner._apply_saved_run_state(safe_point)
	safe_point_valid = safe_point_valid and saved_runner.game.coins == 888 and saved_runner.game.lives == 123 and saved_runner.game.current_wave == 15
	safe_point_valid = safe_point_valid and bool(saved_runner.automatic) and saved_runner.selected.is_empty()
	safe_point_valid = safe_point_valid and is_equal_approx(float(saved_runner.mastery_bonuses.get("slinger_damage_mult", 0.0)), 1.1)
	safe_point_valid = safe_point_valid and saved_runner.towers.size() == 2
	var restored_keeper = {}
	var restored_hero = {}
	for restored_tower in saved_runner.towers:
		if bool(restored_tower.get("is_hero", false)):
			restored_hero = restored_tower
		else:
			restored_keeper = restored_tower
	safe_point_valid = safe_point_valid and not restored_keeper.is_empty() and not restored_hero.is_empty()
	safe_point_valid = safe_point_valid and restored_keeper.get("path_levels", []) == [2, 1, 0] and int(restored_keeper.get("spent", 0)) == 1234 and int(restored_keeper.get("pops", 0)) == 45 and int(restored_keeper.get("mode", 0)) == 2
	safe_point_valid = safe_point_valid and float(restored_keeper.get("stats", {}).get("damage", 0.0)) > float(keeper_catalog.get("slinger", {}).get("damage", 1.0))
	safe_point_valid = safe_point_valid and int(restored_hero.get("hero_level", 0)) == 5 and int(restored_hero.get("hero_xp", 0)) == 42
	safe_point_valid = safe_point_valid and float(restored_hero.get("stats", {}).get("damage", 0.0)) > float(hero_catalog.get("wren", {}).get("base_stats", {}).get("damage", 1.0))
	safe_point_valid = safe_point_valid and is_equal_approx(float(restored_hero.get("skill_cooldown_remaining", 0.0)), 7.5)
	safe_point_valid = safe_point_valid and saved_runner.tower_serial >= int(saved_hero_snapshot.get("uid", 0))
	saved_runner._clear_saved_run()
	safe_point_valid = safe_point_valid and saved_runner._saved_run_data().is_empty()
	safe_point_valid = safe_point_valid and int(saved_runner.profile.get("progression", {}).get("map_records", {}).get("mill_road", {}).get("best_rounds", {}).get("medium_standard", 0)) == 40
	safe_point_valid = safe_point_valid and SaveManager._normalize({"saved_run": safe_point}).get("saved_run", {}).get("round", 0) == 15
	safe_point_valid = safe_point_valid and not saved_runner._saved_run_is_valid({})
	saved_runner.game.free()
	saved_runner.free()
	if safe_point_valid:
		print("PASSED: TestSafePointRunResume")
		passed += 1
	else:
		print("FAILED: TestSafePointRunResume")
		failed += 1

	# Test 22: Authored, boss, Boss Rush, freeplay, and final next-round previews
	var preview_runner = _make_skill_runner(hero_catalog, enemy_data)
	preview_runner.wave_data = wave_data
	preview_runner.game.current_wave = 0
	preview_runner.result = ""
	preview_runner._refresh_wave_preview()
	var preview_valid = str(preview_runner.wave_preview.get("state", "")) == "authored"
	preview_valid = preview_valid and int(preview_runner.wave_preview.get("round", 0)) == 1
	var preview_escorts: Array = preview_runner.wave_preview.get("escorts", [])
	preview_valid = preview_valid and preview_runner.wave_preview.get("bosses", []).is_empty()
	preview_valid = preview_valid and preview_escorts.size() == 1 and str(preview_escorts[0].get("enemy_type", "")) == "mote" and int(preview_escorts[0].get("count", 0)) == 12
	preview_runner.game.current_wave = 39
	preview_runner._refresh_wave_preview()
	var preview_bosses: Array = preview_runner.wave_preview.get("bosses", [])
	preview_valid = preview_valid and int(preview_runner.wave_preview.get("round", 0)) == 40 and preview_bosses.size() == 1 and str(preview_bosses[0].get("enemy_type", "")) == "stone_colossus"
	preview_valid = preview_valid and preview_runner.wave_preview.get("escorts", []).size() >= 1
	preview_runner.game.current_wave = 99
	preview_runner._refresh_wave_preview()
	preview_bosses = preview_runner.wave_preview.get("bosses", [])
	preview_valid = preview_valid and int(preview_runner.wave_preview.get("round", 0)) == 100 and preview_bosses.size() == 1 and str(preview_bosses[0].get("enemy_type", "")) == "void_reaver"
	preview_runner.game.configure_mode(ModeSystem.get_mode("medium_standard"))
	preview_runner.game.current_wave = 0
	preview_runner.running = false
	preview_runner.tutorial_active = false
	preview_runner.result = ""
	preview_runner._refresh_wave_preview()
	preview_runner._start()
	preview_valid = preview_valid and preview_runner.game.current_wave == 1 and int(preview_runner.wave_preview.get("round", 0)) == 2 and str(preview_runner.wave_preview.get("state", "")) == "authored"
	preview_runner.game.configure_mode(ModeSystem.get_mode("boss_rush"))
	preview_runner.game.current_wave = 3
	preview_runner._refresh_wave_preview()
	preview_bosses = preview_runner.wave_preview.get("bosses", [])
	preview_escorts = preview_runner.wave_preview.get("escorts", [])
	preview_valid = preview_valid and str(preview_runner.wave_preview.get("state", "")) == "authored" and int(preview_runner.wave_preview.get("round", 0)) == 4
	preview_valid = preview_valid and preview_bosses.size() == 2 and preview_escorts.size() == 1 and str(preview_escorts[0].get("enemy_type", "")) == "skitter"
	preview_runner.game.configure_mode(ModeSystem.get_mode("endless"))
	preview_runner.game.current_wave = 100
	preview_runner._refresh_wave_preview()
	preview_valid = preview_valid and str(preview_runner.wave_preview.get("state", "")) == "freeplay" and int(preview_runner.wave_preview.get("round", 0)) == 101
	preview_valid = preview_valid and int(preview_runner.wave_preview.get("freeplay_type_count", 0)) == 6 and preview_runner.wave_preview.get("bosses", []).is_empty()
	preview_runner.game.current_wave = 119
	preview_runner._refresh_wave_preview()
	preview_bosses = preview_runner.wave_preview.get("bosses", [])
	preview_valid = preview_valid and str(preview_runner.wave_preview.get("state", "")) == "freeplay" and int(preview_runner.wave_preview.get("round", 0)) == 120
	preview_valid = preview_valid and preview_bosses.size() == 1 and str(preview_bosses[0].get("enemy_type", "")) == "void_reaver"
	preview_runner.game.configure_mode(ModeSystem.get_mode("medium_standard"))
	preview_runner.game.current_wave = 100
	preview_runner.result = ""
	preview_runner._refresh_wave_preview()
	preview_valid = preview_valid and str(preview_runner.wave_preview.get("state", "")) == "final"
	preview_runner.result = "Victory"
	preview_runner._refresh_wave_preview()
	preview_valid = preview_valid and str(preview_runner.wave_preview.get("state", "")) == "complete"
	preview_runner.result = "Defeat"
	preview_runner._refresh_wave_preview()
	preview_valid = preview_valid and str(preview_runner.wave_preview.get("state", "")) == "ended"
	preview_runner.result = ""
	preview_runner.game.configure_mode(ModeSystem.get_mode("boss_rush"))
	preview_runner.game.current_wave = 10
	preview_runner._refresh_wave_preview()
	preview_valid = preview_valid and str(preview_runner.wave_preview.get("state", "")) == "final"
	preview_runner.game.free()
	preview_runner.free()
	if preview_valid:
		print("PASSED: TestNextWavePreview")
		passed += 1
	else:
		print("FAILED: TestNextWavePreview")
		failed += 1

	# Test 23: Achievement definitions, one-time rewards, and durable progress normalization
	var achievement_rules = AchievementManager.new()
	var achievement_groups = achievement_rules.get_groups()
	var achievement_data_valid = achievement_rules.get_ids().size() == 6 and achievement_groups.size() == 3
	achievement_data_valid = achievement_data_valid and str(achievement_groups[0].get("name", "")) == "COMBAT"
	achievement_data_valid = achievement_data_valid and str(achievement_groups[1].get("name", "")) == "COLLECTION"
	achievement_data_valid = achievement_data_valid and str(achievement_groups[2].get("name", "")) == "MASTERY"
	var reward_rules = AchievementManager.new()
	var first_achievement_reward = reward_rules.unlock("first_victory")
	var duplicate_achievement_reward = reward_rules.unlock("first_victory")
	achievement_data_valid = achievement_data_valid and first_achievement_reward == 30 and duplicate_achievement_reward == 0
	achievement_data_valid = achievement_data_valid and reward_rules.record_hero_skill_used("wren") == 0
	achievement_data_valid = achievement_data_valid and reward_rules.record_hero_skill_used("bram") == 0
	achievement_data_valid = achievement_data_valid and reward_rules.record_hero_skill_used("ysolde") == 60
	achievement_data_valid = achievement_data_valid and reward_rules.record_hero_skill_used("ysolde") == 0
	var saved_achievement_rules = AchievementManager.new()
	saved_achievement_rules.load_progress({"achievements": reward_rules.save_progress()})
	achievement_data_valid = achievement_data_valid and saved_achievement_rules.is_unlocked("all_hero_skills")
	achievement_data_valid = achievement_data_valid and saved_achievement_rules.used_hero_skills.size() == 3
	var normalized_achievement_save = SaveManager._normalize({"achievements": {"unlocked": ["first_victory", "first_victory"], "used_hero_skills": ["wren", "wren"]}})
	achievement_data_valid = achievement_data_valid and normalized_achievement_save.get("achievements", {}).get("unlocked", []).size() == 1
	achievement_data_valid = achievement_data_valid and normalized_achievement_save.get("achievements", {}).get("used_hero_skills", []).size() == 1
	if achievement_data_valid:
		print("PASSED: TestAchievementDefinitionsAndPersistence")
		passed += 1
	else:
		print("FAILED: TestAchievementDefinitionsAndPersistence")
		failed += 1

	# Test 24: Victory, CHIMPS, medal, guide, Paragon, and map-select achievement hooks
	var achievement_hooks_valid = true
	var finish_runner = _make_skill_runner(hero_catalog, enemy_data)
	finish_runner.game.configure_mode(ModeSystem.get_mode("hard_chimps"))
	finish_runner.game.current_wave = 10
	finish_runner.run_map_id = "mill_road"
	finish_runner._finish(true)
	achievement_hooks_valid = achievement_hooks_valid and finish_runner.achievement_manager.is_unlocked("first_victory")
	achievement_hooks_valid = achievement_hooks_valid and finish_runner.achievement_manager.is_unlocked("chimps_clear")
	achievement_hooks_valid = achievement_hooks_valid and finish_runner.mastery_manager.embers == 130
	finish_runner.game.free()
	finish_runner.free()

	var medal_runner = _make_skill_runner(hero_catalog, enemy_data)
	medal_runner.profile["progression"] = {"map_records": {
		"mill_road": {"medals": {"bronze": true, "silver": true, "gold": false}},
		"meadow_glade": {"medals": {"bronze": false, "silver": false, "gold": true}}
	}}
	achievement_hooks_valid = achievement_hooks_valid and not medal_runner._has_complete_map_medals(medal_runner.profile["progression"])
	medal_runner.profile["progression"] = {"map_records": {}}
	medal_runner.run_map_id = "mill_road"
	medal_runner._record_run_result(100)
	achievement_hooks_valid = achievement_hooks_valid and medal_runner.achievement_manager.is_unlocked("all_map_medals")
	achievement_hooks_valid = achievement_hooks_valid and medal_runner.mastery_manager.embers == 60
	medal_runner.game.free()
	medal_runner.free()

	var guide_achievement_runner = _make_skill_runner(hero_catalog, enemy_data)
	for guide_achievement_enemy_id in ["mote", "skitter", "husk", "shade", "splitter", "mender", "stone_colossus", "shadow_shifter", "gale_warden", "void_reaver"]:
		guide_achievement_runner._record_enemy_encounter(str(guide_achievement_enemy_id))
	achievement_hooks_valid = achievement_hooks_valid and guide_achievement_runner.achievement_manager.is_unlocked("field_guide_complete")
	achievement_hooks_valid = achievement_hooks_valid and guide_achievement_runner.mastery_manager.embers == 60
	guide_achievement_runner.game.free()
	guide_achievement_runner.free()

	var paragon_achievement_runner = _make_skill_runner(hero_catalog, enemy_data)
	paragon_achievement_runner.keeper_catalog = keeper_catalog
	paragon_achievement_runner.towers = [
		{"uid": 1, "type": "slinger", "name": "Slinger", "p": Vector2(100, 100), "path_levels": [5, 0, 0], "spent": 15000, "pops": 250, "is_paragon": false},
		{"uid": 2, "type": "slinger", "name": "Slinger", "p": Vector2(200, 100), "path_levels": [0, 5, 0], "spent": 15000, "pops": 250, "is_paragon": false},
		{"uid": 3, "type": "slinger", "name": "Slinger", "p": Vector2(300, 100), "path_levels": [0, 0, 5], "spent": 15000, "pops": 250, "is_paragon": false}
	]
	paragon_achievement_runner.selected = paragon_achievement_runner.towers[0]
	paragon_achievement_runner._merge_paragon()
	achievement_hooks_valid = achievement_hooks_valid and paragon_achievement_runner.achievement_manager.is_unlocked("paragon_forged")
	achievement_hooks_valid = achievement_hooks_valid and paragon_achievement_runner.towers.size() == 1 and bool(paragon_achievement_runner.towers[0].get("is_paragon", false))
	achievement_hooks_valid = achievement_hooks_valid and paragon_achievement_runner.mastery_manager.embers == 50
	paragon_achievement_runner.game.free()
	paragon_achievement_runner.free()

	var achievement_navigation_runner = LanternfallGame.new()
	achievement_navigation_runner.achievement_manager = AchievementManager.new()
	achievement_navigation_runner.profile = {"progression": {}}
	achievement_navigation_runner.show_map_select = true
	achievement_navigation_runner._handle_map_select_input(Vector2(360, 1180))
	achievement_hooks_valid = achievement_hooks_valid and achievement_navigation_runner.ui_screen == "achievements"
	achievement_navigation_runner._handle_achievements_input(Vector2(500, 180))
	achievement_hooks_valid = achievement_hooks_valid and achievement_navigation_runner.achievement_selected_id == "paragon_forged"
	achievement_navigation_runner._handle_achievements_input(Vector2(360, 1208))
	achievement_hooks_valid = achievement_hooks_valid and achievement_navigation_runner.ui_screen == "maps"
	achievement_navigation_runner.free()
	if achievement_hooks_valid:
		print("PASSED: TestAchievementUnlockHooksAndNavigation")
		passed += 1
	else:
		print("FAILED: TestAchievementUnlockHooksAndNavigation")
		failed += 1

	print("--- TESTS COMPLETED: PASSED=%d, FAILED=%d ---" % [passed, failed])
	quit(0 if failed == 0 else 1)
