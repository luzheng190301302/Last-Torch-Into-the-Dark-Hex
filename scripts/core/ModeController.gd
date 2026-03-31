extends RefCounted
## ModeController - central mode names and transition validation for the app shell.

const MODE_WORLD := "WORLD"
const MODE_DUNGEON := "DUNGEON"
const MODE_COMBAT := "COMBAT"
const MODE_DIALOG := "DIALOG"

const ALLOWED_TRANSITIONS := {
	# World encounters and dungeon entry can immediately open combat.
	MODE_WORLD: [MODE_WORLD, MODE_DUNGEON, MODE_COMBAT, MODE_DIALOG],
	MODE_DUNGEON: [MODE_WORLD, MODE_DUNGEON, MODE_COMBAT, MODE_DIALOG],
	# Combat must be able to return to either the world map or the dungeon.
	MODE_COMBAT: [MODE_WORLD, MODE_DUNGEON, MODE_COMBAT, MODE_DIALOG],
	MODE_DIALOG: [MODE_WORLD, MODE_DUNGEON, MODE_COMBAT, MODE_DIALOG],
}

static func normalize_mode(mode: String) -> String:
	match mode.to_upper():
		MODE_WORLD, MODE_DUNGEON, MODE_COMBAT, MODE_DIALOG:
			return mode.to_upper()
		_:
			return MODE_WORLD

static func is_valid_mode(mode: String) -> bool:
	return ALLOWED_TRANSITIONS.has(normalize_mode(mode))

static func can_transition(current_mode: String, target_mode: String) -> bool:
	var current = normalize_mode(current_mode)
	var target = normalize_mode(target_mode)
	return target in ALLOWED_TRANSITIONS.get(current, [MODE_WORLD])

static func transition_session_state(session_state: Dictionary, target_mode: String, context: Dictionary = {}) -> Dictionary:
	var updated = session_state.duplicate(true)
	var current_mode = normalize_mode(str(updated.get("mode", MODE_WORLD)))
	var next_mode = normalize_mode(target_mode)
	if not can_transition(current_mode, next_mode):
		return updated

	updated["previous_mode"] = current_mode
	updated["mode"] = next_mode
	updated["mode_context"] = context.duplicate(true)
	return updated
