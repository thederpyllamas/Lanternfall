class_name RunTests
extends SceneTree

const Enemy = preload("res://scripts/entities/Enemy.gd")
const EconomyManager = preload("res://scripts/core/EconomyManager.gd")
const SaveManager = preload("res://scripts/core/SaveManager.gd")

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
		
	# Test 3: Save and Load
	var test_data = {"coins": 999, "wave": 42}
	SaveManager.save_game(test_data)
	var loaded = SaveManager.load_game()
	if loaded.get("coins") == 999 and loaded.get("wave") == 42:
		print("PASSED: TestSaves")
		passed += 1
	else:
		print("FAILED: TestSaves")
		failed += 1
		
	print("--- TESTS COMPLETED: PASSED=%d, FAILED=%d ---" % [passed, failed])
	quit(0 if failed == 0 else 1)
