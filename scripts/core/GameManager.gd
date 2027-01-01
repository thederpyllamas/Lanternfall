class_name GameManager
extends Node

const ModeRules = preload("res://scripts/core/ModeSystem.gd")

enum GameMode { EASY, MEDIUM, HARD, CHIMPS, ENDLESS, DAILY_SEED }

var current_mode: GameMode = GameMode.MEDIUM
var mode_id: String = "medium_standard"
var mode_label: String = "Medium · Standard"
var mode_rules: Dictionary = {}
var coins: int = 650
var lives: int = 150
var current_wave: int = 0
var game_speed: float = 1.0
var is_paused: bool = false
var selected_map: String = "mill_road"
var selected_hero: String = "wren"
var save_data: Dictionary = {}

signal coins_changed(new_coins: int)
signal lives_changed(new_lives: int)
signal wave_started(wave_num: int)
signal wave_ended(wave_num: int)
signal game_over(won: bool)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	mode_rules = ModeRules.get_mode(mode_id)

func configure_mode(config: Dictionary) -> void:
	mode_rules = config.duplicate(true)
	mode_id = str(mode_rules.get("id", "medium_standard"))
	mode_label = str(mode_rules.get("label", "Medium · Standard"))
	selected_hero = str(mode_rules.get("hero_id", selected_hero))
	if bool(mode_rules.get("daily", false)):
		current_mode = GameMode.DAILY_SEED
	elif bool(mode_rules.get("chimps", false)):
		current_mode = GameMode.CHIMPS
	elif bool(mode_rules.get("endless", false)):
		current_mode = GameMode.ENDLESS
	elif str(mode_rules.get("difficulty", "Medium")) == "Easy":
		current_mode = GameMode.EASY
	elif str(mode_rules.get("difficulty", "Medium")) == "Hard":
		current_mode = GameMode.HARD
	else:
		current_mode = GameMode.MEDIUM
	coins = int(mode_rules.get("coins", 650))
	lives = int(mode_rules.get("lives", 150))
	current_wave = 0
	is_paused = false
	coins_changed.emit(coins)
	lives_changed.emit(lives)

func is_chimps() -> bool:
	return bool(mode_rules.get("chimps", false))

func allows_selling() -> bool:
	return not bool(mode_rules.get("no_selling", false))

func allows_mastery() -> bool:
	return not bool(mode_rules.get("no_mastery", false)) and not is_chimps()

func allows_bonus_income() -> bool:
	return not bool(mode_rules.get("no_income", false)) and not bool(mode_rules.get("no_bonus_income", false)) and not is_chimps()

func add_coins(amount: int, bonus_income: bool = false) -> int:
	if amount <= 0 or bool(mode_rules.get("no_income", false)):
		return 0
	if bonus_income and not allows_bonus_income():
		return 0
	var multiplier = float(mode_rules.get("cash_multiplier", 1.0))
	var adjusted_amount = int(floor(float(amount) * multiplier))
	if adjusted_amount <= 0:
		return 0
	coins += adjusted_amount
	coins_changed.emit(coins)
	return adjusted_amount

func refund_coins(amount: int) -> int:
	if amount <= 0 or not allows_selling():
		return 0
	coins += amount
	coins_changed.emit(coins)
	return amount

func spend_coins(amount: int) -> bool:
	if amount < 0 or coins < amount:
		return false
	coins -= amount
	coins_changed.emit(coins)
	return true

func lose_life(amount: int = 1) -> void:
	if amount <= 0:
		return
	lives = 0 if is_chimps() else lives - amount
	lives_changed.emit(lives)
	if lives <= 0:
		game_over.emit(false)
		get_tree().paused = true
