class_name Enemy
extends Node2D

@export var enemy_type: String = "mote"
var max_hp: float = 20.0
var hp: float = 20.0
var speed: float = 100.0
var armor: int = 0
var stealth: bool = false
var is_boss: bool = false
var reward: int = 1
var path_points: PackedVector2Array = []
var current_point_index: int = 0
var distance_traveled: float = 0.0
var slow_timer: float = 0.0
var slow_factor: float = 1.0

signal enemy_died(enemy)
signal enemy_escaped(enemy)

func initialize(p_type: String, p_path: PackedVector2Array, hp_mult: float = 1.0) -> void:
	enemy_type = p_type
	path_points = p_path
	if path_points.size() > 0:
		global_position = path_points[0]
	
	# Load stats from data or defaults
	match enemy_type:
		"mote":
			max_hp = 20 * hp_mult
			speed = 100.0
			armor = 0
			reward = 1
		"skitter":
			max_hp = 15 * hp_mult
			speed = 160.0
			armor = 0
			reward = 2
		"husk":
			max_hp = 120 * hp_mult
			speed = 60.0
			armor = 3
			reward = 5
		"shade":
			max_hp = 45 * hp_mult
			speed = 120.0
			armor = 0
			stealth = true
			reward = 4
		"splitter":
			max_hp = 180 * hp_mult
			speed = 80.0
			armor = 1
			reward = 8
		"mender":
			max_hp = 250 * hp_mult
			speed = 70.0
			armor = 2
			reward = 12
		"colossus":
			max_hp = 3500 * hp_mult
			speed = 40.0
			armor = 8
			is_boss = true
			reward = 100
	hp = max_hp

func _process(delta: float) -> void:
	if path_points.is_empty():
		return
	
	var effective_speed = speed * slow_factor
	if slow_timer > 0:
		slow_timer -= delta
		if slow_timer <= 0:
			slow_factor = 1.0
			
	if current_point_index < path_points.size():
		var target_pos = path_points[current_point_index]
		var dir = global_position.direction_to(target_pos)
		var step = effective_speed * delta
		var dist = global_position.distance_to(target_pos)
		
		if dist <= step:
			global_position = target_pos
			current_point_index += 1
			if current_point_index >= path_points.size():
				enemy_escaped.emit(self)
				queue_free()
		else:
			global_position += dir * step
			distance_traveled += step

func take_damage(amount: float, pierce_armor: int = 0) -> void:
	var effective_armor = max(0, armor - pierce_armor)
	var final_damage = max(1.0, amount - effective_armor)
	hp -= final_damage
	if hp <= 0:
		enemy_died.emit(self)
		queue_free()

func apply_slow(factor: float, duration: float) -> void:
	slow_factor = factor
	slow_timer = duration
