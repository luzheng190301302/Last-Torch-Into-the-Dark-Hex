extends Node
## GameData — AutoLoad singleton
## Loads rules_data.json and provides all table lookup functions.

var _data: Dictionary = {}

func _ready() -> void:
	var file = FileAccess.open("res://data/rules_data.json", FileAccess.READ)
	if file == null:
		push_error("GameData: cannot open res://data/rules_data.json")
		return
	var text = file.get_as_text()
	file.close()
	var result = JSON.parse_string(text)
	if result == null:
		push_error("GameData: failed to parse rules_data.json")
		return
	_data = result

# ---------------------------------------------------------------------------
# Terrain
# ---------------------------------------------------------------------------

## Roll 1d6 and return the terrain type generated from source_terrain.
func roll_terrain(source_terrain: String, climate: String) -> String:
	var table_key = "hot_climate" if climate == "hot" else "cold_climate"
	var terrain_tables = _data.get("terrain_tables", {})
	var climate_table = terrain_tables.get(table_key, {})
	var row = climate_table.get(source_terrain, null)
	if row == null:
		return "plain"
	var roll = randi() % 6
	return row[roll]

## Return movement cost for terrain (null = impassable water).
func get_travel_cost(terrain: String):
	var costs = _data.get("terrain_travel_cost", {})
	if costs.has(terrain):
		return costs[terrain]
	return null

# ---------------------------------------------------------------------------
# Location
# ---------------------------------------------------------------------------

## Roll for location when revealing a hex.
## Returns location name String, or null if no location generated.
func roll_location(terrain: String, climate: String):
	# First roll: 1d6, only on 6 does a location appear
	if randi() % 6 != 5:  # result 6 → index 5
		return null
	return roll_location_forced(terrain, climate)

## Force-roll a location (used for special cases like start hex).
func roll_location_forced(terrain: String, climate: String):
	var table_key = "hot_climate" if climate == "hot" else "cold_climate"
	var loc_tables = _data.get("location_table", {})
	var climate_table = loc_tables.get(table_key, {})
	var row = climate_table.get(terrain, null)
	if row == null:
		return null
	var roll = randi() % 6
	return row[roll]

# ---------------------------------------------------------------------------
# Travel events
# ---------------------------------------------------------------------------

## Roll 2d6 travel event. Returns event dict or null if nothing happens (≥7).
func roll_travel_event(terrain: String):
	var d1 = randi() % 6 + 1
	var d2 = randi() % 6 + 1
	var total = d1 + d2
	if total >= 7:
		return null
	var events = _data.get("travel_events", {})
	var terrain_events = events.get(terrain, null)
	if terrain_events == null:
		return null
	if total == 2:
		return terrain_events.get("2", null)
	elif total <= 4:
		return terrain_events.get("3-4", null)
	else:
		return terrain_events.get("5-6", null)

# ---------------------------------------------------------------------------
# Dungeon types
# ---------------------------------------------------------------------------

## Roll 1d6 for dungeon type near a city, based on terrain.
func roll_dungeon_type(terrain: String) -> String:
	var table = _data.get("dungeon_type_by_terrain", {})
	var row = table.get(terrain, null)
	if row == null:
		return "Cave"
	return row[randi() % 6]

## Roll 2d6 for ruins dungeon type, based on terrain.
func roll_ruins_dungeon(terrain: String) -> String:
	var d1 = randi() % 6 + 1
	var d2 = randi() % 6 + 1
	var total = d1 + d2
	var table = _data.get("ruins_dungeon_type", {})
	# Normalize terrain key (ruins_dungeon_type uses "plain" not "plains")
	var key = terrain
	if key == "plains":
		key = "plain"
	var row = table.get(key, null)
	if row == null:
		return "Cave"
	if total <= 4:
		return row.get("2-4", "Cave")
	elif total <= 7:
		return row.get("5-7", "Cave")
	elif total <= 9:
		return row.get("8-9", "Cave")
	elif total <= 11:
		return row.get("10-11", "Cave")
	else:
		return row.get("12", "Cave")

# ---------------------------------------------------------------------------
# Portal
# ---------------------------------------------------------------------------

## Roll 3d6 for portal destination. Returns effect string.
func roll_portal() -> Dictionary:
	var total = (randi() % 6 + 1) + (randi() % 6 + 1) + (randi() % 6 + 1)
	var results = _data.get("portal_table", {}).get("results", [])
	for entry in results:
		if entry.get("roll", -1) == total:
			return {"roll": total, "effect": entry.get("effect", "未知效果")}
	return {"roll": total, "effect": "未知效果"}

# ---------------------------------------------------------------------------
# City actions
# ---------------------------------------------------------------------------

## Get list of available city actions for this location and race.
func get_city_actions(location_type: String, player_race: String) -> Array:
	var actions_data = _data.get("city_actions", {})
	var result = []

	# Common actions available in all cities and fortresses
	if _is_city_or_fortress(location_type):
		var common = actions_data.get("common", [])
		result.append_array(common)

	# Race-specific action
	var by_race = actions_data.get("by_race", {})
	if by_race.has(player_race):
		result.append(by_race[player_race])

	return result

func _is_city_or_fortress(location: String) -> bool:
	return location.ends_with("City") or location.ends_with("Fortress")

## Check if player race is allowed in a city.
## city_race is extracted from location name (e.g. "Human City" → "Human").
func check_race_affinity(player_race: String, location: String) -> bool:
	var affinity = _data.get("race_affinity", {}).get("your_race", {})
	var player_entry = affinity.get(player_race, null)
	if player_entry == null:
		return true  # Unknown race, allow by default

	var city_race = _extract_city_race(location)
	if city_race == null:
		return true  # Not a city/fortress, always accessible

	return player_entry.get(city_race, true)

func _extract_city_race(location: String) -> String:
	# Maps location names to race affinity keys
	var race_map = {
		"Human City": "Human", "Human Fortress": "Human",
		"Orc City": "Orc", "Orc Fortress": "Orc",
		"Goblin City": "Goblin",
		"Dwarven City": "Dwarven", "Dwarven Fortress": "Dwarven",
		"Elven City": "Elven", "Elven Fortress": "Elven",
		"Gnome City": "Gnome",
	}
	return race_map.get(location, null)

# ---------------------------------------------------------------------------
# Special location rules
# ---------------------------------------------------------------------------

func get_special_location_rule(location: String) -> String:
	var rules = _data.get("special_location_rules", {})
	return rules.get(location, "")

# ---------------------------------------------------------------------------
# Races & Classes
# ---------------------------------------------------------------------------

func get_races() -> Array:
	return _data.get("race_table", {}).get("races", [])

func get_classes() -> Array:
	return _data.get("class_table", {}).get("classes", [])

func get_basic_spells() -> Array:
	return _data.get("basic_spells", {}).get("spells", [])

func get_armor_pieces() -> Array:
	return _data.get("armor_pieces", {}).get("pieces", [])

func get_starting_resources() -> Dictionary:
	return _data.get("character_starting_resources", {
		"torches": 10, "coins": 0, "provisions": 20,
		"max_torches": 10, "max_items_in_backpack": 10, "max_provisions": 20
	})

# ---------------------------------------------------------------------------
# Chinese name mappings
# ---------------------------------------------------------------------------

const TERRAIN_ZH: Dictionary = {
	"plain": "平原", "mountain": "山地", "forest": "森林",
	"swamp": "沼泽", "desert": "沙漠", "water": "水域",
	"glacier": "冰川", "tundra": "冻原", "unknown": "未知"
}

const LOCATION_ZH: Dictionary = {
	"Human City": "人类城市", "Human Fortress": "人类要塞",
	"Orc City": "兽人城市", "Orc Fortress": "兽人要塞",
	"Goblin City": "哥布林城市", "Dwarven City": "矮人城市",
	"Dwarven Fortress": "矮人要塞", "Elven City": "精灵城市",
	"Elven Fortress": "精灵要塞", "Gnome City": "侏儒城市",
	"Ruins": "废墟", "Portal": "传送门", "Oasis": "绿洲",
	"Volcano": "火山", "Thin Ice": "薄冰", "Reef": "暗礁",
	"Rocks": "礁石"
}

const RACE_ZH: Dictionary = {
	"Human": "人类", "Dwarf": "矮人", "Elf": "精灵", "Gnome": "侏儒",
	"Halfling": "霍比特人", "Pixie": "精灵人", "Cat-Person": "猫人",
	"Rinoceroid": "犀牛人", "Lightbugster": "萤火虫人",
	"Slimemen": "史莱姆人", "Dragonkin": "龙裔", "Goblin": "哥布林"
}

const CLASS_ZH: Dictionary = {
	"Hobo": "流浪汉", "Grave Digger": "掘墓人", "Noble": "贵族",
	"Schoolar": "学者", "Blacksmith": "铁匠", "Guard": "卫兵",
	"Cook": "厨师", "Locksmith": "锁匠", "Lumberjack": "伐木工",
	"Miner": "矿工", "Gladiator": "角斗士"
}

func terrain_zh(t: String) -> String:
	return TERRAIN_ZH.get(t, t)

func location_zh(loc: String) -> String:
	if loc == null or loc == "":
		return ""
	return LOCATION_ZH.get(loc, loc)

func race_zh(r: String) -> String:
	return RACE_ZH.get(r, r)

func class_zh(c: String) -> String:
	return CLASS_ZH.get(c, c)

## Roll a random basic spell, return spell dict.
func roll_random_spell() -> Dictionary:
	var spells = get_basic_spells()
	if spells.is_empty():
		return {}
	return spells[randi() % spells.size()]

## Roll 2d6, return index (0-10) for race/class table.
func roll_2d6_index() -> int:
	return (randi() % 6 + 1) + (randi() % 6 + 1) - 2
