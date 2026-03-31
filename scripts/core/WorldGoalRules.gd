extends RefCounted
## WorldGoalRules - campaign-scale progression state and transitions.

const SIGIL_IDS := ["iron", "grave", "rift"]

const STATUS_HIDDEN := "hidden"
const STATUS_RUMORED := "rumored"
const STATUS_LEAD_DISCOVERED := "lead_discovered"
const STATUS_ACCESS_OPEN := "access_open"
const STATUS_CLAIMED := "claimed"

const WORLD_HEART_SEALED := "sealed"
const WORLD_HEART_READY := "ready_to_reveal"
const WORLD_HEART_REVEALED := "revealed"
const WORLD_HEART_COMPLETED := "completed"

static func create_default_world_goal_state() -> Dictionary:
	var rules = GameData.get_world_goal_rules()
	var sigil_rules = rules.get("sigils", {})
	var sigils := {}
	for sigil_id in SIGIL_IDS:
		sigils[sigil_id] = _create_default_sigil_state(sigil_id, sigil_rules.get(sigil_id, {}))

	return {
		"main_story_stage": str(rules.get("main_story_stage", "intro")),
		"intro_revealed": bool(rules.get("intro_revealed", false)),
		"world_heart_status": str(rules.get("world_heart_status", WORLD_HEART_SEALED)),
		"world_heart_hex": null,
		"world_heart_dungeon_id": "",
		"world_heart_revealed_at": 0,
		"sigils": sigils,
		"claimed_boons": [],
		"history": [],
	}

static func normalize_world_goal_state(world_goal: Dictionary) -> Dictionary:
	var normalized = create_default_world_goal_state()
	if world_goal.is_empty():
		return normalized

	normalized["main_story_stage"] = str(world_goal.get("main_story_stage", normalized["main_story_stage"]))
	normalized["intro_revealed"] = bool(world_goal.get("intro_revealed", normalized["intro_revealed"]))
	normalized["world_heart_status"] = str(world_goal.get("world_heart_status", normalized["world_heart_status"]))
	normalized["world_heart_hex"] = world_goal.get("world_heart_hex", normalized["world_heart_hex"])
	normalized["world_heart_dungeon_id"] = str(world_goal.get("world_heart_dungeon_id", normalized["world_heart_dungeon_id"]))
	normalized["world_heart_revealed_at"] = int(world_goal.get("world_heart_revealed_at", normalized["world_heart_revealed_at"]))
	normalized["claimed_boons"] = world_goal.get("claimed_boons", []).duplicate(true)
	normalized["history"] = world_goal.get("history", []).duplicate(true)

	var incoming_sigils = world_goal.get("sigils", {})
	var normalized_sigils := {}
	for sigil_id in SIGIL_IDS:
		normalized_sigils[sigil_id] = _normalize_sigil_state(
			sigil_id,
			incoming_sigils.get(sigil_id, {}),
			normalized["sigils"].get(sigil_id, {})
		)
	normalized["sigils"] = normalized_sigils
	return normalized

static func reveal_sigil_rumor(world_goal: Dictionary, sigil_id: String, source: String = "") -> Dictionary:
	var updated = normalize_world_goal_state(world_goal)
	if not _has_sigil(updated, sigil_id):
		return updated
	var sigil = updated["sigils"][sigil_id].duplicate(true)
	if str(sigil.get("status", STATUS_HIDDEN)) == STATUS_HIDDEN:
		sigil["status"] = STATUS_RUMORED
	_append_unique_string(sigil, "rumor_sources", source)
	_append_history(updated, "sigil_rumored", {"sigil_id": sigil_id, "source": source})
	updated["sigils"][sigil_id] = sigil
	return updated

static func grant_sigil_clue(world_goal: Dictionary, sigil_id: String, clue: Dictionary = {}) -> Dictionary:
	var updated = normalize_world_goal_state(world_goal)
	if not _has_sigil(updated, sigil_id):
		return updated

	var sigil = updated["sigils"][sigil_id].duplicate(true)
	if bool(sigil.get("claimed", false)):
		return updated

	if str(sigil.get("status", STATUS_HIDDEN)) == STATUS_HIDDEN:
		sigil["status"] = STATUS_RUMORED
	var clue_type = str(clue.get("clue_type", "")).strip_edges()
	var clue_types_found: Array = sigil.get("clue_types_found", []).duplicate(true)
	if clue_type != "" and clue_types_found.has(clue_type):
		return updated
	if clue_type != "":
		clue_types_found.append(clue_type)
	sigil["clue_types_found"] = clue_types_found
	var clues: Array = sigil.get("clues", []).duplicate(true)
	if not clue.is_empty():
		clues.append(clue.duplicate(true))
	sigil["clues"] = clues
	sigil["clues_found"] = maxi(int(sigil.get("clues_found", 0)), clue_types_found.size())
	if _sigil_has_all_required_clue_types(sigil):
		sigil["status"] = STATUS_LEAD_DISCOVERED
		_append_history(updated, "sigil_clue_completed", {"sigil_id": sigil_id})
	elif clue_types_found.size() >= 2:
		sigil["status"] = STATUS_LEAD_DISCOVERED
		_append_history(updated, "sigil_clue_progressed", {
			"sigil_id": sigil_id,
			"clues_found": int(sigil.get("clues_found", 0)),
		})
	else:
		_append_history(updated, "sigil_clue_gained", {
			"sigil_id": sigil_id,
			"clues_found": int(sigil.get("clues_found", 0)),
			"clue_type": clue_type,
		})
	updated["sigils"][sigil_id] = sigil
	return updated

static func has_sigil_clue_type(world_goal: Dictionary, sigil_id: String, clue_type: String) -> bool:
	var sigil = get_sigil_state(world_goal, sigil_id)
	var clue_types: Array = sigil.get("clue_types_found", []).duplicate(true)
	return clue_types.has(clue_type)

static func set_sigil_trail_plan(world_goal: Dictionary, sigil_id: String, trail_plan: Dictionary) -> Dictionary:
	var updated = normalize_world_goal_state(world_goal)
	if not _has_sigil(updated, sigil_id):
		return updated
	var sigil = updated["sigils"][sigil_id].duplicate(true)
	sigil["trail_plan"] = trail_plan.duplicate(true)
	updated["sigils"][sigil_id] = sigil
	_append_history(updated, "sigil_trail_planned", {"sigil_id": sigil_id})
	return updated

static func unlock_anchor_dungeon(world_goal: Dictionary, sigil_id: String, lead: Dictionary) -> Dictionary:
	var updated = normalize_world_goal_state(world_goal)
	if not _has_sigil(updated, sigil_id):
		return updated

	var sigil = updated["sigils"][sigil_id].duplicate(true)
	sigil["anchor_hex"] = lead.get("entrance_hex", lead.get("source_hex", sigil.get("anchor_hex", null)))
	sigil["anchor_dungeon_id"] = str(lead.get("id", sigil.get("anchor_dungeon_id", "")))
	sigil["anchor_dungeon_name"] = str(lead.get("name", lead.get("type", sigil.get("anchor_dungeon_name", ""))))
	sigil["status"] = STATUS_ACCESS_OPEN
	updated["sigils"][sigil_id] = sigil
	_append_history(updated, "sigil_anchor_unlocked", {
		"sigil_id": sigil_id,
		"dungeon_id": sigil["anchor_dungeon_id"],
	})
	return updated

static func mark_guardian_defeated(world_goal: Dictionary, sigil_id: String) -> Dictionary:
	var updated = normalize_world_goal_state(world_goal)
	if not _has_sigil(updated, sigil_id):
		return updated
	var sigil = updated["sigils"][sigil_id].duplicate(true)
	sigil["guardian_defeated"] = true
	updated["sigils"][sigil_id] = sigil
	_append_history(updated, "sigil_guardian_defeated", {"sigil_id": sigil_id})
	return updated

static func claim_sigil(world_goal: Dictionary, sigil_id: String, claim_data: Dictionary = {}) -> Dictionary:
	var updated = normalize_world_goal_state(world_goal)
	if not _has_sigil(updated, sigil_id):
		return updated

	var sigil = updated["sigils"][sigil_id].duplicate(true)
	sigil["guardian_defeated"] = true
	sigil["claimed"] = true
	sigil["status"] = STATUS_CLAIMED
	sigil["boon_enabled"] = true
	sigil["claimed_at"] = Time.get_unix_time_from_system()
	if claim_data.has("boon_id"):
		sigil["boon_id"] = str(claim_data.get("boon_id", ""))
	var claimed_boons: Array = updated.get("claimed_boons", []).duplicate(true)
	var boon_id = str(sigil.get("boon_id", ""))
	if boon_id != "" and not claimed_boons.has(boon_id):
		claimed_boons.append(boon_id)
	updated["claimed_boons"] = claimed_boons
	updated["sigils"][sigil_id] = sigil
	_append_history(updated, "sigil_claimed", {"sigil_id": sigil_id, "boon_id": boon_id})

	if are_all_sigils_claimed(updated) and str(updated.get("world_heart_status", WORLD_HEART_SEALED)) == WORLD_HEART_SEALED:
		updated["world_heart_status"] = WORLD_HEART_READY
		_append_history(updated, "world_heart_ready", {})
	return updated

static func refresh_boons_in_city(world_goal: Dictionary, location: String = "") -> Dictionary:
	var updated = normalize_world_goal_state(world_goal)
	var refreshed_any = false
	for sigil_id in SIGIL_IDS:
		var sigil = updated.get("sigils", {}).get(sigil_id, {}).duplicate(true)
		if sigil.is_empty() or not bool(sigil.get("claimed", false)) or not bool(sigil.get("boon_enabled", false)):
			continue
		var runtime: Dictionary = sigil.get("boon_runtime", {}).duplicate(true)
		match sigil_id:
			"grave":
				runtime["questions_remaining"] = 1
				runtime["dungeon_question_ready"] = true
			"rift":
				runtime["hazard_immunities_remaining"] = 3
				runtime["portal_preview_available"] = true
				runtime["rift_link_used_dungeon_ids"] = []
			"iron":
				runtime["dungeon_runs_remaining"] = 3
				runtime["empowered_dungeon_ids"] = []
		runtime["last_city_refresh_at"] = Time.get_unix_time_from_system()
		runtime["last_city_refresh_location"] = location
		sigil["boon_runtime"] = runtime
		updated["sigils"][sigil_id] = sigil
		refreshed_any = true
	if refreshed_any:
		_append_history(updated, "sigil_boons_refreshed", {"location": location})
	return updated

static func get_sigil_runtime(world_goal: Dictionary, sigil_id: String) -> Dictionary:
	return get_sigil_state(world_goal, sigil_id).get("boon_runtime", {}).duplicate(true)

static func consume_grave_question(world_goal: Dictionary, dungeon_id: String, question_id: String) -> Dictionary:
	var updated = normalize_world_goal_state(world_goal)
	if not _has_sigil(updated, "grave"):
		return updated
	var grave = updated.get("sigils", {}).get("grave", {}).duplicate(true)
	if grave.is_empty() or not bool(grave.get("claimed", false)) or not bool(grave.get("boon_enabled", false)):
		return updated
	var runtime: Dictionary = grave.get("boon_runtime", {}).duplicate(true)
	var remaining = int(runtime.get("questions_remaining", 0))
	if remaining <= 0:
		return updated
	runtime["questions_remaining"] = max(0, remaining - 1)
	runtime["dungeon_question_ready"] = false
	runtime["last_question_dungeon_id"] = dungeon_id
	runtime["last_question_id"] = question_id
	grave["boon_runtime"] = runtime
	updated["sigils"]["grave"] = grave
	_append_history(updated, "grave_sigil_question_used", {
		"dungeon_id": dungeon_id,
		"question_id": question_id,
	})
	return updated

static func consume_rift_hazard_immunity(world_goal: Dictionary, source: String = "") -> Dictionary:
	var updated = normalize_world_goal_state(world_goal)
	if not _has_sigil(updated, "rift"):
		return updated
	var rift = updated.get("sigils", {}).get("rift", {}).duplicate(true)
	if rift.is_empty() or not bool(rift.get("claimed", false)) or not bool(rift.get("boon_enabled", false)):
		return updated
	var runtime: Dictionary = rift.get("boon_runtime", {}).duplicate(true)
	var remaining = int(runtime.get("hazard_immunities_remaining", 0))
	if remaining <= 0:
		return updated
	runtime["hazard_immunities_remaining"] = max(0, remaining - 1)
	runtime["last_hazard_ward_source"] = source
	rift["boon_runtime"] = runtime
	updated["sigils"]["rift"] = rift
	_append_history(updated, "rift_sigil_hazard_ward_used", {
		"source": source,
		"remaining": int(runtime.get("hazard_immunities_remaining", 0)),
	})
	return updated

static func consume_rift_portal_preview(world_goal: Dictionary, location: String = "Portal") -> Dictionary:
	var updated = normalize_world_goal_state(world_goal)
	if not _has_sigil(updated, "rift"):
		return updated
	var rift = updated.get("sigils", {}).get("rift", {}).duplicate(true)
	if rift.is_empty() or not bool(rift.get("claimed", false)) or not bool(rift.get("boon_enabled", false)):
		return updated
	var runtime: Dictionary = rift.get("boon_runtime", {}).duplicate(true)
	if not bool(runtime.get("portal_preview_available", false)):
		return updated
	runtime["portal_preview_available"] = false
	runtime["last_portal_preview_location"] = location
	rift["boon_runtime"] = runtime
	updated["sigils"]["rift"] = rift
	_append_history(updated, "rift_sigil_portal_preview_used", {
		"location": location,
	})
	return updated

static func can_use_rift_dungeon_link(world_goal: Dictionary, dungeon_id: String) -> bool:
	if dungeon_id.strip_edges() == "":
		return false
	var rift = get_sigil_state(world_goal, "rift")
	if rift.is_empty() or not bool(rift.get("claimed", false)) or not bool(rift.get("boon_enabled", false)):
		return false
	var runtime: Dictionary = rift.get("boon_runtime", {}).duplicate(true)
	var used_ids: Array = runtime.get("rift_link_used_dungeon_ids", []).duplicate(true)
	return not used_ids.has(dungeon_id)

static func consume_rift_dungeon_link(world_goal: Dictionary, dungeon_id: String) -> Dictionary:
	var updated = normalize_world_goal_state(world_goal)
	if not _has_sigil(updated, "rift") or dungeon_id.strip_edges() == "":
		return updated
	var rift = updated.get("sigils", {}).get("rift", {}).duplicate(true)
	if rift.is_empty() or not bool(rift.get("claimed", false)) or not bool(rift.get("boon_enabled", false)):
		return updated
	var runtime: Dictionary = rift.get("boon_runtime", {}).duplicate(true)
	var used_ids: Array = runtime.get("rift_link_used_dungeon_ids", []).duplicate(true)
	if used_ids.has(dungeon_id):
		return updated
	used_ids.append(dungeon_id)
	runtime["rift_link_used_dungeon_ids"] = used_ids
	runtime["last_rift_link_dungeon_id"] = dungeon_id
	rift["boon_runtime"] = runtime
	updated["sigils"]["rift"] = rift
	_append_history(updated, "rift_sigil_dungeon_link_used", {
		"dungeon_id": dungeon_id,
	})
	return updated

static func try_bind_iron_sigil_dungeon(world_goal: Dictionary, dungeon_id: String) -> Dictionary:
	var updated = normalize_world_goal_state(world_goal)
	if dungeon_id.strip_edges() == "":
		return {
			"world_goal": updated,
			"active": false,
			"newly_bound": false,
		}
	if not _has_sigil(updated, "iron"):
		return {
			"world_goal": updated,
			"active": false,
			"newly_bound": false,
		}
	var iron = updated.get("sigils", {}).get("iron", {}).duplicate(true)
	if iron.is_empty() or not bool(iron.get("claimed", false)) or not bool(iron.get("boon_enabled", false)):
		return {
			"world_goal": updated,
			"active": false,
			"newly_bound": false,
		}
	var runtime: Dictionary = iron.get("boon_runtime", {}).duplicate(true)
	var empowered_ids: Array = runtime.get("empowered_dungeon_ids", []).duplicate(true)
	if empowered_ids.has(dungeon_id):
		return {
			"world_goal": updated,
			"active": true,
			"newly_bound": false,
			"remaining": int(runtime.get("dungeon_runs_remaining", 0)),
		}
	var remaining = int(runtime.get("dungeon_runs_remaining", 0))
	if remaining <= 0:
		return {
			"world_goal": updated,
			"active": false,
			"newly_bound": false,
			"remaining": 0,
		}
	empowered_ids.append(dungeon_id)
	runtime["empowered_dungeon_ids"] = empowered_ids
	runtime["dungeon_runs_remaining"] = max(0, remaining - 1)
	runtime["last_empowered_dungeon_id"] = dungeon_id
	iron["boon_runtime"] = runtime
	updated["sigils"]["iron"] = iron
	_append_history(updated, "iron_sigil_dungeon_bound", {
		"dungeon_id": dungeon_id,
		"remaining": int(runtime.get("dungeon_runs_remaining", 0)),
	})
	return {
		"world_goal": updated,
		"active": true,
		"newly_bound": true,
		"remaining": int(runtime.get("dungeon_runs_remaining", 0)),
	}

static func iron_sigil_applies_to_dungeon(world_goal: Dictionary, dungeon_id: String) -> bool:
	if dungeon_id.strip_edges() == "":
		return false
	var runtime = get_sigil_runtime(world_goal, "iron")
	var empowered_ids: Array = runtime.get("empowered_dungeon_ids", []).duplicate(true)
	return empowered_ids.has(dungeon_id)

static func reveal_world_heart(world_goal: Dictionary, entrance_hex, dungeon_id: String = "") -> Dictionary:
	var updated = normalize_world_goal_state(world_goal)
	updated["world_heart_status"] = WORLD_HEART_REVEALED
	updated["world_heart_hex"] = entrance_hex
	updated["world_heart_dungeon_id"] = dungeon_id
	updated["world_heart_revealed_at"] = Time.get_unix_time_from_system()
	_append_history(updated, "world_heart_revealed", {"dungeon_id": dungeon_id})
	return updated

static func complete_world_heart(world_goal: Dictionary, ending_id: String = "") -> Dictionary:
	var updated = normalize_world_goal_state(world_goal)
	updated["world_heart_status"] = WORLD_HEART_COMPLETED
	updated["main_story_stage"] = "completed"
	_append_history(updated, "world_heart_completed", {"ending_id": ending_id})
	return updated

static func are_all_sigils_claimed(world_goal: Dictionary) -> bool:
	var normalized = normalize_world_goal_state(world_goal)
	for sigil_id in SIGIL_IDS:
		var sigil = normalized.get("sigils", {}).get(sigil_id, {})
		if not bool(sigil.get("claimed", false)):
			return false
	return true

static func get_sigil_state(world_goal: Dictionary, sigil_id: String) -> Dictionary:
	return normalize_world_goal_state(world_goal).get("sigils", {}).get(sigil_id, {}).duplicate(true)

static func _has_sigil(world_goal: Dictionary, sigil_id: String) -> bool:
	return world_goal.get("sigils", {}).has(sigil_id)

static func _create_default_sigil_state(sigil_id: String, rule_data: Dictionary) -> Dictionary:
	var required_clue_types: Array = rule_data.get("required_clue_types", []).duplicate(true)
	var required_clues = int(rule_data.get("required_clues", required_clue_types.size()))
	if required_clues <= 0:
		required_clues = maxi(1, required_clue_types.size())
	return {
		"id": sigil_id,
		"status": str(rule_data.get("status", STATUS_HIDDEN)),
		"label": str(rule_data.get("label", sigil_id.capitalize())),
		"required_clues": required_clues,
		"required_clue_types": required_clue_types,
		"clues_found": 0,
		"clue_types_found": [],
		"clues": [],
		"rumor_sources": [],
		"anchor_hex": null,
		"anchor_dungeon_id": "",
		"anchor_dungeon_name": "",
		"guardian_id": str(rule_data.get("guardian_id", "")),
		"guardian_defeated": false,
		"claimed": false,
		"claimed_at": 0,
		"boon_id": str(rule_data.get("boon_id", "")),
		"boon_enabled": false,
		"boon_runtime": {},
		"trail_plan": {},
	}

static func _normalize_sigil_state(sigil_id: String, incoming: Dictionary, fallback: Dictionary) -> Dictionary:
	var normalized = fallback.duplicate(true)
	if incoming.is_empty():
		return normalized
	for key in incoming.keys():
		normalized[key] = incoming[key]
	normalized["id"] = sigil_id
	normalized["label"] = str(normalized.get("label", sigil_id.capitalize()))
	normalized["status"] = str(normalized.get("status", STATUS_HIDDEN))
	normalized["required_clue_types"] = normalized.get("required_clue_types", []).duplicate(true)
	var required_from_types = (normalized["required_clue_types"] as Array).size()
	normalized["required_clues"] = int(normalized.get("required_clues", required_from_types if required_from_types > 0 else 2))
	if required_from_types > 0:
		normalized["required_clues"] = maxi(normalized["required_clues"], required_from_types)
	normalized["clues_found"] = int(normalized.get("clues_found", 0))
	normalized["clue_types_found"] = normalized.get("clue_types_found", []).duplicate(true)
	normalized["guardian_defeated"] = bool(normalized.get("guardian_defeated", false))
	normalized["claimed"] = bool(normalized.get("claimed", false))
	normalized["claimed_at"] = int(normalized.get("claimed_at", 0))
	normalized["boon_enabled"] = bool(normalized.get("boon_enabled", false))
	normalized["boon_runtime"] = normalized.get("boon_runtime", {}).duplicate(true)
	normalized["clues"] = normalized.get("clues", []).duplicate(true)
	normalized["rumor_sources"] = normalized.get("rumor_sources", []).duplicate(true)
	normalized["trail_plan"] = normalized.get("trail_plan", {}).duplicate(true)
	normalized["clues_found"] = maxi(int(normalized.get("clues_found", 0)), (normalized["clue_types_found"] as Array).size())
	return normalized

static func _sigil_has_all_required_clue_types(sigil: Dictionary) -> bool:
	var required: Array = sigil.get("required_clue_types", []).duplicate(true)
	if required.is_empty():
		return int(sigil.get("clues_found", 0)) >= int(sigil.get("required_clues", 1))
	var found: Array = sigil.get("clue_types_found", []).duplicate(true)
	for clue_type in required:
		if not found.has(clue_type):
			return false
	return true

static func _append_unique_string(target: Dictionary, key: String, value: String) -> void:
	if value.strip_edges() == "":
		return
	var values: Array = target.get(key, []).duplicate(true)
	if not values.has(value):
		values.append(value)
	target[key] = values

static func _append_history(world_goal: Dictionary, event_type: String, payload: Dictionary) -> void:
	var history: Array = world_goal.get("history", []).duplicate(true)
	history.append({
		"type": event_type,
		"timestamp": Time.get_unix_time_from_system(),
		"payload": payload.duplicate(true),
	})
	world_goal["history"] = history
