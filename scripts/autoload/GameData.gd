extends Node
## GameData - AutoLoad singleton.
## Loads rules JSON files and provides table lookup helpers.

var _data: Dictionary = {}
var _system_data: Dictionary = {}
var _dungeon_generation_data: Dictionary = {}
var _monster_tables_data: Dictionary = {}
var _dungeon_room_tables_data: Dictionary = {}
var _dungeon_trap_tables_data: Dictionary = {}
var _dungeon_boss_tables_data: Dictionary = {}
var _dungeon_loot_tables_data: Dictionary = {}
var _dungeon_secret_passage_tables_data: Dictionary = {}
var _dungeon_room_content_rules_data: Dictionary = {}
var _world_to_dungeon_rules_data: Dictionary = {}
var _item_catalog_data: Dictionary = {}
var _world_goal_rules_data: Dictionary = {}
var _npc_catalog_runtime_data: Dictionary = {}
var _dialogue_tables_data: Dictionary = {}
var _reputation_rules_data: Dictionary = {}
var _travel_npc_tables_data: Dictionary = {}
var _hazard_intel_rules_data: Dictionary = {}
var _world_heart_rules_data: Dictionary = {}
var _ui_scale: float = 1.0

const TERRAIN_LABELS: Dictionary = {
	"plain": "Plains",
	"mountain": "Mountains",
	"forest": "Forest",
	"swamp": "Swamp",
	"desert": "Desert",
	"water": "Water",
	"glacier": "Glacier",
	"tundra": "Tundra",
	"unknown": "Unknown",
}

const LOCATION_LABELS: Dictionary = {
	"Human City": "Human City",
	"Human Fortress": "Human Fortress",
	"Orc City": "Orc City",
	"Orc Fortress": "Orc Fortress",
	"Goblin City": "Goblin City",
	"Dwarven City": "Dwarven City",
	"Dwarven Fortress": "Dwarven Fortress",
	"Elven City": "Elven City",
	"Elven Fortress": "Elven Fortress",
	"Gnome City": "Gnome City",
	"Ruins": "Ruins",
	"Portal": "Portal",
	"Oasis": "Oasis",
	"Volcano": "Volcano",
	"Thin Ice": "Thin Ice",
	"Reef": "Reef",
	"Rocks": "Rocks",
}

const CLASS_NAME_ALIASES: Dictionary = {
	"Schoolar": "Scholar"
}

const SPELL_NAME_ALIASES: Dictionary = {
	"Ice Ray": "Cold Ray"
}

func _ready() -> void:
	_data = _load_json_file("res://data/rules_data.json")
	_system_data = _load_json_file("res://data/system_rules.json")
	_dungeon_generation_data = _load_json_file("res://data/dungeon_generation_rules.json")
	_monster_tables_data = _load_json_file("res://data/monster_tables.json")
	_dungeon_room_tables_data = _load_json_file("res://data/dungeon_room_tables.json")
	_dungeon_trap_tables_data = _load_json_file("res://data/dungeon_trap_tables.json")
	_dungeon_boss_tables_data = _load_json_file("res://data/dungeon_boss_tables.json")
	_dungeon_loot_tables_data = _load_json_file("res://data/dungeon_loot_tables.json")
	_dungeon_secret_passage_tables_data = _load_json_file("res://data/dungeon_secret_passage_tables.json")
	_dungeon_room_content_rules_data = _load_json_file("res://data/dungeon_room_content_rules.json")
	_world_to_dungeon_rules_data = _load_json_file("res://data/world_to_dungeon_rules.json")
	_item_catalog_data = _load_json_file("res://data/item_catalog.json")
	_world_goal_rules_data = _load_json_file("res://data/world_goal_rules.json")
	_npc_catalog_runtime_data = _load_json_file("res://data/npc_catalog.json")
	_dialogue_tables_data = _load_json_file("res://data/dialogue_tables.json")
	_reputation_rules_data = _load_json_file("res://data/reputation_rules.json")
	_travel_npc_tables_data = _load_json_file("res://data/travel_npc_tables.json")
	_hazard_intel_rules_data = _load_json_file("res://data/hazard_intel_rules.json")
	_world_heart_rules_data = _load_json_file("res://data/world_heart_rules.json")

func _load_json_file(path: String) -> Dictionary:
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("GameData: cannot open %s" % path)
		return {}

	var result = JSON.parse_string(file.get_as_text())
	file.close()
	if result == null:
		push_error("GameData: failed to parse %s" % path)
		return {}

	return result

func roll_terrain(source_terrain: String, climate: String) -> String:
	var table_key = "hot_climate" if climate == "hot" else "cold_climate"
	var row = _data.get("terrain_tables", {}).get(table_key, {}).get(source_terrain, null)
	if row == null:
		return "plain"
	return row[randi() % 6]

func get_travel_cost(terrain: String):
	var costs = _data.get("terrain_travel_cost", {})
	return costs.get(terrain, null)

func roll_location(terrain: String, climate: String):
	if randi() % 6 != 5:
		return null
	return roll_location_forced(terrain, climate)

func roll_location_forced(terrain: String, climate: String):
	var table_key = "hot_climate" if climate == "hot" else "cold_climate"
	var row = _data.get("location_table", {}).get(table_key, {}).get(terrain, null)
	if row == null:
		return null
	return row[randi() % 6]

func roll_travel_event(terrain: String):
	var total = (randi() % 6 + 1) + (randi() % 6 + 1)
	if total >= 7:
		return null

	var terrain_events = _data.get("travel_events", {}).get(terrain, null)
	if terrain_events == null:
		return null

	if total == 2:
		return terrain_events.get("2", null)
	if total <= 4:
		return terrain_events.get("3-4", null)
	return terrain_events.get("5-6", null)

func roll_dungeon_type(terrain: String) -> String:
	var row = _dungeon_generation_data.get("world_discovery", {}).get("dungeon_type_by_terrain", {}).get(terrain, null)
	if row == null:
		row = _data.get("dungeon_type_by_terrain", {}).get(terrain, null)
	if row == null:
		return "Cave"
	return row[randi() % 6]

func roll_ruins_dungeon(terrain: String) -> String:
	var total = (randi() % 6 + 1) + (randi() % 6 + 1)
	var key = "plain" if terrain == "plains" else terrain
	var row = _dungeon_generation_data.get("world_discovery", {}).get("ruins_generation", {}).get("terrain_tables", {}).get(key, null)
	if row == null:
		row = _data.get("ruins_dungeon_type", {}).get(key, null)
	if row == null:
		return "Cave"
	if total <= 4:
		return row.get("2-4", "Cave")
	if total <= 7:
		return row.get("5-7", "Cave")
	if total <= 9:
		return row.get("8-9", "Cave")
	if total <= 11:
		return row.get("10-11", "Cave")
	return row.get("12", "Cave")

func roll_portal() -> Dictionary:
	var total = (randi() % 6 + 1) + (randi() % 6 + 1) + (randi() % 6 + 1)
	for entry in _data.get("portal_table", {}).get("results", []):
		if entry.get("roll", -1) == total:
			return {"roll": total, "effect": entry.get("effect", "Unknown effect")}
	return {"roll": total, "effect": "Unknown effect"}

func get_city_actions(location_type: String, _player_race: String = "") -> Array:
	var actions_data = _data.get("city_actions", {})
	var result: Array = []

	if _is_city_or_fortress(location_type):
		result.append_array(actions_data.get("common", []))

	var race_action = actions_data.get("by_race", {}).get(get_city_location_race(location_type), null)
	if race_action != null:
		result.append(race_action)

	return result

func check_race_affinity(player_race: String, location: String) -> bool:
	var player_entry = _data.get("race_affinity", {}).get("your_race", {}).get(player_race, null)
	if player_entry == null:
		return true

	var city_race = _extract_city_race(location)
	if city_race == "":
		return true

	return player_entry.get(city_race, true)

func get_special_location_rule(location: String) -> String:
	return _data.get("special_location_rules", {}).get(location, "")

func get_races() -> Array:
	var races = _system_data.get("character_creation", {}).get("races", [])
	if not races.is_empty():
		return races
	return _data.get("race_table", {}).get("races", [])

func get_classes() -> Array:
	var classes = _system_data.get("character_creation", {}).get("classes", [])
	if not classes.is_empty():
		return classes
	return _data.get("class_table", {}).get("classes", [])

func get_basic_spells() -> Array:
	var spells = _system_data.get("spell_tables", {}).get("basic", {}).get("entries", [])
	if not spells.is_empty():
		return spells
	return _data.get("basic_spells", {}).get("spells", [])

func get_armor_pieces() -> Array:
	var pieces = _system_data.get("character_creation", {}).get("armor_pieces", [])
	if not pieces.is_empty():
		return pieces
	return _data.get("armor_pieces", {}).get("pieces", [])

func get_starting_resources() -> Dictionary:
	var resources = _system_data.get("character_creation", {}).get("starting_resources", {})
	if not resources.is_empty():
		return resources
	return _data.get("character_starting_resources", {
		"torches": 10,
		"coins": 0,
		"provisions": 20,
		"max_torches": 10,
		"max_items_in_backpack": 10,
		"max_provisions": 20
	})

func get_spell_tables() -> Dictionary:
	return _system_data.get("spell_tables", {})

func get_all_spell_definitions() -> Array:
	var entries: Array = []
	for table_name in get_spell_tables().keys():
		for spell in get_spell_table(table_name).get("entries", []):
			entries.append(spell.duplicate(true))
	return entries

func get_spell_table(table_name: String) -> Dictionary:
	return get_spell_tables().get(table_name.to_lower(), {})

func get_spell_definition(spell_name: String) -> Dictionary:
	var normalized_spell_name = canonical_spell_name(spell_name)
	for table_name in get_spell_tables().keys():
		for spell in get_spell_table(table_name).get("entries", []):
			if canonical_spell_name(str(spell.get("name", ""))) == normalized_spell_name:
				return spell
	return {}

func spell_supports_timing(spell_name: String, timing: String) -> bool:
	var spell_definition = get_spell_definition(spell_name)
	if spell_definition.is_empty():
		return false
	var allowed_timings: Array = spell_definition.get("timing", []).duplicate(true)
	if allowed_timings.is_empty():
		return timing == "combat"
	if allowed_timings.has(timing):
		return true
	if timing == "non_combat" and allowed_timings.has("world"):
		return true
	return false

func spell_can_refresh_in_city(spell_name: String) -> bool:
	var spell_definition = get_spell_definition(spell_name)
	if spell_definition.is_empty():
		return false
	return bool(spell_definition.get("refresh_in_city", true))

func spell_can_be_restored(spell_name: String) -> bool:
	var spell_definition = get_spell_definition(spell_name)
	if spell_definition.is_empty():
		return false
	return bool(spell_definition.get("restore_eligible", true))

func get_combat_rules() -> Dictionary:
	return _system_data.get("combat", {})

func get_monster_traits() -> Dictionary:
	return _system_data.get("monster_traits", {})

func get_monster_trait(trait_name: String) -> Dictionary:
	return get_monster_traits().get(trait_name, {})

func get_dungeon_rules() -> Dictionary:
	return _system_data.get("dungeon_rules", {})

func get_hireling_tables() -> Dictionary:
	return _system_data.get("hirelings", {}).get("tables", {})

func get_dungeon_generation_rules() -> Dictionary:
	return _dungeon_generation_data

func get_dungeon_generation_core() -> Dictionary:
	return _dungeon_generation_data.get("core_generation", {})

func get_dungeon_template(dungeon_type: String) -> Dictionary:
	return _dungeon_generation_data.get("dungeon_templates", {}).get(dungeon_type, {})

func get_monster_tables() -> Dictionary:
	return _monster_tables_data

func get_dungeon_room_tables() -> Dictionary:
	return _dungeon_room_tables_data

func get_dungeon_trap_tables() -> Dictionary:
	return _dungeon_trap_tables_data

func get_dungeon_boss_tables() -> Dictionary:
	return _dungeon_boss_tables_data

func get_dungeon_loot_tables() -> Dictionary:
	return _dungeon_loot_tables_data

func get_item_catalog() -> Dictionary:
	return _item_catalog_data.duplicate(true)

func get_all_item_definitions() -> Array:
	return _item_catalog_data.get("definitions", []).duplicate(true)

func get_item_definition(definition_id: String) -> Dictionary:
	for definition in _item_catalog_data.get("definitions", []):
		if str(definition.get("id", "")) == definition_id:
			return definition.duplicate(true)
	return {}

func find_item_definition_by_name(item_name: String) -> Dictionary:
	var normalized_name = item_name.strip_edges().to_lower()
	if normalized_name == "":
		return {}
	for definition in _item_catalog_data.get("definitions", []):
		if str(definition.get("name", "")).to_lower() == normalized_name:
			return definition.duplicate(true)
		for alias in definition.get("aliases", []):
			if str(alias).to_lower() == normalized_name:
				return definition.duplicate(true)
	return {}

func get_dungeon_secret_passage_tables() -> Dictionary:
	return _dungeon_secret_passage_tables_data

func get_dungeon_room_content_rules() -> Dictionary:
	return _dungeon_room_content_rules_data.duplicate(true)

func get_world_to_dungeon_rules() -> Dictionary:
	return _world_to_dungeon_rules_data

func get_world_goal_rules() -> Dictionary:
	return _world_goal_rules_data.duplicate(true)

func get_npc_catalog() -> Dictionary:
	return _npc_catalog_runtime_data.duplicate(true)

func get_npc_definition(definition_id: String) -> Dictionary:
	for definition in _npc_catalog_runtime_data.get("definitions", []):
		if str(definition.get("id", "")) == definition_id:
			return definition.duplicate(true)
	return {}

func get_dialogue_tables() -> Dictionary:
	return _dialogue_tables_data.duplicate(true)

func get_reputation_rules() -> Dictionary:
	return _reputation_rules_data.duplicate(true)

func get_travel_npc_tables() -> Dictionary:
	return _travel_npc_tables_data.duplicate(true)

func get_hazard_intel_rules() -> Dictionary:
	return _hazard_intel_rules_data.duplicate(true)

func get_world_heart_rules() -> Dictionary:
	return _world_heart_rules_data.duplicate(true)

func canonical_class_name(char_class: String) -> String:
	return CLASS_NAME_ALIASES.get(char_class, char_class)

func canonical_spell_name(spell_name: String) -> String:
	var normalized_name = spell_name.strip_edges()
	if normalized_name == "":
		return ""
	for alias in SPELL_NAME_ALIASES.keys():
		if str(alias).to_lower() == normalized_name.to_lower():
			return str(SPELL_NAME_ALIASES.get(alias, normalized_name))
	for table_name in get_spell_tables().keys():
		for spell in get_spell_table(table_name).get("entries", []):
			var candidate_name = str(spell.get("name", "")).strip_edges()
			if candidate_name.to_lower() == normalized_name.to_lower():
				return candidate_name
	return normalized_name

func find_race_definition(race_name: String) -> Dictionary:
	for race in get_races():
		if race.get("name", "") == race_name:
			return race
	return {}

func find_class_definition(input_class_name: String) -> Dictionary:
	var canonical_name = canonical_class_name(input_class_name)
	for char_class in get_classes():
		if char_class.get("name", "") == canonical_name:
			return char_class
	return {}

func get_city_location_race(location: String) -> String:
	match _extract_city_race(location):
		"Dwarven":
			return "Dwarf"
		"Elven":
			return "Elf"
		_:
			return _extract_city_race(location)

func terrain_zh(terrain: String) -> String:
	return TERRAIN_LABELS.get(terrain, terrain.capitalize())

func location_zh(location: String) -> String:
	if location == null or location == "":
		return ""
	return LOCATION_LABELS.get(location, location)

func race_zh(race: String) -> String:
	return race

func class_zh(char_class: String) -> String:
	return canonical_class_name(char_class)

func roll_random_spell() -> Dictionary:
	var spells = get_basic_spells()
	if spells.is_empty():
		return {}
	return spells[randi() % spells.size()]

func roll_random_spell_from_table(table_name: String) -> Dictionary:
	var entries = get_spell_table(table_name).get("entries", [])
	if entries.is_empty():
		return {}
	return entries[randi() % entries.size()].duplicate(true)

func roll_2d6_index() -> int:
	return (randi() % 6 + 1) + (randi() % 6 + 1) - 2

func set_ui_scale(scale: float) -> void:
	_ui_scale = clampf(scale, 0.5, 6.0)

func get_ui_scale() -> float:
	return _ui_scale

func _is_city_or_fortress(location: String) -> bool:
	return location.ends_with("City") or location.ends_with("Fortress")

func _extract_city_race(location: String) -> String:
	var race_map = {
		"Human City": "Human",
		"Human Fortress": "Human",
		"Orc City": "Orc",
		"Orc Fortress": "Orc",
		"Goblin City": "Goblin",
		"Dwarven City": "Dwarven",
		"Dwarven Fortress": "Dwarven",
		"Elven City": "Elven",
		"Elven Fortress": "Elven",
		"Gnome City": "Gnome",
	}
	return race_map.get(location, "")
