class_name AchievementManager
extends RefCounted

const DATA_PATH = "res://data/achievements.json"

var catalog: Dictionary = {}
var unlocked_ids: Array[String] = []
var used_hero_skills: Array[String] = []

func _init() -> void:
	var file = FileAccess.open(DATA_PATH, FileAccess.READ)
	if file != null:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			catalog = parsed

func load_progress(save_data: Dictionary) -> void:
	var achievements_value = save_data.get("achievements", {})
	var achievements: Dictionary = achievements_value if achievements_value is Dictionary else {}
	unlocked_ids.clear()
	for achievement_value in achievements.get("unlocked", []):
		var achievement_id = str(achievement_value)
		if not get_definition(achievement_id).is_empty() and not unlocked_ids.has(achievement_id):
			unlocked_ids.append(achievement_id)
	used_hero_skills.clear()
	var configured_heroes: Array = catalog.get("hero_skill_ids", [])
	for hero_value in achievements.get("used_hero_skills", []):
		var hero_id = str(hero_value)
		if configured_heroes.has(hero_id) and not used_hero_skills.has(hero_id):
			used_hero_skills.append(hero_id)

func save_progress() -> Dictionary:
	return {
		"unlocked": unlocked_ids.duplicate(),
		"used_hero_skills": used_hero_skills.duplicate()
	}

func get_groups() -> Array:
	var groups_value = catalog.get("groups", [])
	return groups_value.duplicate(true) if groups_value is Array else []

func get_ids() -> Array[String]:
	var ids: Array[String] = []
	for group_value in get_groups():
		if not group_value is Dictionary:
			continue
		for achievement_value in group_value.get("achievements", []):
			if not achievement_value is Dictionary:
				continue
			var achievement_id = str(achievement_value.get("id", ""))
			if not achievement_id.is_empty():
				ids.append(achievement_id)
	return ids

func get_definition(achievement_id: String) -> Dictionary:
	for group_value in get_groups():
		if not group_value is Dictionary:
			continue
		for achievement_value in group_value.get("achievements", []):
			if achievement_value is Dictionary and str(achievement_value.get("id", "")) == achievement_id:
				return achievement_value.duplicate(true)
	return {}

func is_unlocked(achievement_id: String) -> bool:
	return unlocked_ids.has(achievement_id)

func unlock(achievement_id: String) -> int:
	var achievement = get_definition(achievement_id)
	if achievement.is_empty() or is_unlocked(achievement_id):
		return 0
	unlocked_ids.append(achievement_id)
	return maxi(0, int(achievement.get("reward", 0)))

func record_hero_skill_used(hero_id: String) -> int:
	var configured_heroes: Array = catalog.get("hero_skill_ids", [])
	if not configured_heroes.has(hero_id):
		return 0
	if not used_hero_skills.has(hero_id):
		used_hero_skills.append(hero_id)
	if used_hero_skills.size() < configured_heroes.size():
		return 0
	for configured_hero in configured_heroes:
		if not used_hero_skills.has(str(configured_hero)):
			return 0
	return unlock("all_hero_skills")
