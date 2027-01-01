class_name MapSystem
extends RefCounted

const MAP_DATA_PATH = "res://data/maps.json"

static func load_catalog() -> Dictionary:
	var file = FileAccess.open(MAP_DATA_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}

static func get_roster(catalog: Dictionary) -> Array:
	var roster: Array = catalog.get("roster", [])
	return roster.duplicate()

static func get_map(catalog: Dictionary, map_id: String) -> Dictionary:
	var maps: Dictionary = catalog.get("maps", {})
	return maps.get(map_id, {})
