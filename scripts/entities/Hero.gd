class_name Hero
extends Node2D

@export var hero_name: String = "Wren"
var level: int = 1
var xp: int = 0
var max_level: int = 20
var ability_cooldown_timers: Dictionary = {}

func add_xp(amount: int) -> void:
	xp += amount
	var required_xp = level * 100
	if xp >= required_xp and level < max_level:
		xp -= required_xp
		level += 1

func use_ability(ability_name: String) -> bool:
	if ability_cooldown_timers.get(ability_name, 0.0) <= 0:
		ability_cooldown_timers[ability_name] = 30.0 # Standard cooldown
		return true
	return false

func _process(delta: float) -> void:
	for ability in ability_cooldown_timers.keys():
		if ability_cooldown_timers[ability] > 0:
			ability_cooldown_timers[ability] -= delta
