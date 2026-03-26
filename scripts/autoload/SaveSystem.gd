extends Node
## SaveSystem — AutoLoad singleton
## Handles saving and loading game state to/from user://save.json

const SAVE_PATH = "user://save.json"
const SAVE_VERSION = 1

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

## Save game state. hex_data keys are Vector2i; character.position is Vector2i.
func save(hex_data: Dictionary, character: Dictionary, climate: String) -> void:
	var save_dict = {
		"version": SAVE_VERSION,
		"climate": climate,
		"hex_data": _serialize_hex_data(hex_data),
		"character": _serialize_character(character)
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
	return {
		"hex_data": _deserialize_hex_data(data.get("hex_data", {})),
		"character": _deserialize_character(data.get("character", {})),
		"climate": data.get("climate", "hot")
	}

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
	return c
