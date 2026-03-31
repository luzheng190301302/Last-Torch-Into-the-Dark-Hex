extends Node
## SessionStore - authoritative runtime session state for world, dungeon, and combat layers.

const ModeController = preload("res://scripts/core/ModeController.gd")
const WorldGoalRules = preload("res://scripts/core/WorldGoalRules.gd")
const ReputationRules = preload("res://scripts/core/ReputationRules.gd")
const NPCService = preload("res://scripts/core/NPCService.gd")
const WorldIntelRules = preload("res://scripts/core/WorldIntelRules.gd")

signal session_reset(session_state: Dictionary)
signal session_changed(session_state: Dictionary)
signal mode_changed(previous_mode: String, new_mode: String)
signal character_changed(character: Dictionary)
signal world_changed(world_state: Dictionary)
signal world_goal_changed(world_goal_state: Dictionary)
signal reputation_changed(reputation_state: Dictionary)
signal npc_state_changed(npc_state: Dictionary)
signal dungeon_changed(dungeon_id: String, dungeon_state: Dictionary)
signal combat_changed(combat_state: Dictionary)
signal active_dungeon_changed(dungeon_id: String)

var _session_state: Dictionary = {}

func _ready() -> void:
	_session_state = _create_empty_session_state()

func reset_session() -> void:
	_replace_state(_create_empty_session_state())
	session_reset.emit(get_session_state())

func is_session_initialized() -> bool:
	return not get_character().is_empty() or not get_world_hex_data().is_empty() or not get_all_dungeons().is_empty()

func get_session_state() -> Dictionary:
	return _session_state.duplicate(true)

func export_session_state() -> Dictionary:
	return get_session_state()

func import_session_state(session_state: Dictionary) -> Dictionary:
	_replace_state(_normalize_session_state(session_state))
	return get_session_state()

func import_legacy_world_save(save_data: Dictionary) -> Dictionary:
	return start_new_world_session(
		save_data.get("character", {}),
		str(save_data.get("climate", "hot")),
		save_data.get("hex_data", {}),
		save_data.get("character", {}).get("position", Vector2i.ZERO)
	)

func start_new_world_session(character: Dictionary, climate: String, hex_data: Dictionary, character_hex: Vector2i) -> Dictionary:
	var new_state = _create_empty_session_state()
	new_state["mode"] = ModeController.MODE_WORLD
	new_state["character"] = character.duplicate(true)
	new_state["world"] = {
		"climate": climate,
		"hex_data": hex_data.duplicate(true),
		"character_hex": character_hex,
		"known_dungeons": [],
		"world_flags": {},
		"world_intel": WorldIntelRules.create_default_world_intel_state(),
	}
	new_state["world_goal"] = WorldGoalRules.create_default_world_goal_state()
	new_state["reputation"] = ReputationRules.create_default_reputation_state()
	new_state["npcs"] = NPCService.create_default_npc_state()
	_replace_state(new_state)
	append_session_log({
		"type": "session_started",
		"mode": ModeController.MODE_WORLD,
		"timestamp": Time.get_unix_time_from_system(),
	})
	return get_session_state()

func set_mode(mode: String, context: Dictionary = {}) -> void:
	var previous_mode = get_mode()
	_session_state = ModeController.transition_session_state(_session_state, mode, context)
	if get_mode() != previous_mode:
		mode_changed.emit(previous_mode, get_mode())
	_emit_session_changed()

func sync_world_state(character: Dictionary, climate: String, hex_data: Dictionary, character_hex: Vector2i) -> void:
	if _session_state.is_empty():
		_session_state = _create_empty_session_state()

	_session_state["character"] = character.duplicate(true)
	var world = _session_state.get("world", {}).duplicate(true)
	world["climate"] = climate
	world["hex_data"] = hex_data.duplicate(true)
	world["character_hex"] = character_hex
	world["known_dungeons"] = world.get("known_dungeons", []).duplicate(true)
	world["world_flags"] = world.get("world_flags", {}).duplicate(true)
	world["world_intel"] = WorldIntelRules.normalize_world_intel_state(world.get("world_intel", {}))
	_session_state["world"] = world
	character_changed.emit(get_character())
	world_changed.emit(get_world_state())
	_emit_session_changed()

func update_character(character: Dictionary) -> void:
	_session_state["character"] = character.duplicate(true)
	character_changed.emit(get_character())
	_emit_session_changed()

func update_world_hex_data(hex_data: Dictionary) -> void:
	var world = _session_state.get("world", {}).duplicate(true)
	world["hex_data"] = hex_data.duplicate(true)
	_session_state["world"] = world
	world_changed.emit(get_world_state())
	_emit_session_changed()

func update_climate(climate: String) -> void:
	var world = _session_state.get("world", {}).duplicate(true)
	world["climate"] = climate
	_session_state["world"] = world
	world_changed.emit(get_world_state())
	_emit_session_changed()

func get_world_goal() -> Dictionary:
	return _session_state.get("world_goal", {}).duplicate(true)

func update_world_goal(world_goal: Dictionary) -> void:
	_session_state["world_goal"] = WorldGoalRules.normalize_world_goal_state(world_goal)
	world_goal_changed.emit(get_world_goal())
	_emit_session_changed()

func get_reputation_state() -> Dictionary:
	return _session_state.get("reputation", {}).duplicate(true)

func update_reputation(reputation: Dictionary) -> void:
	_session_state["reputation"] = ReputationRules.normalize_reputation_state(reputation)
	reputation_changed.emit(get_reputation_state())
	_emit_session_changed()

func adjust_global_reputation(delta: int, source: String = "") -> void:
	update_reputation(ReputationRules.adjust_global_reputation(get_reputation_state(), delta, source))

func adjust_faction_reputation(faction_id: String, delta: int, source: String = "") -> void:
	update_reputation(ReputationRules.adjust_faction_reputation(get_reputation_state(), faction_id, delta, source))

func get_npc_state() -> Dictionary:
	return _session_state.get("npcs", {}).duplicate(true)

func get_all_npcs() -> Dictionary:
	return get_npc_state().get("by_id", {}).duplicate(true)

func get_npc_by_id(npc_id: String) -> Dictionary:
	return NPCService.get_npc(get_npc_state(), npc_id)

func upsert_npc_state(npc: Dictionary) -> void:
	_session_state["npcs"] = NPCService.upsert_npc(get_npc_state(), npc)
	npc_state_changed.emit(get_npc_state())
	_emit_session_changed()

func mark_npc_met(npc_id: String) -> void:
	_session_state["npcs"] = NPCService.mark_met(get_npc_state(), npc_id)
	npc_state_changed.emit(get_npc_state())
	_emit_session_changed()

func get_world_intel() -> Dictionary:
	return get_world_state().get("world_intel", {}).duplicate(true)

func update_world_intel(world_intel: Dictionary) -> void:
	var world = _session_state.get("world", {}).duplicate(true)
	world["world_intel"] = WorldIntelRules.normalize_world_intel_state(world_intel)
	_session_state["world"] = world
	world_changed.emit(get_world_state())
	_emit_session_changed()

func upsert_world_intel_entry(bucket: String, entry: Dictionary, id_key: String = "id") -> void:
	update_world_intel(WorldIntelRules.upsert_entry(get_world_intel(), bucket, entry, id_key))

func append_world_intel_entry(bucket: String, entry: Dictionary) -> void:
	update_world_intel(WorldIntelRules.append_entry(get_world_intel(), bucket, entry))

func add_known_dungeon(lead: Dictionary) -> void:
	var world = _session_state.get("world", {}).duplicate(true)
	var known_dungeons: Array = world.get("known_dungeons", []).duplicate(true)
	var replaced = false
	for i in range(known_dungeons.size()):
		if str(known_dungeons[i].get("id", "")) == str(lead.get("id", "")):
			known_dungeons[i] = lead.duplicate(true)
			replaced = true
			break
	if not replaced:
		known_dungeons.append(lead.duplicate(true))
	world["known_dungeons"] = known_dungeons
	_session_state["world"] = world
	world_changed.emit(get_world_state())
	_emit_session_changed()

func upsert_dungeon_state(dungeon_state: Dictionary) -> void:
	var dungeons = _session_state.get("dungeons", {}).duplicate(true)
	var dungeon_id = str(dungeon_state.get("id", ""))
	dungeons[dungeon_id] = dungeon_state.duplicate(true)
	_session_state["dungeons"] = dungeons
	dungeon_changed.emit(dungeon_id, get_dungeon_state(dungeon_id))
	_emit_session_changed()

func set_active_dungeon(dungeon_id: String) -> void:
	_session_state["active_dungeon_id"] = dungeon_id
	active_dungeon_changed.emit(dungeon_id)
	_emit_session_changed()

func set_combat_state(combat_state: Dictionary) -> void:
	_session_state["combat"] = combat_state.duplicate(true)
	combat_changed.emit(get_combat_state())
	_emit_session_changed()

func append_session_log(entry: Dictionary) -> void:
	var entries: Array = _session_state.get("session_log", []).duplicate(true)
	entries.append(entry.duplicate(true))
	_session_state["session_log"] = entries
	_emit_session_changed()

func get_mode() -> String:
	return str(_session_state.get("mode", ModeController.MODE_WORLD))

func get_character() -> Dictionary:
	return _session_state.get("character", {}).duplicate(true)

func get_world_state() -> Dictionary:
	return _session_state.get("world", {}).duplicate(true)

func get_world_hex_data() -> Dictionary:
	return get_world_state().get("hex_data", {}).duplicate(true)

func get_world_climate() -> String:
	return str(get_world_state().get("climate", "hot"))

func get_character_hex() -> Vector2i:
	var world = get_world_state()
	var stored = world.get("character_hex", Vector2i.ZERO)
	return stored if stored is Vector2i else Vector2i.ZERO

func get_known_dungeons() -> Array:
	return get_world_state().get("known_dungeons", []).duplicate(true)

func get_all_dungeons() -> Dictionary:
	return _session_state.get("dungeons", {}).duplicate(true)

func get_dungeon_state(dungeon_id: String) -> Dictionary:
	return get_all_dungeons().get(dungeon_id, {}).duplicate(true)

func get_active_dungeon_id() -> String:
	return str(_session_state.get("active_dungeon_id", ""))

func get_combat_state() -> Dictionary:
	return _session_state.get("combat", {}).duplicate(true)

func _create_empty_session_state() -> Dictionary:
	return {
		"mode": ModeController.MODE_WORLD,
		"previous_mode": ModeController.MODE_WORLD,
		"mode_context": {},
		"character": {},
		"world": {
			"climate": "hot",
			"hex_data": {},
			"character_hex": Vector2i.ZERO,
			"known_dungeons": [],
			"world_flags": {},
			"world_intel": WorldIntelRules.create_default_world_intel_state(),
		},
		"world_goal": WorldGoalRules.create_default_world_goal_state(),
		"reputation": ReputationRules.create_default_reputation_state(),
		"npcs": NPCService.create_default_npc_state(),
		"dungeons": {},
		"active_dungeon_id": "",
		"combat": {},
		"combat_result": {},
		"session_log": [],
	}

func _normalize_session_state(session_state: Dictionary) -> Dictionary:
	var normalized = _create_empty_session_state()
	if session_state.is_empty():
		return normalized

	normalized["mode"] = ModeController.normalize_mode(str(session_state.get("mode", ModeController.MODE_WORLD)))
	normalized["previous_mode"] = ModeController.normalize_mode(str(session_state.get("previous_mode", normalized["mode"])))
	normalized["mode_context"] = session_state.get("mode_context", {}).duplicate(true)
	normalized["character"] = session_state.get("character", {}).duplicate(true)

	var world = normalized.get("world", {}).duplicate(true)
	var incoming_world = session_state.get("world", {})
	world["climate"] = str(incoming_world.get("climate", "hot"))
	world["hex_data"] = incoming_world.get("hex_data", {}).duplicate(true)
	world["character_hex"] = incoming_world.get("character_hex", Vector2i.ZERO)
	world["known_dungeons"] = incoming_world.get("known_dungeons", []).duplicate(true)
	world["world_flags"] = incoming_world.get("world_flags", {}).duplicate(true)
	world["world_intel"] = WorldIntelRules.normalize_world_intel_state(incoming_world.get("world_intel", {}))
	normalized["world"] = world

	normalized["world_goal"] = WorldGoalRules.normalize_world_goal_state(session_state.get("world_goal", {}))
	normalized["reputation"] = ReputationRules.normalize_reputation_state(session_state.get("reputation", {}))
	normalized["npcs"] = NPCService.normalize_npc_state(session_state.get("npcs", {}))
	normalized["dungeons"] = session_state.get("dungeons", {}).duplicate(true)
	normalized["active_dungeon_id"] = str(session_state.get("active_dungeon_id", ""))
	normalized["combat"] = session_state.get("combat", {}).duplicate(true)
	normalized["combat_result"] = session_state.get("combat_result", {}).duplicate(true)
	normalized["session_log"] = session_state.get("session_log", []).duplicate(true)
	return normalized

func _replace_state(new_state: Dictionary) -> void:
	var previous_mode = get_mode()
	_session_state = new_state.duplicate(true)
	if get_mode() != previous_mode:
		mode_changed.emit(previous_mode, get_mode())
	character_changed.emit(get_character())
	world_changed.emit(get_world_state())
	world_goal_changed.emit(get_world_goal())
	reputation_changed.emit(get_reputation_state())
	npc_state_changed.emit(get_npc_state())
	active_dungeon_changed.emit(get_active_dungeon_id())
	combat_changed.emit(get_combat_state())
	_emit_session_changed()

func _emit_session_changed() -> void:
	session_changed.emit(get_session_state())
