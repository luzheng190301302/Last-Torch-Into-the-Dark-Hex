extends RefCounted
## TravelEventRules - non-combat travel and hazard event resolution.

const CharacterRules = preload("res://scripts/core/CharacterRules.gd")

const RELOCATION_NONE := ""
const RELOCATION_PREVIOUS_HEX := "previous_hex"
const RELOCATION_SAFE_LAND := "safe_land"

static func resolve_travel_event(event_dict: Dictionary, terrain: String, character: Dictionary) -> Dictionary:
	var updated = character.duplicate(true)
	var event_name = str(event_dict.get("event", ""))
	var result = {
		"handled": false,
		"title": "Travel Event",
		"character": updated,
		"message": "",
		"status_text": "",
		"relocation": {"type": RELOCATION_NONE}
	}

	if event_dict.has("hp"):
		return result

	match event_name:
		"Heavy Rain":
			updated = _lose_provisions_with_nonlethal_hp(updated, 1)
			result["handled"] = true
			result["message"] = "Heavy Rain.\n\nYou lose 1 provision. If you had none left, you lose 1 HP instead."
			result["status_text"] = "Heavy Rain leaves you short on supplies."
		"Avalanche":
			updated = _lose_hp_nonlethal(updated, 3)
			updated = _lose_provisions_with_nonlethal_hp(updated, 1)
			result["handled"] = true
			result["message"] = "Avalanche.\n\nYou lose 3 HP and 1 provision. Missing provisions convert into non-lethal HP loss."
			result["status_text"] = "An avalanche batters you and scatters your supplies."
		"Sand Storm":
			updated = _lose_provisions_with_nonlethal_hp(updated, 2)
			updated = _lose_hp_nonlethal(updated, 1)
			result["handled"] = true
			result["message"] = "Sand Storm.\n\nYou lose 2 provisions and 1 HP."
			result["status_text"] = "A sand storm strips away supplies and strength."
		"Blizzard":
			updated = _lose_provisions_with_nonlethal_hp(updated, 2)
			updated = CharacterRules.change_numeric_value(updated, "torches", -1, 0)
			updated = _lose_hp_nonlethal(updated, 1)
			result["handled"] = true
			result["message"] = "Blizzard.\n\nYou lose 2 provisions, 1 torch, and 1 HP."
			result["status_text"] = "A blizzard drains supplies, warmth, and stamina."
		"Storm":
			updated = _lose_provisions_with_nonlethal_hp(updated, 1)
			updated["has_boat"] = false
			result["handled"] = true
			result["message"] = "Storm.\n\nYou lose 1 provision and are blown onto nearby land. Any rented boat is lost."
			result["status_text"] = "A storm drives you off course."
			result["relocation"] = {
				"type": RELOCATION_SAFE_LAND,
				"max_radius": 2,
				"excluded_terrains": ["water", "glacier", "unknown"]
			}
		"Cracked Ice":
			updated = _lose_hp_nonlethal(updated, 5)
			updated = _lose_provisions_with_nonlethal_hp(updated, 2)
			updated = CharacterRules.change_numeric_value(updated, "torches", -1, 0)
			result["handled"] = true
			result["message"] = "Cracked Ice.\n\nYou plunge into freezing water, then crawl back to safety. Lose 5 HP, 2 provisions, and 1 torch."
			result["status_text"] = "Cracked ice nearly kills you, but you escape with heavy losses."
			result["relocation"] = {
				"type": RELOCATION_PREVIOUS_HEX,
				"fallback_type": RELOCATION_SAFE_LAND,
				"max_radius": 2,
				"excluded_terrains": ["water", "glacier", "unknown"]
			}

	if bool(result.get("handled", false)):
		result["character"] = updated
	return result

static func resolve_special_location(location: String, roll: int, character: Dictionary) -> Dictionary:
	var updated = character.duplicate(true)
	var result = {
		"handled": false,
		"title": location,
		"character": updated,
		"message": "",
		"status_text": "",
		"relocation": {"type": RELOCATION_NONE}
	}

	match location:
		"Thin Ice":
			result["handled"] = true
			if roll == 1:
				updated = _lose_hp_nonlethal(updated, 4)
				updated = _lose_provisions_with_nonlethal_hp(updated, 1)
				result["message"] = "Thin Ice! Roll: %d\n\nThe ice breaks beneath you, but you manage to drag yourself back out.\nLose 4 HP and 1 provision." % roll
				result["status_text"] = "Thin ice gives way, forcing a painful retreat."
				result["relocation"] = {
					"type": RELOCATION_PREVIOUS_HEX,
					"fallback_type": RELOCATION_SAFE_LAND,
					"max_radius": 2,
					"excluded_terrains": ["water", "glacier", "unknown"]
				}
			else:
				result["message"] = "Thin Ice! Roll: %d\n\nYou cross the weak ice safely." % roll
				result["status_text"] = "You cross the weak ice safely."
		_:
			return result

	result["character"] = updated
	return result

static func _lose_hp_nonlethal(character: Dictionary, amount: int) -> Dictionary:
	var updated = character.duplicate(true)
	if amount <= 0:
		return updated
	var hp = int(updated.get("hp", 0))
	updated["hp"] = maxi(1, hp - amount)
	return updated

static func _lose_provisions_with_nonlethal_hp(character: Dictionary, amount: int) -> Dictionary:
	var updated = character.duplicate(true)
	if amount <= 0:
		return updated
	var provisions = int(updated.get("provisions", 0))
	var lost_provisions = mini(provisions, amount)
	updated["provisions"] = provisions - lost_provisions
	var deficit = amount - lost_provisions
	if deficit > 0:
		updated = _lose_hp_nonlethal(updated, deficit)
	return updated
