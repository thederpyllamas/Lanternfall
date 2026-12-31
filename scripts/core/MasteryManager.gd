class_name MasteryManager
extends RefCounted

var unlocked_perks: Array[String] = []
var embers: int = 0

func has_perk(perk_id: String) -> bool:
	return unlocked_perks.has(perk_id)

func unlock_perk(perk_id: String, cost: int) -> bool:
	if embers >= cost and not has_perk(perk_id):
		embers -= cost
		unlocked_perks.append(perk_id)
		return true
	return false
