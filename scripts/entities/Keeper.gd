class_name Keeper
extends Node2D

@export var keeper_type: String = "slinger"
var range: float = 160.0
var attack_cooldown: float = 0.8
var damage: float = 12.0
var cooldown_timer: float = 0.0
var target_mode: String = "first" # first, last, strong, close
var upgrade_path_1: int = 0
var upgrade_path_2: int = 0
var upgrade_path_3: int = 0
var total_spent: int = 100
var revealed_stealth: bool = false

func _ready() -> void:
	match keeper_type:
		"slinger": range = 160.0; attack_cooldown = 0.8; damage = 12.0; total_spent = 100
		"bellringer": range = 180.0; attack_cooldown = 2.0; damage = 5.0; total_spent = 250
		"kiln": range = 140.0; attack_cooldown = 1.8; damage = 30.0; total_spent = 350
		"harpooner": range = 280.0; attack_cooldown = 2.5; damage = 85.0; total_spent = 400
		"beekeeper": range = 170.0; attack_cooldown = 1.2; damage = 8.0; total_spent = 220
		"lamplighter": range = 200.0; attack_cooldown = 1.5; damage = 10.0; total_spent = 300; revealed_stealth = true
		"miller": range = 100.0; attack_cooldown = 6.0; damage = 0.0; total_spent = 450
		"stormcaller": range = 220.0; attack_cooldown = 1.6; damage = 40.0; total_spent = 500

func _process(delta: float) -> void:
	if cooldown_timer > 0:
		cooldown_timer -= delta
		return
	
	if keeper_type == "miller":
		# Miller generates income instead of attacking
		GameManager.new().add_coins(15 + upgrade_path_1 * 10)
		cooldown_timer = attack_cooldown
		return
		
	# Find target using spatial grid
	var target = _find_target()
	if target:
		_attack(target)
		cooldown_timer = attack_cooldown

func _find_target() -> Node2D:
	var grid = SpatialGrid.new() # In actual game, reference global spatial grid
	var enemies = grid.query_radius(global_position, range)
	if enemies.is_empty():
		return null
	
	# Filter stealth if not revealed
	var valid_enemies: Array[Node2D] = []
	for e in enemies:
		if e is Enemy:
			if e.stealth and not revealed_stealth:
				continue
			valid_enemies.append(e)
			
	if valid_enemies.is_empty():
		return null
		
	# Sort based on targeting mode
	match target_mode:
		"first":
			valid_enemies.sort_custom(func(a, b): return a.distance_traveled > b.distance_traveled)
		"last":
			valid_enemies.sort_custom(func(a, b): return a.distance_traveled < b.distance_traveled)
		"strong":
			valid_enemies.sort_custom(func(a, b): return a.hp > b.hp)
		"close":
			valid_enemies.sort_custom(func(a, b): return global_position.distance_to(a.global_position) < global_position.distance_to(b.global_position))
			
	return valid_enemies[0]

func _attack(target: Node2D) -> void:
	if target is Enemy:
		target.take_damage(damage)

func upgrade(path: int) -> bool:
	# Enforce BTD6 crosspathing rules: only one path can exceed tier 2, max two paths used
	var active_paths_above_2 = 0
	if upgrade_path_1 > 2: active_paths_above_2 += 1
	if upgrade_path_2 > 2: active_paths_above_2 += 1
	if upgrade_path_3 > 2: active_paths_above_2 += 1
	
	if path == 1:
		if upgrade_path_1 >= 5: return false
		if upgrade_path_1 >= 2 and active_paths_above_2 >= 1: return false
		upgrade_path_1 += 1
		total_spent += 150 * upgrade_path_1
		return true
	elif path == 2:
		if upgrade_path_2 >= 5: return false
		if upgrade_path_2 >= 2 and active_paths_above_2 >= 1: return false
		upgrade_path_2 += 1
		total_spent += 150 * upgrade_path_2
		return true
	elif path == 3:
		if upgrade_path_3 >= 5: return false
		if upgrade_path_3 >= 2 and active_paths_above_2 >= 1: return false
		upgrade_path_3 += 1
		total_spent += 150 * upgrade_path_3
		return true
	return false
