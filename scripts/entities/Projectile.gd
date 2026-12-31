class_name Projectile
extends Node2D

var velocity: Vector2 = Vector2.ZERO
var damage: float = 10.0
var pierce: int = 1
var speed: float = 500.0
var target_enemy: Node2D = null

func initialize(p_pos: Vector2, p_target: Node2D, p_damage: float, p_pierce: int, p_speed: float) -> void:
	global_position = p_pos
	target_enemy = p_target
	damage = p_damage
	pierce = p_pierce
	speed = p_speed
	if target_enemy:
		velocity = global_position.direction_to(target_enemy.global_position) * speed

func _process(delta: float) -> void:
	if is_instance_valid(target_enemy):
		velocity = global_position.direction_to(target_enemy.global_position) * speed
	
	global_position += velocity * delta
	
	if target_enemy and global_position.distance_to(target_enemy.global_position) < 15.0:
		target_enemy.take_damage(damage)
		pierce -= 1
		if pierce <= 0:
			queue_free()
		else:
			target_enemy = null # Find next or continue straight
