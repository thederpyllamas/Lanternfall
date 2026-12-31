class_name GameManager
extends Node

enum GameMode { EASY, MEDIUM, HARD, CHIMPS, ENDLESS, DAILY_SEED }

var current_mode: GameMode = GameMode.MEDIUM
var coins: int = 650
var lives: int = 100
var current_wave: int = 0
var game_speed: float = 1.0
var is_paused: bool = false
var selected_map: String = "mill_road"
var selected_hero: String = "wren"

signal coins_changed(new_coins: int)
signal lives_changed(new_lives: int)
signal wave_started(wave_num: int)
signal wave_ended(wave_num: int)
signal game_over(won: bool)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func add_coins(amount: int) -> void:
	if current_mode == GameMode.CHIMPS:
		return # CHIMPS disallows non-wave income
	coins += amount
	coins_changed.emit(coins)

func spend_coins(amount: int) -> bool:
	if coins >= amount:
		coins -= amount
		coins_changed.emit(coins)
		return true
	return false

func lose_life(amount: int = 1) -> void:
	lives -= amount
	lives_changed.emit(lives)
	if lives <= 0:
		game_over.emit(false)
		get_tree().paused = true
