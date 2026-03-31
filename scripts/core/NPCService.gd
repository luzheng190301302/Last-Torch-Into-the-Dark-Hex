extends RefCounted
## NPCService - normalized runtime NPC state and helper builders.

static func create_default_npc_state() -> Dictionary:
	return {
		"by_id": {},
		"met_npc_ids": [],
		"disabled_npc_ids": [],
		"travel_spawns": {},
	}

static func normalize_npc_state(npcs: Dictionary) -> Dictionary:
	var normalized = create_default_npc_state()
	if npcs.is_empty():
		return normalized
	normalized["by_id"] = npcs.get("by_id", {}).duplicate(true)
	normalized["met_npc_ids"] = npcs.get("met_npc_ids", []).duplicate(true)
	normalized["disabled_npc_ids"] = npcs.get("disabled_npc_ids", []).duplicate(true)
	normalized["travel_spawns"] = npcs.get("travel_spawns", {}).duplicate(true)
	return normalized

static func build_npc_instance(definition_id: String, overrides: Dictionary = {}) -> Dictionary:
	var definition = GameData.get_npc_definition(definition_id)
	var npc = {
		"id": str(overrides.get("id", definition.get("id", definition_id))),
		"definition_id": str(definition.get("id", definition_id)),
		"name": str(overrides.get("name", definition.get("name", definition_id.capitalize()))),
		"role": str(overrides.get("role", definition.get("role", "traveler"))),
		"faction_id": str(overrides.get("faction_id", definition.get("faction_id", ""))),
		"location_type": str(overrides.get("location_type", definition.get("location_type", "travel"))),
		"home_hex": overrides.get("home_hex", null),
		"current_hex": overrides.get("current_hex", null),
		"dialogue_pool": definition.get("dialogue_pool", []).duplicate(true),
		"trade_pool": definition.get("trade_pool", []).duplicate(true),
		"intel_pool": definition.get("intel_pool", []).duplicate(true),
		"flags": definition.get("flags", {}).duplicate(true),
		"met": bool(overrides.get("met", false)),
		"disabled": bool(overrides.get("disabled", false)),
	}
	for key in overrides.keys():
		npc[key] = overrides[key]
	return npc

static func upsert_npc(npc_state: Dictionary, npc: Dictionary) -> Dictionary:
	var updated = normalize_npc_state(npc_state)
	var by_id = updated.get("by_id", {}).duplicate(true)
	by_id[str(npc.get("id", ""))] = npc.duplicate(true)
	updated["by_id"] = by_id
	return updated

static func mark_met(npc_state: Dictionary, npc_id: String) -> Dictionary:
	var updated = normalize_npc_state(npc_state)
	var met_ids: Array = updated.get("met_npc_ids", []).duplicate(true)
	if not met_ids.has(npc_id):
		met_ids.append(npc_id)
	updated["met_npc_ids"] = met_ids
	var by_id = updated.get("by_id", {}).duplicate(true)
	if by_id.has(npc_id):
		var npc = by_id[npc_id].duplicate(true)
		npc["met"] = true
		by_id[npc_id] = npc
	updated["by_id"] = by_id
	return updated

static func get_npc(npc_state: Dictionary, npc_id: String) -> Dictionary:
	return normalize_npc_state(npc_state).get("by_id", {}).get(npc_id, {}).duplicate(true)

static func build_city_loremaster(location: String, coord) -> Dictionary:
	var faction_id = _city_faction_id(location)
	var definition_id = "human_loremaster"
	var variant = _pick_city_loremaster_variant(faction_id)
	var display_name = str(variant.get("name", "%s Loremaster" % _city_prefix(location)))
	var variant_id = str(variant.get("variant_id", faction_id))

	return build_npc_instance(definition_id, {
		"id": "city_loremaster_%s_%s_%s" % [_coord_key(coord), faction_id, variant_id],
		"name": display_name,
		"role": "loremaster",
		"display_role": str(variant.get("display_role", _default_loremaster_display_role(faction_id))),
		"faction_id": faction_id,
		"location_type": "city",
		"home_hex": coord,
		"current_hex": coord,
		"variant_id": variant_id,
		"persona": str(variant.get("persona", "")),
		"tone": str(variant.get("tone", "")),
		"persona_description": str(variant.get("description", "")),
	})

static func _coord_key(coord) -> String:
	if coord is Vector2i:
		return "%d_%d" % [coord.x, coord.y]
	if coord is Array and coord.size() >= 2:
		return "%s_%s" % [str(coord[0]), str(coord[1])]
	return "unknown"

static func _city_prefix(location: String) -> String:
	if location.ends_with("Fortress"):
		return "Fortress"
	return "Town"

static func _pick_city_loremaster_variant(faction_id: String) -> Dictionary:
	var catalog = GameData.get_npc_catalog()
	var variants = catalog.get("city_loremaster_variants", {}).get(faction_id, [])
	if variants.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var index = rng.randi_range(0, variants.size() - 1)
	return variants[index].duplicate(true)

static func _default_loremaster_display_role(faction_id: String) -> String:
	match faction_id:
		"dwarven":
			return "Archivist Of Stone"
		"elven":
			return "Keeper Of Leaves"
		"gnome":
			return "Curiosity Scribe"
		"goblin":
			return "Whisper Broker"
		"orc":
			return "War Chronicler"
		_:
			return "Town Loremaster"

static func _city_faction_id(location: String) -> String:
	match GameData.get_city_location_race(location):
		"Human":
			return "human"
		"Dwarf":
			return "dwarven"
		"Elf":
			return "elven"
		"Gnome":
			return "gnome"
		"Goblin":
			return "goblin"
		"Orc":
			return "orc"
		_:
			return "human"
