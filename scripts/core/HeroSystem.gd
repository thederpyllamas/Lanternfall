class_name HeroSystem
extends RefCounted

const HERO_DATA_PATH = "res://data/heroes.json"

static func load_catalog() -> Dictionary:
	var file = FileAccess.open(HERO_DATA_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}

static func get_ids(catalog: Dictionary) -> Array:
	return catalog.keys()

static func xp_to_next_level(level: int) -> int:
	return 80 + maxi(1, level) * 35

static func build_stats(hero: Dictionary, level: int, mastery_bonuses: Dictionary = {}) -> Dictionary:
	var stats: Dictionary = hero.get("base_stats", {}).duplicate(true)
	stats["damage"] = float(stats.get("damage", 12.0))
	stats["range"] = float(stats.get("range", 180.0))
	stats["cooldown"] = float(stats.get("cooldown", 1.0))
	stats["pierce"] = int(stats.get("pierce", 1))
	stats["splash"] = float(stats.get("splash", 0.0))
	stats["slow_factor"] = float(stats.get("slow_factor", 1.0))
	stats["slow_duration"] = float(stats.get("slow_duration", 0.0))
	stats["stun_duration"] = 0.0
	stats["armor_shred"] = 0.0
	stats["bonus_vs_armored"] = 0.0
	stats["splash_mult"] = 0.6
	stats["burn_dps"] = 0.0
	stats["burn_duration"] = 3.0
	stats["poison_dps"] = 0.0
	stats["pull_back"] = 0.0
	stats["reveals_stealth"] = false
	stats["global_illumination"] = false
	stats["keeper_buff_atk"] = 1.0
	stats["keeper_buff_damage"] = 1.0
	stats["aura_range"] = float(stats.get("aura_range", 0.0))
	for passive in hero.get("passives", []):
		if int(passive.get("level", 99)) > level:
			continue
		for stat in ["damage_mult", "cooldown_mult", "range_mult"]:
			if passive.has(stat):
				var destination = "damage" if stat == "damage_mult" else ("cooldown" if stat == "cooldown_mult" else "range")
				stats[destination] = float(stats[destination]) * float(passive[stat])
		for stat in ["damage", "pierce", "splash", "slow_duration", "aura_range"]:
			if passive.has(stat):
				stats[stat] = maxf(float(stats.get(stat, 0.0)), float(passive[stat]))
		if passive.has("slow_factor"):
			stats["slow_factor"] = minf(float(stats.slow_factor), float(passive.slow_factor))
		if passive.has("global_illumination"):
			stats["global_illumination"] = bool(stats.global_illumination) or bool(passive.global_illumination)
		if passive.has("keeper_buff_atk"):
			stats["keeper_buff_atk"] = maxf(float(stats.keeper_buff_atk), float(passive.keeper_buff_atk))
		if passive.has("keeper_buff_damage"):
			stats["keeper_buff_damage"] = maxf(float(stats.keeper_buff_damage), float(passive.keeper_buff_damage))
	stats["cooldown"] = maxf(0.15, float(stats.cooldown) * float(mastery_bonuses.get("hero_cooldown_multiplier", 1.0)))
	return stats
