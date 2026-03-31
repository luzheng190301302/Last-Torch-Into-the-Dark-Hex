extends Node
## SaveSystem — AutoLoad singleton
## Handles saving and loading game state to/from user://save.json

const SAVE_PATH = "user://save.json"
const SAVE_VERSION = 3

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

## Save game state. hex_data keys are Vector2i; character.position is Vector2i.
func save(hex_data: Dictionary, character: Dictionary, climate: String, session_state: Dictionary = {}) -> void:
	var save_dict = {
		"version": SAVE_VERSION,
		"climate": climate,
		"hex_data": _serialize_hex_data(hex_data),
		"character": _serialize_character(character),
		"session_state": _serialize_value(session_state)
	}
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveSystem: cannot write save file")
		return
	file.store_string(JSON.stringify(save_dict, "\t"))
	file.close()

## Load game state. Returns dict with keys: hex_data, character, climate.
## Returns null if no save file or parse error.
func load_game():
	if not has_save():
		return null
	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return null
	var text = file.get_as_text()
	file.close()
	var data = JSON.parse_string(text)
	if data == null:
		push_error("SaveSystem: failed to parse save file")
		return null
	if data.get("version", 0) != SAVE_VERSION:
		push_warning("SaveSystem: save version mismatch, may be incompatible")
	var session_state = _deserialize_value(data.get("session_state", {}))
	var climate = data.get("climate", "hot")
	if climate == null or climate == "":
		climate = str(session_state.get("world", {}).get("climate", "hot"))
	var hex_data = _deserialize_hex_data(data.get("hex_data", {}))
	if hex_data.is_empty():
		hex_data = session_state.get("world", {}).get("hex_data", {}).duplicate(true)
	var character = _deserialize_character(data.get("character", {}))
	if character.is_empty():
		character = session_state.get("character", {}).duplicate(true)
	return {
		"hex_data": hex_data,
		"character": character,
		"climate": climate,
		"session_state": session_state
	}

func save_session(session_state: Dictionary) -> void:
	var world = session_state.get("world", {})
	save(
		world.get("hex_data", {}),
		session_state.get("character", {}),
		str(world.get("climate", "hot")),
		session_state
	)

func load_session() -> Dictionary:
	var save_data = load_game()
	if save_data == null:
		return {}
	return save_data.get("session_state", {})

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)

# ---------------------------------------------------------------------------
# Serialization helpers
# ---------------------------------------------------------------------------

func _serialize_hex_data(hex_data: Dictionary) -> Dictionary:
	var result = {}
	for coord in hex_data:
		var key = "%d,%d" % [coord.x, coord.y]
		result[key] = hex_data[coord]
	return result

func _deserialize_hex_data(raw: Dictionary) -> Dictionary:
	var result = {}
	for key in raw:
		var parts = key.split(",")
		if parts.size() == 2:
			var coord = Vector2i(int(parts[0]), int(parts[1]))
			result[coord] = raw[key]
	return result

func _serialize_character(character: Dictionary) -> Dictionary:
	var c = character.duplicate(true)
	# Convert Vector2i position to array
	if c.has("position") and c["position"] is Vector2i:
		c["position"] = [c["position"].x, c["position"].y]
	return c

func _deserialize_character(raw: Dictionary) -> Dictionary:
	var c = raw.duplicate(true)
	# Convert array back to Vector2i
	if c.has("position") and c["position"] is Array:
		var pos = c["position"]
		c["position"] = Vector2i(int(pos[0]), int(pos[1]))
	# Ensure armor dict exists with correct structure
	if not c.has("armor"):
		c["armor"] = {}
	if c.has("class"):
		c["class"] = GameData.canonical_class_name(str(c["class"]))
	if c.has("spells") and c["spells"] is Array:
		for spell_entry in c["spells"]:
			if spell_entry is Dictionary and spell_entry.has("name"):
				spell_entry["name"] = GameData.canonical_spell_name(str(spell_entry["name"]))
	return c

func _serialize_value(value):
	if value is Vector2i:
		return {"__type": "Vector2i", "x": value.x, "y": value.y}
	if value is Dictionary:
		var entries: Array = []
		for key in value:
			entries.append({
				"key": _serialize_value(key),
				"value": _serialize_value(value[key])
			})
		return {"__type": "Dictionary", "entries": entries}
	if value is Array:
		var items: Array = []
		for item in value:
			items.append(_serialize_value(item))
		return {"__type": "Array", "items": items}
	return value

func _deserialize_value(value):
	if value is Dictionary and value.has("__type"):
		match str(value.get("__type", "")):
			"Vector2i":
				return Vector2i(int(value.get("x", 0)), int(value.get("y", 0)))
			"Dictionary":
				var result := {}
				for entry in value.get("entries", []):
					result[_deserialize_value(entry.get("key", null))] = _deserialize_value(entry.get("value", null))
				return result
			"Array":
				var items: Array = []
				for item in value.get("items", []):
					items.append(_deserialize_value(item))
				return items
	if value is Array:
		var array_result: Array = []
		for item in value:
			array_result.append(_deserialize_value(item))
		return array_result
	if value is Dictionary:
		var dict_result := {}
		for key in value:
			dict_result[key] = _deserialize_value(value[key])
		return dict_result
	return value
