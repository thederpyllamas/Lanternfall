class_name KeeperSystem
extends RefCounted

const KEEPER_DATA_PATH = "res://data/keepers.json"
const EXTENSION_DATA_PATH = "res://data/keeper_path_extensions.json"

static func load_catalog() -> Dictionary:
	var keeper_file = FileAccess.open(KEEPER_DATA_PATH, FileAccess.READ)
	if keeper_file == null:
		return {}
	var catalog = JSON.parse_string(keeper_file.get_as_text())
	if not catalog is Dictionary:
		return {}
	var extension_file = FileAccess.open(EXTENSION_DATA_PATH, FileAccess.READ)
	if extension_file == null:
		return {}
	var extensions = JSON.parse_string(extension_file.get_as_text())
	if not extensions is Dictionary:
		return {}
	for keeper_id in extensions:
		if not catalog.has(keeper_id):
			continue
		var keeper: Dictionary = catalog[keeper_id]
		var keeper_extensions: Dictionary = extensions[keeper_id]
		var paths: Dictionary = keeper.get("paths", {})
		for path_key in ["path_2", "path_3"]:
			if paths.has(path_key) and keeper_extensions.has(path_key):
				paths[path_key].append_array(keeper_extensions[path_key])
		keeper["paths"] = paths
		keeper["paragon"] = keeper_extensions.get("paragon", {})
		catalog[keeper_id] = keeper
	return catalog

static func can_upgrade(levels: Array, path_index: int) -> bool:
	if path_index < 0 or path_index >= 3 or levels.size() < 3:
		return false
	if int(levels[path_index]) >= 5:
		return false
	var active_paths = 0
	for level in levels:
		if int(level) > 0:
			active_paths += 1
	if int(levels[path_index]) == 0 and active_paths >= 2:
		return false
	for other_path in range(3):
		if other_path != path_index and int(levels[other_path]) > 2 and int(levels[path_index]) >= 2:
			return false
	return true

static func next_upgrade(keeper: Dictionary, levels: Array, path_index: int) -> Dictionary:
	if path_index < 0 or path_index >= 3 or levels.size() < 3:
		return {}
	var path_key = "path_%d" % (path_index + 1)
	var upgrades: Array = keeper.get("paths", {}).get(path_key, [])
	var next_tier = int(levels[path_index])
	if next_tier < 0 or next_tier >= upgrades.size():
		return {}
	return upgrades[next_tier]

static func build_stats(keeper: Dictionary, levels: Array, mastery_bonuses: Dictionary = {}) -> Dictionary:
	var base_range = float(keeper.get("range", 140.0))
	var stats = {
		"name": keeper.get("name", "Keeper"),
		"damage": float(keeper.get("damage", 1.0)),
		"range": base_range,
		"cooldown": float(keeper.get("attack_cooldown", 1.0)),
		"pierce": int(keeper.get("pierce", 1)),
		"range_mult": 1.0,
		"damage_mult": 1.0,
		"cooldown_mult": 1.0,
		"splash": float(keeper.get("splash", 0.0)),
		"splash_mult": float(keeper.get("splash_mult", 0.55)),
		"slow_factor": float(keeper.get("slow_factor", 1.0)),
		"slow_duration": float(keeper.get("slow_duration", 0.0)),
		"stun_duration": 0.0,
		"armor_shred": 0.0,
		"bonus_vs_armored": 0.0,
		"burn_dps": 0.0,
		"burn_duration": 3.0,
		"poison_dps": 0.0,
		"pull_back": 0.0,
		"income": float(keeper.get("income", 15.0)),
		"income_mult": 1.0,
		"interest_rate": 0.0,
		"aura_range_mult": 1.0,
		"aura_range": float(keeper.get("aura_range", 0.0)),
		"keeper_buff_atk": float(keeper.get("keeper_buff_atk", 1.0)),
		"keeper_buff_damage": 1.0,
		"reveals_stealth": bool(keeper.get("reveals_stealth", false)),
		"global_illumination": false,
		"health_buff": 0.0,
		"pops_per_attack": 1
	}
	for path_index in range(3):
		var path_key = "path_%d" % (path_index + 1)
		var upgrades: Array = keeper.get("paths", {}).get(path_key, [])
		var tier_count = mini(int(levels[path_index]), upgrades.size()) if levels.size() > path_index else 0
		for tier_index in range(tier_count):
			_apply_upgrade(stats, upgrades[tier_index])
	if str(keeper.get("name", "")) == "Slinger":
		stats["damage_mult"] *= float(mastery_bonuses.get("slinger_damage_mult", 1.0))
	if str(keeper.get("name", "")) == "Harpooner":
		stats["armor_shred"] += float(mastery_bonuses.get("harpooner_armor_shred", 0.0))
	if str(keeper.get("name", "")) == "Kiln":
		stats["burn_duration"] += float(mastery_bonuses.get("kiln_burn_duration", 0.0))
	if str(keeper.get("name", "")) == "Stormcaller":
		stats["pierce"] += int(mastery_bonuses.get("stormcaller_pierce", 0))
	if str(keeper.get("name", "")) == "Miller":
		stats["interest_rate"] += float(mastery_bonuses.get("miller_interest", 0.0))
	stats["range"] = base_range * stats["range_mult"]
	stats["cooldown"] = maxf(0.08, float(keeper.get("attack_cooldown", 1.0)) * stats["cooldown_mult"])
	stats["damage"] = maxf(0.0, stats["damage"] * stats["damage_mult"])
	if stats["aura_range_mult"] > 1.0:
		stats["aura_range"] = maxf(stats["aura_range"], base_range * stats["aura_range_mult"])
	if stats["keeper_buff_atk"] > 1.0 and stats["aura_range"] <= 0.0:
		stats["aura_range"] = stats["range"]
	stats.erase("range_mult")
	stats.erase("damage_mult")
	stats.erase("cooldown_mult")
	stats.erase("aura_range_mult")
	return stats

static func _apply_upgrade(stats: Dictionary, upgrade: Dictionary) -> void:
	if upgrade.has("damage"):
		stats["damage"] = float(upgrade["damage"])
	if upgrade.has("damage_mult"):
		stats["damage_mult"] *= float(upgrade["damage_mult"])
	if upgrade.has("cooldown_mult"):
		stats["cooldown_mult"] *= float(upgrade["cooldown_mult"])
	if upgrade.has("range_mult"):
		stats["range_mult"] *= float(upgrade["range_mult"])
	if upgrade.has("pierce"):
		stats["pierce"] = maxi(int(stats["pierce"]), int(upgrade["pierce"]))
	if upgrade.has("bounces"):
		stats["pierce"] = maxi(int(stats["pierce"]), int(upgrade["bounces"]) + 1)
	if upgrade.has("jumps"):
		stats["pierce"] = maxi(int(stats["pierce"]), int(upgrade["jumps"]))
	if upgrade.has("swarm_size"):
		stats["pierce"] = maxi(int(stats["pierce"]), int(upgrade["swarm_size"]))
	if upgrade.has("splash"):
		stats["splash"] = maxf(float(stats["splash"]), float(upgrade["splash"]))
	if upgrade.has("aoe_radius"):
		stats["splash"] = maxf(float(stats["splash"]), float(upgrade["aoe_radius"]))
	if upgrade.has("splash_mult"):
		stats["splash_mult"] *= float(upgrade["splash_mult"])
	if upgrade.has("slow_mult"):
		stats["slow_factor"] = minf(float(stats["slow_factor"]), float(upgrade["slow_mult"]))
		stats["slow_duration"] = maxf(float(stats["slow_duration"]), float(upgrade.get("slow_duration", 1.5)))
	if upgrade.has("shock_slow"):
		stats["slow_factor"] = minf(float(stats["slow_factor"]), float(upgrade["shock_slow"]))
		stats["slow_duration"] = maxf(float(stats["slow_duration"]), float(upgrade.get("slow_duration", 1.5)))
	if upgrade.has("slow_duration"):
		stats["slow_duration"] = maxf(float(stats["slow_duration"]), float(upgrade["slow_duration"]))
	if upgrade.has("root_duration"):
		stats["slow_factor"] = 0.0
		stats["slow_duration"] = maxf(float(stats["slow_duration"]), float(upgrade["root_duration"]))
	if upgrade.has("stun_duration"):
		stats["stun_duration"] = maxf(float(stats["stun_duration"]), float(upgrade["stun_duration"]))
	if upgrade.has("blind_duration"):
		stats["stun_duration"] = maxf(float(stats["stun_duration"]), float(upgrade["blind_duration"]))
	if upgrade.has("armor_shred"):
		stats["armor_shred"] = maxf(float(stats["armor_shred"]), float(upgrade["armor_shred"]))
	if upgrade.has("bonus_vs_armored"):
		stats["bonus_vs_armored"] += float(upgrade["bonus_vs_armored"])
	if upgrade.has("burn_dps"):
		stats["burn_dps"] = maxf(float(stats["burn_dps"]), float(upgrade["burn_dps"]))
	if upgrade.has("burn_duration"):
		stats["burn_duration"] = maxf(float(stats["burn_duration"]), float(upgrade["burn_duration"]))
	if upgrade.has("poison_dps"): 
		stats["poison_dps"] = maxf(float(stats["poison_dps"]), float(upgrade["poison_dps"]))
	if upgrade.has("pull_back"):
		stats["pull_back"] = maxf(float(stats["pull_back"]), float(upgrade["pull_back"]))
	if upgrade.get("pull_charge", false):
		stats["pull_back"] = maxf(float(stats["pull_back"]), 60.0)
	if upgrade.has("income_mult"):
		stats["income_mult"] = maxf(float(stats["income_mult"]), float(upgrade["income_mult"]))
	if upgrade.has("income"):
		stats["income"] += float(upgrade["income"])
	if upgrade.has("interest_rate"):
		stats["interest_rate"] = maxf(float(stats["interest_rate"]), float(upgrade["interest_rate"]))
	if upgrade.has("radius_mult"):
		stats["aura_range_mult"] *= float(upgrade["radius_mult"])
	if upgrade.has("keeper_buff_atk"):
		stats["keeper_buff_atk"] = maxf(float(stats["keeper_buff_atk"]), float(upgrade["keeper_buff_atk"]))
	if upgrade.has("keeper_buff_damage"):
		stats["keeper_buff_damage"] = maxf(float(stats["keeper_buff_damage"]), float(upgrade["keeper_buff_damage"]))
	if upgrade.has("reveals_stealth"): 
		stats["reveals_stealth"] = bool(stats["reveals_stealth"]) or bool(upgrade["reveals_stealth"])
	if upgrade.has("global_illumination"):
		stats["global_illumination"] = bool(stats["global_illumination"]) or bool(upgrade["global_illumination"])
	if upgrade.has("health_buff"):
		stats["health_buff"] += float(upgrade["health_buff"])


static func build_paragon_stats(keeper: Dictionary, keeper_id: String, paragon_name: String) -> Dictionary:
	var stats = build_stats(keeper, [0, 0, 0])
	stats["name"] = paragon_name
	stats["range"] = float(keeper.get("range", 140.0)) * 1.7
	stats["cooldown"] = maxf(0.15, float(keeper.get("attack_cooldown", 1.0)) * 0.35)
	stats["damage"] = maxf(float(keeper.get("damage", 1.0)) * 12.0, 300.0)
	stats["pierce"] = 12
	stats["splash"] = 80.0
	match keeper_id:
		"slinger":
			stats["damage"] = 260.0
			stats["pierce"] = 20
			stats["splash"] = 90.0
		"bellringer":
			stats["damage"] = 180.0
			stats["slow_factor"] = 0.25
			stats["slow_duration"] = 4.0
			stats["splash"] = 300.0
		"kiln":
			stats["damage"] = 1000.0
			stats["burn_dps"] = 180.0
			stats["splash"] = 240.0
		"harpooner":
			stats["damage"] = 5000.0
			stats["pierce"] = 5
			stats["bonus_vs_armored"] = 50.0
			stats["pull_back"] = 180.0
		"beekeeper":
			stats["damage"] = 550.0
			stats["pierce"] = 24
			stats["poison_dps"] = 80.0
			stats["slow_factor"] = 0.4
			stats["slow_duration"] = 2.5
		"lamplighter":
			stats["damage"] = 500.0
			stats["pierce"] = 6
			stats["keeper_buff_atk"] = 2.0
			stats["reveals_stealth"] = true
			stats["global_illumination"] = true
			stats["aura_range"] = stats["range"]
		"miller":
			stats["damage"] = 0.0
			stats["cooldown"] = 6.0
			stats["income"] = 1000.0
			stats["income_mult"] = 30.0
			stats["interest_rate"] = 0.35
		"stormcaller":
			stats["damage"] = 1800.0
			stats["pierce"] = 24
			stats["splash"] = 150.0
			stats["slow_factor"] = 0.35
			stats["slow_duration"] = 2.0
	return stats
