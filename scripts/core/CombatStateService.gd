extends RefCounted
## CombatStateService - creates and mutates combat state dictionaries.

const ModeController = preload("res://scripts/core/ModeController.gd")

static func start_combat(session_state: Dictionary, dungeon_id: String, segment_id: String, monsters: Array, context: Dictionary = {}) -> Dictionary:
	var updated = session_state.duplicate(true)
	var combat_state = {
		"id": _build_combat_id(dungeon_id, segment_id),
		"dungeon_id": dungeon_id,
		"segment_id": segment_id,
		"round": 1,
		"phase": "",
		"initiative": _determine_initiative(context),
		"player_side": {
			"character_snapshot": updated.get("character", {}).duplicate(true),
			"allies": context.get("allies", []).duplicate(true),
			"temporary_effects": context.get("player_effects", []).duplicate(true),
		},
		"enemy_side": {
			"monsters": _normalize_monsters(monsters),
			"temporary_effects": context.get("enemy_effects", []).duplicate(true),
		},
		"combat_flags": {
			"door_broken": bool(context.get("door_broken", false)),
			"silent_entry_succeeded": bool(context.get("silent_entry_succeeded", false)),
			"trap_triggered_on_entry": bool(context.get("trap_triggered_on_entry", false)),
			"can_escape": bool(context.get("can_escape", true)),
		},
		"context": context.duplicate(true),
		"pending_choice": null,
		"log": [],
	}
	combat_state["phase"] = "player_turn" if combat_state["initiative"] == "player" else "enemy_turn"
	updated["combat"] = combat_state
	return ModeController.transition_session_state(updated, ModeController.MODE_COMBAT, {
		"combat_id": combat_state["id"],
		"dungeon_id": dungeon_id,
		"segment_id": segment_id,
	})

static func finish_combat(session_state: Dictionary, result: Dictionary = {}) -> Dictionary:
	var updated = session_state.duplicate(true)
	updated["combat_result"] = result.duplicate(true)
	updated["combat"] = {}
	var target_mode = ModeController.MODE_DUNGEON if str(updated.get("active_dungeon_id", "")) != "" else ModeController.MODE_WORLD
	return ModeController.transition_session_state(updated, target_mode, result.duplicate(true))

static func append_combat_log(combat_state: Dictionary, entry: Dictionary) -> Dictionary:
	var updated = combat_state.duplicate(true)
	var entries: Array = updated.get("log", []).duplicate(true)
	entries.append(entry.duplicate(true))
	updated["log"] = entries
	return updated

static func build_enemy_combatant(monster_data: Dictionary) -> Dictionary:
	var fallback_id = "enemy_%d" % int(randi())
	return {
		"id": str(monster_data.get("id", fallback_id)),
		"name": str(monster_data.get("name", "Unknown Monster")),
		"hp": int(monster_data.get("hp", 1)),
		"hp_max": int(monster_data.get("hp", monster_data.get("hp_max", 1))),
		"damage": monster_data.get("damage", 0),
		"traits": monster_data.get("traits", []).duplicate(true),
		"statuses": monster_data.get("statuses", []).duplicate(true),
		"side": "enemy",
	}

static func _normalize_monsters(monsters: Array) -> Array:
	var normalized: Array = []
	for monster in monsters:
		if monster is Dictionary:
			normalized.append(build_enemy_combatant(monster))
	return normalized

static func _determine_initiative(context: Dictionary) -> String:
	if bool(context.get("door_broken", false)) or bool(context.get("trap_triggered_on_entry", false)):
		return "enemy"
	if bool(context.get("silent_entry_succeeded", false)):
		return "player"
	return "enemy"

static func _build_combat_id(dungeon_id: String, segment_id: String) -> String:
	return "cmb_%s_%s_%d" % [dungeon_id, segment_id, Time.get_unix_time_from_system()]
