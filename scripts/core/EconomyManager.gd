class_name EconomyManager
extends RefCounted

const SELL_PENALTY: float = 0.7

static func get_sell_value(total_spent: int, is_champs: bool) -> int:
	if is_champs:
		return 0
	return int(total_spent * SELL_PENALTY)

static func calculate_enemy_hp(base_hp: float, wave: int) -> float:
	return base_hp * pow(1.15, wave - 1)
