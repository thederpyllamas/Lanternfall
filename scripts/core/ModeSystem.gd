class_name ModeSystem
extends RefCounted

static func get_modes() -> Array:
	return [
		{"id": "easy_standard", "label": "Easy · Standard", "difficulty": "Easy", "mode": "Standard", "coins": 650, "lives": 200},
		{"id": "easy_primary_only", "label": "Easy · Primary Only", "difficulty": "Easy", "mode": "Primary Only", "coins": 650, "lives": 200, "allowed_class": "Primary"},
		{"id": "easy_deflation", "label": "Easy · Deflation", "difficulty": "Easy", "mode": "Deflation", "coins": 20000, "lives": 200, "no_income": true, "auto_start": true, "round_limit": 40},
		{"id": "medium_standard", "label": "Medium · Standard", "difficulty": "Medium", "mode": "Standard", "coins": 650, "lives": 150},
		{"id": "medium_reverse", "label": "Medium · Reverse", "difficulty": "Medium", "mode": "Reverse", "coins": 650, "lives": 150, "reverse": true},
		{"id": "medium_apopalypse", "label": "Medium · Apopalypse", "difficulty": "Medium", "mode": "Apopalypse", "coins": 650, "lives": 150, "apopalypse": true, "auto_start": true},
		{"id": "medium_military_only", "label": "Medium · Military Only", "difficulty": "Medium", "mode": "Military Only", "coins": 650, "lives": 150, "allowed_class": "Military"},
		{"id": "hard_standard", "label": "Hard · Standard", "difficulty": "Hard", "mode": "Standard", "coins": 650, "lives": 100},
		{"id": "hard_abr", "label": "Hard · ABR", "difficulty": "Hard", "mode": "ABR", "coins": 650, "lives": 100, "abr": true},
		{"id": "hard_impoppable", "label": "Hard · Impoppable", "difficulty": "Hard", "mode": "Impoppable", "coins": 650, "lives": 1, "cost_multiplier": 1.2, "impoppable": true},
		{"id": "hard_half_cash", "label": "Hard · Half Cash", "difficulty": "Hard", "mode": "Half Cash", "coins": 325, "lives": 100, "cash_multiplier": 0.5},
		{"id": "hard_chimps", "label": "Hard · CHIMPS", "difficulty": "Hard", "mode": "CHIMPS", "coins": 650, "lives": 1, "chimps": true, "no_bonus_income": true, "no_mastery": true, "no_selling": true},
		{"id": "hard_magic_only", "label": "Hard · Magic Only", "difficulty": "Hard", "mode": "Magic Only", "coins": 650, "lives": 100, "allowed_class": "Magic"},
		{"id": "boss_rush", "label": "Boss Rush", "difficulty": "Special", "mode": "Boss Rush", "coins": 1200, "lives": 50, "round_limit": 10, "boss_rush": true},
		{"id": "endless", "label": "Endless", "difficulty": "Endless", "mode": "Freeplay", "coins": 650, "lives": 100, "endless": true},
		{"id": "daily_seed", "label": "Daily Seed", "difficulty": "Daily", "mode": "Seeded run", "coins": 650, "lives": 150, "daily": true}
	]

static func get_mode(mode_id: String) -> Dictionary:
	for mode in get_modes():
		if str(mode.id) == mode_id:
			return mode.duplicate(true)
	return get_modes()[3].duplicate(true)

static func get_daily(date: Dictionary, roster: Array) -> Dictionary:
	var day_key = int(date.get("year", 2025)) * 372 + int(date.get("month", 1)) * 31 + int(date.get("day", 1))
	var mode_ids = ["easy_standard", "medium_reverse", "medium_apopalypse", "hard_abr", "hard_half_cash", "hard_chimps"]
	var selected = get_mode(mode_ids[posmod(day_key, mode_ids.size())])
	selected["id"] = "daily_seed"
	selected["label"] = "Daily Seed · %04d-%02d-%02d" % [int(date.get("year", 2025)), int(date.get("month", 1)), int(date.get("day", 1))]
	selected["daily"] = true
	selected["daily_date"] = "%04d-%02d-%02d" % [int(date.get("year", 2025)), int(date.get("month", 1)), int(date.get("day", 1))]
	selected["daily_source_mode"] = str(selected.get("mode", "Standard"))
	selected["map_id"] = str(roster[posmod(int(day_key / 7), roster.size())]) if not roster.is_empty() else "mill_road"
	selected["seed"] = day_key
	return selected

static func keeper_allowed(mode: Dictionary, keeper: Dictionary) -> bool:
	var allowed_class = str(mode.get("allowed_class", ""))
	return allowed_class.is_empty() or str(keeper.get("class", "")) == allowed_class
