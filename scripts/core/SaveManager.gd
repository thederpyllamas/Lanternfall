class_name SaveManager
extends RefCounted

const SAVE_PATH: String = "user://lanternfall_save.json"
const BACKUP_PATH: String = "user://lanternfall_save.bak"
const TEMP_PATH: String = "user://lanternfall_save.json.tmp"
const CURRENT_VERSION: int = 6
const MEDAL_THRESHOLDS: Dictionary = {"bronze": 25, "silver": 50, "gold": 100}

static func medals_for_round(round_reached: int) -> Dictionary:
	var medals = {}
	for medal_id in MEDAL_THRESHOLDS:
		medals[medal_id] = maxi(0, round_reached) >= int(MEDAL_THRESHOLDS[medal_id])
	return medals

static func default_data() -> Dictionary:
	return {
		"version": CURRENT_VERSION,
		"unlocks": {},
		"embers": 0,
		"knowledge": {"unlocked": []},
		"achievements": {"unlocked": [], "used_hero_skills": []},
		"settings": {"fps_cap": 30, "battery_saver": false, "auto_rotate": true, "sound": true},
		"progression": {"hero_levels": {"wren": 1, "bram": 1, "ysolde": 1}, "best_rounds": {}, "map_records": {}, "selected_map": "mill_road", "selected_hero": "wren", "tutorial_seen": false, "field_guide": []},
		"saved_run": {}
	}

static func save_game(data: Dictionary) -> void:
	var normalized = _normalize(data)
	var old_text = ""
	if FileAccess.file_exists(SAVE_PATH):
		old_text = FileAccess.get_file_as_string(SAVE_PATH)
	if not old_text.is_empty():
		var backup_file = FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
		if backup_file != null:
			backup_file.store_string(old_text)
			backup_file.close()
	var temp_file = FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if temp_file == null:
		return
	temp_file.store_string(JSON.stringify(normalized))
	temp_file.flush()
	temp_file.close()
	var directory = DirAccess.open("user://")
	if directory != null:
		if FileAccess.file_exists(SAVE_PATH):
			directory.remove("lanternfall_save.json")
		if directory.rename("lanternfall_save.json.tmp", "lanternfall_save.json") != OK:
			var fallback_file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
			if fallback_file != null:
				fallback_file.store_string(JSON.stringify(normalized))
				fallback_file.close()
			directory.remove("lanternfall_save.json.tmp")

static func load_game() -> Dictionary:
	var data = _read_dictionary(SAVE_PATH)
	if data.is_empty():
		data = _read_dictionary(BACKUP_PATH)
	return _normalize(data)

static func _read_dictionary(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parser = JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return {}
	var parsed = parser.get_data()
	return parsed if parsed is Dictionary else {}

static func _normalize(source: Dictionary) -> Dictionary:
	var normalized = default_data()
	for key in source:
		if key in ["settings", "progression", "knowledge", "achievements"]:
			continue
		normalized[key] = source[key]
	var source_settings: Dictionary = source.get("settings", {}) if source.get("settings", {}) is Dictionary else {}
	var settings: Dictionary = normalized.settings.duplicate(true)
	for key in source_settings:
		settings[key] = source_settings[key]
	normalized["settings"] = settings
	var source_progression: Dictionary = source.get("progression", {}) if source.get("progression", {}) is Dictionary else {}
	var progression: Dictionary = normalized.progression.duplicate(true)
	for key in source_progression:
		progression[key] = source_progression[key]
	var source_levels: Dictionary = source_progression.get("hero_levels", {}) if source_progression.get("hero_levels", {}) is Dictionary else {}
	var levels: Dictionary = progression.hero_levels.duplicate(true)
	for hero_id in source_levels:
		levels[hero_id] = clampi(int(source_levels[hero_id]), 1, 20)
	progression["hero_levels"] = levels
	var source_field_guide = progression.get("field_guide", [])
	var field_guide = []
	if source_field_guide is Array:
		for enemy_id in source_field_guide:
			var guide_id = str(enemy_id)
			if not guide_id.is_empty() and not field_guide.has(guide_id):
				field_guide.append(guide_id)
	progression["field_guide"] = field_guide
	var map_records = {}
	var source_map_records = progression.get("map_records", {})
	if source_map_records is Dictionary:
		for map_key in source_map_records:
			var source_entry = source_map_records[map_key]
			if not source_entry is Dictionary:
				continue
			var best_rounds = {}
			var source_best = source_entry.get("best_rounds", {})
			if source_best is Dictionary:
				for mode_key in source_best:
					var source_round = source_best[mode_key]
					if not (source_round is int or source_round is float):
						continue
					var mode_id = str(mode_key)
					best_rounds[mode_id] = maxi(int(best_rounds.get(mode_id, 0)), maxi(0, int(source_round)))
			var medals = {}
			var source_medals = source_entry.get("medals", {})
			for medal_id in MEDAL_THRESHOLDS:
				medals[medal_id] = bool(source_medals.get(medal_id, false)) if source_medals is Dictionary else false
			map_records[str(map_key)] = {"best_rounds": best_rounds, "medals": medals}
	var legacy_best = progression.get("best_rounds", {})
	if legacy_best is Dictionary:
		for map_key in legacy_best:
			var legacy_value = legacy_best[map_key]
			if not (legacy_value is int or legacy_value is float):
				continue
			var legacy_round = maxi(0, int(legacy_value))
			if legacy_round <= 0:
				continue
			var legacy_map_id = str(map_key)
			if not map_records.has(legacy_map_id):
				map_records[legacy_map_id] = {"best_rounds": {}, "medals": {}}
			var legacy_entry: Dictionary = map_records[legacy_map_id]
			var legacy_rounds: Dictionary = legacy_entry.get("best_rounds", {})
			legacy_rounds["medium_standard"] = maxi(int(legacy_rounds.get("medium_standard", 0)), legacy_round)
			legacy_entry["best_rounds"] = legacy_rounds
			map_records[legacy_map_id] = legacy_entry
	for map_key in map_records:
		var record_entry: Dictionary = map_records[map_key]
		var best_for_map: Dictionary = record_entry.get("best_rounds", {})
		var highest_round = 0
		for mode_key in best_for_map:
			highest_round = maxi(highest_round, int(best_for_map[mode_key]))
		var threshold_medals = medals_for_round(highest_round)
		var record_medals: Dictionary = record_entry.get("medals", {})
		for medal_id in MEDAL_THRESHOLDS:
			record_medals[medal_id] = bool(record_medals.get(medal_id, false)) or bool(threshold_medals.get(medal_id, false))
		record_entry["medals"] = record_medals
		map_records[map_key] = record_entry
	progression["map_records"] = map_records
	progression["best_rounds"] = {}
	normalized["progression"] = progression
	var source_knowledge: Dictionary = source.get("knowledge", {}) if source.get("knowledge", {}) is Dictionary else {}
	var knowledge: Dictionary = normalized.knowledge.duplicate(true)
	var unlocked_perks = source_knowledge.get("unlocked", [])
	knowledge["unlocked"] = unlocked_perks if unlocked_perks is Array else []
	normalized["knowledge"] = knowledge
	var source_achievements = source.get("achievements", {})
	var achievement_source: Dictionary = source_achievements if source_achievements is Dictionary else {}
	var unlocked_achievements = []
	var unlocked_value = achievement_source.get("unlocked", [])
	if unlocked_value is Array:
		for achievement_value in unlocked_value:
			var achievement_id = str(achievement_value)
			if not achievement_id.is_empty() and not unlocked_achievements.has(achievement_id):
				unlocked_achievements.append(achievement_id)
	var used_hero_skills = []
	var used_skills_value = achievement_source.get("used_hero_skills", [])
	if used_skills_value is Array:
		for hero_value in used_skills_value:
			var hero_id = str(hero_value)
			if not hero_id.is_empty() and not used_hero_skills.has(hero_id):
				used_hero_skills.append(hero_id)
	normalized["achievements"] = {"unlocked": unlocked_achievements, "used_hero_skills": used_hero_skills}
	var source_unlocks = source.get("unlocks", {})
	normalized["unlocks"] = source_unlocks if source_unlocks is Dictionary else {}
	var source_saved_run = source.get("saved_run", {})
	normalized["saved_run"] = source_saved_run.duplicate(true) if source_saved_run is Dictionary else {}
	normalized["version"] = CURRENT_VERSION
	return normalized
