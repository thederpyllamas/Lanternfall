class_name WaveSystem
extends RefCounted

const ENEMY_DATA_PATH = "res://data/enemies.json"
const WAVE_DATA_PATH = "res://data/waves.json"

static func _load_json(path: String) -> Variant:
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	return JSON.parse_string(file.get_as_text())

static func load_enemy_catalog() -> Dictionary:
	var parsed = _load_json(ENEMY_DATA_PATH)
	return parsed if parsed is Dictionary else {}

static func load_wave_data() -> Dictionary:
	var parsed = _load_json(WAVE_DATA_PATH)
	return parsed if parsed is Dictionary else {}

static func build_round(round_number: int, data: Dictionary, mode: Dictionary = {}) -> Dictionary:
	if round_number <= 0:
		return {}
	if bool(mode.get("boss_rush", false)):
		return _build_boss_rush_round(round_number, data)
	var rounds: Array = data.get("rounds", [])
	var freeplay: Dictionary = data.get("freeplay", {})
	var freeplay_steps = maxi(0, round_number - 100)
	var health_scale = pow(float(freeplay.get("health_growth", 1.0)), freeplay_steps)
	var count_scale = pow(float(freeplay.get("count_growth", 1.0)), freeplay_steps)
	var speed_scale = pow(float(freeplay.get("speed_growth", 1.0)), freeplay_steps)
	var payout_scale = pow(float(freeplay.get("payout_growth", 1.0)), freeplay_steps)
	var definition: Dictionary
	if round_number <= rounds.size():
		definition = rounds[round_number - 1].duplicate(true)
	else:
		var groups: Array = []
		for group_value in freeplay.get("groups", []):
			var group: Dictionary = group_value.duplicate(true)
			group["count"] = maxi(1, int(ceil(float(group.get("count", 1)) * count_scale)))
			group["health_multiplier"] = float(group.get("health_multiplier", 1.0)) * health_scale
			group["speed_multiplier"] = float(group.get("speed_multiplier", 1.0)) * speed_scale
			group["reward_multiplier"] = payout_scale
			groups.append(group)
		definition = {
			"round": round_number,
			"coin_payout": int(ceil(float(freeplay.get("coin_payout_base", 0)) * payout_scale)),
			"groups": groups
		}
	definition["round"] = round_number
	var boss_rounds: Dictionary = data.get("boss_rounds", {})
	var boss: Dictionary = boss_rounds.get(str(round_number), {})
	if boss.is_empty() and round_number >= 120:
		var boss_interval = maxi(1, int(freeplay.get("boss_interval", 20)))
		if round_number % boss_interval == 0:
			boss = {
				"enemy_type": "void_reaver",
				"display_name": "Void Reaver Ascendant",
				"health_multiplier": 1.25
			}
	if not boss.is_empty():
		var boss_health_multiplier = float(boss.get("health_multiplier", 1.0))
		if round_number > 100:
			boss_health_multiplier *= health_scale
		var boss_group = {
			"enemy_type": str(boss.get("enemy_type", "void_reaver")),
			"display_name": str(boss.get("display_name", "Boss")),
			"count": 1,
			"interval": 0.6,
			"health_multiplier": boss_health_multiplier,
			"speed_multiplier": speed_scale if round_number > 100 else 1.0,
			"reward_multiplier": payout_scale if round_number > 100 else 1.0,
			"is_boss": true
		}
		definition["groups"].insert(0, boss_group)
	if bool(mode.get("abr", false)):
		for group in definition.get("groups", []):
			group["health_multiplier"] = float(group.get("health_multiplier", 1.0)) * 1.25
			group["speed_multiplier"] = float(group.get("speed_multiplier", 1.0)) * 1.08
		if round_number <= 40 and round_number % 3 == 0:
			definition["groups"].append({"enemy_type": "shade", "count": maxi(1, int(round_number / 8)), "interval": 0.55, "health_multiplier": 1.2, "speed_multiplier": 1.12})
	return definition

static func _build_boss_rush_round(round_number: int, data: Dictionary) -> Dictionary:
	var boss_rush_value = data.get("boss_rush", {})
	if not (boss_rush_value is Dictionary):
		return {}
	var ladder_value = boss_rush_value.get("rounds", [])
	if not (ladder_value is Array) or round_number > ladder_value.size():
		return {}
	var entry_value = ladder_value[round_number - 1]
	if not (entry_value is Dictionary):
		return {}
	var definition: Dictionary = entry_value.duplicate(true)
	definition["round"] = round_number
	return definition

static func expand_groups(definition: Dictionary) -> Array:
	var spawn_queue: Array = []
	for group_value in definition.get("groups", []):
		var group: Dictionary = group_value
		for _index in range(maxi(0, int(group.get("count", 0)))):
			spawn_queue.append(group.duplicate(true))
	return spawn_queue
