class_name SaveManager
extends RefCounted

const SAVE_PATH: String = "user://lanternfall_save.json"
const BACKUP_PATH: String = "user://lanternfall_save.bak"

static func save_game(data: Dictionary) -> void:
	var json_str = JSON.stringify(data)
	if FileAccess.file_exists(SAVE_PATH):
		var old_text = FileAccess.get_file_as_string(SAVE_PATH)
		var backup_file = FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
		if backup_file:
			backup_file.store_string(old_text)
			backup_file.close()
	
	var temp_path = SAVE_PATH + ".tmp"
	var file = FileAccess.open(temp_path, FileAccess.WRITE)
	if file:
		file.store_string(json_str)
		file.close()
		DirAccess.rename_absolute(temp_path, SAVE_PATH)

static func load_game() -> Dictionary:
	var path = SAVE_PATH
	if not FileAccess.file_exists(path):
		path = BACKUP_PATH
		if not FileAccess.file_exists(path):
			return {}
	
	var file = FileAccess.open(path, FileAccess.READ)
	if file:
		var json = JSON.new()
		var error = json.parse(file.get_as_text())
		if error == OK:
			return json.get_data() as Dictionary
	return {}
