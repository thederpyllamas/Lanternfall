extends Node2D

const Economy = preload("res://scripts/core/EconomyManager.gd")
const KeeperRules = preload("res://scripts/core/KeeperSystem.gd")
const WaveRules = preload("res://scripts/core/WaveSystem.gd")
const MapRules = preload("res://scripts/core/MapSystem.gd")
const HeroRules = preload("res://scripts/core/HeroSystem.gd")
const ModeRules = preload("res://scripts/core/ModeSystem.gd")
const SaveRules = preload("res://scripts/core/SaveManager.gd")
const MasteryRules = preload("res://scripts/core/MasteryManager.gd")
const AchievementRules = preload("res://scripts/core/AchievementManager.gd")
const GameState = preload("res://scripts/core/GameManager.gd")
const MODES = ["Front", "Rear", "Closest", "Toughest"]
const KEEPER_ORDER = ["slinger", "bellringer", "kiln", "harpooner", "beekeeper", "lamplighter", "miller", "stormcaller"]
const GUIDE_ENEMY_ORDER = ["mote", "skitter", "husk", "shade", "splitter", "mender"]
const GUIDE_BOSS_ORDER = ["stone_colossus", "shadow_shifter", "gale_warden", "void_reaver"]
const RECORD_MEDAL_ORDER = ["bronze", "silver", "gold"]
const RECORD_FILTER_ORDER = ["all", "standard", "special", "daily", "endless"]
const RECORD_FILTER_LABELS = {"all": "ALL MODES", "standard": "STANDARD", "special": "SPECIAL RULES", "daily": "DAILY SEED", "endless": "ENDLESS"}
const RECORD_STANDARD_MODES = ["easy_standard", "medium_standard", "hard_standard"]
const RECORD_SPECIAL_MODES = ["easy_primary_only", "easy_deflation", "medium_reverse", "medium_apopalypse", "medium_military_only", "hard_abr", "hard_impoppable", "hard_half_cash", "hard_chimps", "hard_magic_only", "boss_rush"]
const SAVED_RUN_VERSION = 1
const KEEPER_COLORS = {
	"slinger": "e5b85c",
	"bellringer": "96c9e8",
	"kiln": "ef7953",
	"harpooner": "91a7c5",
	"beekeeper": "e3cf55",
	"lamplighter": "fff0a0",
	"miller": "9bc87a",
	"stormcaller": "8c8ae8"
}
const INK = Color("192237")
const GOLD = Color("ffcf68")
const MINT = Color("89efbf")
const RED = Color("ff8278")
const PAPER = Color("fff4d7")
const PANEL = Color("34445c")
const HERO_COLORS = {"wren": "e5b85c", "bram": "d98964", "ysolde": "91c5ed"}

@onready var game: GameState = $GameManager
var keeper_catalog = {}
var hero_catalog = {}
var enemy_catalog = {}
var wave_data = {}
var map_catalog = {}
var map_roster = []
var mode_list = []
var active_map_data = {}
var map_paths = []
var selected_map_id = "mill_road"
var selected_hero_id = "wren"
var selected_mode_index = 3
var show_map_select = true
var ui_screen = "maps"
var run_mode_config = {}
var run_map_id = "mill_road"
var next_lane_index = 0
var road = Curve2D.new()
var towers = []
var foes = []
var shots = []
var selected = {}
var build_type = "slinger"
var building = false
var preview = Vector2(-1, -1)
var running = false
var automatic = false
var result = ""
var pending = []
var current_round_data = {}
var wave_preview = {"state": "empty", "round": 0, "bosses": [], "escorts": [], "freeplay_type_count": 0}
var buff_disrupted_timer = 0.0
var timer = 0.0
var banner = "Mill Road"
var foe_serial = 0
var tower_serial = 0
var fps_cap = 30
var battery_saver = false
var auto_rotate = true
var sound_enabled = true
var profile = {}
var mastery_manager
var achievement_manager
var mastery_bonuses = {}
var achievement_selected_id = "first_victory"
var tutorial_active = false
var tutorial_step = 0
var run_rewarded = false
var screen_notice = ""
var discovered_enemies = []
var guide_selected_id = "mote"
var records_filter = "all"
var music_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var sfx_cooldown = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	keeper_catalog = KeeperRules.load_catalog()
	hero_catalog = HeroRules.load_catalog()
	enemy_catalog = WaveRules.load_enemy_catalog()
	wave_data = WaveRules.load_wave_data()
	map_catalog = MapRules.load_catalog()
	map_roster = MapRules.get_roster(map_catalog)
	mode_list = ModeRules.get_modes()
	profile = SaveRules.load_game()
	game.save_data = profile
	mastery_manager = MasteryRules.new()
	mastery_manager.load_progress(profile)
	achievement_manager = AchievementRules.new()
	achievement_manager.load_progress(profile)
	mastery_bonuses = mastery_manager.get_bonuses()
	var progression: Dictionary = profile.get("progression", {})
	selected_hero_id = str(progression.get("selected_hero", "wren"))
	selected_map_id = str(progression.get("selected_map", "mill_road"))
	for enemy_value in progression.get("field_guide", []):
		var discovered_id = str(enemy_value)
		if enemy_catalog.has(discovered_id) and not discovered_enemies.has(discovered_id):
			discovered_enemies.append(discovered_id)
	if not hero_catalog.has(selected_hero_id):
		selected_hero_id = "wren"
	for mode_index in range(mode_list.size()):
		if str(mode_list[mode_index].get("id", "")) == "medium_standard":
			selected_mode_index = mode_index
			break
	if not map_roster.is_empty():
		if not map_roster.has(selected_map_id):
			selected_map_id = str(map_roster[0])
		game.selected_map = selected_map_id
		_configure_map(selected_map_id)
	var settings: Dictionary = profile.get("settings", {})
	fps_cap = 60 if int(settings.get("fps_cap", 30)) == 60 else 30
	battery_saver = bool(settings.get("battery_saver", false))
	if battery_saver:
		fps_cap = 30
	auto_rotate = bool(settings.get("auto_rotate", true))
	sound_enabled = bool(settings.get("sound", true))
	Engine.max_fps = fps_cap
	_apply_orientation()
	music_player = AudioStreamPlayer.new()
	music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music_player)
	sfx_player = AudioStreamPlayer.new()
	sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(sfx_player)
	music_player.finished.connect(_on_music_finished)
	if sound_enabled:
		_play_music()
	game.game_over.connect(_finish)
	Input.emulate_mouse_from_touch = true
	_refresh_wave_preview()
	if _sync_legacy_achievements():
		_persist_profile()
	queue_redraw()

func _selected_mode_config() -> Dictionary:
	if mode_list.is_empty():
		return ModeRules.get_mode("medium_standard")
	var mode: Dictionary = mode_list[clampi(selected_mode_index, 0, mode_list.size() - 1)]
	if str(mode.get("id", "")) == "daily_seed":
		return ModeRules.get_daily(Time.get_date_dict_from_system(true), map_roster)
	return mode.duplicate(true)

func _apply_orientation() -> void:
	if DisplayServer.get_name() == "headless" or not OS.has_feature("mobile"):
		return
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR if auto_rotate else DisplayServer.SCREEN_PORTRAIT)

func _touch_rect(rect: Rect2) -> Rect2:
	var target_size = Vector2(maxf(rect.size.x, 88.0), maxf(rect.size.y, 88.0))
	return Rect2(rect.position - (target_size - rect.size) * 0.5, target_size)

func _make_tone_stream(frequency: float, duration: float, amplitude: float = 0.08) -> AudioStreamWAV:
	var sample_rate = 22050
	var frame_count = maxi(1, int(sample_rate * duration))
	var bytes = PackedByteArray()
	bytes.resize(frame_count * 2)
	for frame in range(frame_count):
		var time_value = float(frame) / float(sample_rate)
		var envelope = minf(1.0, float(frame) / 180.0) * clampf(float(frame_count - frame) / 500.0, 0.0, 1.0)
		var sample_value = int(sin(TAU * frequency * time_value) * amplitude * envelope * 32767.0)
		bytes[frame * 2] = sample_value & 255
		bytes[frame * 2 + 1] = (sample_value >> 8) & 255
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = bytes
	return stream

func _make_music_stream() -> AudioStreamWAV:
	var sample_rate = 22050
	var duration = 3.2
	var frame_count = int(sample_rate * duration)
	var notes = [261.63, 329.63, 392.0, 329.63, 293.66, 349.23, 440.0, 349.23]
	var bytes = PackedByteArray()
	bytes.resize(frame_count * 2)
	for frame in range(frame_count):
		var time_value = float(frame) / float(sample_rate)
		var note_position = fposmod(time_value, 0.4)
		var note_index = int(time_value / 0.4) % notes.size()
		var envelope = minf(1.0, note_position * 8.0) * clampf((0.4 - note_position) * 4.0, 0.0, 1.0)
		var sample_value = int(sin(TAU * float(notes[note_index]) * time_value) * 0.035 * envelope * 32767.0)
		bytes[frame * 2] = sample_value & 255
		bytes[frame * 2 + 1] = (sample_value >> 8) & 255
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = bytes
	return stream

func _play_music() -> void:
	if music_player == null or not sound_enabled:
		return
	music_player.stream = _make_music_stream()
	music_player.play()

func _on_music_finished() -> void:
	if sound_enabled:
		_play_music()

func _play_sfx(frequency: float = 540.0) -> void:
	if not sound_enabled or battery_saver or sfx_player == null or sfx_cooldown > 0.0:
		return
	sfx_cooldown = 0.13
	sfx_player.stream = _make_tone_stream(frequency, 0.11, 0.055)
	sfx_player.play()

func _persist_profile() -> void:
	if profile.is_empty():
		profile = SaveRules.default_data()
	var settings: Dictionary = profile.get("settings", {}).duplicate(true)
	settings["fps_cap"] = fps_cap
	settings["battery_saver"] = battery_saver
	settings["auto_rotate"] = auto_rotate
	settings["sound"] = sound_enabled
	profile["settings"] = settings
	var progression: Dictionary = profile.get("progression", {}).duplicate(true)
	var hero_levels: Dictionary = progression.get("hero_levels", {}).duplicate(true)
	for tower in towers:
		if bool(tower.get("is_hero", false)):
			hero_levels[tower.hero_id] = maxi(int(hero_levels.get(tower.hero_id, 1)), int(tower.hero_level))
	progression["hero_levels"] = hero_levels
	progression["selected_hero"] = selected_hero_id
	progression["selected_map"] = selected_map_id
	progression["field_guide"] = discovered_enemies.duplicate()
	progression["tutorial_seen"] = bool(progression.get("tutorial_seen", false))
	profile["progression"] = progression
	var mastery_data: Dictionary = mastery_manager.save_progress()
	profile["embers"] = int(mastery_data.get("embers", mastery_manager.embers))
	profile["knowledge"] = mastery_data.get("knowledge", {"unlocked": []})
	if achievement_manager != null:
		profile["achievements"] = achievement_manager.save_progress()
	SaveRules.save_game(profile)
	game.save_data = profile

func _enemy_is_discovered(enemy_id: String) -> bool:
	return discovered_enemies.has(enemy_id)

func _record_enemy_encounter(enemy_id: String) -> void:
	if enemy_id.is_empty() or not enemy_catalog.has(enemy_id) or discovered_enemies.has(enemy_id):
		return
	discovered_enemies.append(enemy_id)
	if not profile.is_empty():
		var progression: Dictionary = profile.get("progression", {}).duplicate(true)
		var listed_value = progression.get("field_guide", [])
		var listed_entries: Array = listed_value.duplicate() if listed_value is Array else []
		if not listed_entries.has(enemy_id):
			listed_entries.append(enemy_id)
		progression["field_guide"] = listed_entries
		profile["progression"] = progression
	_update_field_guide_achievement()
	if mastery_manager != null:
		_persist_profile()

func _unlock_achievement(achievement_id: String) -> bool:
	if achievement_manager == null:
		return false
	var reward = achievement_manager.unlock(achievement_id)
	if reward <= 0:
		return false
	if mastery_manager != null:
		mastery_manager.earn_embers(reward)
	var achievement = achievement_manager.get_definition(achievement_id)
	var achievement_name = str(achievement.get("name", "Achievement"))
	banner = "Achievement unlocked: %s  •  +%d Embers" % [achievement_name, reward]
	if ui_screen == "achievements":
		screen_notice = "%s unlocked! +%d Embers" % [achievement_name, reward]
	return true

func _update_field_guide_achievement() -> bool:
	if achievement_manager == null:
		return false
	var expected_ids: Array = achievement_manager.catalog.get("field_guide_enemy_ids", [])
	if expected_ids.is_empty():
		return false
	for enemy_id in expected_ids:
		if not discovered_enemies.has(str(enemy_id)):
			return false
	return _unlock_achievement("field_guide_complete")

func _has_complete_map_medals(progression: Dictionary) -> bool:
	var records_value = progression.get("map_records", {})
	if not records_value is Dictionary:
		return false
	for record_value in records_value.values():
		if not record_value is Dictionary:
			continue
		var medals_value = record_value.get("medals", {})
		if not medals_value is Dictionary:
			continue
		var all_earned = true
		for medal_id in RECORD_MEDAL_ORDER:
			if not bool(medals_value.get(medal_id, false)):
				all_earned = false
				break
		if all_earned:
			return true
	return false

func _sync_legacy_achievements() -> bool:
	if achievement_manager == null:
		return false
	var changed = false
	var unlocks_value = profile.get("unlocks", {})
	if unlocks_value is Dictionary:
		for unlock_key in unlocks_value:
			if not bool(unlocks_value[unlock_key]):
				continue
			changed = _unlock_achievement("first_victory") or changed
			if str(unlock_key).ends_with(":hard_chimps"):
				changed = _unlock_achievement("chimps_clear") or changed
	var progression_value = profile.get("progression", {})
	var progression: Dictionary = progression_value if progression_value is Dictionary else {}
	if _has_complete_map_medals(progression):
		changed = _unlock_achievement("all_map_medals") or changed
	var guide_value = progression.get("field_guide", [])
	if guide_value is Array:
		for enemy_value in guide_value:
			var enemy_id = str(enemy_value)
			if enemy_catalog.has(enemy_id) and not discovered_enemies.has(enemy_id):
				discovered_enemies.append(enemy_id)
		changed = _update_field_guide_achievement() or changed
	return changed

func _merge_map_record(progression: Dictionary, map_id: String, mode_id: String, round_reached: int) -> void:
	if map_id.is_empty() or mode_id.is_empty() or round_reached <= 0:
		return
	var records_value = progression.get("map_records", {})
	var records: Dictionary = records_value.duplicate(true) if records_value is Dictionary else {}
	var existing_value = records.get(map_id, {})
	var entry: Dictionary = existing_value.duplicate(true) if existing_value is Dictionary else {}
	var best_value = entry.get("best_rounds", {})
	var best_rounds: Dictionary = best_value.duplicate(true) if best_value is Dictionary else {}
	best_rounds[mode_id] = maxi(int(best_rounds.get(mode_id, 0)), round_reached)
	entry["best_rounds"] = best_rounds
	var highest_round = 0
	for mode_key in best_rounds:
		highest_round = maxi(highest_round, int(best_rounds[mode_key]))
	var threshold_medals = SaveRules.medals_for_round(highest_round)
	var medals_value = entry.get("medals", {})
	var medals: Dictionary = medals_value.duplicate(true) if medals_value is Dictionary else {}
	for medal_id in RECORD_MEDAL_ORDER:
		medals[medal_id] = bool(medals.get(medal_id, false)) or bool(threshold_medals.get(medal_id, false))
	entry["medals"] = medals
	records[map_id] = entry
	progression["map_records"] = records

func _record_run_result(round_reached: int) -> void:
	if profile.is_empty() or run_map_id.is_empty() or round_reached <= 0:
		return
	var mode_id = str(game.mode_id) if not str(game.mode_id).is_empty() else str(run_mode_config.get("id", "medium_standard"))
	var progression_value = profile.get("progression", {})
	var progression: Dictionary = progression_value.duplicate(true) if progression_value is Dictionary else {}
	_merge_map_record(progression, run_map_id, mode_id, round_reached)
	profile["progression"] = progression
	if _has_complete_map_medals(progression):
		_unlock_achievement("all_map_medals")

func _saved_run_data() -> Dictionary:
	if profile.is_empty():
		return {}
	var saved_value = profile.get("saved_run", {})
	return saved_value if saved_value is Dictionary else {}

func _saved_run_is_valid(snapshot: Dictionary) -> bool:
	if snapshot.is_empty() or int(snapshot.get("version", 0)) != SAVED_RUN_VERSION:
		return false
	if int(snapshot.get("round", 0)) <= 0:
		return false
	var map_id = str(snapshot.get("map_id", ""))
	if map_id.is_empty() or MapRules.get_map(map_catalog, map_id).is_empty():
		return false
	var mode_config_value = snapshot.get("mode_config", {})
	if not (mode_config_value is Dictionary) or mode_config_value.is_empty():
		return false
	var towers_value = snapshot.get("towers", [])
	if not (towers_value is Array):
		return false
	return true

func _clear_saved_run() -> void:
	if not profile.is_empty():
		profile["saved_run"] = {}

func _serialize_saved_tower(tower: Dictionary) -> Dictionary:
	var point_value = tower.get("p", Vector2.ZERO)
	var point_list = [360.0, 520.0]
	if point_value is Vector2:
		point_list = [float(point_value.x), float(point_value.y)]
	var levels = [0, 0, 0]
	var levels_value = tower.get("path_levels", [0, 0, 0])
	if levels_value is Array:
		for level_index in range(mini(3, levels_value.size())):
			levels[level_index] = clampi(int(levels_value[level_index]), 0, 5)
	var entry = {
		"uid": int(tower.get("uid", 0)),
		"type": str(tower.get("type", "")),
		"name": str(tower.get("name", "")),
		"p": point_list,
		"pops": maxi(0, int(tower.get("pops", 0))),
		"mode": clampi(int(tower.get("mode", 0)), 0, MODES.size() - 1),
		"path_levels": levels,
		"spent": maxi(0, int(tower.get("spent", 0))),
		"is_paragon": bool(tower.get("is_paragon", false)),
		"is_hero": bool(tower.get("is_hero", false))
	}
	if bool(tower.get("is_hero", false)):
		entry["hero_id"] = str(tower.get("hero_id", ""))
		entry["hero_level"] = clampi(int(tower.get("hero_level", 1)), 1, 20)
		entry["hero_xp"] = maxi(0, int(tower.get("hero_xp", 0)))
		entry["hero_xp_multiplier"] = float(tower.get("hero_xp_multiplier", 1.0))
		entry["skill_cooldown_remaining"] = maxf(0.0, float(tower.get("skill_cooldown_remaining", 0.0)))
		entry["skill_cooldown_max"] = maxf(0.1, float(tower.get("skill_cooldown_max", 0.0)))
	return entry

func _save_safe_point() -> void:
	if profile.is_empty() or run_map_id.is_empty() or int(game.current_wave) <= 0:
		return
	var saved_towers = []
	for tower in towers:
		saved_towers.append(_serialize_saved_tower(tower))
	profile["saved_run"] = {
		"version": SAVED_RUN_VERSION,
		"map_id": run_map_id,
		"mode_config": run_mode_config.duplicate(true),
		"round": int(game.current_wave),
		"coins": int(game.coins),
		"lives": int(game.lives),
		"automatic": automatic,
		"tower_serial": tower_serial,
		"towers": saved_towers,
		"mastery_bonuses": mastery_bonuses.duplicate(true)
	}

func _deserialize_saved_tower(saved: Dictionary) -> Dictionary:
	if saved.is_empty():
		return {}
	var point_list = saved.get("p", [])
	var point = Vector2(360, 520)
	if point_list is Array and point_list.size() >= 2:
		point = Vector2(float(point_list[0]), float(point_list[1]))
	var levels = [0, 0, 0]
	var levels_value = saved.get("path_levels", [0, 0, 0])
	if levels_value is Array:
		for level_index in range(mini(3, levels_value.size())):
			levels[level_index] = clampi(int(levels_value[level_index]), 0, 5)
	var tower_uid = maxi(1, int(saved.get("uid", 1)))
	var pop_count = maxi(0, int(saved.get("pops", 0)))
	var target_mode = clampi(int(saved.get("mode", 0)), 0, MODES.size() - 1)
	if bool(saved.get("is_hero", false)):
		var hero_id = str(saved.get("hero_id", ""))
		var hero: Dictionary = hero_catalog.get(hero_id, {})
		if hero.is_empty():
			return {}
		var hero_level = clampi(int(saved.get("hero_level", 1)), 1, 20)
		var hero_xp = maxi(0, int(saved.get("hero_xp", 0)))
		var xp_multiplier = float(saved.get("hero_xp_multiplier", 1.0))
		if xp_multiplier <= 0.0:
			xp_multiplier = 1.0
		var skill = _hero_active_skill(hero_id)
		var skill_max = maxf(0.1, float(saved.get("skill_cooldown_max", skill.get("cooldown", 30.0))))
		var skill_remaining = clampf(float(saved.get("skill_cooldown_remaining", 0.0)), 0.0, skill_max)
		return {
			"uid": tower_uid,
			"type": "hero_" + hero_id,
			"hero_id": hero_id,
			"name": str(hero.get("name", "Hero")),
			"p": point,
			"wait": 0.0,
			"pops": pop_count,
			"mode": target_mode,
			"path_levels": [0, 0, 0],
			"spent": 0,
			"is_paragon": false,
			"is_hero": true,
			"hero_level": hero_level,
			"hero_xp": hero_xp,
			"hero_xp_multiplier": xp_multiplier,
			"skill_cooldown_remaining": skill_remaining,
			"skill_cooldown_max": skill_max,
			"skill_flash_timer": 0.0,
			"skill_flash_radius": 0.0,
			"stats": HeroRules.build_stats(hero, hero_level, mastery_bonuses if game.allows_mastery() else {})
		}
	var keeper_id = str(saved.get("type", ""))
	var keeper: Dictionary = keeper_catalog.get(keeper_id, {})
	if keeper.is_empty():
		return {}
	var is_paragon = bool(saved.get("is_paragon", false))
	var saved_name = str(saved.get("name", ""))
	if saved_name.is_empty():
		saved_name = str(keeper.get("name", "Keeper"))
	var spent = maxi(0, int(saved.get("spent", 0)))
	if is_paragon:
		return {
			"uid": tower_uid,
			"type": keeper_id,
			"name": saved_name,
			"p": point,
			"wait": 0.0,
			"pops": pop_count,
			"mode": target_mode,
			"path_levels": [5, 5, 5],
			"spent": spent,
			"is_paragon": true,
			"is_hero": false,
			"stats": KeeperRules.build_paragon_stats(keeper, keeper_id, saved_name)
		}
	return {
		"uid": tower_uid,
		"type": keeper_id,
		"name": saved_name,
		"p": point,
		"wait": 0.0,
		"pops": pop_count,
		"mode": target_mode,
		"path_levels": levels,
		"spent": spent,
		"is_paragon": false,
		"is_hero": false,
		"stats": KeeperRules.build_stats(keeper, levels, mastery_bonuses)
	}

func _apply_saved_run_state(snapshot: Dictionary) -> bool:
	if snapshot.is_empty():
		return false
	var bonuses_value = snapshot.get("mastery_bonuses", {})
	mastery_bonuses = bonuses_value.duplicate(true) if bonuses_value is Dictionary else {}
	game.coins = maxi(0, int(snapshot.get("coins", 0)))
	game.lives = maxi(1, int(snapshot.get("lives", 1)))
	game.current_wave = maxi(1, int(snapshot.get("round", 0)))
	game.game_speed = 1.0
	game.is_paused = false
	automatic = bool(snapshot.get("automatic", false))
	running = false
	result = ""
	run_rewarded = false
	pending.clear()
	foes.clear()
	shots.clear()
	current_round_data = {}
	towers.clear()
	next_lane_index = 0
	foe_serial = 0
	buff_disrupted_timer = 0.0
	timer = 0.0
	sfx_cooldown = 0.0
	selected = {}
	building = false
	preview = Vector2(-1, -1)
	var restored_towers = []
	var highest_uid = 0
	var saved_towers = snapshot.get("towers", [])
	if saved_towers is Array:
		for tower_value in saved_towers:
			if not tower_value is Dictionary:
				continue
			var restored = _deserialize_saved_tower(tower_value)
			if restored.is_empty():
				continue
			restored_towers.append(restored)
			highest_uid = maxi(highest_uid, int(restored.get("uid", 0)))
	towers = restored_towers
	tower_serial = maxi(highest_uid, int(snapshot.get("tower_serial", 0)))
	game.coins_changed.emit(game.coins)
	game.lives_changed.emit(game.lives)
	_refresh_wave_preview()
	return true

func _resume_saved_run() -> bool:
	var snapshot_value = _saved_run_data()
	var snapshot: Dictionary = snapshot_value.duplicate(true)
	if not _saved_run_is_valid(snapshot):
		_clear_saved_run()
		if mastery_manager != null:
			_persist_profile()
		queue_redraw()
		return false
	var mode_config_value = snapshot.get("mode_config", {})
	if not mode_config_value is Dictionary:
		_clear_saved_run()
		if mastery_manager != null:
			_persist_profile()
		return false
	var saved_mode_config: Dictionary = mode_config_value
	var saved_map_id = str(snapshot.get("map_id", "mill_road"))
	_start_run(saved_mode_config, saved_map_id, false, false)
	if show_map_select:
		_clear_saved_run()
		if mastery_manager != null:
			_persist_profile()
		return false
	if not _apply_saved_run_state(snapshot):
		_clear_saved_run()
		if mastery_manager != null:
			_persist_profile()
		_show_map_select()
		return false
	banner = "Resume: Round %d cleared" % int(game.current_wave)
	if mastery_manager != null:
		_persist_profile()
	queue_redraw()
	return true

func _configure_map(map_id: String) -> void:
	active_map_data = MapRules.get_map(map_catalog, map_id)
	if active_map_data.is_empty() and not map_roster.is_empty():
		map_id = str(map_roster[0])
		active_map_data = MapRules.get_map(map_catalog, map_id)
	selected_map_id = map_id
	map_paths.clear()
	for path_data in active_map_data.get("paths", []):
		var curve = Curve2D.new()
		var source_points: Array = path_data.get("points", []).duplicate()
		if bool(game.mode_rules.get("reverse", false)):
			source_points.reverse()
		for point_data in source_points:
			curve.add_point(Vector2(float(point_data.get("x", 0.0)), float(point_data.get("y", 0.0))))
		if curve.get_point_count() >= 2:
			map_paths.append({
				"curve": curve,
				"length": curve.get_baked_length(),
				"shadow": bool(path_data.get("shadow", false)),
				"shadow_start": float(path_data.get("shadow_start", 0.0)),
				"shadow_end": float(path_data.get("shadow_end", 1.0))
			})
	if map_paths.is_empty():
		var fallback_curve = Curve2D.new()
		fallback_curve.add_point(Vector2(-20, 200))
		fallback_curve.add_point(Vector2(720, 700))
		map_paths.append({"curve": fallback_curve, "shadow": false})
	road = map_paths[0]["curve"]
	next_lane_index = 0

func _curve_for_lane(lane_index: int) -> Curve2D:
	if map_paths.is_empty():
		return road
	return map_paths[clampi(lane_index, 0, map_paths.size() - 1)]["curve"]

func _refresh_wave_preview() -> void:
	var next_round = int(game.current_wave) + 1
	wave_preview = {"state": "empty", "round": next_round, "bosses": [], "escorts": [], "freeplay_type_count": 0}
	if result != "":
		wave_preview["state"] = "complete" if result == "Victory" else "ended"
		return
	if game.mode_rules.is_empty() or wave_data.is_empty():
		return
	if next_round > _round_limit() and not _is_endless():
		wave_preview["state"] = "final"
		return
	var authored_count = wave_data.get("rounds", []).size()
	var is_freeplay = _is_endless() and next_round > authored_count
	var round_definition = WaveRules.build_round(next_round, wave_data, game.mode_rules)
	if round_definition.is_empty():
		return
	var bosses = []
	var escorts = []
	var escort_index = {}
	for group_value in round_definition.get("groups", []):
		if not (group_value is Dictionary):
			continue
		var group: Dictionary = group_value
		var enemy_type = str(group.get("enemy_type", ""))
		var count = maxi(0, int(group.get("count", 0)))
		if enemy_type.is_empty() or count <= 0:
			continue
		var stats: Dictionary = enemy_catalog.get(enemy_type, {})
		var is_boss_group = bool(group.get("is_boss", false)) or bool(stats.get("is_boss", false))
		if is_boss_group:
			var display_name = str(group.get("display_name", stats.get("name", enemy_type.capitalize())))
			var merged = false
			for existing_boss in bosses:
				if str(existing_boss.get("enemy_type", "")) == enemy_type and str(existing_boss.get("name", "")) == display_name:
					existing_boss["count"] = int(existing_boss.get("count", 0)) + count
					merged = true
					break
			if not merged:
				bosses.append({
					"enemy_type": enemy_type,
					"name": display_name,
					"count": count,
					"color": str(stats.get("color", "8a96a8"))
				})
		elif not is_freeplay:
			if escort_index.has(enemy_type):
				var escort_position = int(escort_index[enemy_type])
				escorts[escort_position]["count"] = int(escorts[escort_position].get("count", 0)) + count
			else:
				escort_index[enemy_type] = escorts.size()
				escorts.append({
					"enemy_type": enemy_type,
					"name": str(stats.get("name", enemy_type.capitalize())),
					"count": count,
					"color": str(stats.get("color", "8a96a8"))
				})
	if is_freeplay:
		var freeplay_types = {}
		for group_value in round_definition.get("groups", []):
			if not (group_value is Dictionary):
				continue
			var group: Dictionary = group_value
			var enemy_type = str(group.get("enemy_type", ""))
			var stats: Dictionary = enemy_catalog.get(enemy_type, {})
			if bool(group.get("is_boss", false)) or bool(stats.get("is_boss", false)):
				continue
			if not enemy_type.is_empty():
				freeplay_types[enemy_type] = true
		wave_preview["state"] = "freeplay"
		wave_preview["bosses"] = bosses
		wave_preview["freeplay_type_count"] = freeplay_types.size()
		return
	wave_preview["state"] = "authored"
	wave_preview["bosses"] = bosses
	wave_preview["escorts"] = escorts

func _finish(won: bool) -> void:
	if result != "":
		return
	result = "Victory" if won else "Defeat"
	running = false
	game.is_paused = false
	if is_inside_tree():
		get_tree().paused = false
	if not run_rewarded and game.allows_mastery():
		mastery_manager.earn_embers(maxi(2, int(ceil(float(game.current_wave) * 0.5))) + (20 if won else 0))
		run_rewarded = true
	if won:
		var unlocks: Dictionary = profile.get("unlocks", {}).duplicate(true)
		unlocks["%s:%s" % [run_map_id, str(game.mode_id)]] = true
		profile["unlocks"] = unlocks
		_unlock_achievement("first_victory")
		if str(game.mode_id) == "hard_chimps":
			_unlock_achievement("chimps_clear")
	_clear_saved_run()
	_record_run_result(int(game.current_wave))
	_persist_profile()
	_refresh_wave_preview()
	queue_redraw()

func _round_limit() -> int:
	return maxi(1, int(game.mode_rules.get("round_limit", 100)))

func _is_endless() -> bool:
	return bool(game.mode_rules.get("endless", false))

func _start_run(mode_config: Dictionary, map_id: String, include_tutorial: bool = true, clear_snapshot: bool = true) -> void:
	if mode_config.is_empty():
		mode_config = _selected_mode_config()
	run_mode_config = mode_config.duplicate(true)
	run_map_id = map_id
	selected_map_id = map_id
	active_map_data = MapRules.get_map(map_catalog, selected_map_id)
	if active_map_data.is_empty():
		return
	if bool(run_mode_config.get("daily", false)):
		selected_map_id = str(run_mode_config.get("map_id", selected_map_id))
		run_map_id = selected_map_id
		active_map_data = MapRules.get_map(map_catalog, selected_map_id)
		if active_map_data.is_empty():
			return
	if clear_snapshot:
		_clear_saved_run()
	game.configure_mode(run_mode_config)
	game.selected_map = selected_map_id
	game.selected_hero = selected_hero_id
	mastery_bonuses = mastery_manager.get_bonuses() if game.allows_mastery() else {}
	game.add_coins(int(mastery_bonuses.get("starting_coins", 0)))
	game.game_speed = 1.0
	game.is_paused = false
	get_tree().paused = false
	running = false
	result = ""
	run_rewarded = false
	pending.clear()
	foes.clear()
	shots.clear()
	towers.clear()
	next_lane_index = 0
	foe_serial = 0
	tower_serial = 0
	selected = {}
	building = false
	preview = Vector2(-1, -1)
	buff_disrupted_timer = 0.0
	sfx_cooldown = 0.0
	timer = 0.0
	automatic = bool(run_mode_config.get("auto_start", false))
	_configure_map(selected_map_id)
	banner = str(active_map_data.get("name", "Mill Road"))
	var progression: Dictionary = profile.get("progression", {})
	tutorial_active = include_tutorial and not bool(progression.get("tutorial_seen", false))
	tutorial_step = 0
	show_map_select = false
	ui_screen = "maps"
	if clear_snapshot:
		_persist_profile()
	_refresh_wave_preview()
	queue_redraw()

func _show_map_select() -> void:
	running = false
	result = ""
	game.is_paused = false
	get_tree().paused = false
	tutorial_active = false
	building = false
	preview = Vector2(-1, -1)
	selected = {}
	show_map_select = true
	ui_screen = "maps"
	queue_redraw()

func _start() -> void:
	if running or tutorial_active:
		return
	var next_round = int(game.current_wave) + 1
	if next_round > _round_limit() and not _is_endless():
		_finish(true)
		return
	current_round_data = WaveRules.build_round(next_round, wave_data, game.mode_rules)
	if current_round_data.is_empty():
		return
	game.current_wave = next_round
	pending = WaveRules.expand_groups(current_round_data)
	game.wave_started.emit(game.current_wave)
	timer = 0.0
	running = true
	banner = str(active_map_data.get("name", "Mill Road"))
	for group in current_round_data.get("groups", []):
		if bool(group.get("is_boss", false)):
			banner = "BOSS: %s" % group.get("display_name", "Boss")
			break
	_refresh_wave_preview()

func _process(delta: float) -> void:
	sfx_cooldown = maxf(0.0, sfx_cooldown - delta)
	if show_map_select or tutorial_active:
		return
	if game.is_paused or result != "":
		return
	if not running and automatic:
		timer -= delta
		if timer <= 0:
			_start()
	if running and result == "":
		for _step in range(maxi(1, int(game.game_speed))):
			_tick(minf(delta, 0.05))
			if not running or result != "":
				break
		queue_redraw()

func _tick(dt: float) -> void:
	buff_disrupted_timer = maxf(0.0, buff_disrupted_timer - dt)
	_update_hero_skills(dt)
	timer -= dt
	if timer <= 0 and not pending.is_empty():
		var spawn: Dictionary = pending.pop_front()
		_spawn_foe(spawn)
		timer += float(spawn.get("interval", 0.4))
	_update_foes(dt)
	if result != "":
		return
	for tower in towers:
		_update_tower(tower, dt)
	for index in range(shots.size() - 1, -1, -1):
		if _move_shot(shots[index], dt):
			shots.remove_at(index)
	if pending.is_empty() and foes.is_empty():
		shots.clear()
		running = false
		var payout_multiplier = float(active_map_data.get("round_payout_multiplier", 1.0))
		if bool(game.mode_rules.get("apopalypse", false)):
			payout_multiplier = 0.0
		var bonus = int(round(float(current_round_data.get("coin_payout", 0)) * payout_multiplier))
		var paid_payout = game.add_coins(bonus)
		var interest_rate_total = 0.0
		for tower in towers:
			if tower.type == "miller":
				interest_rate_total += float(tower.stats.interest_rate)
		var interest_total = 0
		if interest_rate_total > 0.0:
			interest_total = game.add_coins(int(floor(float(game.coins) * interest_rate_total)), true)
		game.wave_ended.emit(game.current_wave)
		_award_hero_xp(10 + game.current_wave * 2)
		banner = ("Round clear +%d" % (paid_payout + interest_total)) if paid_payout + interest_total > 0 else "Round clear"
		timer = 0.45 if bool(game.mode_rules.get("apopalypse", false)) else 1.2
		_record_run_result(int(game.current_wave))
		if game.current_wave >= _round_limit() and not _is_endless():
			_finish(true)
		else:
			_save_safe_point()
			_persist_profile()

func _spawn_foe(spawn: Dictionary, start_distance: float = 0.0, route_index: int = -1) -> void:
	var enemy_type = str(spawn.get("enemy_type", "mote"))
	var stats: Dictionary = enemy_catalog.get(enemy_type, {})
	if stats.is_empty():
		return
	_record_enemy_encounter(enemy_type)
	var lane_count = maxi(1, map_paths.size())
	var lane_index = route_index
	if lane_index < 0:
		lane_index = next_lane_index % lane_count
		next_lane_index = (next_lane_index + 1) % lane_count
	lane_index = clampi(lane_index, 0, lane_count - 1)
	var route = _curve_for_lane(lane_index)
	var shadow_lane = false
	if not map_paths.is_empty():
		shadow_lane = bool(map_paths[lane_index].get("shadow", false))
	foe_serial += 1
	var health_multiplier = float(spawn.get("health_multiplier", 1.0))
	var speed_multiplier = float(spawn.get("speed_multiplier", 1.0))
	var max_hp = float(stats.get("hp", 1.0)) * health_multiplier
	var boss_title = str(spawn.get("display_name", stats.get("name", enemy_type.capitalize())))
	foes.append({
		"id": foe_serial,
		"type": enemy_type,
		"name": boss_title,
		"path_index": lane_index,
		"shadow_lane": shadow_lane,
		"health_multiplier": health_multiplier,
		"d": start_distance,
		"p": route.sample_baked(start_distance),
		"previous_p": route.sample_baked(start_distance),
		"speed": float(stats.get("speed", 100.0)) * speed_multiplier,
		"route_length": route.get_baked_length(),
		"hp": max_hp,
		"max_hp": max_hp,
		"armor": float(stats.get("armor", 0.0)),
		"base_armor": float(stats.get("armor", 0.0)),
		"armor_bonus": 0.0,
		"armor_buff_timer": 0.0,
		"stealth": bool(stats.get("stealth", false)),
		"stealth_revealed": not bool(stats.get("stealth", false)),
		"is_boss": bool(stats.get("is_boss", false)) or bool(spawn.get("is_boss", false)),
		"reward": int(ceil(float(stats.get("reward", 1)) * float(spawn.get("reward_multiplier", 1.0)))),
		"slow_resist": float(stats.get("slow_resist", 0.0)),
		"slow_factor": 1.0,
		"slow_timer": 0.0,
		"burn_dps": 0.0,
		"burn_timer": 0.0,
		"poison_dps": 0.0,
		"poison_timer": 0.0,
		"status_source": {},
		"children": stats.get("children", {}),
		"child_health_multiplier": float(stats.get("child_health_multiplier", 1.0)),
		"heal_amount": float(stats.get("heal_amount", 0.0)),
		"heal_radius": float(stats.get("heal_radius", 0.0)),
		"heal_interval": float(stats.get("heal_interval", 0.0)),
		"support_timer": 0.0,
		"armor_aura": float(stats.get("armor_aura", 0.0)),
		"armor_aura_duration": float(stats.get("armor_aura_duration", 0.0)),
		"ability": str(stats.get("ability", "")),
		"ability_timer": float(stats.get("ability_interval", 0.0)),
		"ability_interval": float(stats.get("ability_interval", 0.0)),
		"ability_duration": float(stats.get("ability_duration", 0.0)),
		"ability_flash": 0.0,
		"armor_surge": float(stats.get("armor_surge", 0.0)),
		"shift_distance": float(stats.get("shift_distance", 0.0)),
		"speed_surge_multiplier": float(stats.get("speed_surge_multiplier", 1.0)),
		"speed_surge_timer": 0.0,
		"shift_flash": 0.0
	})

func _update_foes(dt: float) -> void:
	for index in range(foes.size() - 1, -1, -1):
		var foe: Dictionary = foes[index]
		foe.shift_flash = maxf(0.0, float(foe.shift_flash) - dt)
		if foe.armor_buff_timer > 0.0:
			foe.armor_buff_timer = maxf(0.0, float(foe.armor_buff_timer) - dt)
			if foe.armor_buff_timer <= 0.0:
				foe.armor_bonus = 0.0
		foe.armor = float(foe.base_armor) + float(foe.armor_bonus)
		if foe.slow_timer > 0.0:
			foe.slow_timer = maxf(0.0, float(foe.slow_timer) - dt)
			if foe.slow_timer <= 0.0:
				foe.slow_factor = 1.0
		for effect in [["burn_dps", "burn_timer"], ["poison_dps", "poison_timer"]]:
			var dps_key: String = effect[0]
			var timer_key: String = effect[1]
			if foe[timer_key] > 0.0:
				foe[timer_key] = maxf(0.0, float(foe[timer_key]) - dt)
				foe.hp -= float(foe[dps_key]) * dt
				if foe[timer_key] <= 0.0:
					foe[dps_key] = 0.0
		if foe.hp <= 0.0:
			_pop_foe(int(foe.id), foe.status_source)
			continue
		if float(foe.heal_interval) > 0.0:
			foe.support_timer = float(foe.support_timer) - dt
			if foe.support_timer <= 0.0:
				_pulse_mender(foe)
				foe.support_timer = float(foe.heal_interval)
		if bool(foe.is_boss):
			_update_boss_ability(foe, dt)
		var slow_strength = (1.0 - float(foe.slow_factor)) * (1.0 - float(foe.slow_resist))
		var effective_slow = 1.0 - slow_strength
		var speed_multiplier = float(foe.speed_surge_multiplier) if float(foe.speed_surge_timer) > 0.0 else 1.0
		var route = _curve_for_lane(int(foe.path_index))
		foe.d += float(foe.speed) * speed_multiplier * effective_slow * dt
		foe.p = route.sample_baked(foe.d)
		if foe.d >= float(foe.route_length):
			foes.remove_at(index)
			game.lose_life()
			if result != "":
				return
			continue
		_refresh_stealth_reveal(foe)

func _pulse_mender(mender: Dictionary) -> void:
	for ally in foes:
		if int(ally.id) == int(mender.id):
			continue
		if mender.p.distance_to(ally.p) > float(mender.heal_radius):
			continue
		ally.hp = minf(float(ally.max_hp), float(ally.hp) + float(mender.heal_amount))
		if float(mender.armor_aura) > 0.0:
			ally.armor_bonus = maxf(float(ally.armor_bonus), float(mender.armor_aura))
			ally.armor_buff_timer = maxf(float(ally.armor_buff_timer), float(mender.armor_aura_duration))
			ally.armor = float(ally.base_armor) + float(ally.armor_bonus)

func _update_boss_ability(foe: Dictionary, dt: float) -> void:
	foe.ability_flash = maxf(0.0, float(foe.ability_flash) - dt)
	foe.speed_surge_timer = maxf(0.0, float(foe.speed_surge_timer) - dt)
	if float(foe.ability_interval) <= 0.0:
		return
	foe.ability_timer = float(foe.ability_timer) - dt
	if float(foe.ability_timer) > 0.0:
		return
	foe.ability_timer = float(foe.ability_interval)
	foe.ability_flash = 1.0
	match str(foe.ability):
		"stone_guard":
			foe.armor_bonus = maxf(float(foe.armor_bonus), float(foe.armor_surge))
			foe.armor_buff_timer = maxf(float(foe.armor_buff_timer), float(foe.ability_duration))
			foe.armor = float(foe.base_armor) + float(foe.armor_bonus)
		"lane_shift":
			var route = _curve_for_lane(int(foe.path_index))
			foe.previous_p = foe.p
			foe.d = minf(route.get_baked_length(), float(foe.d) + float(foe.shift_distance))
			foe.p = route.sample_baked(foe.d)
			foe.shift_flash = 0.7
		"tempest_surge":
			foe.speed_surge_timer = float(foe.ability_duration)
		"strip_keeper_buffs":
			buff_disrupted_timer = maxf(buff_disrupted_timer, float(foe.ability_duration))

func _update_tower(tower: Dictionary, dt: float) -> void:
	tower.wait = float(tower.wait) - dt
	if tower.wait > 0.0:
		return
	var stats: Dictionary = tower.stats
	if tower.type == "miller":
		var payout = int(float(stats.income) * float(stats.income_mult))
		if payout > 0:
			game.add_coins(payout, true)
		tower.wait = maxf(0.5, float(stats.cooldown))
		return
	var target = _find_target(tower)
	if target.is_empty():
		return
	_fire(tower, target)
	tower.wait = float(stats.cooldown) / _attack_speed_multiplier(tower)

func _find_target(tower: Dictionary) -> Dictionary:
	var best = -INF
	var target = {}
	var stats: Dictionary = tower.stats
	for foe in foes:
		var distance: float = tower.p.distance_to(foe.p)
		if distance > float(stats.range):
			continue
		if _is_in_shadow_segment(foe) or not _has_line_of_sight(tower.p, foe.p):
			continue
		if bool(foe.stealth) and not _is_stealth_revealed(foe):
			continue
		var score: float = [foe.d, -foe.d, -distance, foe.hp][int(tower.mode)]
		if score > best:
			best = score
			target = foe
	return target

func _is_in_shadow_segment(foe: Dictionary) -> bool:
	if not bool(foe.shadow_lane) or map_paths.is_empty():
		return false
	var lane_index = clampi(int(foe.path_index), 0, map_paths.size() - 1)
	var path_info: Dictionary = map_paths[lane_index]
	var route: Curve2D = path_info.get("curve", road)
	var route_length = float(path_info.get("length", 0.0))
	if route_length <= 0.0:
		route_length = route.get_baked_length()
	var progress = float(foe.d) / maxf(1.0, route_length)
	return progress >= float(path_info.get("shadow_start", 0.0)) and progress <= float(path_info.get("shadow_end", 1.0))

func _has_line_of_sight(start: Vector2, finish: Vector2) -> bool:
	for blocker in active_map_data.get("blockers", []):
		var center = Vector2(float(blocker.get("x", 0.0)), float(blocker.get("y", 0.0)))
		var nearest = Geometry2D.get_closest_point_to_segment(center, start, finish)
		if nearest.distance_to(center) < float(blocker.get("radius", 0.0)):
			return false
	return true

func _refresh_stealth_reveal(foe: Dictionary) -> void:
	if not bool(foe.stealth):
		foe["stealth_revealed"] = true
		return
	if buff_disrupted_timer > 0.0:
		foe["stealth_revealed"] = false
		return
	for tower in towers:
		var stats: Dictionary = tower.stats
		if bool(stats.global_illumination):
			foe["stealth_revealed"] = true
			return
		if bool(stats.reveals_stealth) and tower.p.distance_to(foe.p) <= float(stats.aura_range):
			foe["stealth_revealed"] = true
			return
	foe["stealth_revealed"] = false

func _is_stealth_revealed(foe: Dictionary) -> bool:
	return bool(foe.get("stealth_revealed", not bool(foe.get("stealth", false))))

func _attack_speed_multiplier(tower: Dictionary) -> float:
	if buff_disrupted_timer > 0.0:
		return 1.0
	var multiplier = 1.0
	for support in towers:
		var stats: Dictionary = support.stats
		if float(stats.keeper_buff_atk) <= 1.0:
			continue
		if support.p.distance_to(tower.p) <= float(stats.aura_range):
			multiplier = maxf(multiplier, float(stats.keeper_buff_atk))
	return minf(multiplier, 3.0)

func _damage_multiplier(tower: Dictionary) -> float:
	if buff_disrupted_timer > 0.0:
		return 1.0
	var multiplier = 1.0
	for support in towers:
		var stats: Dictionary = support.stats
		if float(stats.get("keeper_buff_damage", 1.0)) <= 1.0:
			continue
		if support.p.distance_to(tower.p) <= float(stats.get("aura_range", 0.0)):
			multiplier = maxf(multiplier, float(stats.keeper_buff_damage))
	return multiplier

func _fire(tower: Dictionary, target: Dictionary) -> void:
	var stats: Dictionary = tower.stats
	shots.append({
		"p": tower.p,
		"dir": tower.p.direction_to(target.p),
		"aim_id": target.id,
		"source": tower,
		"hit_ids": [],
		"remaining": maxi(1, int(stats.pierce)),
		"left": maxf(float(stats.range) * 1.8, 420.0),
		"damage": float(stats.damage) * _damage_multiplier(tower),
		"stats": stats.duplicate(),
		"color": Color(HERO_COLORS.get(str(tower.get("hero_id", "")), KEEPER_COLORS.get(tower.type, "ffcf68")))
	})
	if not battery_saver:
		_play_sfx(640.0 if bool(tower.get("is_hero", false)) else 520.0)

func _move_shot(shot: Dictionary, dt: float) -> bool:
	var start: Vector2 = shot.p
	var aim = _find_foe(int(shot.aim_id))
	if not aim.is_empty():
		shot.dir = start.direction_to(aim.p)
	shot.p += shot.dir * 560.0 * dt
	shot.left = float(shot.left) - 560.0 * dt
	var collisions = []
	var min_shot_x = minf(start.x, shot.p.x) - 22.0
	var max_shot_x = maxf(start.x, shot.p.x) + 22.0
	var min_shot_y = minf(start.y, shot.p.y) - 22.0
	var max_shot_y = maxf(start.y, shot.p.y) + 22.0
	for foe in foes:
		if shot.hit_ids.has(foe.id) or _is_in_shadow_segment(foe):
			continue
		if bool(foe.stealth) and not _is_stealth_revealed(foe):
			continue
		if foe.p.x < min_shot_x or foe.p.x > max_shot_x or foe.p.y < min_shot_y or foe.p.y > max_shot_y:
			continue
		var nearest = Geometry2D.get_closest_point_to_segment(foe.p, start, shot.p)
		if nearest.distance_to(foe.p) <= 18.0:
			collisions.append(foe.id)
	for foe_id in collisions:
		if int(shot.remaining) <= 0:
			break
		if shot.hit_ids.has(foe_id):
			continue
		var hit_foe = _find_foe(int(foe_id))
		if hit_foe.is_empty():
			continue
		var hit_position: Vector2 = hit_foe.p
		shot.hit_ids.append(foe_id)
		shot.aim_id = -1
		_apply_tower_hit(shot, int(foe_id), false)
		shot.remaining = int(shot.remaining) - 1
		var stats: Dictionary = shot.stats
		if float(stats.splash) > 0.0:
			var splash_ids = []
			for nearby in foes:
				if nearby.p.distance_to(hit_position) <= float(stats.splash):
					splash_ids.append(nearby.id)
			for splash_id in splash_ids:
				if splash_id != foe_id:
					shot.hit_ids.append(splash_id)
					_apply_tower_hit(shot, int(splash_id), true)
	if int(shot.remaining) <= 0:
		return true
	return float(shot.left) <= 0.0

func _apply_tower_hit(shot: Dictionary, foe_id: int, is_splash: bool) -> void:
	var stats: Dictionary = shot.stats
	var foe = _find_foe(foe_id)
	if foe.is_empty() or _is_in_shadow_segment(foe):
		return
	if bool(foe.stealth) and not _is_stealth_revealed(foe):
		return
	var raw_damage = float(shot.damage)
	if float(foe.armor) > 0.0:
		raw_damage += float(stats.bonus_vs_armored)
		raw_damage = maxf(1.0, raw_damage - maxf(0.0, float(foe.armor) - float(stats.armor_shred)))
	if is_splash:
		raw_damage *= float(stats.splash_mult)
	_damage_foe(foe_id, raw_damage, shot.source)
	foe = _find_foe(foe_id)
	if foe.is_empty():
		return
	var duration = maxf(float(stats.slow_duration), float(stats.stun_duration))
	if duration > 0.0:
		var slow_strength = (1.0 - float(stats.slow_factor)) * (1.0 - float(foe.slow_resist))
		var incoming_factor = 0.0 if float(stats.stun_duration) > 0.0 else 1.0 - slow_strength
		if float(foe.slow_timer) <= 0.0 or incoming_factor < float(foe.slow_factor):
			foe.slow_factor = incoming_factor
		foe.slow_timer = maxf(float(foe.slow_timer), duration)
	if float(stats.burn_dps) > 0.0:
		foe.burn_dps = maxf(float(foe.burn_dps), float(stats.burn_dps))
		foe.burn_timer = maxf(float(foe.burn_timer), float(stats.get("burn_duration", 3.0)))
		foe.status_source = shot.source
	if float(stats.poison_dps) > 0.0:
		foe.poison_dps = maxf(float(foe.poison_dps), float(stats.poison_dps))
		foe.poison_timer = maxf(float(foe.poison_timer), 4.0)
		foe.status_source = shot.source
	if float(stats.pull_back) > 0.0:
		foe.d = maxf(0.0, float(foe.d) - float(stats.pull_back))
		var route = _curve_for_lane(int(foe.path_index))
		foe.p = route.sample_baked(float(foe.d))

func _damage_foe(foe_id: int, damage: float, source: Dictionary) -> void:
	for index in range(foes.size() - 1, -1, -1):
		if int(foes[index].id) != foe_id:
			continue
		foes[index].hp = float(foes[index].hp) - maxf(1.0, damage)
		if float(foes[index].hp) <= 0.0:
			_pop_foe(foe_id, source)
		return

func _pop_foe(foe_id: int, source: Dictionary) -> void:
	for index in range(foes.size() - 1, -1, -1):
		if int(foes[index].id) != foe_id:
			continue
		var foe: Dictionary = foes[index]
		var children: Dictionary = foe.get("children", {})
		var child_count = int(children.get("count", 0))
		var child_type = str(children.get("type", "mote"))
		var child_health_multiplier = float(foe.get("child_health_multiplier", 1.0)) * float(foe.get("health_multiplier", 1.0))
		var start_distance = float(foe.d)
		var path_index = int(foe.path_index)
		_register_pop(source, int(foe.reward))
		foes.remove_at(index)
		for _child_index in range(child_count):
			_spawn_foe({
				"enemy_type": child_type,
				"health_multiplier": child_health_multiplier
			}, start_distance, path_index)
		return

func _register_pop(source: Dictionary, reward: int) -> void:
	if not source.is_empty():
		source.pops = int(source.pops) + 1
	game.add_coins(reward)
	_award_hero_xp(1)

func _find_foe(foe_id: int) -> Dictionary:
	for foe in foes:
		if int(foe.id) == foe_id:
			return foe
	return {}

func _modified_cost(base_cost: int) -> int:
	return int(ceil(float(base_cost) * float(game.mode_rules.get("cost_multiplier", 1.0))))

func _keeper_cost(keeper_id: String) -> int:
	var keeper: Dictionary = keeper_catalog.get(keeper_id, {})
	return _modified_cost(int(keeper.get("cost", 0)))

func _target_mode_index(mode_name: String) -> int:
	match mode_name:
		"last", "rear":
			return 1
		"close", "closest":
			return 2
		"strong", "toughest":
			return 3
	return 0

func _make_tower(keeper_id: String, point: Vector2) -> Dictionary:
	var keeper: Dictionary = keeper_catalog[keeper_id]
	tower_serial += 1
	var levels = [0, 0, 0]
	return {
		"uid": tower_serial,
		"type": keeper_id,
		"name": keeper.name,
		"p": point,
		"wait": 0.0,
		"pops": 0,
		"mode": _target_mode_index(str(keeper.get("target_mode", "first"))),
		"path_levels": levels,
		"spent": _keeper_cost(keeper_id),
		"is_paragon": false,
		"is_hero": false,
		"stats": KeeperRules.build_stats(keeper, levels, mastery_bonuses)
	}

func _make_hero(hero_id: String, point: Vector2) -> Dictionary:
	var hero: Dictionary = hero_catalog.get(hero_id, {})
	if hero.is_empty():
		return {}
	var progression: Dictionary = profile.get("progression", {})
	var saved_levels: Dictionary = progression.get("hero_levels", {})
	var level = clampi(int(saved_levels.get(hero_id, 1)), 1, 20)
	tower_serial += 1
	var hero_stats = HeroRules.build_stats(hero, level, mastery_bonuses if game.allows_mastery() else {})
	var xp_multiplier = float(mastery_bonuses.get("hero_xp_multiplier", 1.0)) if game.allows_mastery() else 1.0
	var active_skill: Dictionary = _hero_active_skill(hero_id)
	return {
		"uid": tower_serial,
		"type": "hero_" + hero_id,
		"hero_id": hero_id,
		"name": str(hero.get("name", "Hero")),
		"p": point,
		"wait": 0.0,
		"pops": 0,
		"mode": 0,
		"path_levels": [0, 0, 0],
		"spent": 0,
		"is_paragon": false,
		"is_hero": true,
		"hero_level": level,
		"hero_xp": 0,
		"hero_xp_multiplier": xp_multiplier,
		"skill_cooldown_remaining": 0.0,
		"skill_cooldown_max": maxf(0.1, float(active_skill.get("cooldown", 30.0))),
		"skill_flash_timer": 0.0,
		"skill_flash_radius": 0.0,
		"stats": hero_stats
	}

func _award_hero_xp(amount: int) -> void:
	for tower in towers:
		if not bool(tower.get("is_hero", false)):
			continue
		var hero: Dictionary = hero_catalog.get(tower.hero_id, {})
		var xp_amount = maxi(0, int(round(float(amount) * float(tower.hero_xp_multiplier))))
		tower.hero_xp = int(tower.hero_xp) + xp_amount
		var leveled_up = false
		while int(tower.hero_level) < 20 and int(tower.hero_xp) >= HeroRules.xp_to_next_level(int(tower.hero_level)):
			tower.hero_xp = int(tower.hero_xp) - HeroRules.xp_to_next_level(int(tower.hero_level))
			tower.hero_level = int(tower.hero_level) + 1
			tower.stats = HeroRules.build_stats(hero, int(tower.hero_level), mastery_bonuses if game.allows_mastery() else {})
			banner = "%s reached level %d" % [tower.name, int(tower.hero_level)]
			leveled_up = true
		if leveled_up:
			queue_redraw()
		return

func _hero_skill_button_rect() -> Rect2:
	return Rect2(360, 1050, 342, 132)

func _hero_active_skill(hero_id: String) -> Dictionary:
	var hero: Dictionary = hero_catalog.get(hero_id, {})
	var skill_value = hero.get("active_skill", {})
	return skill_value.duplicate(true) if skill_value is Dictionary else {}

func _find_placed_hero(hero: Dictionary) -> Dictionary:
	if hero.is_empty():
		return {}
	var hero_id = str(hero.get("hero_id", ""))
	var has_uid = hero.has("uid")
	for tower in towers:
		if not bool(tower.get("is_hero", false)) or str(tower.get("hero_id", "")) != hero_id:
			continue
		if not has_uid or int(tower.get("uid", -2)) == int(hero.get("uid", -1)):
			return tower
	return {}

func _update_hero_skills(dt: float) -> void:
	for tower in towers:
		if not bool(tower.get("is_hero", false)):
			continue
		tower["skill_cooldown_remaining"] = maxf(0.0, float(tower.get("skill_cooldown_remaining", 0.0)) - dt)
		tower["skill_flash_timer"] = maxf(0.0, float(tower.get("skill_flash_timer", 0.0)) - dt)

func _activate_hero_skill(hero: Dictionary) -> bool:
	if hero.is_empty() or result != "":
		return false
	var placed = _find_placed_hero(hero)
	if placed.is_empty():
		if not selected.is_empty() and bool(selected.get("is_hero", false)) and int(selected.get("uid", -2)) == int(hero.get("uid", -1)):
			selected = {}
		banner = "%s is not on the field" % str(hero.get("name", "Hero"))
		queue_redraw()
		return false
	var skill = _hero_active_skill(str(placed.hero_id))
	if skill.is_empty():
		banner = "%s has no active skill" % str(placed.name)
		queue_redraw()
		return false
	var skill_name = str(skill.get("name", "Active Skill"))
	if game.is_paused:
		banner = "Resume the run to use %s" % skill_name
		queue_redraw()
		return false
	if not running:
		banner = "Start a wave to use %s" % skill_name
		queue_redraw()
		return false
	if float(placed.get("skill_cooldown_remaining", 0.0)) > 0.0:
		banner = "%s is cooling down (%.1fs)" % [skill_name, float(placed.skill_cooldown_remaining)]
		queue_redraw()
		return false
	var used = false
	match str(skill.get("effect", "")):
		"flare_volley":
			used = _skill_flare_volley(placed, skill)
		"forge_quake":
			used = _skill_forge_quake(placed, skill)
		"glacial_hush":
			used = _skill_glacial_hush(placed, skill)
	if not used:
		banner = "No enemies in range for %s" % skill_name
		queue_redraw()
		return false
	var cooldown = maxf(0.1, float(skill.get("cooldown", 30.0)))
	placed["skill_cooldown_remaining"] = cooldown
	placed["skill_cooldown_max"] = cooldown
	placed["skill_flash_timer"] = 0.55
	placed["skill_flash_radius"] = float(skill.get("flash_radius", 0.0))
	banner = "%s used %s!" % [str(placed.name), skill_name]
	if achievement_manager != null:
		var skill_reward = achievement_manager.record_hero_skill_used(str(placed.hero_id))
		if skill_reward > 0:
			if mastery_manager != null:
				mastery_manager.earn_embers(skill_reward)
			screen_notice = "Achievement unlocked: Hero Mastery  •  +%d Embers" % skill_reward
		if game != null and not profile.is_empty():
			_persist_profile()
	if not battery_saver and sound_enabled:
		_play_sfx(float(skill.get("sfx_frequency", 700.0)))
	queue_redraw()
	return true

func _skill_damage_foe(hero: Dictionary, foe: Dictionary, damage_multiplier: float) -> void:
	if foe.is_empty():
		return
	var stats: Dictionary = hero.stats
	var raw_damage = float(stats.damage) * damage_multiplier * _damage_multiplier(hero)
	if float(foe.armor) > 0.0:
		raw_damage += float(stats.get("bonus_vs_armored", 0.0))
		raw_damage = maxf(1.0, raw_damage - maxf(0.0, float(foe.armor) - float(stats.get("armor_shred", 0.0))))
	_damage_foe(int(foe.id), raw_damage, hero)

func _skill_flare_volley(hero: Dictionary, skill: Dictionary) -> bool:
	var reach = float(hero.stats.range) * float(skill.get("range_mult", 1.25))
	var targets = []
	for foe in foes:
		if hero.p.distance_to(foe.p) > reach:
			continue
		if _is_in_shadow_segment(foe) or not _has_line_of_sight(hero.p, foe.p):
			continue
		if bool(foe.stealth) and not _is_stealth_revealed(foe):
			continue
		targets.append({"id": int(foe.id), "d": float(foe.d)})
	if targets.is_empty():
		return false
	targets.sort_custom(func(a, b): return float(a.d) > float(b.d))
	var target_count = mini(maxi(1, int(skill.get("targets", 5))), targets.size())
	var hit_count = 0
	for index in range(target_count):
		var target = _find_foe(int(targets[index].id))
		if target.is_empty():
			continue
		_skill_damage_foe(hero, target, float(skill.get("damage_mult", 4.0)))
		hit_count += 1
	return hit_count > 0

func _skill_forge_quake(hero: Dictionary, skill: Dictionary) -> bool:
	var reach = float(hero.stats.range) * float(skill.get("range_mult", 1.15))
	var targets = []
	for foe in foes:
		if hero.p.distance_to(foe.p) <= reach:
			targets.append({"id": int(foe.id), "resist": float(foe.slow_resist)})
	if targets.is_empty():
		return false
	var affected = 0
	for target_data in targets:
		var foe = _find_foe(int(target_data.id))
		if foe.is_empty():
			continue
		affected += 1
		_skill_damage_foe(hero, foe, float(skill.get("damage_mult", 3.0)))
		foe = _find_foe(int(target_data.id))
		if foe.is_empty():
			continue
		var stun_duration = maxf(0.0, float(skill.get("stun_duration", 2.5)) * (1.0 - clampf(float(target_data.resist), 0.0, 0.85)))
		if stun_duration > 0.0:
			if float(foe.slow_timer) <= 0.0 or 0.0 < float(foe.slow_factor):
				foe.slow_factor = 0.0
			foe.slow_timer = maxf(float(foe.slow_timer), stun_duration)
	return affected > 0

func _skill_glacial_hush(hero: Dictionary, skill: Dictionary) -> bool:
	if foes.is_empty():
		return false
	var targets = []
	for foe in foes:
		targets.append({"id": int(foe.id), "resist": float(foe.slow_resist)})
	var affected = 0
	for target_data in targets:
		var foe = _find_foe(int(target_data.id))
		if foe.is_empty():
			continue
		affected += 1
		_skill_damage_foe(hero, foe, float(skill.get("damage_mult", 1.2)))
		foe = _find_foe(int(target_data.id))
		if foe.is_empty():
			continue
		var freeze_duration = maxf(0.0, float(skill.get("freeze_duration", 2.2)) * (1.0 - clampf(float(target_data.resist), 0.0, 0.85)))
		if freeze_duration > 0.0:
			if float(foe.slow_timer) <= 0.0 or 0.0 < float(foe.slow_factor):
				foe.slow_factor = 0.0
			foe.slow_timer = maxf(float(foe.slow_timer), freeze_duration)
	return affected > 0

func _choose_keeper(keeper_id: String) -> void:
	if not keeper_catalog.has(keeper_id):
		return
	var keeper: Dictionary = keeper_catalog[keeper_id]
	if not ModeRules.keeper_allowed(game.mode_rules, keeper):
		banner = "%s is unavailable in this mode" % keeper.name
		return
	if game.coins < _keeper_cost(keeper_id):
		banner = "Need %d coins for %s" % [_keeper_cost(keeper_id), keeper.name]
		return
	build_type = keeper_id
	building = true
	selected = {}
	preview = Vector2(360, 520)
	banner = "Place %s" % keeper.name
	queue_redraw()

func _choose_hero() -> void:
	for tower in towers:
		if bool(tower.get("is_hero", false)):
			selected = tower
			banner = "%s is already in the field" % tower.name
			queue_redraw()
			return
	build_type = "hero_" + selected_hero_id
	building = true
	selected = {}
	preview = Vector2(360, 520)
	banner = "Place %s for free" % hero_catalog.get(selected_hero_id, {}).get("name", "Hero")
	queue_redraw()

func _try_upgrade_selected(path_index: int) -> void:
	if selected.is_empty() or bool(selected.is_paragon):
		return
	var levels: Array = selected.path_levels
	if not KeeperRules.can_upgrade(levels, path_index):
		banner = "Crosspath locked"
		queue_redraw()
		return
	var keeper: Dictionary = keeper_catalog[selected.type]
	var upgrade: Dictionary = KeeperRules.next_upgrade(keeper, levels, path_index)
	if upgrade.is_empty():
		return
	var cost = _modified_cost(int(upgrade.get("cost", 0)))
	if not game.spend_coins(cost):
		banner = "Need %d coins for %s" % [cost, upgrade.get("name", "upgrade")]
		queue_redraw()
		return
	levels[path_index] = int(levels[path_index]) + 1
	selected.path_levels = levels
	selected.spent = int(selected.spent) + cost
	selected.stats = KeeperRules.build_stats(keeper, levels, mastery_bonuses)
	selected.name = upgrade.get("name", keeper.name)
	if upgrade.has("health_buff") and not game.is_chimps():
		game.lives += int(upgrade.health_buff)
		game.lives_changed.emit(game.lives)
	banner = "%s: %s" % [keeper.name, upgrade.get("name", "Upgrade")]
	queue_redraw()

func _paragon_info(keeper_id: String) -> Dictionary:
	var keeper: Dictionary = keeper_catalog.get(keeper_id, {})
	var requirements: Dictionary = keeper.get("paragon", {})
	var members_by_path = {}
	for tower in towers:
		if tower.type != keeper_id or bool(tower.is_paragon):
			continue
		for path_index in range(3):
			if int(tower.path_levels[path_index]) >= 5 and not members_by_path.has(path_index):
				members_by_path[path_index] = tower
	var investment = 0
	var pops = 0
	for member in members_by_path.values():
		investment += int(member.spent)
		pops += int(member.pops)
	var count = members_by_path.size()
	var needed_investment = int(requirements.get("required_investment", 30000))
	var needed_pops = int(requirements.get("required_pops", 500))
	var requirements_met = count == 3 and investment >= needed_investment and pops >= needed_pops
	var selected_is_member = false
	for member in members_by_path.values():
		if not selected.is_empty() and int(member.uid) == int(selected.uid):
			selected_is_member = true
	return {
		"members_by_path": members_by_path,
		"count": count,
		"investment": investment,
		"pops": pops,
		"needed_investment": needed_investment,
		"needed_pops": needed_pops,
		"eligible": requirements_met and selected_is_member,
		"name": requirements.get("name", keeper.get("name", "Paragon"))
	}

func _merge_paragon() -> void:
	if selected.is_empty() or bool(selected.is_paragon):
		return
	var keeper_id: String = selected.type
	var info = _paragon_info(keeper_id)
	if not bool(info.eligible):
		banner = "Paragon requirements not met"
		queue_redraw()
		return
	var member_ids = {}
	for member in info.members_by_path.values():
		member_ids[int(member.uid)] = true
	var position: Vector2 = selected.p
	var total_spent = int(info.investment)
	var total_pops = int(info.pops)
	for index in range(towers.size() - 1, -1, -1):
		if member_ids.has(int(towers[index].uid)):
			towers.remove_at(index)
	var keeper: Dictionary = keeper_catalog[keeper_id]
	var paragon_name: String = str(info.name)
	tower_serial += 1
	var paragon = {
		"uid": tower_serial,
		"type": keeper_id,
		"name": paragon_name,
		"p": position,
		"wait": 0.0,
		"pops": total_pops,
		"mode": 0,
		"path_levels": [5, 5, 5],
		"spent": total_spent,
		"is_paragon": true,
		"stats": KeeperRules.build_paragon_stats(keeper, keeper_id, paragon_name)
	}
	towers.append(paragon)
	selected = paragon
	banner = "%s forged" % paragon_name
	_unlock_achievement("paragon_forged")
	if game != null and not profile.is_empty():
		_persist_profile()
	queue_redraw()

func _sell_selected() -> void:
	if selected.is_empty() or bool(selected.get("is_hero", false)):
		return
	if not game.allows_selling():
		banner = "Selling is disabled in CHIMPS"
		queue_redraw()
		return
	var refund = Economy.get_sell_value(int(selected.spent), game.is_chimps())
	refund = game.refund_coins(refund)
	for index in range(towers.size() - 1, -1, -1):
		if int(towers[index].uid) == int(selected.uid):
			towers.remove_at(index)
			break
	banner = "Sold for %d coins" % refund
	selected = {}
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if not show_map_select and result == "" and not tutorial_active:
			game.is_paused = not game.is_paused
		queue_redraw()
	if tutorial_active and ((event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed)):
		tutorial_step += 1
		if tutorial_step >= 3:
			tutorial_active = false
			var tutorial_progress: Dictionary = profile.get("progression", {}).duplicate(true)
			tutorial_progress["tutorial_seen"] = true
			profile["progression"] = tutorial_progress
			_persist_profile()
		queue_redraw()
		return
	if event is InputEventMouseMotion:
		if building:
			preview = event.position
			queue_redraw()
		return
	if not event is InputEventMouseButton or not event.pressed:
		return
	var point: Vector2 = event.position
	if show_map_select:
		_handle_map_select_input(point)
		return
	if result != "":
		_handle_result_input(point)
		return
	var toolbar_buttons = [
		Rect2(16, 928, 108, 62), Rect2(132, 928, 108, 62), Rect2(248, 928, 108, 62),
		Rect2(364, 928, 108, 62), Rect2(480, 928, 108, 62), Rect2(596, 928, 108, 62)
	]
	for toolbar_index in range(toolbar_buttons.size()):
		if not _touch_rect(toolbar_buttons[toolbar_index]).has_point(point):
			continue
		match toolbar_index:
			0:
				_start()
			1:
				game.is_paused = not game.is_paused
			2:
				game.game_speed = 2.0 if game.game_speed == 1.0 else 1.0
			3:
				automatic = not automatic
			4:
				if battery_saver:
					banner = "Battery Saver locks 30 FPS"
				else:
					fps_cap = 60 if fps_cap == 30 else 30
					Engine.max_fps = fps_cap
					_persist_profile()
			5:
				building = false
				preview = Vector2(-1, -1)
				selected = {}
		queue_redraw()
		return
	if point.y >= 1010:
		_handle_panel_input(point)
		return
	if building:
		if _legal(point):
			if build_type.begins_with("hero_"):
				var hero_id = build_type.trim_prefix("hero_")
				var new_hero = _make_hero(hero_id, point)
				if not new_hero.is_empty():
					towers.append(new_hero)
					selected = new_hero
					building = false
					preview = Vector2(-1, -1)
					banner = "%s joined the field" % new_hero.name
			else:
				var keeper: Dictionary = keeper_catalog[build_type]
				if game.spend_coins(_keeper_cost(build_type)):
					var new_tower = _make_tower(build_type, point)
					towers.append(new_tower)
					selected = new_tower
					building = false
					preview = Vector2(-1, -1)
					banner = "%s placed" % keeper.name
				else:
					banner = "Not enough coins"
		else:
			banner = "Choose a clear spot off the road"
		queue_redraw()
		return
	var nearest_tower = {}
	var nearest_tower_distance = 44.0
	for tower in towers:
		var distance = tower.p.distance_to(point)
		if distance <= nearest_tower_distance:
			nearest_tower = tower
			nearest_tower_distance = distance
	if not nearest_tower.is_empty():
		if not selected.is_empty() and int(selected.uid) == int(nearest_tower.uid):
			nearest_tower.mode = (int(nearest_tower.mode) + 1) % MODES.size()
		else:
			selected = nearest_tower
		building = false
		queue_redraw()
		return
	selected = {}
	queue_redraw()

func _handle_result_input(point: Vector2) -> void:
	if _touch_rect(Rect2(82, 522, 260, 68)).has_point(point):
		_start_run(run_mode_config, run_map_id, false)
	elif _touch_rect(Rect2(378, 522, 260, 68)).has_point(point):
		_show_map_select()

func _map_card_rect(index: int) -> Rect2:
	var column = index % 2
	var row = int(index / 2)
	return Rect2(16.0 + column * 350.0, 145.0 + row * 275.0, 338.0, 252.0)

func _handle_map_select_input(point: Vector2) -> void:
	if ui_screen == "knowledge":
		_handle_knowledge_input(point)
		return
	if ui_screen == "settings":
		_handle_settings_input(point)
		return
	if ui_screen == "guide":
		_handle_guide_input(point)
		return
	if ui_screen == "records":
		_handle_records_input(point)
		return
	if ui_screen == "achievements":
		_handle_achievements_input(point)
		return
	if _touch_rect(Rect2(18, 966, 394, 70)).has_point(point):
		selected_mode_index = (selected_mode_index + 1) % mode_list.size()
		var mode_for_controls = _selected_mode_config()
		if bool(mode_for_controls.get("daily", false)):
			selected_map_id = str(mode_for_controls.get("map_id", "mill_road"))
		queue_redraw()
		return
	if _touch_rect(Rect2(428, 966, 274, 70)).has_point(point):
		var hero_ids = HeroRules.get_ids(hero_catalog)
		if not hero_ids.is_empty():
			var current_index = hero_ids.find(selected_hero_id)
			selected_hero_id = str(hero_ids[(current_index + 1) % hero_ids.size()])
		_persist_profile()
		queue_redraw()
		return
	var saved_run = _saved_run_data()
	var has_saved_run = _saved_run_is_valid(saved_run)
	if has_saved_run and _touch_rect(Rect2(370, 1054, 326, 72)).has_point(point):
		_resume_saved_run()
		return
	var new_run_rect = Rect2(24, 1054, 326, 72) if has_saved_run else Rect2(24, 1054, 672, 72)
	if _touch_rect(new_run_rect).has_point(point):
		var mode_for_start = _selected_mode_config()
		var map_for_start = selected_map_id
		if bool(mode_for_start.get("daily", false)):
			map_for_start = str(mode_for_start.get("map_id", "mill_road"))
		_start_run(mode_for_start, map_for_start, true)
		return
	if _touch_rect(Rect2(14, 1150, 132, 72)).has_point(point):
		_open_guide()
		return
	if _touch_rect(Rect2(154, 1150, 132, 72)).has_point(point):
		_open_records()
		return
	if _touch_rect(Rect2(294, 1150, 132, 72)).has_point(point):
		_open_achievements()
		return
	if _touch_rect(Rect2(434, 1150, 132, 72)).has_point(point):
		ui_screen = "knowledge"
		screen_notice = ""
		queue_redraw()
		return
	if _touch_rect(Rect2(574, 1150, 132, 72)).has_point(point):
		ui_screen = "settings"
		screen_notice = ""
		queue_redraw()
		return
	for index in range(map_roster.size()):
		if _map_card_rect(index).has_point(point):
			var mode_for_card = _selected_mode_config()
			if not bool(mode_for_card.get("daily", false)):
				selected_map_id = str(map_roster[index])
				game.selected_map = selected_map_id
				_persist_profile()
			queue_redraw()
			return

func _open_achievements() -> void:
	ui_screen = "achievements"
	screen_notice = ""
	if achievement_manager != null:
		var ids = achievement_manager.get_ids()
		if not ids.is_empty() and not ids.has(achievement_selected_id):
			achievement_selected_id = str(ids[0])
	queue_redraw()

func _handle_achievements_input(point: Vector2) -> void:
	if _touch_rect(Rect2(24, 1172, 672, 72)).has_point(point):
		ui_screen = "maps"
		screen_notice = ""
		queue_redraw()
		return
	if achievement_manager == null:
		return
	var groups = achievement_manager.get_groups()
	for group_index in range(groups.size()):
		var group: Dictionary = groups[group_index]
		var entries = group.get("achievements", [])
		for achievement_index in range(entries.size()):
			if _touch_rect(_achievement_card_rect(group_index, achievement_index)).has_point(point):
				achievement_selected_id = str(entries[achievement_index].get("id", ""))
				queue_redraw()
				return

func _open_guide() -> void:
	ui_screen = "guide"
	screen_notice = ""
	if not _enemy_is_discovered(guide_selected_id):
		if discovered_enemies.is_empty():
			guide_selected_id = str(GUIDE_ENEMY_ORDER[0])
		else:
			guide_selected_id = str(discovered_enemies[0])
	queue_redraw()

func _guide_card_rect(is_boss: bool, index: int) -> Rect2:
	var column = index % 2
	var row = int(index / 2)
	var base_y = 440.0 if is_boss else 142.0
	return Rect2(18.0 + float(column) * 352.0, base_y + float(row) * 88.0, 332.0, 72.0)

func _handle_guide_input(point: Vector2) -> void:
	if _touch_rect(Rect2(24, 1180, 672, 72)).has_point(point):
		ui_screen = "maps"
		screen_notice = ""
		queue_redraw()
		return
	for index in range(GUIDE_ENEMY_ORDER.size()):
		if _touch_rect(_guide_card_rect(false, index)).has_point(point):
			guide_selected_id = str(GUIDE_ENEMY_ORDER[index])
			queue_redraw()
			return
	for index in range(GUIDE_BOSS_ORDER.size()):
		if _touch_rect(_guide_card_rect(true, index)).has_point(point):
			guide_selected_id = str(GUIDE_BOSS_ORDER[index])
			queue_redraw()
			return

func _guide_order_count(order: Array) -> int:
	var total = 0
	for enemy_id in order:
		if _enemy_is_discovered(str(enemy_id)):
			total += 1
	return total

func _get_map_record(map_id: String) -> Dictionary:
	var progression_value = profile.get("progression", {})
	if not progression_value is Dictionary:
		return {"best_rounds": {}, "medals": {}}
	var records_value = progression_value.get("map_records", {})
	if not records_value is Dictionary:
		return {"best_rounds": {}, "medals": {}}
	var entry_value = records_value.get(map_id, {})
	if not entry_value is Dictionary:
		return {"best_rounds": {}, "medals": {}}
	var best_value = entry_value.get("best_rounds", {})
	var medals_value = entry_value.get("medals", {})
	return {
		"best_rounds": best_value.duplicate(true) if best_value is Dictionary else {},
		"medals": medals_value.duplicate(true) if medals_value is Dictionary else {}
	}

func _open_records() -> void:
	ui_screen = "records"
	screen_notice = ""
	records_filter = "all"
	queue_redraw()

func _achievement_progress_data(achievement_id: String) -> Dictionary:
	var current = 0
	var total = 1
	match achievement_id:
		"first_victory":
			var unlocks_value = profile.get("unlocks", {})
			if unlocks_value is Dictionary:
				for unlock_value in unlocks_value.values():
					if bool(unlock_value):
						current = 1
						break
		"all_map_medals":
			var progression_value = profile.get("progression", {})
			var progression: Dictionary = progression_value if progression_value is Dictionary else {}
			var records_value = progression.get("map_records", {})
			if records_value is Dictionary:
				for record_value in records_value.values():
					if not record_value is Dictionary:
						continue
					var medals_value = record_value.get("medals", {})
					if not medals_value is Dictionary:
						continue
					var map_medals = 0
					for medal_id in RECORD_MEDAL_ORDER:
						if bool(medals_value.get(medal_id, false)):
							map_medals += 1
					current = maxi(current, map_medals)
					if map_medals == RECORD_MEDAL_ORDER.size():
						break
			total = RECORD_MEDAL_ORDER.size()
		"paragon_forged":
			current = 1 if achievement_manager.is_unlocked(achievement_id) else 0
		"chimps_clear":
			var chimps_unlocks_value = profile.get("unlocks", {})
			if chimps_unlocks_value is Dictionary:
				for unlock_key in chimps_unlocks_value:
					if bool(chimps_unlocks_value[unlock_key]) and str(unlock_key).ends_with(":hard_chimps"):
						current = 1
						break
		"field_guide_complete":
			var expected_ids: Array = achievement_manager.catalog.get("field_guide_enemy_ids", [])
			total = expected_ids.size()
			for enemy_id in expected_ids:
				if discovered_enemies.has(str(enemy_id)):
					current += 1
		"all_hero_skills":
			var hero_ids: Array = achievement_manager.catalog.get("hero_skill_ids", [])
			total = hero_ids.size()
			current = achievement_manager.used_hero_skills.size()
	if achievement_manager.is_unlocked(achievement_id):
		current = total
	return {"current": mini(current, total), "total": total, "complete": current >= total, "label": "%d / %d" % [mini(current, total), total]}

func _achievement_group_top(group_index: int) -> float:
	return 118.0 + float(group_index) * 194.0

func _achievement_card_rect(group_index: int, achievement_index: int) -> Rect2:
	var column = achievement_index % 2
	var row = int(achievement_index / 2)
	return Rect2(18.0 + float(column) * 352.0, _achievement_group_top(group_index) + 28.0 + float(row) * 82.0, 332.0, 76.0)

func _achievement_group_color(group_index: int) -> Color:
	var colors = [Color("e9a66f"), Color("8dc8ee"), Color("c3a7ff")]
	return colors[clampi(group_index, 0, colors.size() - 1)]

func _draw_achievement_badge(center: Vector2, radius: float, unlocked: bool, accent: Color) -> void:
	var badge_color = GOLD if unlocked else Color("687587")
	draw_circle(center, radius, Color("1d293c"))
	draw_circle(center, radius - 3.0, accent.darkened(0.48) if unlocked else Color("354255"))
	draw_arc(center, radius - 2.0, 0.0, TAU, 32, badge_color, 2.0)
	if unlocked:
		var star_points = PackedVector2Array()
		for vertex in range(10):
			var star_angle = float(vertex) * TAU / 10.0 - PI / 2.0
			var star_radius = radius * (0.58 if vertex % 2 == 0 else 0.28)
			star_points.append(center + Vector2(cos(star_angle), sin(star_angle)) * star_radius)
		draw_colored_polygon(star_points, badge_color)
	else:
		var body = Rect2(center + Vector2(-radius * 0.34, -radius * 0.02), Vector2(radius * 0.68, radius * 0.5))
		draw_rect(body, badge_color)
		draw_arc(center + Vector2(0, -radius * 0.05), radius * 0.22, PI, TAU, 16, badge_color, 2.5)

func _draw_achievements_screen() -> void:
	draw_rect(Rect2(0, 0, 720, 1280), INK)
	draw_rect(Rect2(0, 0, 720, 100), PANEL)
	_draw_text(Vector2(24, 43), "ACHIEVEMENTS", 27, GOLD)
	var achievement_ids = achievement_manager.get_ids() if achievement_manager != null else []
	var unlocked_count = 0
	if achievement_manager != null:
		for achievement_id in achievement_ids:
			if achievement_manager.is_unlocked(str(achievement_id)):
				unlocked_count += 1
	_draw_text(Vector2(24, 78), "%d / %d unlocked  •  %d Embers" % [unlocked_count, achievement_ids.size(), mastery_manager.embers], 14, MINT)
	if achievement_manager == null:
		_draw_button(Rect2(24, 1172, 672, 72), "BACK TO MAP SELECT", 17)
		return
	var groups = achievement_manager.get_groups()
	for group_index in range(groups.size()):
		var group: Dictionary = groups[group_index]
		var group_top = _achievement_group_top(group_index)
		var entries: Array = group.get("achievements", [])
		var group_unlocked = 0
		for entry_value in entries:
			if entry_value is Dictionary and achievement_manager.is_unlocked(str(entry_value.get("id", ""))):
				group_unlocked += 1
		_draw_text(Vector2(18, group_top + 18), str(group.get("name", "ACHIEVEMENTS")), 14, _achievement_group_color(group_index))
		_draw_text(Vector2(638, group_top + 18), "%d/%d" % [group_unlocked, entries.size()], 11, MINT)
		for achievement_index in range(entries.size()):
			var achievement: Dictionary = entries[achievement_index]
			var achievement_id = str(achievement.get("id", ""))
			var card_unlocked = achievement_manager.is_unlocked(achievement_id)
			var card = _achievement_card_rect(group_index, achievement_index)
			var card_accent = _achievement_group_color(group_index)
			draw_rect(card, Color("30415a") if achievement_selected_id == achievement_id else Color("26344b"))
			draw_rect(card, GOLD if achievement_selected_id == achievement_id else (card_accent if card_unlocked else Color("526177")), false, 2.0 if achievement_selected_id == achievement_id else 1.4)
			_draw_achievement_badge(card.position + Vector2(39, 38), 24.0, card_unlocked, card_accent)
			_draw_text(card.position + Vector2(76, 23), str(achievement.get("name", "Achievement")), 13, PAPER if card_unlocked else Color("b0bac7"))
			_draw_wrapped_text(card.position + Vector2(76, 43), str(achievement.get("description", "")), 9, Color("c4ced9"), 242.0, 2)
			var card_progress = _achievement_progress_data(achievement_id)
			var status_text = "UNLOCKED" if card_unlocked else "%s  •  %d EMBERS" % [str(card_progress.get("label", "0 / 1")), int(achievement.get("reward", 0))]
			_draw_text(card.position + Vector2(76, 70), status_text, 9, MINT if card_unlocked else Color("9ba7b5"))
	var selected = achievement_manager.get_definition(achievement_selected_id)
	if selected.is_empty():
		selected = achievement_manager.get_definition(str(achievement_ids[0])) if not achievement_ids.is_empty() else {}
	if not selected.is_empty():
		var selected_id = str(selected.get("id", ""))
		var category_index = 0
		for group_index in range(groups.size()):
			var selected_group_entries: Array = groups[group_index].get("achievements", [])
			for entry_value in selected_group_entries:
				if str(entry_value.get("id", "")) == selected_id:
					category_index = group_index
					break
		var detail_unlocked = achievement_manager.is_unlocked(selected_id)
		var detail_accent = _achievement_group_color(category_index)
		var detail = Rect2(18, 712, 684, 438)
		draw_rect(detail, Color("26344b"))
		draw_rect(detail, detail_accent, false, 2.0)
		draw_rect(Rect2(detail.position, Vector2(detail.size.x, 7)), detail_accent)
		_draw_text(Vector2(38, 744), "SELECTED BADGE", 11, GOLD)
		_draw_achievement_badge(Vector2(82, 790), 31.0, detail_unlocked, detail_accent)
		_draw_text(Vector2(132, 775), str(selected.get("name", "Achievement")), 21, PAPER)
		_draw_text(Vector2(132, 801), "%s  •  %s" % [str(groups[category_index].get("name", "")), "UNLOCKED" if detail_unlocked else "LOCKED"], 12, MINT if detail_unlocked else Color("9ba7b5"))
		_draw_wrapped_text(Vector2(42, 846), str(selected.get("description", "")), 14, PAPER, 630.0, 2)
		var detail_progress = _achievement_progress_data(selected_id)
		_draw_text(Vector2(42, 920), "PROGRESS  •  %s" % str(detail_progress.get("label", "0 / 1")), 14, GOLD)
		var progress_rect = Rect2(42, 936, 636, 12)
		draw_rect(progress_rect, Color("182437"))
		var progress_ratio = float(detail_progress.get("current", 0)) / maxf(1.0, float(detail_progress.get("total", 1)))
		if progress_ratio > 0.0:
			draw_rect(Rect2(progress_rect.position, Vector2(progress_rect.size.x * clampf(progress_ratio, 0.0, 1.0), progress_rect.size.y)), MINT if detail_unlocked else detail_accent)
		_draw_text(Vector2(42, 989), "REQUIREMENT", 11, GOLD)
		_draw_wrapped_text(Vector2(42, 1014), str(selected.get("requirement", "Complete the achievement objective.")), 13, PAPER, 630.0, 2)
		var reward_text = "REWARD CLAIMED  •  +%d EMBERS" % int(selected.get("reward", 0)) if detail_unlocked else "REWARD  •  +%d EMBERS" % int(selected.get("reward", 0))
		_draw_button(Rect2(42, 1090, 636, 44), reward_text, 14)
	_draw_button(Rect2(24, 1172, 672, 72), "BACK TO MAP SELECT", 17)

func _records_filter_rect(index: int) -> Rect2:
	return Rect2(30, 434 + index * 88, 200, 72)

func _handle_records_input(point: Vector2) -> void:
	if _touch_rect(Rect2(24, 1168, 672, 72)).has_point(point):
		ui_screen = "maps"
		screen_notice = ""
		queue_redraw()
		return
	for filter_index in range(RECORD_FILTER_ORDER.size()):
		if _touch_rect(_records_filter_rect(filter_index)).has_point(point):
			records_filter = str(RECORD_FILTER_ORDER[filter_index])
			queue_redraw()
			return

func _record_mode_ids_for_filter(filter_id: String) -> Array:
	if filter_id == "standard":
		return RECORD_STANDARD_MODES.duplicate()
	if filter_id == "special":
		return RECORD_SPECIAL_MODES.duplicate()
	if filter_id == "daily":
		return ["daily_seed"]
	if filter_id == "endless":
		return ["endless"]
	var all_ids = []
	for mode in mode_list:
		all_ids.append(str(mode.get("id", "")))
	return all_ids

func _record_mode_label(mode_id: String) -> String:
	for mode in mode_list:
		if str(mode.get("id", "")) == mode_id:
			return str(mode.get("label", mode_id))
	return mode_id.capitalize()

func _handle_knowledge_input(point: Vector2) -> void:
	if _touch_rect(Rect2(24, 1148, 672, 72)).has_point(point):
		ui_screen = "maps"
		screen_notice = ""
		queue_redraw()
		return
	var tree_ids = ["kinetic", "thermal", "economic", "hero"]
	for tree_index in range(tree_ids.size()):
		var column = tree_index % 2
		var row = int(tree_index / 2)
		var card = Rect2(18 + column * 350, 150 + row * 380, 334, 330)
		if not card.has_point(point):
			continue
		var perks: Array = mastery_manager.catalog.get(tree_ids[tree_index], {}).get("perks", [])
		for perk_index in range(perks.size()):
			var perk_rect = Rect2(card.position.x + 10, card.position.y + 62 + perk_index * 92, 314, 82)
			if _touch_rect(perk_rect).has_point(point):
				var perk: Dictionary = perks[perk_index]
				if mastery_manager.unlock_perk(str(perk.id), int(perk.cost), false):
					mastery_bonuses = mastery_manager.get_bonuses()
					screen_notice = "%s unlocked." % str(perk.get("name", "Knowledge"))
					_persist_profile()
				else:
					screen_notice = "Not enough Embers."
					banner = "Need more Embers or mastery is disabled"
				queue_redraw()
				return

func _handle_settings_input(point: Vector2) -> void:
	if _touch_rect(Rect2(24, 1148, 672, 72)).has_point(point):
		ui_screen = "maps"
	elif _touch_rect(Rect2(60, 180, 600, 82)).has_point(point):
		if not battery_saver:
			fps_cap = 60 if fps_cap == 30 else 30
			Engine.max_fps = fps_cap
			screen_notice = "Frame cap set to %d FPS." % fps_cap
		else:
			screen_notice = "Battery Saver locks the frame cap to 30 FPS."
	elif _touch_rect(Rect2(60, 292, 600, 82)).has_point(point):
		battery_saver = not battery_saver
		if battery_saver:
			fps_cap = 30
		screen_notice = "Battery Saver on: 30 FPS and reduced effects." if battery_saver else "Battery Saver off."
		Engine.max_fps = fps_cap
	elif _touch_rect(Rect2(60, 404, 600, 82)).has_point(point):
		auto_rotate = not auto_rotate
		screen_notice = "Screen auto-rotation enabled." if auto_rotate else "Screen auto-rotation disabled."
		_apply_orientation()
	elif _touch_rect(Rect2(60, 516, 600, 82)).has_point(point):
		sound_enabled = not sound_enabled
		screen_notice = "Synthesized audio enabled." if sound_enabled else "Audio muted."
		if sound_enabled:
			_play_music()
		else:
			music_player.stop()
			sfx_player.stop()
	_persist_profile()
	queue_redraw()

func _handle_panel_input(point: Vector2) -> void:
	if not selected.is_empty():
		if bool(selected.get("is_hero", false)):
			if _touch_rect(_hero_skill_button_rect()).has_point(point):
				_activate_hero_skill(selected)
				return
			if _touch_rect(Rect2(18, 1210, 160, 52)).has_point(point):
				selected = {}
				queue_redraw()
			return
		if not bool(selected.is_paragon):
			for path_index in range(3):
				var path_rect = Rect2(12 + path_index * 236, 1052, 224, 138)
				if _touch_rect(path_rect).has_point(point):
					_try_upgrade_selected(path_index)
					return
		if _touch_rect(Rect2(12, 1200, 170, 60)).has_point(point):
			_sell_selected()
		elif _touch_rect(Rect2(190, 1200, 188, 60)).has_point(point) and bool(_paragon_info(selected.type).eligible):
			_merge_paragon()
		return
	if _touch_rect(Rect2(500, 1010, 204, 88)).has_point(point):
		_choose_hero()
		return
	for keeper_index in range(KEEPER_ORDER.size()):
		var column = keeper_index % 4
		var row = int(keeper_index / 4)
		var keeper_rect = Rect2(10 + column * 175, 1104 + row * 90, 170, 82)
		if _touch_rect(keeper_rect).has_point(point):
			_choose_keeper(KEEPER_ORDER[keeper_index])
			return

func _legal(point: Vector2) -> bool:
	if point.x < 12.0 or point.x > 708.0 or point.y < 120.0 or point.y > 895.0:
		return false
	var inside_buildable_ground = false
	for region in active_map_data.get("buildable_regions", []):
		var rect = Rect2(float(region.get("x", 0.0)), float(region.get("y", 0.0)), float(region.get("width", 0.0)), float(region.get("height", 0.0)))
		if rect.has_point(point):
			inside_buildable_ground = true
			break
	if not inside_buildable_ground:
		return false
	for path_data in map_paths:
		var route: Curve2D = path_data.get("curve", road)
		if route.get_closest_point(point).distance_to(point) < 48.0:
			return false
	for blocker in active_map_data.get("blockers", []):
		var blocker_center = Vector2(float(blocker.get("x", 0.0)), float(blocker.get("y", 0.0)))
		if blocker_center.distance_to(point) < float(blocker.get("radius", 0.0)) + 28.0:
			return false
	for tower in towers:
		if tower.p.distance_to(point) < 54.0:
			return false
	return true

func _draw_map_select() -> void:
	if ui_screen == "knowledge":
		_draw_knowledge_screen()
		return
	if ui_screen == "settings":
		_draw_settings_screen()
		return
	if ui_screen == "guide":
		_draw_guide_screen()
		return
	if ui_screen == "records":
		_draw_records_screen()
		return
	if ui_screen == "achievements":
		_draw_achievements_screen()
		return
	draw_rect(Rect2(0, 0, 720, 1280), INK)
	draw_rect(Rect2(0, 0, 720, 126), PANEL)
	_draw_text(Vector2(24, 45), "CHOOSE YOUR ROUTE", 28, GOLD)
	_draw_text(Vector2(24, 86), "Six original maps, ordered by route difficulty", 16, PAPER)
	for index in range(map_roster.size()):
		var map_id = str(map_roster[index])
		var map_info = MapRules.get_map(map_catalog, map_id)
		var rect = _map_card_rect(index)
		var difficulty = str(map_info.get("difficulty", "Beginner"))
		var difficulty_color = Color("89efbf")
		match difficulty:
			"Intermediate": difficulty_color = Color("8dc8ee")
			"Advanced": difficulty_color = Color("e9a66f")
			"Expert": difficulty_color = Color("ee7e83")
		var is_selected = map_id == selected_map_id
		draw_rect(rect, Color("30415a") if is_selected else Color("26344b"))
		draw_rect(rect, GOLD if is_selected else difficulty_color, false, 3.0 if is_selected else 2.0)
		_draw_text(rect.position + Vector2(12, 27), str(map_info.get("name", map_id)), 19, PAPER)
		_draw_text(rect.position + Vector2(12, 49), "%s  •  %s" % [difficulty.to_upper(), str(map_info.get("archetype", "Route"))], 12, difficulty_color)
		var preview_rect = Rect2(rect.position + Vector2(12, 62), Vector2(rect.size.x - 24, 112))
		_draw_map_thumbnail(map_info, preview_rect)
		_draw_text(rect.position + Vector2(12, 194), str(map_info.get("description", "")), 11, PAPER)
		_draw_text(rect.position + Vector2(12, 229), "ROUND PAYOUT  x%.2f" % float(map_info.get("round_payout_multiplier", 1.0)), 13, MINT)
	var selected_map = MapRules.get_map(map_catalog, selected_map_id)
	var mode = _selected_mode_config()
	var mode_rounds = int(mode.get("round_limit", 100))
	var mode_lives = int(mode.get("lives", 150))
	var mode_summary = "%d coins  •  %d %s  •  %d rounds" % [int(mode.get("coins", 650)), mode_lives, "life" if mode_lives == 1 else "lives", mode_rounds]
	if float(mode.get("cost_multiplier", 1.0)) > 1.0:
		mode_summary += "  •  +%d%% costs" % int(round((float(mode.cost_multiplier) - 1.0) * 100.0))
	elif float(mode.get("cash_multiplier", 1.0)) < 1.0:
		mode_summary += "  •  half cash"
	elif bool(mode.get("no_selling", false)):
		mode_summary += "  •  no selling"
	elif bool(mode.get("no_income", false)):
		mode_summary += "  •  no income"
	mode_summary += "  •  tap to cycle"
	_draw_button(Rect2(18, 966, 394, 70), str(mode.get("label", "Medium · Standard")), 15)
	_draw_text(Vector2(30, 1023), mode_summary, 10, MINT)
	var hero = hero_catalog.get(selected_hero_id, {})
	var hero_level = int(profile.get("progression", {}).get("hero_levels", {}).get(selected_hero_id, 1))
	_draw_button(Rect2(428, 966, 274, 70), "HERO  •  %s" % str(hero.get("name", "Wren")).to_upper(), 15)
	_draw_text(Vector2(442, 1023), "Level %d  •  tap to change" % hero_level, 12, MINT)
	var saved_run = _saved_run_data()
	var has_saved_run = _saved_run_is_valid(saved_run)
	if has_saved_run:
		var saved_map = MapRules.get_map(map_catalog, str(saved_run.get("map_id", "")))
		_draw_button(Rect2(24, 1054, 326, 72), "NEW RUN  •  %s" % str(selected_map.get("name", "MILL ROAD")).to_upper(), 13)
		_draw_button(Rect2(370, 1054, 326, 72), "RESUME  •  %s  •  R%d" % [str(saved_map.get("name", "RUN")).to_upper(), int(saved_run.get("round", 0)) + 1], 13)
	else:
		_draw_button(Rect2(24, 1054, 672, 72), "START  •  %s" % str(selected_map.get("name", "MILL ROAD")).to_upper(), 19)
	_draw_button(Rect2(14, 1150, 132, 72), "GUIDE  %d/10" % discovered_enemies.size(), 12)
	_draw_button(Rect2(154, 1150, 132, 72), "RECORDS", 12)
	_draw_button(Rect2(294, 1150, 132, 72), "BADGES", 13)
	_draw_button(Rect2(434, 1150, 132, 72), "KNOWLEDGE", 11)
	_draw_button(Rect2(574, 1150, 132, 72), "SETTINGS", 12)

func _draw_guide_card(card: Rect2, enemy_id: String, is_boss: bool) -> void:
	var stats: Dictionary = enemy_catalog.get(enemy_id, {})
	var unlocked = _enemy_is_discovered(enemy_id)
	var base_color = Color(str(stats.get("color", "8a96a8")))
	var card_color = base_color if unlocked else Color("747e8b")
	var selected = guide_selected_id == enemy_id
	draw_rect(card, Color("30415a") if selected else Color("26344b"))
	draw_rect(card, GOLD if selected else (card_color if unlocked else Color("566170")), false, 3.0 if selected else 1.5)
	draw_rect(Rect2(card.position, Vector2(8, card.size.y)), card_color)
	_draw_enemy_silhouette(enemy_id, card.position + Vector2(43, 36), 20.0, card_color, not unlocked)
	if unlocked:
		_draw_text(card.position + Vector2(76, 24), str(stats.get("name", enemy_id.capitalize())), 15, PAPER)
		_draw_text(card.position + Vector2(76, 45), "HP %d  •  SPD %d  •  ARM %d" % [int(round(float(stats.get("hp", 0)))), int(round(float(stats.get("speed", 0)))), int(stats.get("armor", 0))], 11, MINT)
		_draw_text(card.position + Vector2(76, 63), "%s  •  STEALTH %s" % ["BOSS" if is_boss else "ENEMY", "YES" if bool(stats.get("stealth", false)) else "NO"], 10, GOLD if is_boss else PAPER)
	else:
		_draw_text(card.position + Vector2(76, 29), "???", 18, Color("a5afbb"))
		_draw_text(card.position + Vector2(76, 52), "Not yet encountered", 11, Color("8793a1"))

func _draw_guide_screen() -> void:
	draw_rect(Rect2(0, 0, 720, 1280), INK)
	draw_rect(Rect2(0, 0, 720, 100), PANEL)
	var enemy_count = _guide_order_count(GUIDE_ENEMY_ORDER)
	var boss_count = _guide_order_count(GUIDE_BOSS_ORDER)
	_draw_text(Vector2(24, 42), "ENEMY FIELD GUIDE", 26, GOLD)
	_draw_text(Vector2(24, 76), "Discovered %d of 10  •  tap a card to inspect" % (enemy_count + boss_count), 14, MINT)
	_draw_text(Vector2(18, 128), "ENEMIES", 16, GOLD)
	_draw_text(Vector2(120, 128), "%d / %d discovered" % [enemy_count, GUIDE_ENEMY_ORDER.size()], 12, MINT)
	for index in range(GUIDE_ENEMY_ORDER.size()):
		var enemy_id = str(GUIDE_ENEMY_ORDER[index])
		_draw_guide_card(_guide_card_rect(false, index), enemy_id, false)
	_draw_text(Vector2(18, 426), "BOSSES", 16, GOLD)
	_draw_text(Vector2(112, 426), "%d / %d discovered" % [boss_count, GUIDE_BOSS_ORDER.size()], 12, MINT)
	for index in range(GUIDE_BOSS_ORDER.size()):
		var boss_id = str(GUIDE_BOSS_ORDER[index])
		_draw_guide_card(_guide_card_rect(true, index), boss_id, true)
	var selected_id = guide_selected_id
	if not enemy_catalog.has(selected_id):
		selected_id = str(GUIDE_ENEMY_ORDER[0])
	var stats: Dictionary = enemy_catalog.get(selected_id, {})
	var unlocked = _enemy_is_discovered(selected_id)
	var is_boss_selected = GUIDE_BOSS_ORDER.has(selected_id)
	var accent = Color(str(stats.get("color", "8a96a8"))) if unlocked else Color("748090")
	draw_rect(Rect2(18, 616, 684, 542), Color("26344b"))
	draw_rect(Rect2(18, 616, 684, 542), accent, false, 2.0)
	draw_rect(Rect2(18, 616, 684, 8), accent)
	_draw_enemy_silhouette(selected_id, Vector2(94, 690), 38.0, accent, not unlocked)
	var display_name = str(stats.get("name", selected_id.capitalize())) if unlocked else "Undiscovered"
	_draw_text(Vector2(164, 674), display_name, 24, PAPER if unlocked else Color("a5afbb"))
	if unlocked:
		_draw_text(Vector2(164, 704), "%s  •  Base stats before scaling" % ("BOSS" if is_boss_selected else "STANDARD ENEMY"), 13, GOLD if is_boss_selected else MINT)
	else:
		_draw_text(Vector2(164, 704), "Encounter this enemy to unlock its entry.", 13, Color("9ba7b5"))
	var stat_labels = ["HEALTH", "SPEED", "ARMOR", "STEALTH"]
	var stat_values = [
		str(int(round(float(stats.get("hp", 0))))) if unlocked else "?",
		str(int(round(float(stats.get("speed", 0))))) if unlocked else "?",
		str(int(stats.get("armor", 0))) if unlocked else "?",
		("YES" if bool(stats.get("stealth", false)) else "NO") if unlocked else "?"
	]
	for stat_index in range(stat_labels.size()):
		var box = Rect2(45.0 + float(stat_index) * 160.0, 742.0, 150.0, 76.0)
		draw_rect(box, Color("1c293d"))
		draw_rect(box, Color("40546d"), false, 1.0)
		_draw_text(box.position + Vector2(10, 22), str(stat_labels[stat_index]), 10, MINT if unlocked else Color("8793a1"))
		_draw_text(box.position + Vector2(10, 56), str(stat_values[stat_index]), 22, PAPER if unlocked else Color("a5afbb"))
	draw_rect(Rect2(38, 830, 644, 82), Color("1e2c40"))
	_draw_text(Vector2(52, 851), "BEHAVIOR", 11, GOLD)
	if unlocked:
		_draw_wrapped_text(Vector2(52, 876), str(stats.get("behavior", "No behavior notes recorded.")), 14, PAPER, 616.0, 2)
	else:
		_draw_text(Vector2(52, 876), "Not yet recorded.", 14, Color("9ba7b5"))
	draw_rect(Rect2(38, 922, 644, 202), Color("1e2c40"))
	_draw_text(Vector2(52, 944), "ABILITY", 11, GOLD)
	var ability_name = str(stats.get("ability_name", "None")) if unlocked else "???"
	_draw_text(Vector2(52, 972), ability_name, 18, MINT if unlocked else Color("a5afbb"))
	if unlocked:
		_draw_wrapped_text(Vector2(52, 1000), str(stats.get("ability_description", "No special ability.")), 14, PAPER, 616.0, 3)
	else:
		_draw_wrapped_text(Vector2(52, 1000), "Encounter this enemy in a run to record its behavior and abilities.", 14, Color("9ba7b5"), 616.0, 3)
	_draw_text(Vector2(40, 1144), "Base health, speed, and armor are shown before round and mode scaling.", 10, Color("8fa2b5"))
	_draw_button(Rect2(24, 1180, 672, 72), "BACK TO MAP SELECT", 17)

func _draw_enemy_silhouette(enemy_type: String, center: Vector2, radius: float, color: Color, silhouette: bool = false) -> void:
	var inner_color = color.darkened(0.42) if silhouette else INK
	match enemy_type:
		"skitter":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -radius), center + Vector2(radius, 0),
				center + Vector2(0, radius), center + Vector2(-radius, 0)
			]), color)
			draw_circle(center, radius * 0.24, inner_color)
		"husk":
			var husk_points = PackedVector2Array()
			for vertex in range(6):
				var husk_angle = float(vertex) * TAU / 6.0 + PI / 6.0
				husk_points.append(center + Vector2(cos(husk_angle), sin(husk_angle)) * radius)
			draw_colored_polygon(husk_points, color)
			draw_circle(center, radius * 0.42, inner_color)
		"shade":
			draw_circle(center, radius * 0.82, color)
			draw_arc(center, radius + 3.0, -0.7, TAU - 1.2, 28, color.lightened(0.25), 2.5)
			draw_circle(center + Vector2(-radius * 0.22, 0), radius * 0.18, inner_color)
		"splitter":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -radius), center + Vector2(radius * 0.95, -radius * 0.2),
				center + Vector2(radius * 0.55, radius * 0.9), center + Vector2(-radius * 0.55, radius * 0.9),
				center + Vector2(-radius * 0.95, -radius * 0.2)
			]), color)
			draw_line(center, center + Vector2(-radius * 0.42, radius * 0.62), inner_color, 2.0)
			draw_line(center, center + Vector2(radius * 0.42, radius * 0.62), inner_color, 2.0)
		"mender":
			draw_circle(center, radius * 0.88, color)
			draw_line(center + Vector2(-radius * 0.48, 0), center + Vector2(radius * 0.48, 0), inner_color if silhouette else PAPER, 4.0)
			draw_line(center + Vector2(0, -radius * 0.48), center + Vector2(0, radius * 0.48), inner_color if silhouette else PAPER, 4.0)
		"stone_colossus":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-radius * 0.62, -radius), center + Vector2(radius * 0.62, -radius),
				center + Vector2(radius, -radius * 0.48), center + Vector2(radius, radius * 0.62),
				center + Vector2(radius * 0.58, radius), center + Vector2(-radius * 0.58, radius),
				center + Vector2(-radius, radius * 0.62), center + Vector2(-radius, -radius * 0.48)
			]), color)
			draw_rect(Rect2(center - Vector2(radius * 0.48, radius * 0.2), Vector2(radius * 0.96, radius * 0.58)), inner_color)
			draw_arc(center, radius - 5.0, 0.0, TAU, 28, color.lightened(0.25), 2.0)
		"shadow_shifter":
			draw_circle(center + Vector2(-radius * 0.22, 0), radius * 0.68, color)
			draw_circle(center + Vector2(radius * 0.28, radius * 0.1), radius * 0.58, Color(color.r, color.g, color.b, 0.72))
			draw_arc(center, radius + 3.0, -0.4, PI + 0.9, 28, color.lightened(0.25), 2.5)
			draw_circle(center + Vector2(radius * 0.1, -radius * 0.08), radius * 0.16, inner_color)
		"gale_warden":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-radius * 0.35, -radius * 0.3), center + Vector2(-radius * 1.12, 0),
				center + Vector2(-radius * 0.35, radius * 0.38)
			]), color)
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(radius * 0.35, -radius * 0.3), center + Vector2(radius * 1.12, 0),
				center + Vector2(radius * 0.35, radius * 0.38)
			]), color)
			draw_circle(center, radius * 0.55, color)
			draw_circle(center, radius * 0.22, inner_color)
			draw_arc(center, radius * 0.78, -2.1, 0.25, 18, color.lightened(0.28), 2.5)
			draw_arc(center, radius * 0.78, 1.05, 3.35, 18, color.lightened(0.28), 2.5)
		"void_reaver":
			var star_points = PackedVector2Array()
			for vertex in range(16):
				var star_angle = float(vertex) * TAU / 16.0 - PI / 2.0
				var star_radius = radius if vertex % 2 == 0 else radius * 0.58
				star_points.append(center + Vector2(cos(star_angle), sin(star_angle)) * star_radius)
			draw_colored_polygon(star_points, color)
			draw_circle(center, radius * 0.36, inner_color)
			draw_arc(center, radius * 0.48, 0.0, TAU, 24, color.lightened(0.22), 2.0)
		_:
			draw_circle(center, radius, color)
			draw_circle(center, radius * 0.4, inner_color)

func _draw_wrapped_text(pos: Vector2, text: String, size: int, color: Color, max_width: float, max_lines: int = 3) -> void:
	if text.is_empty():
		return
	var font = ThemeDB.fallback_font
	var words = text.split(" ", false)
	var line = ""
	var line_index = 0
	var baseline_y = pos.y
	for word_value in words:
		var word = str(word_value)
		var candidate = word if line.is_empty() else line + " " + word
		if not line.is_empty() and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_width:
			draw_string(font, Vector2(pos.x, baseline_y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
			line_index += 1
			if line_index >= max_lines:
				return
			baseline_y += float(size) + 7.0
			line = word
		else:
			line = candidate
	if not line.is_empty() and line_index < max_lines:
		draw_string(font, Vector2(pos.x, baseline_y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _record_highest_round(best_rounds: Dictionary) -> int:
	var highest = 0
	for mode_key in best_rounds:
		highest = maxi(highest, int(best_rounds[mode_key]))
	return highest

func _record_medal_name(medal_id: String) -> String:
	match medal_id:
		"bronze":
			return "Bronze"
		"silver":
			return "Silver"
		"gold":
			return "Gold"
	return medal_id.capitalize()

func _record_medal_color(medal_id: String) -> Color:
	match medal_id:
		"bronze":
			return Color("c98a54")
		"silver":
			return Color("cbd5df")
		"gold":
			return Color("ffcf68")
	return Color("8fa2b5")

func _draw_records_screen() -> void:
	draw_rect(Rect2(0, 0, 720, 1280), INK)
	draw_rect(Rect2(0, 0, 720, 94), PANEL)
	_draw_text(Vector2(24, 40), "MAP RECORDS", 26, GOLD)
	_draw_text(Vector2(24, 70), "Best rounds are saved separately for each map and mode", 13, MINT)
	var record_map_id = selected_map_id
	var map_info = MapRules.get_map(map_catalog, record_map_id)
	if map_info.is_empty() and not map_roster.is_empty():
		record_map_id = str(map_roster[0])
		map_info = MapRules.get_map(map_catalog, record_map_id)
	var record = _get_map_record(record_map_id)
	var best_rounds: Dictionary = record.get("best_rounds", {})
	var medals: Dictionary = record.get("medals", {})
	var highest_round = _record_highest_round(best_rounds)
	var difficulty = str(map_info.get("difficulty", "Beginner"))
	var difficulty_color = Color("89efbf")
	match difficulty:
		"Intermediate":
			difficulty_color = Color("8dc8ee")
		"Advanced":
			difficulty_color = Color("e9a66f")
		"Expert":
			difficulty_color = Color("ee7e83")
	draw_rect(Rect2(18, 102, 684, 148), Color(str(map_info.get("ground_color", "26344b"))))
	draw_rect(Rect2(18, 102, 684, 148), difficulty_color, false, 2.0)
	_draw_map_thumbnail(map_info, Rect2(28, 112, 218, 128))
	_draw_text(Vector2(266, 142), str(map_info.get("name", record_map_id.capitalize())), 26, PAPER)
	_draw_text(Vector2(266, 171), "%s  •  %s" % [difficulty.to_upper(), str(map_info.get("archetype", "Route"))], 13, difficulty_color)
	_draw_wrapped_text(Vector2(266, 196), str(map_info.get("description", "")), 11, PAPER, 410.0, 2)
	_draw_text(Vector2(266, 236), ("Best overall: Round %d" % highest_round) if highest_round > 0 else "No runs recorded yet", 13, MINT if highest_round > 0 else Color("8fa2b5"))
	draw_rect(Rect2(18, 260, 684, 116), Color("26344b"))
	draw_rect(Rect2(18, 260, 684, 116), Color("53677e"), false, 2.0)
	_draw_text(Vector2(34, 286), "COMPLETION MEDALS", 13, GOLD)
	var earned_medals = 0
	for medal_id in RECORD_MEDAL_ORDER:
		var medal_round = int(SaveRules.MEDAL_THRESHOLDS.get(medal_id, 0))
		if bool(medals.get(medal_id, false)) or highest_round >= medal_round:
			earned_medals += 1
	_draw_text(Vector2(574, 286), "%d / %d earned" % [earned_medals, RECORD_MEDAL_ORDER.size()], 12, MINT if earned_medals > 0 else Color("8fa2b5"))
	for medal_index in range(RECORD_MEDAL_ORDER.size()):
		var medal_id = str(RECORD_MEDAL_ORDER[medal_index])
		var medal_round = int(SaveRules.MEDAL_THRESHOLDS.get(medal_id, 0))
		var earned = bool(medals.get(medal_id, false)) or highest_round >= medal_round
		var item_x = 34.0 + float(medal_index) * 220.0
		var medal_center = Vector2(item_x + 23.0, 338.0)
		var medal_color = _record_medal_color(medal_id) if earned else Color("445266")
		draw_circle(medal_center, 22.0, medal_color.darkened(0.22 if earned else 0.15))
		draw_arc(medal_center, 22.0, 0.0, TAU, 32, medal_color.lightened(0.25) if earned else Color("66768b"), 2.5)
		draw_circle(medal_center, 13.0, medal_color.darkened(0.38) if earned else Color("26344b"))
		_draw_text(Vector2(item_x + 54.0, 334.0), "%s  •  %s" % [_record_medal_name(medal_id).to_upper(), "EARNED" if earned else "LOCKED"], 13, medal_color.lightened(0.18) if earned else Color("98a5b5"))
		_draw_text(Vector2(item_x + 54.0, 355.0), "Reach Round %d" % medal_round, 11, PAPER if earned else Color("7f8da0"))
	draw_rect(Rect2(18, 388, 224, 754), Color("26344b"))
	draw_rect(Rect2(18, 388, 224, 754), Color("53677e"), false, 2.0)
	_draw_text(Vector2(30, 416), "MODE FILTER", 14, GOLD)
	for filter_index in range(RECORD_FILTER_ORDER.size()):
		var filter_id = str(RECORD_FILTER_ORDER[filter_index])
		var filter_rect = _records_filter_rect(filter_index)
		var active = filter_id == records_filter
		draw_rect(filter_rect, Color("305547") if active else Color("31425b"))
		draw_rect(filter_rect, MINT if active else Color("596b82"), false, 2.0)
		_draw_text(filter_rect.position + Vector2(12, 44), str(RECORD_FILTER_LABELS.get(filter_id, filter_id.to_upper())), 13, PAPER if active else Color("c5cfdb"))
	_draw_wrapped_text(Vector2(30, 906), "Each mode keeps its own best round and never overwrites another mode.", 11, Color("9ba7b5"), 196.0, 3)
	draw_rect(Rect2(260, 388, 442, 754), Color("26344b"))
	draw_rect(Rect2(260, 388, 442, 754), Color("53677e"), false, 2.0)
	_draw_text(Vector2(274, 418), "BEST ROUNDS", 14, GOLD)
	_draw_text(Vector2(274, 442), "Filter: %s" % str(RECORD_FILTER_LABELS.get(records_filter, "ALL MODES")), 11, MINT)
	_draw_text(Vector2(284, 474), "MODE", 10, MINT)
	_draw_text(Vector2(610, 474), "BEST", 10, MINT)
	var visible_mode_ids = _record_mode_ids_for_filter(records_filter)
	for mode_index in range(visible_mode_ids.size()):
		var mode_id = str(visible_mode_ids[mode_index])
		var row_rect = Rect2(274, 488 + mode_index * 39, 414, 35)
		draw_rect(row_rect, Color("31425b") if mode_index % 2 == 0 else Color("2b394f"))
		var best_round = int(best_rounds.get(mode_id, 0))
		_draw_text(Vector2(row_rect.position.x + 10.0, row_rect.position.y + 23.0), _record_mode_label(mode_id), 12, PAPER if best_round > 0 else Color("8fa2b5"))
		var round_text = ("Round %d" % best_round) if best_round > 0 else "Not played"
		_draw_text(Vector2(row_rect.position.x + row_rect.size.x - 86.0, row_rect.position.y + 23.0), round_text, 12, MINT if best_round > 0 else Color("7e8da0"))
	_draw_button(Rect2(24, 1168, 672, 72), "BACK TO MAP SELECT", 17)

func _draw_knowledge_screen() -> void:
	draw_rect(Rect2(0, 0, 720, 1280), INK)
	draw_rect(Rect2(0, 0, 720, 110), PANEL)
	_draw_text(Vector2(24, 46), "LANTERN KNOWLEDGE", 27, GOLD)
	_draw_text(Vector2(24, 84), "Permanent bonuses  •  %d Embers available" % mastery_manager.embers, 16, MINT)
	var tree_ids = ["kinetic", "thermal", "economic", "hero"]
	for tree_index in range(tree_ids.size()):
		var tree_id = tree_ids[tree_index]
		var column = tree_index % 2
		var row = int(tree_index / 2)
		var card = Rect2(18 + column * 350, 150 + row * 380, 334, 330)
		draw_rect(card, Color("26344b"))
		draw_rect(card, Color("53677e"), false, 2.0)
		var tree: Dictionary = mastery_manager.catalog.get(tree_id, {})
		_draw_text(card.position + Vector2(14, 34), str(tree.get("name", tree_id.capitalize())), 19, GOLD)
		var perks: Array = tree.get("perks", [])
		for perk_index in range(perks.size()):
			var perk: Dictionary = perks[perk_index]
			var perk_rect = Rect2(card.position.x + 10, card.position.y + 62 + perk_index * 92, 314, 82)
			var owned = mastery_manager.has_perk(str(perk.get("id", "")))
			draw_rect(perk_rect, Color("354862") if not owned else Color("305547"))
			draw_rect(perk_rect, MINT if owned else Color("65788e"), false, 1.5)
			_draw_text(perk_rect.position + Vector2(9, 22), "%s  •  %s" % [str(perk.get("name", "Knowledge")), "OWNED" if owned else "%d embers" % int(perk.get("cost", 0))], 13, MINT if owned else PAPER)
			_draw_text(perk_rect.position + Vector2(9, 48), str(perk.get("description", "")), 11, PAPER)
			_draw_text(perk_rect.position + Vector2(9, 70), "PERMANENT BONUS", 10, GOLD)
	_draw_text(Vector2(24, 912), "Knowledge bonuses apply to every eligible run and are disabled in CHIMPS.", 14, PAPER)
	if not screen_notice.is_empty():
		_draw_text(Vector2(24, 944), screen_notice, 14, MINT)
	_draw_button(Rect2(24, 1148, 672, 72), "BACK TO MAP SELECT", 17)

func _draw_settings_screen() -> void:
	draw_rect(Rect2(0, 0, 720, 1280), INK)
	draw_rect(Rect2(0, 0, 720, 110), PANEL)
	_draw_text(Vector2(24, 46), "GAME SETTINGS", 27, GOLD)
	_draw_text(Vector2(24, 84), "Saved on this device", 16, PAPER)
	_draw_button(Rect2(60, 180, 600, 82), "FRAME RATE  •  %d FPS" % fps_cap, 18)
	_draw_button(Rect2(60, 292, 600, 82), "BATTERY SAVER  •  %s" % ("ON" if battery_saver else "OFF"), 18)
	_draw_button(Rect2(60, 404, 600, 82), "AUTO-ROTATION  •  %s" % ("ON" if auto_rotate else "OFF"), 18)
	_draw_button(Rect2(60, 516, 600, 82), "SYNTHESIZED MUSIC + SOUND  •  %s" % ("ON" if sound_enabled else "OFF"), 17)
	_draw_text(Vector2(72, 650), "Battery Saver reduces visual effects and locks the frame cap to 30 FPS.", 14, MINT)
	if not screen_notice.is_empty():
		_draw_text(Vector2(72, 692), screen_notice, 14, GOLD)
	_draw_button(Rect2(24, 1148, 672, 72), "BACK TO MAP SELECT", 17)

func _draw_tutorial_overlay() -> void:
	var tips = [
		["PLACE YOUR KEEPERS", "Choose a keeper below, then tap a green buildable area.", "The range preview shows which lanes it can cover."],
		["START THE WAVE", "Tap START when you are ready. You can pause or change speed", "from the controls below the map."],
		["UPGRADE AND ADAPT", "Select a keeper to upgrade its three paths. Tap it again to", "change targeting. Your hero gains XP from pops and round clears."]
	]
	draw_rect(Rect2(0, 0, 720, 1280), Color(0.02, 0.04, 0.08, 0.78))
	draw_rect(Rect2(42, 390, 636, 410), Color("26344b"))
	draw_rect(Rect2(42, 390, 636, 410), GOLD, false, 3.0)
	_draw_text(Vector2(78, 462), str(tips[tutorial_step][0]), 27, GOLD)
	_draw_text(Vector2(78, 535), str(tips[tutorial_step][1]), 17, PAPER)
	_draw_text(Vector2(78, 568), str(tips[tutorial_step][2]), 17, PAPER)
	_draw_button(Rect2(78, 685, 544, 72), "TAP TO CONTINUE  •  %d / 3" % (tutorial_step + 1), 17)

func _sample_polyline(points: PackedVector2Array, distance: float, total_length: float) -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	var remaining = clampf(distance, 0.0, total_length)
	for index in range(1, points.size()):
		var segment_length = points[index - 1].distance_to(points[index])
		if remaining <= segment_length:
			return points[index - 1].lerp(points[index], remaining / maxf(0.001, segment_length))
		remaining -= segment_length
	return points[points.size() - 1]

func _polyline_portion(points: PackedVector2Array, start_fraction: float, end_fraction: float) -> PackedVector2Array:
	var portion = PackedVector2Array()
	if points.size() < 2:
		return points
	var total_length = 0.0
	for index in range(1, points.size()):
		total_length += points[index - 1].distance_to(points[index])
	var start_distance = total_length * clampf(start_fraction, 0.0, 1.0)
	var end_distance = total_length * clampf(end_fraction, 0.0, 1.0)
	if end_distance <= start_distance:
		return portion
	portion.append(_sample_polyline(points, start_distance, total_length))
	var traversed = 0.0
	for index in range(1, points.size()):
		traversed += points[index - 1].distance_to(points[index])
		if traversed > start_distance and traversed < end_distance:
			portion.append(points[index])
	portion.append(_sample_polyline(points, end_distance, total_length))
	return portion

func _draw_map_thumbnail(map_info: Dictionary, rect: Rect2) -> void:
	draw_rect(rect, Color("192536"))
	draw_rect(rect, Color("53677e"), false, 1.0)
	for region in map_info.get("buildable_regions", []):
		var x = float(region.get("x", 0.0)) / 720.0
		var y = clampf((float(region.get("y", 120.0)) - 120.0) / 780.0, 0.0, 1.0)
		var width = float(region.get("width", 0.0)) / 720.0
		var height = float(region.get("height", 0.0)) / 780.0
		var area = Rect2(rect.position + Vector2(x * rect.size.x, y * rect.size.y), Vector2(width * rect.size.x, height * rect.size.y))
		draw_rect(area, Color(0.55, 0.86, 0.62, 0.28))
		draw_rect(area, Color(0.67, 0.93, 0.72, 0.55), false, 1.0)
	for blocker in map_info.get("blockers", []):
		var blocker_position = Vector2(float(blocker.get("x", 0.0)) / 720.0, clampf((float(blocker.get("y", 0.0)) - 120.0) / 780.0, 0.0, 1.0))
		var center = rect.position + Vector2(blocker_position.x * rect.size.x, blocker_position.y * rect.size.y)
		var radius = maxf(5.0, float(blocker.get("radius", 20.0)) * rect.size.x / 720.0)
		draw_circle(center, radius, Color("697b85"))
	for path_info in map_info.get("paths", []):
		var points = PackedVector2Array()
		for point_data in path_info.get("points", []):
			var x = float(point_data.get("x", 0.0)) / 720.0
			var y = clampf((float(point_data.get("y", 120.0)) - 120.0) / 780.0, 0.0, 1.0)
			points.append(rect.position + Vector2(x * rect.size.x, y * rect.size.y))
		if points.size() < 2:
			continue
		var shadow = bool(path_info.get("shadow", false))
		var lane_color = Color(str(map_info.get("lane_color", "d49b54")))
		draw_polyline(points, Color("111827"), 8.0, true)
		draw_polyline(points, lane_color, 4.0, true)
		if shadow:
			var shadow_points = _polyline_portion(points, float(path_info.get("shadow_start", 0.32)), float(path_info.get("shadow_end", 0.68)))
			if shadow_points.size() >= 2:
				draw_polyline(shadow_points, Color("211d2d"), 8.0, true)
				draw_polyline(shadow_points, Color("b9a0ec"), 4.0, true)
		draw_circle(points[0], 3.0, MINT)
		draw_circle(points[points.size() - 1], 3.0, RED)

func _draw_map_geometry() -> void:
	for region in active_map_data.get("buildable_regions", []):
		var buildable_rect = Rect2(float(region.get("x", 0.0)), float(region.get("y", 0.0)), float(region.get("width", 0.0)), float(region.get("height", 0.0)))
		draw_rect(buildable_rect, Color(0.52, 0.79, 0.58, 0.08))
		draw_rect(buildable_rect, Color(0.55, 0.78, 0.64, 0.22), false, 1.0)
	for path_data in map_paths:
		var route: Curve2D = path_data.get("curve", road)
		var points = route.get_baked_points()
		if points.size() < 2:
			continue
		var shadow = bool(path_data.get("shadow", false))
		var lane_color = Color(str(active_map_data.get("lane_color", "d49b54")))
		draw_polyline(points, Color("111827"), 74.0, true)
		draw_polyline(points, lane_color, 52.0, true)
		draw_polyline(points, Color("f5c871"), 3.0, true)
		if shadow:
			var shadow_points = _polyline_portion(points, float(path_data.get("shadow_start", 0.32)), float(path_data.get("shadow_end", 0.68)))
			if shadow_points.size() >= 2:
				draw_polyline(shadow_points, Color("151423"), 74.0, true)
				draw_polyline(shadow_points, Color("5e4a85"), 52.0, true)
				draw_polyline(shadow_points, Color("b9a0ec"), 3.0, true)
	for blocker in active_map_data.get("blockers", []):
		var center = Vector2(float(blocker.get("x", 0.0)), float(blocker.get("y", 0.0)))
		var radius = float(blocker.get("radius", 0.0))
		draw_circle(center, radius, Color("222933"))
		draw_circle(center, radius * 0.68, Color("59636c"))
		draw_arc(center, radius, 0.0, TAU, 40, Color("a3a7a3"), 3.0)

func _draw_wave_preview_entry(entry: Dictionary, pos: Vector2, is_boss: bool) -> void:
	var enemy_type = str(entry.get("enemy_type", ""))
	var color = Color(str(entry.get("color", "8a96a8")))
	_draw_enemy_silhouette(enemy_type, pos + Vector2(8, -3), 7.0, color, false)
	var label = "%s  x%d" % [str(entry.get("name", enemy_type.capitalize())), int(entry.get("count", 0))]
	_draw_text(pos + Vector2(19, 0), label, 9, GOLD if is_boss else PAPER)

func _draw_wave_preview() -> void:
	var rect = Rect2(486, 4, 222, 102)
	var state = str(wave_preview.get("state", "empty"))
	var bosses_value = wave_preview.get("bosses", [])
	var escorts_value = wave_preview.get("escorts", [])
	var bosses: Array = bosses_value if bosses_value is Array else []
	var escorts: Array = escorts_value if escorts_value is Array else []
	var has_boss = not bosses.is_empty()
	var header_text = "NEXT ROUND"
	var header_color = MINT
	var border_color = Color("526983")
	match state:
		"authored":
			header_text = "NEXT  R%d" % int(wave_preview.get("round", 0))
			if has_boss:
				header_text += "  •  BOSS"
				header_color = GOLD
				border_color = GOLD
		"freeplay":
			header_text = "FREEPLAY  R%d" % int(wave_preview.get("round", 0))
			header_color = Color("c5b8ff")
			border_color = Color("8c8ae8")
			if has_boss:
				header_text += "  •  BOSS"
				header_color = GOLD
				border_color = GOLD
		"final":
			header_text = "FINAL ROUND"
			header_color = GOLD
			border_color = GOLD
		"complete":
			header_text = "ROUTE COMPLETE"
			header_color = GOLD
			border_color = GOLD
		"ended":
			header_text = "RUN ENDED"
			header_color = RED
			border_color = RED
		_:
			header_text = "NEXT ROUND"
			header_color = Color("9ba7b5")
	draw_rect(rect, Color("1d2a3f"))
	draw_rect(rect, border_color, false, 2.0)
	_draw_text(rect.position + Vector2(10, 17), header_text, 10, header_color)
	if state in ["final", "complete", "ended", "empty"]:
		var final_line = "No next round"
		if state == "complete":
			final_line = "Run complete"
		elif state == "empty":
			final_line = "No preview available"
		_draw_text(rect.position + Vector2(10, 40), final_line, 9, Color("9ba7b5"))
		return
	var boss_draw_count = mini(2, bosses.size())
	for boss_index in range(boss_draw_count):
		var boss_value = bosses[boss_index]
		if boss_value is Dictionary:
			_draw_wave_preview_entry(boss_value, Vector2(rect.position.x + 10, 35 + boss_index * 15), true)
	var list_top = 36.0 + float(boss_draw_count) * 15.0
	if boss_draw_count > 0:
		list_top += 3.0
	if state == "freeplay":
		var summary_y = list_top + 8.0
		_draw_text(Vector2(rect.position.x + 10, summary_y), "Escalating mixed swarm", 9, PAPER)
		_draw_text(Vector2(rect.position.x + 10, summary_y + 15), "%d enemy types" % int(wave_preview.get("freeplay_type_count", 0)), 9, MINT)
		return
	var rows_available = maxi(1, int((100.0 - list_top) / 16.0) + 1)
	var shown_count = mini(escorts.size(), rows_available * 2)
	for entry_index in range(shown_count):
		var entry_value = escorts[entry_index]
		if not (entry_value is Dictionary):
			continue
		var column = entry_index % 2
		var row = int(entry_index / 2)
		var entry_pos = Vector2(rect.position.x + 10 + column * 106, list_top + row * 16)
		_draw_wave_preview_entry(entry_value, entry_pos, false)

func _draw() -> void:
	if show_map_select:
		_draw_map_select()
		return
	draw_rect(Rect2(0, 0, 720, 1280), INK)
	draw_rect(Rect2(0, 110, 720, 805), Color(str(active_map_data.get("ground_color", "26344b"))))
	draw_rect(Rect2(0, 0, 720, 110), PANEL)
	_draw_text(Vector2(18, 29), "LANTERNFALL", 17, GOLD)
	_draw_text(Vector2(132, 29), "COINS  %d" % game.coins, 13, MINT)
	_draw_text(Vector2(236, 29), "LIVES  %d" % game.lives, 13, RED)
	var round_text = "ROUND %03d" % game.current_wave
	if not _is_endless():
		round_text = "ROUND %03d / %03d" % [game.current_wave, _round_limit()]
	_draw_text(Vector2(348, 29), round_text, 12, PAPER)
	_draw_text(Vector2(18, 49), str(active_map_data.get("name", "Mill Road")).to_upper(), 11, PAPER)
	_draw_text(Vector2(18, 65), str(game.mode_label).to_upper(), 9, MINT)
	var banner_text = banner
	if banner_text.length() > 58:
		banner_text = banner_text.left(57) + "…"
	_draw_text(Vector2(18, 83), banner_text, 10, GOLD)
	if buff_disrupted_timer > 0.0:
		_draw_text(Vector2(18, 101), "KEEPER AURAS STRIPPED", 9, RED)
	_draw_wave_preview()
	_draw_map_geometry()
	for tower in towers:
		_draw_tower(tower)
	for foe in foes:
		_draw_foe(foe)
	for shot in shots:
		draw_circle(shot.p, 5.0 if battery_saver else (7.0 if not bool(shot.stats.splash) else 9.0), shot.color)
	if building and preview.x >= 0.0:
		var preview_stats: Dictionary
		if build_type.begins_with("hero_"):
			var hero_id = build_type.trim_prefix("hero_")
			preview_stats = HeroRules.build_stats(hero_catalog.get(hero_id, {}), int(profile.get("progression", {}).get("hero_levels", {}).get(hero_id, 1)), mastery_bonuses if game.allows_mastery() else {})
		else:
			preview_stats = KeeperRules.build_stats(keeper_catalog[build_type], [0, 0, 0], mastery_bonuses)
		draw_circle(preview, float(preview_stats.get("range", 120.0)), Color(0.54, 0.94, 0.75, 0.1 if battery_saver else 0.16))
		draw_circle(preview, 24.0, MINT if _legal(preview) else RED)
	_draw_text(Vector2(24, 902), _hint_text(), 14, MINT)
	_draw_toolbar()
	if selected.is_empty():
		_draw_keeper_catalog()
	elif bool(selected.get("is_hero", false)):
		_draw_hero_panel()
	else:
		_draw_upgrade_panel()
	if result != "":
		draw_rect(Rect2(50, 360, 620, 300), Color(0.08, 0.11, 0.18, 0.97))
		draw_rect(Rect2(50, 360, 620, 300), GOLD if result == "Victory" else RED, false, 3.0)
		_draw_text(Vector2(86, 438), result.to_upper(), 40, GOLD if result == "Victory" else RED)
		if result == "Victory":
			_draw_text(Vector2(86, 484), "Route held on %s after %d rounds" % [str(active_map_data.get("name", "Mill Road")), int(game.current_wave)], 17, PAPER)
		else:
			_draw_text(Vector2(86, 484), "The line broke on round %d. Rebuild and try again." % int(game.current_wave), 17, PAPER)
		_draw_button(Rect2(82, 522, 260, 68), "RETRY RUN", 18)
		_draw_button(Rect2(378, 522, 260, 68), "MAP SELECT", 18)
	elif game.is_paused:
		draw_rect(Rect2(70, 400, 580, 220), Color(0.08, 0.11, 0.18, 0.9))
		_draw_text(Vector2(275, 490), "PAUSED", 40, GOLD)
		_draw_text(Vector2(190, 550), "Tap RESUME or press Escape", 18, PAPER)
	if tutorial_active:
		_draw_tutorial_overlay()

func _draw_foe(foe: Dictionary) -> void:
	var stats: Dictionary = enemy_catalog.get(str(foe.type), {})
	var color = Color(str(stats.get("color", "74d0ac")))
	var radius = float(stats.get("radius", 18.0))
	if bool(foe.is_boss):
		radius = maxf(radius, 30.0)
	if float(foe.shift_flash) > 0.0:
		draw_circle(foe.previous_p, radius * 0.7, Color(0.58, 0.42, 0.9, 0.24))
	match str(foe.type):
		"skitter":
			draw_colored_polygon(PackedVector2Array([
				foe.p + Vector2(0, -radius), foe.p + Vector2(radius, 0),
				foe.p + Vector2(0, radius), foe.p + Vector2(-radius, 0)
			]), color)
		"shade", "shadow_shifter":
			var shade_color = color
			shade_color.a = 0.78
			draw_circle(foe.p, radius, shade_color)
			draw_arc(foe.p, radius + 5.0, 0.0, TAU, 32, Color("c9a8ff"), 2.0)
		"splitter":
			draw_colored_polygon(PackedVector2Array([
				foe.p + Vector2(0, -radius), foe.p + Vector2(radius, -radius * 0.35),
				foe.p + Vector2(radius * 0.75, radius), foe.p + Vector2(-radius * 0.75, radius),
				foe.p + Vector2(-radius, -radius * 0.35)
			]), color)
		"mender":
			draw_circle(foe.p, radius, color)
			draw_line(foe.p + Vector2(-8, 0), foe.p + Vector2(8, 0), PAPER, 4.0)
			draw_line(foe.p + Vector2(0, -8), foe.p + Vector2(0, 8), PAPER, 4.0)
		"stone_colossus":
			draw_circle(foe.p, radius, color)
			draw_arc(foe.p, radius + 5.0, 0.0, TAU, 36, Color("e3c48a"), 4.0)
		"gale_warden":
			draw_circle(foe.p, radius, color)
			draw_arc(foe.p, radius + 8.0, 0.0, TAU * 0.75, 36, Color("b9eafa"), 3.0)
		"void_reaver":
			draw_circle(foe.p, radius, color)
			draw_arc(foe.p, radius + 7.0, 0.0, TAU, 40, Color("f69be2"), 3.0)
		_:
			draw_circle(foe.p, radius, color)
			draw_circle(foe.p, radius * 0.42, INK)
	if bool(foe.is_boss):
		if not battery_saver and float(foe.ability_flash) > 0.0:
			draw_arc(foe.p, radius + 13.0, 0.0, TAU, 40, Color("fff0a0"), 3.0)
		var bar = Rect2(foe.p + Vector2(-70, -47), Vector2(140, 9))
		draw_rect(bar, Color("221c28"))
		draw_rect(bar, Color("ef6878"), false, 1.0)
		var hp_ratio = clampf(float(foe.hp) / maxf(1.0, float(foe.max_hp)), 0.0, 1.0)
		if hp_ratio > 0.0:
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * hp_ratio, bar.size.y)), Color("f1757d"))
		_draw_text(foe.p + Vector2(-68, -70), str(foe.name), 12, PAPER)
		_draw_text(foe.p + Vector2(-68, -54), "%s / %s HP" % [_compact_number(float(foe.hp)), _compact_number(float(foe.max_hp))], 11, PAPER)
	elif not battery_saver and float(foe.max_hp) > 35.0:
		var hp_ratio = clampf(float(foe.hp) / maxf(1.0, float(foe.max_hp)), 0.0, 1.0)
		draw_rect(Rect2(foe.p + Vector2(-radius, -radius - 8), Vector2(radius * 2.0, 4.0)), Color("31252b"))
		draw_rect(Rect2(foe.p + Vector2(-radius, -radius - 8), Vector2(radius * 2.0 * hp_ratio, 4.0)), Color("e87570"))

func _compact_number(value: float) -> String:
	if value >= 1000000.0:
		return "%.1fm" % (value / 1000000.0)
	if value >= 1000.0:
		return "%.1fk" % (value / 1000.0)
	return str(int(ceil(value)))

func _draw_tower(tower: Dictionary) -> void:
	var is_hero = bool(tower.get("is_hero", false))
	var tower_color = Color(HERO_COLORS.get(str(tower.get("hero_id", "")), KEEPER_COLORS.get(tower.type, "ffcf68")))
	if is_hero and float(tower.get("skill_flash_timer", 0.0)) > 0.0:
		var flash_radius = float(tower.get("skill_flash_radius", 0.0))
		if flash_radius > 0.0:
			var flash_ratio = clampf(float(tower.get("skill_flash_timer", 0.0)) / 0.55, 0.0, 1.0)
			var radius = flash_radius * (1.0 - 0.14 * flash_ratio)
			var fill_alpha = (0.03 if battery_saver else 0.075) * (0.35 + 0.65 * flash_ratio)
			var line_alpha = (0.24 if battery_saver else 0.52) * flash_ratio
			draw_circle(tower.p, radius, Color(tower_color.r, tower_color.g, tower_color.b, fill_alpha))
			draw_arc(tower.p, radius, 0.0, TAU, 48, Color(tower_color.r, tower_color.g, tower_color.b, line_alpha), 3.0)
	if bool(tower.is_paragon):
		draw_arc(tower.p, 34.0, 0.0, TAU, 48, GOLD, 4.0)
		draw_circle(tower.p, 26.0, Color("f1c95e"))
		draw_circle(tower.p, 15.0, tower_color)
	elif is_hero:
		draw_circle(tower.p, 27.0, Color("26344b"))
		draw_circle(tower.p, 22.0, tower_color)
		draw_colored_polygon(PackedVector2Array([tower.p + Vector2(0, -14), tower.p + Vector2(12, 0), tower.p + Vector2(0, 14), tower.p + Vector2(-12, 0)]), PAPER)
	else:
		draw_circle(tower.p, 24.0, Color("26344b"))
		draw_circle(tower.p, 19.0, tower_color)
		draw_line(tower.p + Vector2(-10, 6), tower.p + Vector2(11, -8), PAPER, 4.0)
	if tower == selected:
		draw_arc(tower.p, float(tower.stats.range), 0.0, TAU, 48, Color(0.54, 0.94, 0.75, 0.24 if battery_saver else 0.34), 3.0)
		_draw_text(tower.p + Vector2(-52, 49), "%s • %d pops" % [MODES[int(tower.mode)], int(tower.pops)], 12, PAPER)
		if is_hero:
			_draw_text(tower.p + Vector2(-25, -33), "LV %d" % int(tower.hero_level), 12, GOLD)

func _hint_text() -> String:
	if building:
		if build_type.begins_with("hero_"):
			return "Place %s for free  •  tap BUILD to cancel" % hero_catalog.get(selected_hero_id, {}).get("name", "Hero")
		var keeper: Dictionary = keeper_catalog[build_type]
		return "Place %s for %d coins  •  tap BUILD to cancel" % [keeper.name, _keeper_cost(build_type)]
	if selected.is_empty():
		return "Choose a keeper or free hero below, then tap a clear spot"
	if bool(selected.get("is_hero", false)):
		return "Use the active skill during a wave  •  hero level %d" % int(selected.hero_level)
	return "Tap the selected keeper again to cycle targeting  •  BUILD opens the roster"

func _draw_toolbar() -> void:
	draw_rect(Rect2(0, 915, 720, 90), Color("26344b"))
	_draw_button(Rect2(16, 928, 108, 62), "START" if not running else "WAVE LIVE", 14)
	_draw_button(Rect2(132, 928, 108, 62), "PAUSE" if not game.is_paused else "RESUME", 14)
	_draw_button(Rect2(248, 928, 108, 62), "2X SPEED" if game.game_speed == 1.0 else "1X SPEED", 14)
	_draw_button(Rect2(364, 928, 108, 62), "AUTO: ON" if automatic else "AUTO: OFF", 14)
	_draw_button(Rect2(480, 928, 108, 62), "FPS: %d" % fps_cap, 14)
	_draw_button(Rect2(596, 928, 108, 62), "BUILD", 14)

func _draw_keeper_catalog() -> void:
	draw_rect(Rect2(0, 1010, 720, 270), Color("26344b"))
	_draw_text(Vector2(16, 1040), "KEEPER ROSTER  •  choose a class to preview and place", 14, PAPER)
	var hero: Dictionary = hero_catalog.get(selected_hero_id, {})
	var progression: Dictionary = profile.get("progression", {})
	var hero_levels: Dictionary = progression.get("hero_levels", {})
	_draw_button(Rect2(500, 1010, 204, 88), "PLACE %s  •  LV %d" % [str(hero.get("name", "HERO")).to_upper(), int(hero_levels.get(selected_hero_id, 1))], 11)
	for index in range(KEEPER_ORDER.size()):
		var keeper_id: String = KEEPER_ORDER[index]
		var keeper: Dictionary = keeper_catalog[keeper_id]
		var column = index % 4
		var row = int(index / 4)
		var rect = Rect2(10 + column * 175, 1104 + row * 90, 170, 82)
		var tile_color = Color(KEEPER_COLORS[keeper_id])
		var allowed = ModeRules.keeper_allowed(game.mode_rules, keeper)
		draw_rect(rect, Color("3c4d65"))
		draw_rect(rect, tile_color if allowed else Color("657080"), false, 2.0)
		var keeper_cost = _keeper_cost(keeper_id)
		if game.coins < keeper_cost or not allowed:
			draw_rect(rect, Color(0.05, 0.07, 0.1, 0.38))
		_draw_text(rect.position + Vector2(10, 25), keeper.name, 16, tile_color if allowed else Color("a1aab3"))
		_draw_text(rect.position + Vector2(10, 48), str(keeper.get("class", "Keeper")), 11, PAPER)
		_draw_text(rect.position + Vector2(10, 72), "MODE LOCK" if not allowed else "%d coins" % keeper_cost, 12, MINT if allowed and game.coins >= keeper_cost else RED)

func _draw_hero_panel() -> void:
	draw_rect(Rect2(0, 1010, 720, 270), Color("26344b"))
	var hero: Dictionary = hero_catalog.get(selected.hero_id, {})
	var color = Color(HERO_COLORS.get(selected.hero_id, "e5b85c"))
	var level = int(selected.hero_level)
	var xp_needed = HeroRules.xp_to_next_level(level) if level < 20 else 0
	_draw_text(Vector2(18, 1042), "%s  •  LEVEL %d  •  %d pops" % [selected.name, level, int(selected.pops)], 18, color)
	if level < 20:
		_draw_text(Vector2(18, 1070), "Experience  %d / %d" % [int(selected.hero_xp), xp_needed], 14, PAPER)
		draw_rect(Rect2(18, 1082, 300, 12), Color("192237"))
		draw_rect(Rect2(18, 1082, 300.0 * clampf(float(selected.hero_xp) / maxf(1.0, float(xp_needed)), 0.0, 1.0), 12), MINT)
	else:
		_draw_text(Vector2(18, 1070), "Master hero level reached", 14, MINT)
	_draw_text(Vector2(18, 1124), str(hero.get("role", "Hero")) + "  •  passive abilities", 14, GOLD)
	var next_passive = "All passive abilities unlocked."
	for passive in hero.get("passives", []):
		if int(passive.get("level", 99)) > level:
			next_passive = "Next at level %d: %s — %s" % [int(passive.level), str(passive.name), str(passive.description)]
			break
	_draw_wrapped_text(Vector2(18, 1150), next_passive, 12, PAPER, 324.0, 2)
	_draw_hero_skill_button(selected, color)
	_draw_button(Rect2(18, 1210, 160, 52), "KEEPER LIST", 13)
	_draw_text(Vector2(196, 1242), "Active skill requires a placed hero and a live wave.", 11, Color("8fa2b5"))

func _draw_hero_skill_button(hero_tower: Dictionary, color: Color) -> void:
	var rect = _hero_skill_button_rect()
	var skill = _hero_active_skill(str(hero_tower.get("hero_id", "")))
	var skill_name = str(skill.get("name", "Active Skill"))
	var cooldown_remaining = maxf(0.0, float(hero_tower.get("skill_cooldown_remaining", 0.0)))
	var cooldown_max = maxf(0.1, float(hero_tower.get("skill_cooldown_max", skill.get("cooldown", 30.0))))
	var flash_timer = float(hero_tower.get("skill_flash_timer", 0.0))
	var ready = cooldown_remaining <= 0.0
	var can_activate = ready and running and not game.is_paused and result == ""
	var background = Color("303d52")
	var border = Color("66768b")
	if ready and can_activate:
		background = Color("28463f")
		border = MINT
	elif not ready:
		background = Color("2b374a")
		border = color.darkened(0.28)
	draw_rect(rect, background)
	draw_rect(rect, border, false, 2.5)
	draw_rect(Rect2(rect.position, Vector2(6, rect.size.y)), color)
	_draw_text(rect.position + Vector2(16, 28), "ACTIVE  •  %s  •  %ds" % [skill_name, int(round(cooldown_max))], 14, color if can_activate else Color("b3bfcc"))
	var status = "READY  •  TAP TO USE"
	var status_color = MINT
	if not ready:
		status_color = GOLD
		status = ("USED!  •  %.1fs" % cooldown_remaining) if flash_timer > 0.0 else ("COOLDOWN  •  %.1fs" % cooldown_remaining)
	elif game.is_paused:
		status = "PAUSED  •  RESUME TO USE"
		status_color = Color("9ba7b5")
	elif not running or result != "":
		status = "READY  •  START A WAVE"
		status_color = Color("9ba7b5")
	_draw_text(rect.position + Vector2(16, 55), status, 14, status_color)
	var description = str(skill.get("description", "No active skill assigned."))
	_draw_wrapped_text(rect.position + Vector2(16, 81), description, 11, PAPER if ready else Color("8f9eb0"), 310.0, 2)
	var bar_rect = Rect2(rect.position + Vector2(16, 116), Vector2(310, 7))
	draw_rect(bar_rect, Color("192237"))
	if ready:
		draw_rect(bar_rect, MINT if can_activate else Color("66768b"))
	else:
		var cooldown_ratio = clampf(cooldown_remaining / cooldown_max, 0.0, 1.0)
		draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x * cooldown_ratio, bar_rect.size.y)), GOLD)

func _draw_sell_control(rect: Rect2, refund: int) -> void:
	if game.allows_selling():
		_draw_button(rect, "SELL %d" % refund, 14)
	else:
		draw_rect(rect, Color("273342"))
		draw_rect(rect, Color("657080"), false, 2.0)
		_draw_text(rect.position + Vector2(10, rect.size.y * 0.62), "SELL DISABLED", 12, RED)

func _draw_upgrade_panel() -> void:
	draw_rect(Rect2(0, 1010, 720, 270), Color("26344b"))
	var keeper: Dictionary = keeper_catalog[selected.type]
	if bool(selected.is_paragon):
		_draw_text(Vector2(16, 1044), "%s  •  PARAGON  •  %d pops" % [selected.name, selected.pops], 19, GOLD)
		_draw_text(Vector2(16, 1090), "The ultimate keeper is already at maximum power.", 16, PAPER)
		_draw_sell_control(Rect2(16, 1205, 160, 58), Economy.get_sell_value(int(selected.spent), false))
		_draw_text(Vector2(200, 1242), "Total investment: %d coins" % int(selected.spent), 15, PAPER)
		return
	_draw_text(Vector2(16, 1040), "%s  •  %d pops  •  invested %d" % [keeper.name, int(selected.pops), int(selected.spent)], 15, PAPER)
	var levels: Array = selected.path_levels
	for path_index in range(3):
		var rect = Rect2(12 + path_index * 236, 1052, 224, 138)
		var path_key = "path_%d" % (path_index + 1)
		var upgrades: Array = keeper.paths[path_key]
		var level = int(levels[path_index])
		var unlocked = KeeperRules.can_upgrade(levels, path_index)
		draw_rect(rect, Color("3c4d65"))
		draw_rect(rect, Color(KEEPER_COLORS[selected.type]), false, 2.0)
		_draw_text(rect.position + Vector2(10, 24), "PATH %d  •  %d/5" % [path_index + 1, level], 14, GOLD)
		if level >= 5:
			_draw_text(rect.position + Vector2(10, 55), "MAXED", 15, MINT)
			_draw_text(rect.position + Vector2(10, 83), upgrades[4].name, 13, PAPER)
			_draw_text(rect.position + Vector2(10, 112), "Complete", 13, MINT)
		else:
			var upgrade: Dictionary = upgrades[level]
			_draw_text(rect.position + Vector2(10, 55), upgrade.name, 13, PAPER)
			var cost = _modified_cost(int(upgrade.cost))
			if not unlocked:
				_draw_text(rect.position + Vector2(10, 84), "CROSSPATH LOCK", 13, RED)
			elif game.coins < cost:
				_draw_text(rect.position + Vector2(10, 84), "NEED %d COINS" % cost, 13, RED)
			else:
				_draw_text(rect.position + Vector2(10, 84), "BUY  •  %d COINS" % cost, 13, MINT)
			_draw_text(rect.position + Vector2(10, 112), "Tier %d" % (level + 1), 13, PAPER)
	var paragon = _paragon_info(selected.type)
	_draw_sell_control(Rect2(12, 1200, 170, 60), Economy.get_sell_value(int(selected.spent), false))
	_draw_button(Rect2(190, 1200, 188, 60), "MERGE PARAGON" if bool(paragon.eligible) else "PARAGON LOCKED", 13)
	_draw_text(Vector2(392, 1223), "Tier V %d/3  •  Invest %d/%d" % [int(paragon.count), int(paragon.investment), int(paragon.needed_investment)], 12, PAPER)
	_draw_text(Vector2(392, 1248), "Pops %d/%d" % [int(paragon.pops), int(paragon.needed_pops)], 12, GOLD)

func _draw_button(rect: Rect2, label: String, font_size: int = 16) -> void:
	draw_rect(rect, Color("53677e"))
	draw_rect(rect, GOLD, false, 2.0)
	_draw_text(rect.position + Vector2(10, rect.size.y * 0.62), label, font_size, PAPER)

func _draw_text(pos: Vector2, text: String, size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
