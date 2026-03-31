extends RefCounted
## DungeonStateService - persistent dungeon graph generation and traversal.

const DungeonRules = preload("res://scripts/core/DungeonRules.gd")
const DungeonTableRules = preload("res://scripts/core/DungeonTableRules.gd")
const DungeonContentRules = preload("res://scripts/core/DungeonContentRules.gd")
const CharacterRules = preload("res://scripts/core/CharacterRules.gd")
const ModeController = preload("res://scripts/core/ModeController.gd")
const ItemRules = preload("res://scripts/core/ItemRules.gd")

const EXIT_APPROACH_NORMAL := "normal"
const EXIT_APPROACH_SILENT := "silent"
const EXIT_APPROACH_OPEN_LOCK := "open_lock"
const EXIT_APPROACH_BREAK_DOOR := "break_door"
const EXIT_APPROACH_USE_KEY := "use_key"

const DIRECTION_VECTORS := {
	"N": Vector2i(0, -1),
	"NE": Vector2i(1, -1),
	"E": Vector2i(1, 0),
	"SE": Vector2i(1, 1),
	"S": Vector2i(0, 1),
	"SW": Vector2i(-1, 1),
	"W": Vector2i(-1, 0),
	"NW": Vector2i(-1, -1),
}

const OPPOSITE_DIRECTIONS := {
	"N": "S",
	"NE": "SW",
	"E": "W",
	"SE": "NW",
	"S": "N",
	"SW": "NE",
	"W": "E",
	"NW": "SE",
}

static func create_dungeon_lead(entrance_hex: Vector2i, source_hex: Vector2i, dungeon_type: String, origin: String, linked_location: String = "") -> Dictionary:
	var normalized_type = dungeon_type if dungeon_type != "" else "Cave"
	return {
		"id": _build_dungeon_id(entrance_hex, source_hex, normalized_type),
		"source_hex": source_hex,
		"entrance_hex": entrance_hex,
		"name": DungeonRules.build_dungeon_name(normalized_type),
		"type": normalized_type,
		"status": "discovered",
		"origin": origin,
		"linked_location": linked_location,
		"goal_role": "",
		"sigil_type": "",
		"guardian_id": "",
		"guardian_name": "",
		"boon_id": "",
	}

static func create_dungeon_state(lead: Dictionary) -> Dictionary:
	var dungeon_type = str(lead.get("type", "Cave"))
	var template = DungeonRules.resolve_dungeon_template(dungeon_type)
	var layout = DungeonTableRules.get_initial_layout(dungeon_type)
	var entrance_segment = _build_initial_segment(lead, template, layout)
	var segments := {}
	segments[entrance_segment["id"]] = entrance_segment

	var dungeon_state = {
		"id": str(lead.get("id", _build_dungeon_id(lead.get("entrance_hex", Vector2i.ZERO), lead.get("source_hex", Vector2i.ZERO), dungeon_type))),
		"name": str(lead.get("name", DungeonRules.build_dungeon_name(dungeon_type))),
		"type": dungeon_type,
		"template": template,
		"entrance_hex": lead.get("entrance_hex", Vector2i.ZERO),
		"source_hex": lead.get("source_hex", Vector2i.ZERO),
		"status": "active",
		"origin": str(lead.get("origin", "")),
		"linked_location": str(lead.get("linked_location", "")),
		"goal_role": str(lead.get("goal_role", "")),
		"sigil_type": str(lead.get("sigil_type", "")),
		"guardian_id": str(lead.get("guardian_id", "")),
		"guardian_name": str(lead.get("guardian_name", "")),
		"boon_id": str(lead.get("boon_id", "")),
		"sigil_claimed": false,
		"current_segment_id": entrance_segment["id"],
		"current_depth": 1,
		"segments": segments,
		"visited_order": [entrance_segment["id"]],
		"keys": 0,
		"master_key_used": false,
		"broken_doors": [],
		"boss_defeated": false,
		"completed": false,
		"faction_state": {},
		"temporary_effects": [],
		"special_counters": {"large_organs": 0},
		"grave_guidance": {
			"question_used": false,
			"question_kind": "",
			"treasure_exit_id": "",
			"treasure_seeded": false,
			"final_exit_id": "",
			"key_exit_id": "",
			"key_seeded": false,
		},
		"log": [
			{"type": "enter", "text": "You enter %s." % str(lead.get("name", dungeon_type))}
		],
	}

	dungeon_state = _ensure_segment_encounter(dungeon_state, entrance_segment["id"])
	dungeon_state = _ensure_segment_content(dungeon_state, entrance_segment["id"])
	return dungeon_state

static func add_known_dungeon(world_state: Dictionary, lead: Dictionary) -> Dictionary:
	var updated = world_state.duplicate(true)
	var known_dungeons: Array = updated.get("known_dungeons", []).duplicate(true)
	var replaced = false
	for i in range(known_dungeons.size()):
		if str(known_dungeons[i].get("id", "")) == str(lead.get("id", "")):
			known_dungeons[i] = lead.duplicate(true)
			replaced = true
			break
	if not replaced:
		known_dungeons.append(lead.duplicate(true))
	updated["known_dungeons"] = known_dungeons
	return updated

static func upsert_dungeon(session_state: Dictionary, dungeon_state: Dictionary) -> Dictionary:
	var updated = session_state.duplicate(true)
	var dungeons = updated.get("dungeons", {}).duplicate(true)
	dungeons[str(dungeon_state.get("id", ""))] = dungeon_state.duplicate(true)
	updated["dungeons"] = dungeons
	return updated

static func enter_dungeon(session_state: Dictionary, dungeon_id: String) -> Dictionary:
	var updated = session_state.duplicate(true)
	var dungeons = updated.get("dungeons", {})
	if not dungeons.has(dungeon_id):
		return updated
	updated["active_dungeon_id"] = dungeon_id
	return ModeController.transition_session_state(updated, ModeController.MODE_DUNGEON, {"active_dungeon_id": dungeon_id})

static func leave_dungeon(session_state: Dictionary) -> Dictionary:
	var updated = session_state.duplicate(true)
	updated["combat"] = {}
	return ModeController.transition_session_state(updated, ModeController.MODE_WORLD, {"active_dungeon_id": str(updated.get("active_dungeon_id", ""))})

static func can_leave_current_segment(dungeon_state: Dictionary) -> bool:
	var path = _get_path_to_entrance_ids(dungeon_state)
	if path.is_empty():
		return false
	var segments = dungeon_state.get("segments", {})
	for segment_id in path:
		var segment = segments.get(segment_id, {})
		if segment.is_empty() or not _segment_is_empty(segment):
			return false
	return true

static func prepare_leave_dungeon(dungeon_state: Dictionary) -> Dictionary:
	var updated = dungeon_state.duplicate(true)
	var entrance_segment_id = _get_entrance_segment_id(updated)
	if entrance_segment_id == "":
		return updated
	updated = set_current_segment(updated, entrance_segment_id)
	updated["status"] = "completed" if bool(updated.get("completed", false)) else "discovered"
	return append_dungeon_log(updated, {"type": "leave", "text": "You leave the dungeon and return to the world."})

static func get_current_segment(dungeon_state: Dictionary) -> Dictionary:
	var current_id = str(dungeon_state.get("current_segment_id", ""))
	return dungeon_state.get("segments", {}).get(current_id, {}).duplicate(true)

static func get_available_exits(dungeon_state: Dictionary) -> Array:
	return get_current_segment(dungeon_state).get("exits", []).duplicate(true)

static func get_current_exit_action_groups(dungeon_state: Dictionary, character: Dictionary) -> Array:
	var segment = get_current_segment(dungeon_state)
	if segment.is_empty():
		return []
	var encounter_active = not bool(segment.get("encounter", {}).get("cleared", true))
	var action_groups: Array = []
	for exit_data in segment.get("exits", []):
		action_groups.append(_build_exit_action_group(dungeon_state, segment, exit_data, character, encounter_active))
	return action_groups

static func set_current_segment(dungeon_state: Dictionary, segment_id: String) -> Dictionary:
	var updated = dungeon_state.duplicate(true)
	var segments = updated.get("segments", {}).duplicate(true)
	if segments.has(segment_id):
		var segment = segments.get(segment_id, {}).duplicate(true)
		var flags = segment.get("flags", {}).duplicate(true)
		flags["visited"] = true
		segment["flags"] = flags
		segments[segment_id] = segment
		updated["segments"] = segments
		updated["current_segment_id"] = segment_id
		updated["current_depth"] = int(segment.get("depth", updated.get("current_depth", 1)))
		var visited_order: Array = updated.get("visited_order", []).duplicate(true)
		if not visited_order.has(segment_id):
			visited_order.append(segment_id)
		updated["visited_order"] = visited_order
		updated = _ensure_segment_content(updated, segment_id)
	return updated

static func append_dungeon_log(dungeon_state: Dictionary, entry: Dictionary) -> Dictionary:
	var updated = dungeon_state.duplicate(true)
	var entries: Array = updated.get("log", []).duplicate(true)
	entries.append(entry.duplicate(true))
	updated["log"] = entries
	return updated

static func traverse_exit(dungeon_state: Dictionary, exit_id: String) -> Dictionary:
	var updated = dungeon_state.duplicate(true)
	var segments = updated.get("segments", {}).duplicate(true)
	var current_id = str(updated.get("current_segment_id", "seg_0"))
	var current_segment = segments.get(current_id, {}).duplicate(true)
	if current_segment.is_empty():
		return {"dungeon_state": dungeon_state, "status_text": "No current segment.", "combat_monsters": []}

	var exit_index = _find_exit_index(current_segment.get("exits", []), exit_id)
	if exit_index == -1:
		return {"dungeon_state": dungeon_state, "status_text": "That path is not available.", "combat_monsters": []}

	var exit_data = current_segment.get("exits", [])[exit_index].duplicate(true)
	var target_segment_id = str(exit_data.get("target_segment_id", ""))
	if target_segment_id == "":
		var generation = _generate_segment_from_exit(updated, current_segment, exit_data)
		updated = generation.get("dungeon_state", updated)
		segments = updated.get("segments", {}).duplicate(true)
		current_segment = segments.get(current_id, {}).duplicate(true)
		target_segment_id = str(generation.get("target_segment_id", ""))

	if target_segment_id == "":
		return {"dungeon_state": updated, "status_text": "This way leads nowhere.", "combat_monsters": []}

	updated = set_current_segment(updated, target_segment_id)
	updated = _promote_dead_end_to_final_room_if_needed(updated, target_segment_id)
	updated = _ensure_segment_encounter(updated, target_segment_id)
	updated = _ensure_segment_content(updated, target_segment_id)

	var entered_segment = updated.get("segments", {}).get(target_segment_id, {})
	var encounter = entered_segment.get("encounter", {})
	var monsters = encounter.get("monsters", []).duplicate(true) if not bool(encounter.get("cleared", false)) else []

	updated = append_dungeon_log(updated, {
		"type": "move",
		"text": "You move into %s." % str(entered_segment.get("title", "the next segment"))
	})

	return {
		"dungeon_state": updated,
		"entered_segment": entered_segment.duplicate(true),
		"combat_monsters": monsters,
		"status_text": "Moved to %s." % str(entered_segment.get("title", "the next segment")),
	}

static func resolve_segment_combat(dungeon_state: Dictionary, segment_id: String, result_type: String) -> Dictionary:
	var updated = dungeon_state.duplicate(true)
	var segments = updated.get("segments", {}).duplicate(true)
	if not segments.has(segment_id):
		return updated

	var segment = segments.get(segment_id, {}).duplicate(true)
	var encounter = segment.get("encounter", {}).duplicate(true)
	if result_type == "victory":
		encounter["cleared"] = true
		encounter["monsters"] = []
		segment["encounter"] = encounter
		if bool(segment.get("flags", {}).get("is_final_room", false)):
			updated["boss_defeated"] = true
			updated["completed"] = true
			updated["status"] = "completed"
			segment["boss_reputation_reward"] = (randi() % 6 + 1) + (randi() % 6 + 1)
		segments[segment_id] = segment
		updated["segments"] = segments
		updated = append_dungeon_log(updated, {"type": "combat", "text": "You cleared %s." % str(segment.get("title", "the segment"))})
		if bool(segment.get("flags", {}).get("is_final_room", false)):
			updated = append_dungeon_log(updated, {"type": "completion", "text": "The dungeon objective has been completed."})
			updated = append_dungeon_log(updated, {"type": "reputation", "text": "Defeating the dungeon boss earns you %d reputation." % int(segment.get("boss_reputation_reward", 0))})
	elif result_type == "escaped":
		updated = append_dungeon_log(updated, {"type": "combat", "text": "You escaped from %s." % str(segment.get("title", "the segment"))})
	return updated

static func get_current_segment_content_summary(dungeon_state: Dictionary) -> String:
	var segment = get_current_segment(dungeon_state)
	if segment.is_empty():
		return ""
	return DungeonContentRules.summarize_content(segment)

static func get_grave_guidance_questions(dungeon_state: Dictionary) -> Array:
	var segment = get_current_segment(dungeon_state)
	if segment.is_empty() or not bool(segment.get("flags", {}).get("is_entrance", false)):
		return []
	return [
		{"id": "treasure", "label": "Ask where wealth lies buried"},
		{"id": "final_room", "label": "Ask where the keeper waits"},
		{"id": "key_point", "label": "Ask what hidden turning matters"},
	]

static func resolve_grave_guidance_question(dungeon_state: Dictionary, question_id: String) -> Dictionary:
	var updated = dungeon_state.duplicate(true)
	var segment = get_current_segment(updated)
	if segment.is_empty() or not bool(segment.get("flags", {}).get("is_entrance", false)):
		return {
			"success": false,
			"dungeon_state": updated,
			"message": "The dead will not answer from here.",
		}
	var forward_exits: Array = []
	for exit_data in segment.get("exits", []):
		if bool(exit_data.get("is_back", false)):
			continue
		forward_exits.append(exit_data.duplicate(true))
	if forward_exits.is_empty():
		return {
			"success": false,
			"dungeon_state": updated,
			"message": "No living path lies ahead for the dead to name.",
		}
	var chosen_exit: Dictionary = forward_exits[randi() % forward_exits.size()].duplicate(true)
	var guidance: Dictionary = updated.get("grave_guidance", {}).duplicate(true)
	guidance["question_used"] = true
	guidance["question_kind"] = question_id
	var answer := ""
	match question_id:
		"treasure":
			guidance["treasure_exit_id"] = str(chosen_exit.get("id", ""))
			answer = "The whisper gathers around the %s.\n\nNot the proudest path, but the heavier one.\n\nFollow it, and the first chamber that truly yields will hold a chest under dust and waiting hands." % _grave_exit_phrase(chosen_exit)
		"final_room":
			guidance["final_exit_id"] = str(chosen_exit.get("id", ""))
			answer = "The dead grow colder when they name the %s.\n\nGo that way whenever the stone offers to fall deeper.\n\nThe keeper does not wait beside the threshold. It waits below." % _grave_exit_phrase(chosen_exit)
		"key_point":
			guidance["key_exit_id"] = str(chosen_exit.get("id", ""))
			answer = "A thin choir leans toward the %s.\n\nThere the mortar remembers a seam.\n\nSearch that way before you hurry too far, and you will find a hidden turning that matters." % _grave_exit_phrase(chosen_exit)
		_:
			return {
				"success": false,
				"dungeon_state": updated,
				"message": "The dead do not understand that question.",
			}
	updated["grave_guidance"] = guidance
	updated = append_dungeon_log(updated, {
		"type": "grave_guidance",
		"text": "At the entrance, the dead whisper of the %s." % _grave_exit_phrase(chosen_exit),
	})
	return {
		"success": true,
		"dungeon_state": updated,
		"message": answer,
		"question_id": question_id,
	}

static func get_rift_link_target_choices(dungeon_state: Dictionary) -> Array:
	var current_segment = get_current_segment(dungeon_state)
	if current_segment.is_empty():
		return []
	var current_id = str(current_segment.get("id", ""))
	if current_id == "" or bool(current_segment.get("flags", {}).get("is_entrance", false)):
		return []
	var current_branch = _get_branch_root_child_id(dungeon_state, current_id)
	if current_branch == "":
		return []
	var segments: Dictionary = dungeon_state.get("segments", {})
	var visited_order: Array = dungeon_state.get("visited_order", []).duplicate(true)
	var choices: Array = []
	for segment_id_variant in visited_order:
		var segment_id = str(segment_id_variant)
		if segment_id == "" or segment_id == current_id or not segments.has(segment_id):
			continue
		var candidate = segments.get(segment_id, {}).duplicate(true)
		if candidate.is_empty():
			continue
		var candidate_branch = _get_branch_root_child_id(dungeon_state, segment_id)
		if candidate_branch == "" or candidate_branch == current_branch:
			continue
		if _segments_have_rift_link(dungeon_state, current_id, segment_id):
			continue
		choices.append({
			"id": segment_id,
			"label": "Fold toward %s" % str(candidate.get("title", "another branch")),
			"summary": "Depth %d  |  %s" % [int(candidate.get("depth", 1)), _describe_segment_for_rift(candidate)],
		})
	return choices

static func create_rift_link(dungeon_state: Dictionary, target_segment_id: String) -> Dictionary:
	var updated = dungeon_state.duplicate(true)
	var current_segment = get_current_segment(updated)
	if current_segment.is_empty():
		return {
			"success": false,
			"dungeon_state": updated,
			"message": "There is no current segment to bend toward another branch.",
		}
	var current_id = str(current_segment.get("id", ""))
	var segments: Dictionary = updated.get("segments", {}).duplicate(true)
	if target_segment_id.strip_edges() == "" or not segments.has(target_segment_id):
		return {
			"success": false,
			"dungeon_state": updated,
			"message": "That branch cannot be reached through the Rift Sigil.",
		}
	if _segments_have_rift_link(updated, current_id, target_segment_id):
		return {
			"success": false,
			"dungeon_state": updated,
			"message": "A folded path already joins those branches.",
		}
	var valid = false
	for choice in get_rift_link_target_choices(updated):
		if str(choice.get("id", "")) == target_segment_id:
			valid = true
			break
	if not valid:
		return {
			"success": false,
			"dungeon_state": updated,
			"message": "The Rift Sigil cannot bridge those rooms from here.",
		}

	var target_segment = segments.get(target_segment_id, {}).duplicate(true)
	var current_exits: Array = current_segment.get("exits", []).duplicate(true)
	var target_exits: Array = target_segment.get("exits", []).duplicate(true)
	var current_direction = _allocate_secret_direction(current_exits)
	var target_direction = _allocate_secret_direction(target_exits)
	current_exits.append(_normalize_exit_data({
		"id": "%s_rift_%d" % [current_id, current_exits.size() + 1],
		"direction": current_direction,
		"target_segment_id": target_segment_id,
		"label": "Folded Path",
		"generated": true,
		"is_back": false,
		"is_rift_link": true,
		"has_door": false,
		"locked": false,
	}, str(current_segment.get("kind", "room")), str(updated.get("type", ""))))
	target_exits.append(_normalize_exit_data({
		"id": "%s_rift_%d" % [target_segment_id, target_exits.size() + 1],
		"direction": target_direction,
		"target_segment_id": current_id,
		"label": "Folded Path",
		"generated": true,
		"is_back": false,
		"is_rift_link": true,
		"has_door": false,
		"locked": false,
	}, str(target_segment.get("kind", "room")), str(updated.get("type", ""))))
	current_segment["exits"] = current_exits
	target_segment["exits"] = target_exits
	segments[current_id] = current_segment
	segments[target_segment_id] = target_segment
	updated["segments"] = segments
	updated = append_dungeon_log(updated, {
		"type": "rift_link",
		"text": "The Rift Sigil folds a path from %s to %s." % [
			str(current_segment.get("title", "this branch")),
			str(target_segment.get("title", "another branch"))
		],
	})
	return {
		"success": true,
		"dungeon_state": updated,
		"message": "Space kinks between %s and %s.\n\nA folded path now joins the branches." % [
			str(current_segment.get("title", "this branch")),
			str(target_segment.get("title", "another branch"))
		],
		"status_text": "The Rift Sigil folds a new path between distant branches.",
	}

static func get_current_segment_actions(dungeon_state: Dictionary, character: Dictionary) -> Array:
	var segment = get_current_segment(dungeon_state)
	if segment.is_empty():
		return []
	return DungeonContentRules.get_segment_actions(dungeon_state, segment, character)

static func resolve_current_segment_action(dungeon_state: Dictionary, character: Dictionary, action_id: String) -> Dictionary:
	var updated_dungeon = dungeon_state.duplicate(true)
	var segment_id = str(updated_dungeon.get("current_segment_id", ""))
	if segment_id == "":
		return {
			"success": false,
			"dungeon_state": updated_dungeon,
			"character": character,
			"message": "There is no active dungeon segment.",
		}
	var segments = updated_dungeon.get("segments", {}).duplicate(true)
	if not segments.has(segment_id):
		return {
			"success": false,
			"dungeon_state": updated_dungeon,
			"character": character,
			"message": "That dungeon segment could not be found.",
		}
	var segment = segments.get(segment_id, {}).duplicate(true)
	var resolution = DungeonContentRules.resolve_action(updated_dungeon, segment, character, action_id)
	segment["content"] = DungeonContentRules.normalize_content_state(resolution.get("content", segment.get("content", {})))
	if bool(resolution.get("reveal_secret_exit", false)):
		segment = _add_secret_exit(segment)
	segments[segment_id] = segment
	updated_dungeon["segments"] = segments
	for line in resolution.get("log_lines", []):
		updated_dungeon = append_dungeon_log(updated_dungeon, {
			"type": "segment_action",
			"text": str(line),
		})
	return {
		"success": bool(resolution.get("success", false)),
		"dungeon_state": updated_dungeon,
		"character": resolution.get("character", character),
		"message": str(resolution.get("message", "")),
		"reputation_delta": int(resolution.get("reputation_delta", 0)),
	}

static func resolve_exit_action(dungeon_state: Dictionary, character: Dictionary, exit_id: String, approach: String) -> Dictionary:
	var updated_dungeon = dungeon_state.duplicate(true)
	var updated_character = ItemRules.normalize_character_state(character)
	var current_segment_id = str(updated_dungeon.get("current_segment_id", ""))
	if current_segment_id == "":
		return _exit_failure(updated_dungeon, updated_character, "There is no active dungeon segment.")

	var segments = updated_dungeon.get("segments", {}).duplicate(true)
	if not segments.has(current_segment_id):
		return _exit_failure(updated_dungeon, updated_character, "The current segment could not be found.")

	var current_segment = segments.get(current_segment_id, {}).duplicate(true)
	var encounter_active = not bool(current_segment.get("encounter", {}).get("cleared", true))
	var exit_index = _find_exit_index(current_segment.get("exits", []), exit_id)
	if exit_index == -1:
		return _exit_failure(updated_dungeon, updated_character, "That path is not available.")

	var exit_data = current_segment.get("exits", [])[exit_index].duplicate(true)
	var is_back = bool(exit_data.get("is_back", false))
	if encounter_active and not is_back:
		return _exit_failure(updated_dungeon, updated_character, "Enemies block that way. Clear the room or retreat first.")

	if not is_back and bool(exit_data.get("has_door", false)) and bool(exit_data.get("locked", false)):
		if approach not in [EXIT_APPROACH_OPEN_LOCK, EXIT_APPROACH_BREAK_DOOR, EXIT_APPROACH_USE_KEY]:
			return _exit_failure(updated_dungeon, updated_character, "That door is locked.")
	if not bool(exit_data.get("has_door", false)) and approach in [EXIT_APPROACH_OPEN_LOCK, EXIT_APPROACH_BREAK_DOOR, EXIT_APPROACH_USE_KEY]:
		return _exit_failure(updated_dungeon, updated_character, "There is no door to manipulate there.")

	var generation = {}
	if str(exit_data.get("target_segment_id", "")) == "":
		generation = _generate_segment_from_exit(updated_dungeon, current_segment, exit_data)
		updated_dungeon = generation.get("dungeon_state", updated_dungeon)
		segments = updated_dungeon.get("segments", {}).duplicate(true)
		current_segment = segments.get(current_segment_id, {}).duplicate(true)
		exit_index = _find_exit_index(current_segment.get("exits", []), exit_id)
		if exit_index == -1:
			return _exit_failure(updated_dungeon, updated_character, "That path collapses before you can use it.")
		exit_data = current_segment.get("exits", [])[exit_index].duplicate(true)

	var target_segment_id = str(exit_data.get("target_segment_id", ""))
	if target_segment_id == "":
		return _exit_failure(updated_dungeon, updated_character, "This way leads nowhere.")

	var target_segment = segments.get(target_segment_id, {}).duplicate(true)
	var combat_context := {
		"door_broken": str(exit_data.get("door_state", "")) == "broken",
		"silent_entry_succeeded": false,
		"trap_triggered_on_entry": false,
	}
	var log_lines: Array[String] = []

	match approach:
		EXIT_APPROACH_OPEN_LOCK:
			var open_lock_result = _resolve_open_lock(updated_dungeon, updated_character, current_segment, exit_data)
			if not bool(open_lock_result.get("success", false)):
				return _exit_failure(
					open_lock_result.get("dungeon_state", updated_dungeon),
					open_lock_result.get("character", updated_character),
					str(open_lock_result.get("message", "You cannot open that lock."))
				)
			updated_dungeon = open_lock_result.get("dungeon_state", updated_dungeon)
			updated_character = open_lock_result.get("character", updated_character)
			segments = updated_dungeon.get("segments", {}).duplicate(true)
			current_segment = segments.get(current_segment_id, {}).duplicate(true)
			exit_index = _find_exit_index(current_segment.get("exits", []), exit_id)
			exit_data = current_segment.get("exits", [])[exit_index].duplicate(true)
			log_lines.append_array(open_lock_result.get("log_lines", []))
		EXIT_APPROACH_BREAK_DOOR:
			var break_result = _resolve_break_door(updated_dungeon, updated_character, current_segment, exit_data)
			if not bool(break_result.get("success", false)):
				return _exit_failure(
					break_result.get("dungeon_state", updated_dungeon),
					break_result.get("character", updated_character),
					str(break_result.get("message", "You cannot break that door."))
				)
			updated_dungeon = break_result.get("dungeon_state", updated_dungeon)
			updated_character = break_result.get("character", updated_character)
			segments = updated_dungeon.get("segments", {}).duplicate(true)
			current_segment = segments.get(current_segment_id, {}).duplicate(true)
			exit_index = _find_exit_index(current_segment.get("exits", []), exit_id)
			exit_data = current_segment.get("exits", [])[exit_index].duplicate(true)
			combat_context["door_broken"] = true
			log_lines.append_array(break_result.get("log_lines", []))
		EXIT_APPROACH_USE_KEY:
			var key_result = _resolve_use_key(updated_dungeon, updated_character, current_segment, exit_data)
			if not bool(key_result.get("success", false)):
				return _exit_failure(
					key_result.get("dungeon_state", updated_dungeon),
					key_result.get("character", updated_character),
					str(key_result.get("message", "You cannot use a key here."))
				)
			updated_dungeon = key_result.get("dungeon_state", updated_dungeon)
			updated_character = key_result.get("character", updated_character)
			segments = updated_dungeon.get("segments", {}).duplicate(true)
			current_segment = segments.get(current_segment_id, {}).duplicate(true)
			exit_index = _find_exit_index(current_segment.get("exits", []), exit_id)
			exit_data = current_segment.get("exits", [])[exit_index].duplicate(true)
			log_lines.append_array(key_result.get("log_lines", []))
		_:
			pass

	if bool(exit_data.get("has_door", false)) and str(exit_data.get("door_state", "closed")) == "closed":
		updated_dungeon = _update_connection_door_state(updated_dungeon, current_segment_id, exit_id, "open", false)
		segments = updated_dungeon.get("segments", {}).duplicate(true)
		current_segment = segments.get(current_segment_id, {}).duplicate(true)
		exit_index = _find_exit_index(current_segment.get("exits", []), exit_id)
		exit_data = current_segment.get("exits", [])[exit_index].duplicate(true)
		log_lines.append("You open the %s." % _describe_door(exit_data))

	updated_dungeon = set_current_segment(updated_dungeon, target_segment_id)
	updated_dungeon = _promote_dead_end_to_final_room_if_needed(updated_dungeon, target_segment_id)
	updated_dungeon = _ensure_segment_encounter(updated_dungeon, target_segment_id)
	updated_dungeon = _ensure_segment_content(updated_dungeon, target_segment_id)

	segments = updated_dungeon.get("segments", {}).duplicate(true)
	target_segment = segments.get(target_segment_id, {}).duplicate(true)
	var encounter = target_segment.get("encounter", {})
	var monsters = encounter.get("monsters", []).duplicate(true) if not bool(encounter.get("cleared", false)) else []

	if approach == EXIT_APPROACH_SILENT:
		var silent_result = _resolve_move_silently(updated_dungeon, updated_character, target_segment, monsters)
		if not bool(silent_result.get("success", false)):
			return _exit_failure(
				silent_result.get("dungeon_state", updated_dungeon),
				silent_result.get("character", updated_character),
				str(silent_result.get("message", "You fail to move silently."))
			)
		updated_dungeon = silent_result.get("dungeon_state", updated_dungeon)
		updated_character = silent_result.get("character", updated_character)
		combat_context["silent_entry_succeeded"] = bool(silent_result.get("silent_entry_succeeded", false))
		log_lines.append_array(silent_result.get("log_lines", []))

	updated_dungeon = append_dungeon_log(updated_dungeon, {
		"type": "move",
		"text": "You move into %s." % str(target_segment.get("title", "the next segment"))
	})
	for line in log_lines:
		updated_dungeon = append_dungeon_log(updated_dungeon, {"type": "door", "text": str(line)})

	return {
		"success": true,
		"dungeon_state": updated_dungeon,
		"character": updated_character,
		"entered_segment": target_segment.duplicate(true),
		"combat_monsters": monsters,
		"combat_context": combat_context,
		"status_text": _build_exit_status_text(target_segment, approach, combat_context, monsters),
	}

static func _build_exit_action_group(dungeon_state: Dictionary, segment: Dictionary, exit_data: Dictionary, character: Dictionary, encounter_active: bool) -> Dictionary:
	var dungeon_type = str(dungeon_state.get("type", "Dungeon"))
	var normalized_exit = _normalize_exit_data(exit_data, str(segment.get("kind", "room")), dungeon_type)
	var is_back = bool(normalized_exit.get("is_back", false))
	var known_target = str(normalized_exit.get("target_segment_id", ""))
	var exit_kind = "Retreat" if is_back else ("Secret Passage" if bool(normalized_exit.get("is_secret", false)) else "Advance")
	var heading = "%s  |  %s%s" % [
		exit_kind,
		str(normalized_exit.get("label", "Passage")),
		" (known)" if known_target != "" and not is_back else ""
	]
	var hint_parts: Array[String] = []
	if bool(normalized_exit.get("has_door", false)):
		var door_state = str(normalized_exit.get("door_state", "closed"))
		var door_text = "broken door" if door_state == "broken" else ("open door" if door_state == "open" else "closed door")
		if bool(normalized_exit.get("locked", false)):
			door_text = "locked %s" % door_text
		hint_parts.append(door_text.capitalize())
	if bool(normalized_exit.get("is_secret", false)):
		hint_parts.append("Hidden route")
	if is_back:
		hint_parts.append("Leads toward the entrance")

	var actions: Array = []
	var forward_blocked = encounter_active and not is_back
	if is_back:
		actions.append(_build_exit_action(normalized_exit, EXIT_APPROACH_NORMAL, "Backtrack", false, ""))
	else:
		if bool(normalized_exit.get("has_door", false)) and bool(normalized_exit.get("locked", false)):
			if _character_can_use_dungeon_key(character, dungeon_state):
				actions.append(_build_exit_action(normalized_exit, EXIT_APPROACH_USE_KEY, "Use Key", forward_blocked, "Clear the room before moving on."))
			var lockpick_cost = "" if _character_has_tag(character, "open_lock_without_torch") else " (-1 Torch)"
			var lockpick_reason = "Clear the room before moving on." if forward_blocked else ""
			if not _character_has_tag(character, "open_lock_without_torch") and int(character.get("torches", 0)) <= 0:
				lockpick_reason = "You need 1 torch to open locks."
			actions.append(_build_exit_action(normalized_exit, EXIT_APPROACH_OPEN_LOCK, "Open Lock%s" % lockpick_cost, forward_blocked or (lockpick_reason != "" and not forward_blocked), lockpick_reason))
			actions.append(_build_exit_action(normalized_exit, EXIT_APPROACH_BREAK_DOOR, "Break Door", forward_blocked, "Clear the room before moving on." if forward_blocked else ""))
		else:
			var primary_label = "Advance"
			if bool(normalized_exit.get("has_door", false)):
				primary_label = "Open And Enter" if str(normalized_exit.get("door_state", "closed")) != "broken" else "Move Through Broken Door"
			actions.append(_build_exit_action(normalized_exit, EXIT_APPROACH_NORMAL, primary_label, forward_blocked, "Clear the room before moving on." if forward_blocked else ""))
			var silent_reason = ""
			var silent_disabled = forward_blocked
			var allow_silent = true
			if _character_disables_move_silently(character):
				silent_disabled = true
				silent_reason = "Your current gear makes too much noise."
			elif bool(normalized_exit.get("is_secret", false)):
				silent_disabled = true
				silent_reason = "Secret passages are already concealed routes."
			elif known_target != "":
				var target_segment = dungeon_state.get("segments", {}).get(known_target, {})
				if bool(target_segment.get("flags", {}).get("is_final_room", false)):
					silent_disabled = true
					silent_reason = "You cannot move silently in the boss room."
				elif _segment_is_known_clear(target_segment):
					allow_silent = false
			if int(character.get("torches", 0)) <= 0 and not silent_disabled:
				silent_disabled = true
				silent_reason = "You need 1 torch to move silently."
			if allow_silent:
				actions.append(_build_exit_action(normalized_exit, EXIT_APPROACH_SILENT, "Move Silently (-1 Torch)", silent_disabled, silent_reason if silent_reason != "" else ("Clear the room before moving on." if forward_blocked else "")))

	return {
		"exit_id": str(normalized_exit.get("id", "")),
		"is_back": is_back,
		"heading": heading,
		"hint": "" if hint_parts.is_empty() else "  |  ".join(hint_parts),
		"actions": actions,
	}

static func _build_exit_action(exit_data: Dictionary, approach: String, label_text: String, disabled: bool, disabled_reason: String) -> Dictionary:
	return {
		"exit_id": str(exit_data.get("id", "")),
		"approach": approach,
		"label": label_text,
		"disabled": disabled,
		"disabled_reason": disabled_reason,
	}

static func _resolve_open_lock(dungeon_state: Dictionary, character: Dictionary, current_segment: Dictionary, exit_data: Dictionary) -> Dictionary:
	var updated_character = ItemRules.normalize_character_state(character)
	if not bool(exit_data.get("has_door", false)) or not bool(exit_data.get("locked", false)):
		return {"success": false, "dungeon_state": dungeon_state, "character": updated_character, "message": "That door is not locked."}
	var log_lines: Array[String] = []
	if not _character_has_tag(updated_character, "open_lock_without_torch"):
		if int(updated_character.get("torches", 0)) <= 0:
			return {"success": false, "dungeon_state": dungeon_state, "character": updated_character, "message": "You need 1 torch to open this lock."}
		updated_character = CharacterRules.change_numeric_value(updated_character, "torches", -1, 0)
		log_lines.append("You spend 1 torch to open the lock.")
	else:
		log_lines.append("Your training lets you open the lock without spending a torch.")
	var updated_dungeon = _update_connection_door_state(dungeon_state, str(current_segment.get("id", "")), str(exit_data.get("id", "")), "open", false)
	log_lines.append("You unlock the %s." % _describe_door(exit_data))
	return {"success": true, "dungeon_state": updated_dungeon, "character": updated_character, "log_lines": log_lines}

static func _resolve_break_door(dungeon_state: Dictionary, character: Dictionary, current_segment: Dictionary, exit_data: Dictionary) -> Dictionary:
	var updated_character = ItemRules.normalize_character_state(character)
	if not bool(exit_data.get("has_door", false)):
		return {"success": false, "dungeon_state": dungeon_state, "character": updated_character, "message": "There is no door to break."}
	var updated_dungeon = _update_connection_door_state(dungeon_state, str(current_segment.get("id", "")), str(exit_data.get("id", "")), "broken", false)
	updated_dungeon = _register_broken_connection(updated_dungeon, str(current_segment.get("id", "")), str(exit_data.get("target_segment_id", "")))
	var log_lines: Array[String] = ["You smash through the %s." % _describe_door(exit_data)]
	if _character_has_tag(updated_character, "break_door_gain_torch_on_6"):
		var torch_roll = randi() % 6 + 1
		if torch_roll == 6:
			updated_character = CharacterRules.change_numeric_value(updated_character, "torches", 1, 0)
			log_lines.append("You salvage 1 torch from the wreckage.")
	return {"success": true, "dungeon_state": updated_dungeon, "character": updated_character, "log_lines": log_lines}

static func _resolve_use_key(dungeon_state: Dictionary, character: Dictionary, current_segment: Dictionary, exit_data: Dictionary) -> Dictionary:
	var updated_dungeon = dungeon_state.duplicate(true)
	var updated_character = ItemRules.normalize_character_state(character)
	if not bool(exit_data.get("has_door", false)) or not bool(exit_data.get("locked", false)):
		return {"success": false, "dungeon_state": updated_dungeon, "character": updated_character, "message": "That door is not locked."}
	var log_lines: Array[String] = []
	if _character_has_effect_type(updated_character, "master_key"):
		updated_dungeon["master_key_used"] = true
		log_lines.append("The Master Key opens the way without being consumed.")
	elif int(updated_dungeon.get("keys", 0)) > 0:
		updated_dungeon["keys"] = int(updated_dungeon.get("keys", 0)) - 1
		log_lines.append("You spend 1 dungeon key.")
	else:
		return {"success": false, "dungeon_state": updated_dungeon, "character": updated_character, "message": "You do not have a usable key."}
	updated_dungeon = _update_connection_door_state(updated_dungeon, str(current_segment.get("id", "")), str(exit_data.get("id", "")), "open", false)
	log_lines.append("You unlock the %s." % _describe_door(exit_data))
	return {"success": true, "dungeon_state": updated_dungeon, "character": updated_character, "log_lines": log_lines}

static func _resolve_move_silently(dungeon_state: Dictionary, character: Dictionary, target_segment: Dictionary, monsters: Array) -> Dictionary:
	var updated_character = ItemRules.normalize_character_state(character)
	if _character_disables_move_silently(updated_character):
		return {"success": false, "dungeon_state": dungeon_state, "character": updated_character, "message": "Your current equipment makes silent movement impossible."}
	if bool(target_segment.get("flags", {}).get("is_final_room", false)):
		return {"success": false, "dungeon_state": dungeon_state, "character": updated_character, "message": "You cannot move silently in the boss room."}
	if monsters.is_empty():
		return {"success": false, "dungeon_state": dungeon_state, "character": updated_character, "message": "There are no enemies here to sneak past."}
	if int(updated_character.get("torches", 0)) <= 0:
		return {"success": false, "dungeon_state": dungeon_state, "character": updated_character, "message": "You need 1 torch to move silently."}
	updated_character = CharacterRules.change_numeric_value(updated_character, "torches", -1, 0)
	var detected = false
	var detection_values = _silent_detection_values(dungeon_state, target_segment)
	for _monster in monsters:
		var roll = _roll_move_silently_die(updated_character, target_segment)
		if detection_values.has(roll):
			detected = true
			break
	var log_lines: Array[String] = []
	if detected:
		log_lines.append("You try to move silently, but the monsters notice you.")
	else:
		log_lines.append("You open the way quietly and seize the initiative.")
	return {
		"success": true,
		"dungeon_state": dungeon_state,
		"character": updated_character,
		"silent_entry_succeeded": not detected,
		"log_lines": log_lines,
	}

static func _build_exit_status_text(target_segment: Dictionary, approach: String, combat_context: Dictionary, monsters: Array) -> String:
	var segment_name = str(target_segment.get("title", "the next segment"))
	if approach == EXIT_APPROACH_SILENT:
		if bool(combat_context.get("silent_entry_succeeded", false)) and not monsters.is_empty():
			return "You slip into %s unnoticed and can strike first." % segment_name
		if monsters.is_empty():
			return "You move into %s quietly." % segment_name
		return "You move into %s, but the monsters hear you." % segment_name
	if bool(combat_context.get("door_broken", false)) and not monsters.is_empty():
		return "You crash into %s. The monsters attack first." % segment_name
	return "Moved to %s." % segment_name

static func _exit_failure(dungeon_state: Dictionary, character: Dictionary, message: String, failure_character: Dictionary = {}) -> Dictionary:
	return {
		"success": false,
		"dungeon_state": dungeon_state,
		"character": failure_character if not failure_character.is_empty() else character,
		"message": message,
		"combat_monsters": [],
		"combat_context": {},
	}

static func get_map_segments(dungeon_state: Dictionary) -> Array:
	var segments = dungeon_state.get("segments", {})
	var result: Array = []
	for segment_id in segments.keys():
		result.append(segments[segment_id].duplicate(true))
	return result

static func _build_initial_segment(lead: Dictionary, template: Dictionary, layout: Dictionary) -> Dictionary:
	var segment = {
		"id": "seg_0",
		"depth": 1,
		"kind": str(layout.get("kind", "room")),
		"shape": str(layout.get("shape", "entrance")),
		"title": "Entrance",
		"description": str(layout.get("description", template.get("entrance", "A dark entrance leads onward."))),
		"map_pos": Vector2i.ZERO,
		"exits": [],
		"encounter": {"generated": false, "monsters": [], "cleared": false, "summary": ""},
		"content": DungeonContentRules.create_default_content_state(),
		"flags": {
			"visited": true,
			"is_entrance": true,
			"is_final_room": false,
		},
	}
	segment["exits"] = _build_placeholder_exits(segment["id"], int(layout.get("new_exit_count", 1)), "", str(segment.get("kind", "room")), str(lead.get("type", "Cave")))
	return segment

static func _generate_segment_from_exit(dungeon_state: Dictionary, current_segment: Dictionary, exit_data: Dictionary) -> Dictionary:
	var updated = dungeon_state.duplicate(true)
	var segments = updated.get("segments", {}).duplicate(true)
	var current_id = str(current_segment.get("id", ""))
	var direction = str(exit_data.get("direction", "N"))
	var dungeon_type = str(updated.get("type", "Cave"))
	var outcome = DungeonTableRules.roll_segment_outcome(dungeon_type, str(current_segment.get("kind", "room")), int(current_segment.get("depth", 1)), updated)
	var grave_guidance: Dictionary = updated.get("grave_guidance", {}).duplicate(true)
	var current_flags: Dictionary = current_segment.get("flags", {}).duplicate(true)
	var grave_final_branch = bool(current_flags.get("grave_final_branch", false)) or (
		bool(current_flags.get("is_entrance", false)) and str(grave_guidance.get("final_exit_id", "")) == str(exit_data.get("id", ""))
	)
	if grave_final_branch and int(current_segment.get("depth", 1)) < 3 and int(outcome.get("depth_change", 0)) <= 0 and str(outcome.get("kind", "")) != "final_room":
		outcome = outcome.duplicate(true)
		outcome["kind"] = "staircase"
		outcome["shape"] = "grave_descent"
		outcome["new_exit_count"] = maxi(1, int(outcome.get("new_exit_count", 1)))
		outcome["depth_change"] = 1
		outcome["description"] = "A cold stair drops away where the dead urged you onward."
	var next_segment_id = "seg_%d" % segments.size()
	var next_pos = _allocate_map_pos(segments, current_segment.get("map_pos", Vector2i.ZERO), direction)
	var next_depth = int(current_segment.get("depth", 1)) + int(outcome.get("depth_change", 0))

	var next_segment = {
		"id": next_segment_id,
		"depth": next_depth,
		"kind": str(outcome.get("kind", "room")),
		"shape": str(outcome.get("shape", "room")),
		"title": _build_segment_title(outcome),
		"description": str(outcome.get("description", "A new dungeon segment.")),
		"map_pos": next_pos,
		"exits": [],
		"encounter": {"generated": false, "monsters": [], "cleared": false, "summary": ""},
		"content": DungeonContentRules.create_default_content_state(),
		"flags": {
			"visited": false,
			"is_entrance": false,
			"is_final_room": str(outcome.get("kind", "")) == "final_room",
			"grave_final_branch": grave_final_branch,
		},
	}
	var seeded_treasure_branch = bool(current_flags.get("is_entrance", false)) and str(grave_guidance.get("treasure_exit_id", "")) == str(exit_data.get("id", "")) and not bool(grave_guidance.get("treasure_seeded", false))
	var seeded_key_branch = bool(current_flags.get("is_entrance", false)) and str(grave_guidance.get("key_exit_id", "")) == str(exit_data.get("id", "")) and not bool(grave_guidance.get("key_seeded", false))
	if seeded_treasure_branch:
		next_segment["content"] = _build_grave_guided_content("treasure")
		grave_guidance["treasure_seeded"] = true
	if seeded_key_branch:
		next_segment["content"] = _build_grave_guided_content("key_point")
		grave_guidance["key_seeded"] = true

	var back_exit = _build_linked_exit(next_segment_id, current_id, OPPOSITE_DIRECTIONS.get(direction, "S"), "Back", exit_data)
	var extra_exits = _build_placeholder_exits(next_segment_id, int(outcome.get("new_exit_count", 0)), OPPOSITE_DIRECTIONS.get(direction, "S"), str(next_segment.get("kind", "room")), dungeon_type)
	var next_exits: Array = [back_exit]
	next_exits.append_array(extra_exits)
	next_segment["exits"] = next_exits

	var current_exits: Array = current_segment.get("exits", []).duplicate(true)
	for i in range(current_exits.size()):
		if str(current_exits[i].get("id", "")) == str(exit_data.get("id", "")):
			current_exits[i]["target_segment_id"] = next_segment_id
			current_exits[i]["generated"] = true
			current_exits[i]["label"] = _build_exit_label(outcome)
			break
	current_segment["exits"] = current_exits
	segments[current_id] = current_segment
	segments[next_segment_id] = next_segment
	updated["segments"] = segments
	updated["grave_guidance"] = grave_guidance

	if dungeon_type == "Mega Dungeon" and not updated.get("faction_state", {}).has(str(next_depth)):
		var faction_state = updated.get("faction_state", {}).duplicate(true)
		faction_state[str(next_depth)] = DungeonTableRules.roll_mega_dungeon_faction()
		updated["faction_state"] = faction_state

	if dungeon_type == "Entrails" and str(outcome.get("shape", "")).contains("large_organ"):
		var counters = updated.get("special_counters", {}).duplicate(true)
		counters["large_organs"] = int(counters.get("large_organs", 0)) + 1
		updated["special_counters"] = counters

	updated = append_dungeon_log(updated, {"type": "generate", "text": "A new path opens into %s." % str(next_segment.get("title", "a new segment"))})
	if int(outcome.get("depth_change", 0)) > 0:
		updated = append_dungeon_log(updated, {"type": "depth", "text": "You discover a way down to depth %d." % next_depth})
	if seeded_treasure_branch:
		updated = append_dungeon_log(updated, {"type": "grave_guidance", "text": "The chamber ahead feels heavy with the promise of buried wealth."})
	if seeded_key_branch:
		updated = append_dungeon_log(updated, {"type": "grave_guidance", "text": "A seam of old intent runs through the stones ahead."})
	return {"dungeon_state": updated, "target_segment_id": next_segment_id}

static func _ensure_segment_encounter(dungeon_state: Dictionary, segment_id: String) -> Dictionary:
	var updated = dungeon_state.duplicate(true)
	var segments = updated.get("segments", {}).duplicate(true)
	if not segments.has(segment_id):
		return updated

	var segment = segments.get(segment_id, {}).duplicate(true)
	var encounter = segment.get("encounter", {}).duplicate(true)
	if bool(encounter.get("generated", false)):
		return updated

	var roll_result = DungeonTableRules.roll_monster_encounter(str(updated.get("type", "Cave")), str(segment.get("kind", "room")), updated)
	encounter["generated"] = true
	encounter["monsters"] = roll_result.get("monsters", []).duplicate(true)
	encounter["summary"] = str(roll_result.get("summary", ""))
	encounter["roll"] = int(roll_result.get("roll", 0))
	encounter["cleared"] = encounter["monsters"].is_empty()
	if roll_result.has("faction"):
		var faction_state = updated.get("faction_state", {}).duplicate(true)
		faction_state[str(segment.get("depth", 1))] = roll_result.get("faction", {}).duplicate(true)
		updated["faction_state"] = faction_state

	segment["encounter"] = encounter
	segments[segment_id] = segment
	updated["segments"] = segments
	return updated

static func _ensure_segment_content(dungeon_state: Dictionary, segment_id: String) -> Dictionary:
	var updated = dungeon_state.duplicate(true)
	var segments = updated.get("segments", {}).duplicate(true)
	if not segments.has(segment_id):
		return updated
	var segment = segments.get(segment_id, {}).duplicate(true)
	if bool(segment.get("flags", {}).get("is_entrance", false)):
		var entrance_content = DungeonContentRules.normalize_content_state({
			"generated": true,
			"type": "none",
			"hidden": false,
			"revealed": true,
			"searched": true,
			"payload": {}
		})
		segment["content"] = entrance_content
		segments[segment_id] = segment
		updated["segments"] = segments
		return updated
	var content = DungeonContentRules.normalize_content_state(segment.get("content", {}))
	if bool(content.get("generated", false)):
		segment["content"] = content
		segments[segment_id] = segment
		updated["segments"] = segments
		return updated
	content = DungeonContentRules.roll_segment_content(segment)
	segment["content"] = content
	segments[segment_id] = segment
	updated["segments"] = segments
	return updated

static func _promote_dead_end_to_final_room_if_needed(dungeon_state: Dictionary, segment_id: String) -> Dictionary:
	var updated = dungeon_state.duplicate(true)
	if not DungeonTableRules.has_final_room(str(updated.get("type", "Cave"))):
		return updated
	if _has_existing_final_room(updated):
		return updated
	if int(updated.get("current_depth", 1)) >= 3:
		return updated
	if _has_unexplored_forward_exits(updated):
		return updated

	var segments = updated.get("segments", {}).duplicate(true)
	if not segments.has(segment_id):
		return updated
	var segment = segments.get(segment_id, {}).duplicate(true)
	if not DungeonTableRules.is_room_like(str(segment.get("kind", "room"))):
		return updated
	if bool(segment.get("flags", {}).get("is_final_room", false)):
		return updated

	segment["kind"] = "final_room"
	segment["shape"] = "final_room"
	segment["title"] = "Final Room"
	segment["description"] = "The last open room becomes the Final Room."
	segment["encounter"] = {
		"generated": false,
		"monsters": [],
		"cleared": false,
		"summary": "The Final Room awaits its dungeon boss."
	}
	var flags = segment.get("flags", {}).duplicate(true)
	flags["is_final_room"] = true
	segment["flags"] = flags
	segments[segment_id] = segment
	updated["segments"] = segments
	updated = append_dungeon_log(updated, {"type": "final_room", "text": "The last open room becomes the Final Room."})
	return updated

static func _add_secret_exit(segment: Dictionary) -> Dictionary:
	var updated_segment = segment.duplicate(true)
	var exits: Array = updated_segment.get("exits", []).duplicate(true)
	for exit_data in exits:
		if bool(exit_data.get("is_secret", false)):
			return updated_segment
	var secret_direction = _allocate_secret_direction(exits)
	exits.append(_normalize_exit_data({
		"id": "%s_secret_%d" % [str(updated_segment.get("id", "seg")), exits.size() + 1],
		"direction": secret_direction,
		"target_segment_id": "",
		"label": "Secret Passage",
		"generated": false,
		"is_back": false,
		"is_secret": true,
	}, str(updated_segment.get("kind", "room")), ""))
	updated_segment["exits"] = exits
	return updated_segment

static func _has_existing_final_room(dungeon_state: Dictionary) -> bool:
	for segment in dungeon_state.get("segments", {}).values():
		if bool(segment.get("flags", {}).get("is_final_room", false)):
			return true
	return false

static func _get_entrance_segment_id(dungeon_state: Dictionary) -> String:
	for segment_id in dungeon_state.get("segments", {}).keys():
		var segment = dungeon_state.get("segments", {}).get(segment_id, {})
		if bool(segment.get("flags", {}).get("is_entrance", false)):
			return str(segment_id)
	return ""

static func _get_path_to_entrance_ids(dungeon_state: Dictionary) -> Array:
	var current_id = str(dungeon_state.get("current_segment_id", ""))
	if current_id == "":
		return []
	var entrance_id = _get_entrance_segment_id(dungeon_state)
	if entrance_id == "":
		return []

	var path: Array = []
	var segments = dungeon_state.get("segments", {})
	var cursor = current_id
	var guard = 0
	while cursor != "":
		path.append(cursor)
		if cursor == entrance_id:
			return path
		var segment = segments.get(cursor, {})
		cursor = _get_parent_segment_id(segment)
		guard += 1
		if guard > segments.size():
			break
	return []

static func _get_parent_segment_id(segment: Dictionary) -> String:
	for exit_data in segment.get("exits", []):
		if bool(exit_data.get("is_back", false)):
			return str(exit_data.get("target_segment_id", ""))
	return ""

static func _segment_is_empty(segment: Dictionary) -> bool:
	var encounter = segment.get("encounter", {})
	if not bool(encounter.get("generated", false)):
		return true
	if bool(encounter.get("cleared", false)):
		return true
	return encounter.get("monsters", []).is_empty()

static func _segment_is_known_clear(segment: Dictionary) -> bool:
	if segment.is_empty():
		return false
	var encounter = segment.get("encounter", {})
	if not bool(encounter.get("generated", false)):
		return false
	return bool(encounter.get("cleared", false)) or encounter.get("monsters", []).is_empty()

static func _get_path_to_entrance_ids_for_segment(dungeon_state: Dictionary, segment_id: String) -> Array:
	if segment_id.strip_edges() == "":
		return []
	var entrance_id = _get_entrance_segment_id(dungeon_state)
	if entrance_id == "":
		return []
	var path: Array = []
	var segments = dungeon_state.get("segments", {})
	var cursor = segment_id
	var guard = 0
	while cursor != "":
		path.append(cursor)
		if cursor == entrance_id:
			return path
		var segment = segments.get(cursor, {})
		cursor = _get_parent_segment_id(segment)
		guard += 1
		if guard > segments.size():
			break
	return []

static func _get_branch_root_child_id(dungeon_state: Dictionary, segment_id: String) -> String:
	var path = _get_path_to_entrance_ids_for_segment(dungeon_state, segment_id)
	if path.size() < 2:
		return ""
	return str(path[path.size() - 2])

static func _segments_have_rift_link(dungeon_state: Dictionary, segment_a: String, segment_b: String) -> bool:
	var segments = dungeon_state.get("segments", {})
	if not segments.has(segment_a) or not segments.has(segment_b):
		return false
	for exit_data in segments.get(segment_a, {}).get("exits", []):
		if bool(exit_data.get("is_rift_link", false)) and str(exit_data.get("target_segment_id", "")) == segment_b:
			return true
	return false

static func _describe_segment_for_rift(segment: Dictionary) -> String:
	if bool(segment.get("flags", {}).get("is_final_room", false)):
		return "Boss chamber"
	var encounter = segment.get("encounter", {})
	if bool(encounter.get("generated", false)) and not bool(encounter.get("cleared", true)):
		return str(encounter.get("summary", "Uncleared"))
	if _segment_is_known_clear(segment):
		return "Clear"
	return str(segment.get("shape", "Unknown")).replace("_", " ").capitalize()

static func _has_unexplored_forward_exits(dungeon_state: Dictionary) -> bool:
	for segment in dungeon_state.get("segments", {}).values():
		for exit_data in segment.get("exits", []):
			if bool(exit_data.get("is_back", false)):
				continue
			if str(exit_data.get("target_segment_id", "")) == "":
				return true
	return false

static func _find_exit_index(exits: Array, exit_id: String) -> int:
	for i in range(exits.size()):
		if str(exits[i].get("id", "")) == exit_id:
			return i
	return -1

static func _build_placeholder_exits(segment_id: String, count: int, blocked_direction: String, segment_kind: String, dungeon_type: String) -> Array:
	var exits: Array = []
	var directions = _allocate_directions(count, blocked_direction)
	for i in range(directions.size()):
		exits.append(_normalize_exit_data({
			"id": "%s_exit_%d" % [segment_id, i + 1],
			"direction": directions[i],
			"target_segment_id": "",
			"label": "Unexplored Path",
			"generated": false,
			"is_back": false,
		}, segment_kind, dungeon_type))
	return exits

static func _build_linked_exit(segment_id: String, target_segment_id: String, direction: String, label: String, source_exit: Dictionary = {}) -> Dictionary:
	var exit_data = {
		"id": "%s_back" % segment_id,
		"direction": direction,
		"target_segment_id": target_segment_id,
		"label": label,
		"generated": true,
		"is_back": true,
	}
	if not source_exit.is_empty():
		exit_data["has_door"] = bool(source_exit.get("has_door", false))
		exit_data["door_state"] = str(source_exit.get("door_state", "open"))
		exit_data["locked"] = bool(source_exit.get("locked", false))
	return exit_data

static func _normalize_exit_data(exit_data: Dictionary, segment_kind: String, dungeon_type: String) -> Dictionary:
	var normalized = exit_data.duplicate(true)
	var is_back = bool(normalized.get("is_back", false))
	var is_secret = bool(normalized.get("is_secret", false))
	var has_door = bool(normalized.get("has_door", _segment_uses_doors(segment_kind, dungeon_type, is_secret)))
	normalized["has_door"] = has_door
	normalized["door_state"] = str(normalized.get("door_state", "open" if is_back or not has_door else "closed"))
	normalized["locked"] = bool(normalized.get("locked", false if is_back or not has_door else _roll_locked_exit(segment_kind, dungeon_type)))
	if not has_door:
		normalized["door_state"] = "open"
		normalized["locked"] = false
	return normalized

static func _segment_uses_doors(segment_kind: String, dungeon_type: String, is_secret: bool) -> bool:
	if is_secret:
		return false
	if dungeon_type in ["Cave", "Mine", "Underwater Cave", "Volcanic Cave", "Sewers", "Entrails"]:
		return false
	return segment_kind in ["room", "corridor", "staircase", "final_room"]

static func _roll_locked_exit(segment_kind: String, dungeon_type: String) -> bool:
	if segment_kind == "staircase":
		return randi() % 6 + 1 <= 2
	if dungeon_type in ["Palace", "Citadel", "Prison", "Pyramid", "Ziggurat", "Laboratory", "Necropolis"]:
		return randi() % 6 + 1 <= 2
	return randi() % 6 + 1 == 1

static func _update_connection_door_state(dungeon_state: Dictionary, segment_id: String, exit_id: String, door_state: String, locked: bool) -> Dictionary:
	var updated = dungeon_state.duplicate(true)
	var segments = updated.get("segments", {}).duplicate(true)
	if not segments.has(segment_id):
		return updated
	var segment = segments.get(segment_id, {}).duplicate(true)
	var exits: Array = segment.get("exits", []).duplicate(true)
	var target_segment_id := ""
	for i in range(exits.size()):
		if str(exits[i].get("id", "")) != exit_id:
			continue
		exits[i]["door_state"] = door_state
		exits[i]["locked"] = locked
		target_segment_id = str(exits[i].get("target_segment_id", ""))
		break
	segment["exits"] = exits
	segments[segment_id] = segment
	if target_segment_id != "" and segments.has(target_segment_id):
		var target_segment = segments.get(target_segment_id, {}).duplicate(true)
		var target_exits: Array = target_segment.get("exits", []).duplicate(true)
		for i in range(target_exits.size()):
			if not bool(target_exits[i].get("is_back", false)):
				continue
			if str(target_exits[i].get("target_segment_id", "")) != segment_id:
				continue
			target_exits[i]["door_state"] = door_state
			target_exits[i]["locked"] = locked
			break
		target_segment["exits"] = target_exits
		segments[target_segment_id] = target_segment
	updated["segments"] = segments
	return updated

static func _register_broken_connection(dungeon_state: Dictionary, segment_a: String, segment_b: String) -> Dictionary:
	var updated = dungeon_state.duplicate(true)
	if segment_a == "" or segment_b == "":
		return updated
	var parts = [segment_a, segment_b]
	parts.sort()
	var connection_key = "%s<->%s" % [parts[0], parts[1]]
	var broken_connections: Array = updated.get("broken_doors", []).duplicate(true)
	if not broken_connections.has(connection_key):
		broken_connections.append(connection_key)
	updated["broken_doors"] = broken_connections
	return updated

static func _character_has_tag(character: Dictionary, tag_name: String) -> bool:
	var normalized = ItemRules.normalize_character_state(character)
	var tag_sources = [
		GameData.find_race_definition(str(normalized.get("race", ""))),
		GameData.find_class_definition(str(normalized.get("class", "")))
	]
	for source in tag_sources:
		for tag in source.get("tags", []):
			if str(tag) == tag_name:
				return true
	return false

static func _character_has_effect_type(character: Dictionary, effect_type: String) -> bool:
	var normalized = ItemRules.normalize_character_state(character)
	var equipment = normalized.get("equipment", {})
	var items: Array = []
	if equipment.get("weapon", {}) is Dictionary and not equipment.get("weapon", {}).is_empty():
		items.append(equipment.get("weapon", {}))
	for accessory in equipment.get("accessories", []):
		items.append(accessory)
	for armor_item in equipment.get("armor", {}).values():
		if armor_item is Dictionary and not armor_item.is_empty():
			items.append(armor_item)
	for inventory_item in normalized.get("inventory", []):
		items.append(inventory_item)
	for item in items:
		for effect in item.get("effects", []):
			if str(effect.get("type", "")) == effect_type:
				return true
	return false

static func _character_disables_move_silently(character: Dictionary) -> bool:
	return _character_has_effect_type(character, "disable_move_silently")

static func _character_can_use_dungeon_key(character: Dictionary, dungeon_state: Dictionary) -> bool:
	return int(dungeon_state.get("keys", 0)) > 0 or _character_has_effect_type(character, "master_key")

static func _roll_move_silently_die(character: Dictionary, target_segment: Dictionary) -> int:
	var first = randi() % 6 + 1
	if bool(target_segment.get("flags", {}).get("is_final_room", false)):
		return first
	if _character_has_tag(character, "move_silently_advantage_low_except_boss"):
		return maxi(first, randi() % 6 + 1)
	return first

static func _silent_detection_values(dungeon_state: Dictionary, target_segment: Dictionary) -> Array:
	if str(dungeon_state.get("type", "")) == "Sewers" and str(target_segment.get("kind", "")) in ["wide_tunnel", "narrow_tunnel"]:
		return [1, 2]
	return [1]

static func _describe_door(exit_data: Dictionary) -> String:
	return "secret way" if bool(exit_data.get("is_secret", false)) else "door"

static func _allocate_directions(count: int, blocked_direction: String) -> Array:
	var pool = ["N", "E", "W", "S", "NE", "NW", "SE", "SW"]
	if blocked_direction != "":
		pool.erase(blocked_direction)
	pool.shuffle()
	var result: Array = []
	for i in range(min(count, pool.size())):
		result.append(pool[i])
	return result

static func _allocate_secret_direction(exits: Array) -> String:
	var pool = ["N", "E", "W", "S", "NE", "NW", "SE", "SW"]
	for exit_data in exits:
		pool.erase(str(exit_data.get("direction", "")))
	if pool.is_empty():
		return "N"
	pool.shuffle()
	return pool[0]

static func _allocate_map_pos(segments: Dictionary, origin: Vector2i, direction: String) -> Vector2i:
	var base = origin + DIRECTION_VECTORS.get(direction, Vector2i(0, -1))
	if not _map_pos_taken(segments, base):
		return base
	var ring = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)
	]
	for offset in ring:
		if not _map_pos_taken(segments, base + offset):
			return base + offset
	return base + Vector2i(randi() % 3 - 1, randi() % 3 - 1)

static func _map_pos_taken(segments: Dictionary, pos: Vector2i) -> bool:
	for segment in segments.values():
		if segment.get("map_pos", Vector2i.ZERO) == pos:
			return true
	return false

static func _build_segment_title(outcome: Dictionary) -> String:
	match str(outcome.get("kind", "room")):
		"corridor":
			return "Corridor"
		"staircase":
			return "Staircase"
		"wide_tunnel":
			return "Wide Tunnel"
		"narrow_tunnel":
			return "Narrow Tunnel"
		"grotto":
			return "Grotto"
		"organ":
			return "Organ"
		"final_room":
			return "Final Room"
		"dead_end":
			return "Dead End"
		_:
			return "Room"

static func _build_exit_label(outcome: Dictionary) -> String:
	match str(outcome.get("kind", "room")):
		"corridor":
			return "Corridor"
		"staircase":
			return "Staircase"
		"wide_tunnel":
			return "Wide Tunnel"
		"narrow_tunnel":
			return "Narrow Tunnel"
		"grotto":
			return "Grotto"
		"organ":
			return "Organ"
		"final_room":
			return "Final Room"
		"dead_end":
			return "Dead End"
		_:
			return "Room"

static func _build_dungeon_id(entrance_hex: Vector2i, source_hex: Vector2i, dungeon_type: String) -> String:
	var slug = dungeon_type.to_lower().replace(" ", "_")
	return "dg_%s_%d_%d_%d_%d" % [slug, source_hex.x, source_hex.y, entrance_hex.x, entrance_hex.y]

static func _build_grave_guided_content(question_id: String) -> Dictionary:
	match question_id:
		"treasure":
			return DungeonContentRules.normalize_content_state({
				"generated": true,
				"type": "chest",
				"hidden": false,
				"revealed": true,
				"searched": false,
				"payload": {}
			})
		"key_point":
			return DungeonContentRules.normalize_content_state({
				"generated": true,
				"type": "secret",
				"hidden": false,
				"revealed": true,
				"searched": false,
				"payload": {}
			})
	return DungeonContentRules.create_default_content_state()

static func _grave_exit_phrase(exit_data: Dictionary) -> String:
	var label = str(exit_data.get("label", "")).strip_edges()
	if label != "":
		return label
	var direction = str(exit_data.get("direction", "")).strip_edges()
	if direction != "":
		return "%s passage" % direction
	return "open way"
