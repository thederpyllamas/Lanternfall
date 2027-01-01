class_name MasteryManager
extends RefCounted

const DATA_PATH = "res://data/masteries.json"

var unlocked_perks: Array[String] = []
var embers: int = 0
var catalog: Dictionary = {}

func _init() -> void:
	var file = FileAccess.open(DATA_PATH, FileAccess.READ)
	if file != null:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			catalog = parsed

func load_progress(save_data: Dictionary) -> void:
	embers = maxi(0, int(save_data.get("embers", 0)))
	var knowledge: Dictionary = save_data.get("knowledge", {}) if save_data.get("knowledge", {}) is Dictionary else {}
	unlocked_perks.clear()
	for perk_id in knowledge.get("unlocked", []):
		unlocked_perks.append(str(perk_id))

func save_progress() -> Dictionary:
	return {"embers": embers, "knowledge": {"unlocked": unlocked_perks.duplicate()}}

func has_perk(perk_id: String) -> bool:
	return unlocked_perks.has(perk_id)

func earn_embers(amount: int) -> void:
	embers += maxi(0, amount)

func unlock_perk(perk_id: String, cost: int, is_chimps: bool = false) -> bool:
	if is_chimps or embers < cost or has_perk(perk_id):
		return false
	embers -= cost
	unlocked_perks.append(perk_id)
	return true

func get_perk(tree_id: String, perk_id: String) -> Dictionary:
	for perk in catalog.get(tree_id, {}).get("perks", []):
		if str(perk.get("id", "")) == perk_id:
			return perk
	return {}

func get_bonuses() -> Dictionary:
	var bonuses = {}
	for tree_id in catalog:
		for perk in catalog[tree_id].get("perks", []):
			if not has_perk(str(perk.get("id", ""))):
				continue
			var effect = str(perk.get("bonus", ""))
			match effect:
				"slinger_damage_plus_10_percent": bonuses["slinger_damage_mult"] = 1.1
				"harpooner_armor_pierce_plus_1": bonuses["harpooner_armor_shred"] = 1.0
				"kiln_burn_duration_plus_2s": bonuses["kiln_burn_duration"] = 2.0
				"stormcaller_jumps_plus_2": bonuses["stormcaller_pierce"] = 2
				"start_with_plus_100_coins": bonuses["starting_coins"] = 100
				"miller_interest_plus_2_percent": bonuses["miller_interest"] = 0.02
				"hero_xp_gain_plus_15_percent": bonuses["hero_xp_multiplier"] = 1.15
				"hero_attack_speed_plus_10_percent": bonuses["hero_cooldown_multiplier"] = 0.9
	return bonuses
