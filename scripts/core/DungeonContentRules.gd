extends RefCounted
## DungeonContentRules - segment content generation and non-combat dungeon action resolution.

const CharacterRules = preload("res://scripts/core/CharacterRules.gd")
const ItemRules = preload("res://scripts/core/ItemRules.gd")
const ReputationRules = preload("res://scripts/core/ReputationRules.gd")

const ACTION_SEARCH := "search_segment"
const ACTION_OPEN_CHEST := "open_chest"
const ACTION_DISARM_TRAP := "disarm_trap"
const ACTION_FIND_SECRET := "find_secret_passage"
const ACTION_SCAVENGE_CACHE := "scavenge_cache"
const ACTION_USE_SHRINE := "use_shrine"
const ACTION_INSPECT_LORE := "inspect_lore"

static func create_default_content_state() -> Dictionary:
	return {
		"generated": false,
		"type": "none",
		"hidden": false,
		"revealed": true,
		"searched": false,
		"trap_disarmed": false,
		"trap_triggered": false,
		"chest_opened": false,
		"cache_claimed": false,
		"secret_found": false,
		"shrine_used": false,
		"lore_claimed": false,
		"payload": {},
	}

static func roll_segment_content(segment: Dictionary) -> Dictionary:
	var rules = GameData.get_dungeon_room_content_rules()
	var tables = rules.get("tables", {})
	var table_name = "room_like" if _segment_uses_room_table(segment) else "passage"
	var table = tables.get(table_name, {})
	var roll = (randi() % 6 + 1) + (randi() % 6 + 1)
	var entry = table.get(str(roll), {"type": "none", "hidden": false})
	var content = create_default_content_state()
	content["generated"] = true
	content["type"] = str(entry.get("type", "none"))
	content["hidden"] = bool(entry.get("hidden", false))
	content["revealed"] = not bool(entry.get("hidden", false))
	content["payload"] = _build_payload_for_type(str(content.get("type", "none")), rules)
	return content

static func get_segment_actions(dungeon_state: Dictionary, segment: Dictionary, character: Dictionary) -> Array:
	if bool(segment.get("flags", {}).get("is_entrance", false)):
		return []
	var content = normalize_content_state(segment.get("content", {}))
	var encounter = segment.get("encounter", {})
	var encounter_active = not bool(encounter.get("cleared", true))
	var actions: Array = []
	if encounter_active:
		return actions

	if _search_has_value(content):
		actions.append(_action(ACTION_SEARCH, "Search Segment (-1 Torch)", "Search for hidden supplies, dangers, or passages."))

	var content_type = str(content.get("type", "none"))
	var revealed = bool(content.get("revealed", false))
	if content_type in ["trap", "trap_chest"] and revealed and not bool(content.get("trap_disarmed", false)) and not bool(content.get("trap_triggered", false)):
		actions.append(_action(ACTION_DISARM_TRAP, "Disarm Trap (-1 Torch)", "Attempt to disarm the trap before it is triggered."))
	if content_type == "secret" and (revealed or bool(content.get("searched", false))) and not bool(content.get("secret_found", false)):
		actions.append(_action(ACTION_FIND_SECRET, "Find Secret Passage (-1 Torch)", "Search the walls and floor for a hidden way onward."))
	if content_type == "cache" and revealed and not bool(content.get("cache_claimed", false)):
		actions.append(_action(ACTION_SCAVENGE_CACHE, "Scavenge Cache", "Recover supplies and valuables from this stash."))
	if content_type in ["chest", "trap_chest"] and revealed and not bool(content.get("chest_opened", false)) and not _trap_is_active(content):
		actions.append(_action(ACTION_OPEN_CHEST, "Open Chest", "Open the chest for coin and reputation."))
	if content_type == "shrine" and revealed and not bool(content.get("shrine_used", false)):
		actions.append(_action(ACTION_USE_SHRINE, "Use Shrine", "Take a brief blessing and recover a little."))
	if content_type == "lore" and revealed and not bool(content.get("lore_claimed", false)):
		actions.append(_action(ACTION_INSPECT_LORE, "Inspect Lore", "Study inscriptions and gain reputation."))
	return actions

static func summarize_content(segment: Dictionary) -> String:
	var content = normalize_content_state(segment.get("content", {}))
	var content_type = str(content.get("type", "none"))
	if not bool(content.get("generated", false)):
		return "Unsearched."
	if content_type == "none":
		return "Nothing of value found."
	if bool(content.get("hidden", false)) and not bool(content.get("revealed", false)):
		return "Something feels concealed here."
	match content_type:
		"trap":
			return "A visible trap blocks easy scavenging." if not bool(content.get("trap_disarmed", false)) else "The trap here has been disarmed."
		"trap_chest":
			if bool(content.get("chest_opened", false)):
				return "The trapped chest has already been opened."
			if bool(content.get("trap_disarmed", false)):
				return "A disarmed trapped chest waits to be opened."
			return "A suspicious chest is wired to a trap."
		"chest":
			return "A chest rests in the room." if not bool(content.get("chest_opened", false)) else "The chest here stands open."
		"cache":
			return "There may be supplies worth scavenging." if not bool(content.get("cache_claimed", false)) else "The cache has been stripped clean."
		"secret":
			return "Loose stonework hints at a hidden passage." if bool(content.get("revealed", false)) else "Something is hidden nearby."
		"shrine":
			return "A forgotten shrine still holds a trace of power." if not bool(content.get("shrine_used", false)) else "The shrine's blessing has faded."
		"lore":
			return "Ancient markings cover the walls." if not bool(content.get("lore_claimed", false)) else "You already copied what mattered from the inscriptions."
	return "Unusual signs linger in this segment."

static func resolve_action(dungeon_state: Dictionary, segment: Dictionary, character: Dictionary, action_id: String) -> Dictionary:
	var updated_character = ItemRules.normalize_character_state(character)
	var content = normalize_content_state(segment.get("content", {}))
	match action_id:
		ACTION_SEARCH:
			return _resolve_search(updated_character, content)
		ACTION_DISARM_TRAP:
			return _resolve_disarm(updated_character, content)
		ACTION_FIND_SECRET:
			return _resolve_find_secret(updated_character, content)
		ACTION_SCAVENGE_CACHE:
			return _resolve_scavenge(updated_character, content)
		ACTION_OPEN_CHEST:
			return _resolve_open_chest(updated_character, content)
		ACTION_USE_SHRINE:
			return _resolve_shrine(updated_character, content)
		ACTION_INSPECT_LORE:
			return _resolve_lore(updated_character, content)
	return _failure(updated_character, content, "Nothing happens.")

static func normalize_content_state(content: Dictionary) -> Dictionary:
	var normalized = create_default_content_state()
	if content.is_empty():
		return normalized
	for key in content.keys():
		normalized[key] = content.get(key)
	if not normalized.has("payload") or not (normalized.get("payload", {}) is Dictionary):
		normalized["payload"] = {}
	return normalized

static func _resolve_search(character: Dictionary, content: Dictionary) -> Dictionary:
	var updated = character
	var content_state = content.duplicate(true)
	if bool(content_state.get("searched", false)):
		return _failure(updated, content_state, "You already searched this segment.")
	if int(updated.get("torches", 0)) <= 0:
		return _failure(updated, content_state, "You need 1 torch to search carefully.")
	updated = CharacterRules.change_numeric_value(updated, "torches", -1, 0)
	content_state["searched"] = true
	if str(content_state.get("type", "none")) == "none":
		return _success(updated, content_state, "You search the segment but find nothing of value.")
	content_state["revealed"] = true
	var reveal_text = "You discover %s." % _content_label(str(content_state.get("type", "none")))
	if str(content_state.get("type", "")) == "trap":
		reveal_text = "You spot a trap before it can spring."
	elif str(content_state.get("type", "")) == "trap_chest":
		reveal_text = "You uncover a trapped chest."
	elif str(content_state.get("type", "")) == "secret":
		reveal_text = "You notice signs of a secret passage."
	return _success(updated, content_state, reveal_text)

static func _resolve_disarm(character: Dictionary, content: Dictionary) -> Dictionary:
	var updated = character
	var content_state = content.duplicate(true)
	if not _trap_is_active(content_state):
		return _failure(updated, content_state, "There is no active trap to disarm.")
	if int(updated.get("torches", 0)) <= 0:
		return _failure(updated, content_state, "You need 1 torch to work on the trap.")
	updated = CharacterRules.change_numeric_value(updated, "torches", -1, 0)
	var success_roll = _roll_with_secret_advantage(updated, GameData.get_dungeon_room_content_rules().get("disarm", {}).get("success_on", 4))
	if success_roll.get("success", false):
		content_state["trap_disarmed"] = true
		return _success(updated, content_state, "You disarm the trap.")
	return _trigger_trap(updated, content_state, "You fail to disarm the trap.")

static func _resolve_find_secret(character: Dictionary, content: Dictionary) -> Dictionary:
	var updated = character
	var content_state = content.duplicate(true)
	if str(content_state.get("type", "")) != "secret":
		return _failure(updated, content_state, "There is no secret passage here.")
	if bool(content_state.get("secret_found", false)):
		return _failure(updated, content_state, "The secret passage has already been revealed.")
	if int(updated.get("torches", 0)) <= 0:
		return _failure(updated, content_state, "You need 1 torch to search for a secret passage.")
	updated = CharacterRules.change_numeric_value(updated, "torches", -1, 0)
	content_state["revealed"] = true
	var success_roll = _roll_with_secret_advantage(updated, GameData.get_dungeon_room_content_rules().get("secret", {}).get("success_on", 5))
	if not success_roll.get("success", false):
		return _failure(updated, content_state, "You search carefully but fail to uncover a route.")
	content_state["secret_found"] = true
	return {
		"success": true,
		"character": updated,
		"content": content_state,
		"message": "You reveal a secret passage.",
		"log_lines": ["You reveal a secret passage."],
		"reveal_secret_exit": true,
	}

static func _resolve_scavenge(character: Dictionary, content: Dictionary) -> Dictionary:
	var updated = character
	var content_state = content.duplicate(true)
	if str(content_state.get("type", "")) != "cache" or not bool(content_state.get("revealed", false)):
		return _failure(updated, content_state, "There is no revealed cache to scavenge.")
	if bool(content_state.get("cache_claimed", false)):
		return _failure(updated, content_state, "The cache has already been taken.")
	var payload = content_state.get("payload", {})
	updated = CharacterRules.change_numeric_value(updated, "coins", int(payload.get("coins", 0)), 0)
	updated = CharacterRules.change_numeric_value(updated, "provisions", int(payload.get("provisions", 0)), 0)
	updated = CharacterRules.change_numeric_value(updated, "torches", int(payload.get("torches", 0)), 0)
	content_state["cache_claimed"] = true
	return {
		"success": true,
		"character": updated,
		"content": content_state,
		"message": "You recover %d coin%s, %d provision%s, and %d torch%s." % [
			int(payload.get("coins", 0)), "" if int(payload.get("coins", 0)) == 1 else "s",
			int(payload.get("provisions", 0)), "" if int(payload.get("provisions", 0)) == 1 else "s",
			int(payload.get("torches", 0)), "" if int(payload.get("torches", 0)) == 1 else "es"
		],
		"log_lines": ["You strip the cache of every useful supply."],
	}

static func _resolve_open_chest(character: Dictionary, content: Dictionary) -> Dictionary:
	var updated = character
	var content_state = content.duplicate(true)
	var content_type = str(content_state.get("type", ""))
	if content_type not in ["chest", "trap_chest"] or not bool(content_state.get("revealed", false)):
		return _failure(updated, content_state, "There is no revealed chest to open.")
	if bool(content_state.get("chest_opened", false)):
		return _failure(updated, content_state, "The chest has already been opened.")
	if content_type == "trap_chest" and _trap_is_active(content_state):
		if not _character_negates_chest_trap(updated):
			var trap_result = _trigger_trap(updated, content_state, "The trapped chest snaps open.")
			updated = trap_result.get("character", updated)
			content_state = trap_result.get("content", content_state)
			if int(updated.get("hp", 0)) <= 0:
				return trap_result
		else:
			content_state["trap_triggered"] = true
			content_state["trap_disarmed"] = true
	var chest_roll_a = randi() % 6 + 1
	var chest_roll_b = randi() % 6 + 1
	var high_roll = maxi(chest_roll_a, chest_roll_b)
	var low_roll = mini(chest_roll_a, chest_roll_b)
	updated = CharacterRules.change_numeric_value(updated, "coins", high_roll, 0)
	content_state["chest_opened"] = true
	return {
		"success": true,
		"character": updated,
		"content": content_state,
		"message": "The chest yields %d coin%s and %d reputation." % [high_roll, "" if high_roll == 1 else "s", low_roll],
		"log_lines": ["You crack open the chest and collect its spoils."],
		"reputation_delta": low_roll,
	}

static func _resolve_shrine(character: Dictionary, content: Dictionary) -> Dictionary:
	var updated = character
	var content_state = content.duplicate(true)
	if str(content_state.get("type", "")) != "shrine" or not bool(content_state.get("revealed", false)):
		return _failure(updated, content_state, "There is no shrine to use here.")
	if bool(content_state.get("shrine_used", false)):
		return _failure(updated, content_state, "The shrine has already gone silent.")
	var rules = GameData.get_dungeon_room_content_rules().get("shrine", {})
	var heal_amount = int(rules.get("heal", 4))
	var hp_before = int(updated.get("hp", 0))
	updated["hp"] = mini(int(updated.get("hp_max", 0)), hp_before + heal_amount)
	content_state["shrine_used"] = true
	return {
		"success": true,
		"character": updated,
		"content": content_state,
		"message": "The shrine restores %d HP and grants 1 reputation." % (int(updated.get("hp", 0)) - hp_before),
		"log_lines": ["You draw a little strength from the old shrine."],
		"reputation_delta": int(rules.get("reputation", 1)),
	}

static func _resolve_lore(character: Dictionary, content: Dictionary) -> Dictionary:
	var updated = character
	var content_state = content.duplicate(true)
	if str(content_state.get("type", "")) != "lore" or not bool(content_state.get("revealed", false)):
		return _failure(updated, content_state, "There is no lore to inspect here.")
	if bool(content_state.get("lore_claimed", false)):
		return _failure(updated, content_state, "You already copied the important details.")
	content_state["lore_claimed"] = true
	return {
		"success": true,
		"character": updated,
		"content": content_state,
		"message": "The inscriptions sharpen your understanding of the dungeon. Gain 2 reputation.",
		"log_lines": ["You record useful lore from the segment walls."],
		"reputation_delta": 2,
	}

static func _trigger_trap(character: Dictionary, content: Dictionary, prefix: String) -> Dictionary:
	var updated = character
	var content_state = content.duplicate(true)
	var trap_kind = "chest" if str(content_state.get("type", "")) == "trap_chest" else "default"
	var trap_rules = GameData.get_dungeon_room_content_rules().get("trap_damage", {}).get(trap_kind, {})
	if _character_has_trap_protection(updated):
		content_state["trap_triggered"] = true
		content_state["trap_disarmed"] = true
		return _success(updated, content_state, "%s Your gear or luck spares you from the trap." % prefix)
	updated["hp"] = max(0, int(updated.get("hp", 0)) - int(trap_rules.get("hp", 0)))
	updated = CharacterRules.change_numeric_value(updated, "torches", -int(trap_rules.get("torches", 0)), 0)
	content_state["trap_triggered"] = true
	return {
		"success": true,
		"character": updated,
		"content": content_state,
		"message": "%s The trap deals %d HP damage." % [prefix, int(trap_rules.get("hp", 0))],
		"log_lines": ["A trap is triggered in the segment."],
	}

static func _build_payload_for_type(content_type: String, rules: Dictionary) -> Dictionary:
	match content_type:
		"cache":
			var cache_rules = rules.get("cache_rewards", {})
			return {
				"coins": _pick_int(cache_rules.get("coins", [1])),
				"provisions": _pick_int(cache_rules.get("provisions", [1])),
				"torches": _pick_int(cache_rules.get("torches", [1])),
			}
		_:
			return {}

static func _action(id: String, label: String, effect: String) -> Dictionary:
	return {"id": id, "label": label, "effect": effect}

static func _content_label(content_type: String) -> String:
	match content_type:
		"trap":
			return "a trap"
		"trap_chest":
			return "a trapped chest"
		"cache":
			return "a hidden supply cache"
		"secret":
			return "signs of a secret passage"
		"shrine":
			return "an old shrine"
		"lore":
			return "useful inscriptions"
		"chest":
			return "a chest"
		_:
			return "something useful"

static func _search_has_value(content: Dictionary) -> bool:
	if bool(content.get("searched", false)):
		return false
	if bool(content.get("hidden", false)) and not bool(content.get("revealed", false)):
		return true
	return false

static func _segment_uses_room_table(segment: Dictionary) -> bool:
	var kind = str(segment.get("kind", "room"))
	return kind in ["room", "final_room", "grotto", "organ"]

static func _trap_is_active(content: Dictionary) -> bool:
	return str(content.get("type", "")) in ["trap", "trap_chest"] and not bool(content.get("trap_disarmed", false)) and not bool(content.get("trap_triggered", false))

static func _roll_with_secret_advantage(character: Dictionary, success_on: int) -> Dictionary:
	var first = randi() % 6 + 1
	var best = first
	var race_definition = GameData.find_race_definition(str(character.get("race", "")))
	for tag in race_definition.get("tags", []):
		if str(tag) == "secret_passage_advantage_low":
			best = maxi(first, randi() % 6 + 1)
			break
	return {"roll": best, "success": best >= success_on}

static func _character_negates_chest_trap(character: Dictionary) -> bool:
	var updated = ItemRules.normalize_character_state(character)
	for item in ItemRules.get_equipped_accessories(updated):
		for effect in item.get("effects", []):
			if str(effect.get("type", "")) == "ignore_chest_traps":
				return true
	return false

static func _character_has_trap_protection(character: Dictionary) -> bool:
	var updated = ItemRules.normalize_character_state(character)
	for item in ItemRules.get_equipped_accessories(updated):
		for effect in item.get("effects", []):
			if str(effect.get("type", "")) == "reroll_trap_once":
				return true
			if str(effect.get("type", "")) == "ignore_next_trap":
				return true
	return false

static func _pick_int(values: Array) -> int:
	if values.is_empty():
		return 0
	return int(values[randi() % values.size()])

static func _success(character: Dictionary, content: Dictionary, message: String) -> Dictionary:
	return {
		"success": true,
		"character": character,
		"content": content,
		"message": message,
		"log_lines": [message],
	}

static func _failure(character: Dictionary, content: Dictionary, message: String) -> Dictionary:
	return {
		"success": false,
		"character": character,
		"content": content,
		"message": message,
		"log_lines": [],
	}
