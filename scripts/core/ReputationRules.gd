extends RefCounted
## ReputationRules - world and faction reputation state helpers.

static func create_default_reputation_state() -> Dictionary:
	var rules = GameData.get_reputation_rules()
	var factions := {}
	for faction_id in rules.get("factions", {}):
		factions[faction_id] = int(rules.get("factions", {}).get(faction_id, {}).get("starting_value", 0))
	return {
		"global": int(rules.get("global", {}).get("starting_value", 0)),
		"factions": factions,
		"regions": {},
		"history": [],
	}

static func normalize_reputation_state(reputation: Dictionary) -> Dictionary:
	var normalized = create_default_reputation_state()
	if reputation.is_empty():
		return normalized
	normalized["global"] = int(reputation.get("global", normalized["global"]))
	normalized["factions"] = normalized.get("factions", {}).duplicate(true)
	for faction_id in reputation.get("factions", {}):
		normalized["factions"][faction_id] = int(reputation.get("factions", {}).get(faction_id, 0))
	normalized["regions"] = reputation.get("regions", {}).duplicate(true)
	for region_id in normalized["regions"].keys():
		normalized["regions"][region_id] = int(normalized["regions"][region_id])
	normalized["history"] = reputation.get("history", []).duplicate(true)
	return normalized

static func adjust_global_reputation(reputation: Dictionary, delta: int, source: String = "") -> Dictionary:
	var updated = normalize_reputation_state(reputation)
	updated["global"] = _clamp_reputation_value(int(updated.get("global", 0)) + delta)
	_append_history(updated, "global", delta, source)
	return updated

static func adjust_faction_reputation(reputation: Dictionary, faction_id: String, delta: int, source: String = "") -> Dictionary:
	var updated = normalize_reputation_state(reputation)
	var factions = updated.get("factions", {}).duplicate(true)
	factions[faction_id] = _clamp_reputation_value(int(factions.get(faction_id, 0)) + delta)
	updated["factions"] = factions
	_append_history(updated, faction_id, delta, source)
	return updated

static func adjust_region_reputation(reputation: Dictionary, region_id: String, delta: int, source: String = "") -> Dictionary:
	var updated = normalize_reputation_state(reputation)
	var regions = updated.get("regions", {}).duplicate(true)
	regions[region_id] = _clamp_reputation_value(int(regions.get(region_id, 0)) + delta)
	updated["regions"] = regions
	_append_history(updated, region_id, delta, source)
	return updated

static func get_price_multiplier(reputation: Dictionary, faction_id: String = "") -> float:
	var updated = normalize_reputation_state(reputation)
	var score = int(updated.get("global", 0))
	if faction_id != "":
		score = int(updated.get("factions", {}).get(faction_id, score))

	if score >= 60:
		return 0.8
	if score >= 25:
		return 0.9
	if score <= -60:
		return 1.5
	if score <= -25:
		return 1.2
	return 1.0

static func get_sale_multiplier(reputation: Dictionary, faction_id: String = "") -> float:
	var updated = normalize_reputation_state(reputation)
	var score = int(updated.get("global", 0))
	if faction_id != "":
		score = int(updated.get("factions", {}).get(faction_id, score))

	if score >= 60:
		return 1.25
	if score >= 25:
		return 1.10
	if score <= -60:
		return 0.75
	if score <= -25:
		return 0.90
	return 1.0

static func get_reaction_band(reputation: Dictionary, faction_id: String = "") -> String:
	var updated = normalize_reputation_state(reputation)
	var score = int(updated.get("global", 0))
	if faction_id != "":
		score = int(updated.get("factions", {}).get(faction_id, score))

	if score >= 60:
		return "revered"
	if score >= 25:
		return "trusted"
	if score <= -60:
		return "hunted"
	if score <= -25:
		return "distrusted"
	return "neutral"

static func _clamp_reputation_value(value: int) -> int:
	var rules = GameData.get_reputation_rules()
	var min_value = int(rules.get("caps", {}).get("min", -100))
	var max_value = int(rules.get("caps", {}).get("max", 100))
	return clampi(value, min_value, max_value)

static func _append_history(reputation: Dictionary, track_id: String, delta: int, source: String) -> void:
	var history: Array = reputation.get("history", []).duplicate(true)
	history.append({
		"track_id": track_id,
		"delta": delta,
		"source": source,
		"timestamp": Time.get_unix_time_from_system(),
	})
	reputation["history"] = history
