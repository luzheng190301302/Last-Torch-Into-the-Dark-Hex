extends RefCounted
## DungeonTableRules - standardized procedural tables for dungeon layout and dungeon monster rolls.

const NO_FINAL_ROOM_TYPES := {
	"Sewers": true,
	"Entrails": true,
	"Mega Dungeon": true,
	"Cave": true,
	"Mine": true,
	"Underwater Cave": true,
	"Volcanic Cave": true,
}

const INFINITE_DUNGEON_TYPES := {
	"Mega Dungeon": true,
}

const INITIAL_LAYOUTS := {
	"Palace": {"kind": "room", "shape": "grand_hall", "new_exit_count": 5, "description": "Grand entrance hall with side doors and a central staircase."},
	"Crypt": {"kind": "staircase", "shape": "entrance_staircase", "new_exit_count": 1, "description": "A staircase descends into the crypt."},
	"Tomb": {"kind": "corridor", "shape": "long_corridor", "new_exit_count": 3, "description": "A long corridor with two side doors and a door at the far end."},
	"Sanctuary": {"kind": "staircase", "shape": "chapel_staircase", "new_exit_count": 1, "description": "A dark staircase descends beneath the ruined chapel."},
	"Temple": {"kind": "corridor", "shape": "entrance_corridor", "new_exit_count": 4, "description": "An entrance corridor with four doors branching ahead."},
	"Prison": {"kind": "staircase", "shape": "prison_staircase", "new_exit_count": 1, "description": "A reinforced trapdoor hides the prison staircase."},
	"Sewers": {"kind": "wide_tunnel", "shape": "sewer_intersection", "new_exit_count": 4, "description": "A foul tunnel intersection with dark water flowing in four directions."},
	"Citadel": {"kind": "room", "shape": "citadel_hall", "new_exit_count": 6, "description": "A huge dwarven hall with six doors leading onward."},
	"Pyramid": {"kind": "staircase", "shape": "pyramid_staircase", "new_exit_count": 1, "description": "A long hidden staircase descends into the pyramid."},
	"Ziggurat": {"kind": "room", "shape": "square_chamber", "new_exit_count": 4, "description": "A large square chamber with one door on each wall."},
	"Laboratory": {"kind": "staircase", "shape": "laboratory_staircase", "new_exit_count": 1, "description": "A slime-covered stairway leads to a rusted metal door."},
	"Necropolis": {"kind": "staircase", "shape": "necropolis_staircase", "new_exit_count": 1, "description": "A long staircase leads down from the mausoleum."},
	"Entrails": {"kind": "wide_tunnel", "shape": "flesh_tunnel", "new_exit_count": 1, "description": "A disgusting biological tunnel extends into the creature's body."},
	"Mega Dungeon": {"kind": "staircase", "shape": "mega_dungeon_staircase", "new_exit_count": 1, "description": "A huge rusted stair descends into the depths."},
	"Cave": {"kind": "wide_tunnel", "shape": "wide_tunnel", "new_exit_count": 1, "description": "A wide cave tunnel is the only visible way forward."},
	"Mine": {"kind": "wide_tunnel", "shape": "mine_wide_tunnel", "new_exit_count": 1, "description": "A wide tunnel with rails disappears into the darkness."},
	"Underwater Cave": {"kind": "wide_tunnel", "shape": "underwater_wide_tunnel", "new_exit_count": 1, "description": "A submerged cave tunnel stretches forward below the water."},
	"Volcanic Cave": {"kind": "wide_tunnel", "shape": "volcanic_wide_tunnel", "new_exit_count": 1, "description": "A hot volcanic cave tunnel leads deeper underground."},
}

static func get_initial_layout(dungeon_type: String) -> Dictionary:
	return INITIAL_LAYOUTS.get(dungeon_type, {"kind": "room", "shape": "entrance", "new_exit_count": 1, "description": "A dark entrance leads onward."}).duplicate(true)

static func has_final_room(dungeon_type: String) -> bool:
	return not NO_FINAL_ROOM_TYPES.has(dungeon_type)

static func is_infinite_dungeon(dungeon_type: String) -> bool:
	return INFINITE_DUNGEON_TYPES.has(dungeon_type)

static func is_room_like(kind: String) -> bool:
	return kind in ["room", "final_room", "grotto", "organ"]

static func can_roll_monsters(kind: String) -> bool:
	return kind in ["room", "corridor", "grotto", "organ", "wide_tunnel"]

static func _segment(kind: String, shape: String, new_exit_count: int, description: String, is_staircase: bool = false) -> Dictionary:
	return {
		"kind": kind,
		"shape": shape,
		"new_exit_count": new_exit_count,
		"description": description,
		"is_staircase": is_staircase,
	}

static func _monster(name: String, hp: int, damage: int, traits: Array = []) -> Dictionary:
	return {
		"name": name,
		"count_formula": "1",
		"hp": hp,
		"damage": damage,
		"traits": traits.duplicate(true),
	}

static func _group(name: String, count_formula: String, hp: int, damage: int, traits: Array = []) -> Dictionary:
	return {
		"name": name,
		"count_formula": count_formula,
		"hp": hp,
		"damage": damage,
		"traits": traits.duplicate(true),
	}

static func _roll_count(formula: String) -> int:
	var text = formula.strip_edges().to_lower()
	if text == "1":
		return 1
	if text.is_valid_int():
		return max(1, int(text))
	if text == "1d6":
		return randi() % 6 + 1
	if text == "2d6":
		return (randi() % 6 + 1) + (randi() % 6 + 1)
	return 1

static func _roll_2d6() -> int:
	return (randi() % 6 + 1) + (randi() % 6 + 1)

static func _expand_monster_group(group: Array) -> Array:
	var monsters: Array = []
	for entry in group:
		var count = _roll_count(str(entry.get("count_formula", "1")))
		for i in range(count):
			monsters.append({
				"id": "%s_%d" % [str(entry.get("name", "monster")).to_lower().replace(" ", "_"), i + 1],
				"name": str(entry.get("name", "Monster")),
				"hp": int(entry.get("hp", 1)),
				"hp_max": int(entry.get("hp", 1)),
				"damage": int(entry.get("damage", 0)),
				"traits": entry.get("traits", []).duplicate(true),
				"statuses": [],
			})
	return monsters

static func _build_monster_summary(monsters: Array) -> String:
	if monsters.is_empty():
		return "No monsters."

	var counts: Dictionary = {}
	for monster in monsters:
		var name = str(monster.get("name", "Monster"))
		counts[name] = int(counts.get(name, 0)) + 1

	var parts: Array[String] = []
	for name in counts.keys():
		var count = int(counts[name])
		if count == 1:
			parts.append(name)
		else:
			parts.append("%d %s" % [count, name])
	return ", ".join(parts)

static func roll_segment_outcome(dungeon_type: String, from_kind: String, current_depth: int, dungeon_state: Dictionary) -> Dictionary:
	var table_key = _table_key_for_kind(from_kind)
	var row = randi() % 6 + 1
	var table = _get_segment_table(dungeon_type)
	var entry = table.get(table_key, {}).get(str(row), null)
	if entry == null:
		entry = {"kind": "room", "shape": "medium_room", "new_exit_count": 0, "description": "A medium room."}

	var outcome = entry.duplicate(true)
	outcome["roll"] = row

	if bool(outcome.get("is_staircase", false)):
		if has_final_room(dungeon_type) and current_depth >= 2:
			return {
				"kind": "final_room",
				"shape": "final_room",
				"new_exit_count": 0,
				"description": "The Final Room. The dungeon boss should await here.",
				"depth_change": 1,
				"roll": row,
			}
		outcome["depth_change"] = 1
	else:
		outcome["depth_change"] = int(outcome.get("depth_change", 0))

	if dungeon_type == "Entrails" and outcome.get("kind", "") == "organ" and str(outcome.get("shape", "")).contains("large"):
		var counters = dungeon_state.get("special_counters", {})
		if int(counters.get("large_organs", 0)) >= 3 and row == 1:
			return {
				"kind": "dead_end",
				"shape": "exit_tunnel",
				"new_exit_count": 0,
				"description": "The tunnel narrows toward the dungeon exit.",
				"depth_change": 0,
				"roll": row,
			}

	return outcome

static func _table_key_for_kind(kind: String) -> String:
	match kind:
		"staircase":
			return "from_staircase"
		"corridor":
			return "from_corridor"
		"room", "final_room", "grotto", "organ":
			return "from_room"
		"wide_tunnel":
			return "from_wide_tunnel"
		"narrow_tunnel":
			return "from_narrow_tunnel"
		_:
			return "from_room"

static func _get_segment_table(dungeon_type: String) -> Dictionary:
	match dungeon_type:
		"Palace", "Crypt", "Tomb", "Sanctuary", "Temple", "Prison":
			return _classic_v1_segment_table()
		"Citadel":
			return _citadel_segment_table()
		"Pyramid":
			return _pyramid_segment_table()
		"Necropolis":
			return _necropolis_segment_table()
		"Ziggurat":
			return _ziggurat_segment_table()
		"Laboratory":
			return _laboratory_segment_table()
		"Mega Dungeon":
			return _mega_dungeon_segment_table()
		"Sewers":
			return _sewers_segment_table()
		"Entrails":
			return _entrails_segment_table()
		"Cave", "Mine", "Underwater Cave", "Volcanic Cave":
			return _cave_segment_table()
		_:
			return _classic_v1_segment_table()

static func _classic_v1_segment_table() -> Dictionary:
	return {
		"from_staircase": {
			"1": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"2": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"3": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"4": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"5": _segment("corridor", "corridor", 3, "Corridor with three other doors."),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
		"from_corridor": {
			"1": _segment("room", "small_room", 1, "Small room with another door."),
			"2": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"3": _segment("room", "wide_room", 1, "Wide room with another door."),
			"4": _segment("room", "wide_room", 2, "Wide room with two other doors."),
			"5": _segment("room", "large_room", 2, "Large room with two other doors."),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
		"from_room": {
			"1": _segment("room", "small_room", 1, "Small room with another door."),
			"2": _segment("room", "medium_room", 0, "Medium size room."),
			"3": _segment("room", "medium_room", 0, "Medium size room."),
			"4": _segment("room", "wide_room", 0, "Wide room."),
			"5": _segment("room", "large_hall", 0, "Large room with pillars."),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
	}

static func _citadel_segment_table() -> Dictionary:
	return {
		"from_staircase": {
			"1": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"2": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"3": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"4": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"5": _segment("corridor", "corridor", 3, "Corridor with three other doors."),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
		"from_corridor": {
			"1": _segment("room", "small_room", 1, "Small room with another door."),
			"2": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"3": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"4": _segment("room", "wide_room", 2, "Wide room with two other doors."),
			"5": _segment("room", "wide_room", 2, "Wide room with two other doors."),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
		"from_room": {
			"1": _segment("room", "small_room", 0, "Small room."),
			"2": _segment("room", "medium_room", 0, "Medium size room."),
			"3": _segment("room", "medium_room", 0, "Medium size room."),
			"4": _segment("room", "big_room", 0, "Big room."),
			"5": _segment("room", "large_hall", 0, "Large hall with pillars."),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
	}

static func _pyramid_segment_table() -> Dictionary:
	return {
		"from_staircase": {
			"1": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"2": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"3": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"4": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"5": _segment("corridor", "corridor", 3, "Corridor with three other doors."),
			"6": _segment("corridor", "corridor", 3, "Corridor with three other doors."),
		},
		"from_corridor": {
			"1": _segment("room", "small_room", 1, "Small room with another door."),
			"2": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"3": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"4": _segment("room", "wide_room", 2, "Wide room with two other doors."),
			"5": _segment("room", "wide_room", 2, "Wide room with two other doors."),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
		"from_room": {
			"1": _segment("room", "small_room", 0, "Small room."),
			"2": _segment("room", "medium_room", 0, "Medium size room."),
			"3": _segment("room", "medium_room", 0, "Medium size room."),
			"4": _segment("room", "big_room", 0, "Big room."),
			"5": _segment("room", "large_hall", 0, "Large hall with pillars."),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
	}

static func _necropolis_segment_table() -> Dictionary:
	return {
		"from_staircase": {
			"1": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"2": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"3": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"4": _segment("corridor", "corridor", 3, "Corridor with three other doors."),
			"5": _segment("corridor", "corridor", 3, "Corridor with three other doors."),
			"6": _segment("corridor", "corridor", 3, "Corridor with three other doors."),
		},
		"from_corridor": {
			"1": _segment("room", "small_room", 1, "Small room with another door."),
			"2": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"3": _segment("room", "wide_room", 2, "Wide room with two other doors."),
			"4": _segment("room", "wide_room", 2, "Wide room with two other doors."),
			"5": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
		"from_room": {
			"1": _segment("room", "small_room", 1, "Small room with another door."),
			"2": _segment("room", "medium_room", 0, "Medium size room."),
			"3": _segment("room", "big_room", 0, "Big room."),
			"4": _segment("room", "large_hall", 0, "Large hall with pillars."),
			"5": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
	}

static func _ziggurat_segment_table() -> Dictionary:
	return {
		"from_staircase": {
			"1": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"2": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"3": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"4": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"5": _segment("corridor", "corridor", 3, "Corridor with three other doors."),
			"6": _segment("corridor", "corridor", 3, "Corridor with three other doors."),
		},
		"from_corridor": {
			"1": _segment("room", "small_room", 1, "Small room with another door."),
			"2": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"3": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"4": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"5": _segment("room", "wide_room", 2, "Wide room with two other doors."),
			"6": _segment("room", "wide_room", 2, "Wide room with two other doors."),
		},
		"from_room": {
			"1": _segment("room", "large_hall", 0, "Large hall with pillars."),
			"2": _segment("room", "large_hall", 0, "Large hall with pillars."),
			"3": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"4": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"5": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
	}

static func _laboratory_segment_table() -> Dictionary:
	return {
		"from_staircase": {
			"1": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"2": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"3": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"4": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"5": _segment("corridor", "corridor", 3, "Corridor with three other doors."),
			"6": _segment("corridor", "corridor", 3, "Corridor with three other doors."),
		},
		"from_corridor": {
			"1": _segment("room", "small_room", 1, "Small room with another door."),
			"2": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"3": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"4": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"5": _segment("room", "wide_room", 2, "Wide room with two other doors."),
			"6": _segment("room", "wide_room", 2, "Wide room with two other doors."),
		},
		"from_room": {
			"1": _segment("room", "large_hall", 0, "Large hall with pillars."),
			"2": _segment("room", "large_hall", 0, "Large hall with pillars."),
			"3": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"4": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"5": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
	}

static func _mega_dungeon_segment_table() -> Dictionary:
	return {
		"from_staircase": {
			"1": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"2": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"3": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"4": _segment("corridor", "corridor", 2, "Corridor with two other doors."),
			"5": _segment("corridor", "corridor", 3, "Corridor with three other doors."),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
		"from_corridor": {
			"1": _segment("room", "small_room", 1, "Small room with another door."),
			"2": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"3": _segment("room", "medium_room", 2, "Medium size room with two other doors."),
			"4": _segment("room", "wide_room", 2, "Wide room with two other doors."),
			"5": _segment("room", "big_room", 1, "Big room with another door."),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
		"from_room": {
			"1": _segment("corridor", "corridor", 1, "Corridor with another door."),
			"2": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"3": _segment("room", "medium_room", 1, "Medium size room with another door."),
			"4": _segment("room", "wide_room", 1, "Wide room with another door."),
			"5": _segment("room", "big_room", 1, "Big room with another door."),
			"6": _segment("staircase", "staircase", 1, "Staircase with a door in the end.", true),
		},
	}

static func _sewers_segment_table() -> Dictionary:
	return {
		"from_wide_tunnel": {
			"1": _segment("wide_tunnel", "floodgate_dead_end", 0, "Tunnel that ends in a floodgate."),
			"2": _segment("wide_tunnel", "floodgate_tunnel", 1, "Tunnel follows. Has a floodgate."),
			"3": _segment("wide_tunnel", "floodgate_tunnel", 1, "Tunnel follows. Has a floodgate."),
			"4": _segment("wide_tunnel", "wide_tunnel", 1, "Tunnel follows."),
			"5": _segment("wide_tunnel", "curved_tunnel", 1, "Tunnel follows making a curve."),
			"6": _segment("wide_tunnel", "ladder_tunnel", 1, "Tunnel follows. Has a ladder."),
		},
		"from_corridor": {
			"1": _segment("room", "small_room", 0, "A small room."),
			"2": _segment("room", "small_room", 0, "A small room."),
			"3": _segment("room", "average_room", 0, "An average room."),
			"4": _segment("room", "room_with_floodgate", 0, "A room with a floodgate."),
			"5": _segment("room", "room_with_floodgate", 0, "A room with a floodgate."),
			"6": _segment("room", "room_with_floodgate", 0, "A room with a floodgate."),
		},
		"from_room": {
			"1": _segment("room", "small_room", 0, "A small room."),
			"2": _segment("room", "small_room", 0, "A small room."),
			"3": _segment("room", "average_room", 0, "An average room."),
			"4": _segment("room", "average_room", 0, "An average room."),
			"5": _segment("wide_tunnel", "wide_tunnel", 1, "A tunnel that goes on."),
			"6": _segment("wide_tunnel", "wide_tunnel", 1, "A tunnel that goes on."),
		},
	}

static func _entrails_segment_table() -> Dictionary:
	return {
		"from_wide_tunnel": {
			"1": _segment("wide_tunnel", "wide_tunnel", 1, "The tunnel goes on."),
			"2": _segment("wide_tunnel", "wide_tunnel_with_side_branch", 2, "Wide tunnel follows. There is a narrow tunnel on the side."),
			"3": _segment("wide_tunnel", "wide_tunnel_with_side_branch", 2, "Wide tunnel follows. There is a narrow tunnel on the side."),
			"4": _segment("wide_tunnel", "wide_tunnel_with_side_branch", 2, "Wide tunnel follows. There is a narrow tunnel on the side."),
			"5": _segment("organ", "large_organ", 1, "Arrives in a big organ. Wide tunnel goes forward."),
			"6": _segment("organ", "large_organ", 2, "Arrives in a big organ. The tunnel splits into two narrow tunnels."),
		},
		"from_narrow_tunnel": {
			"1": _segment("organ", "small_organ", 0, "It ends up in a small organ."),
			"2": _segment("organ", "large_organ", 0, "It ends up in a big organ."),
			"3": _segment("organ", "large_organ", 0, "It ends up in a big organ."),
			"4": _segment("organ", "small_organ", 1, "A small organ. Narrow tunnel goes on."),
			"5": _segment("narrow_tunnel", "narrow_tunnel", 1, "Narrow tunnel goes on."),
			"6": _segment("narrow_tunnel", "split_narrow_tunnel", 2, "The tunnel splits into two narrow tunnels."),
		},
		"from_room": {
			"1": _segment("wide_tunnel", "wide_tunnel", 1, "The wide tunnel goes forward."),
			"2": _segment("wide_tunnel", "wide_tunnel", 1, "The wide tunnel goes forward."),
			"3": _segment("narrow_tunnel", "narrow_tunnel", 1, "A narrow tunnel goes on."),
			"4": _segment("narrow_tunnel", "narrow_tunnel", 1, "A narrow tunnel goes on."),
			"5": _segment("wide_tunnel", "wide_tunnel", 1, "The wide tunnel goes forward."),
			"6": _segment("narrow_tunnel", "split_narrow_tunnel", 2, "The tunnel splits into two narrow tunnels."),
		},
	}

static func _cave_segment_table() -> Dictionary:
	return {
		"from_wide_tunnel": {
			"1": _segment("narrow_tunnel", "narrow_tunnel", 1, "The tunnel narrows."),
			"2": _segment("wide_tunnel", "wide_tunnel_with_side_branch", 2, "Wide tunnel follows. There is a narrow tunnel on the side."),
			"3": _segment("wide_tunnel", "wide_tunnel_with_side_branch", 2, "Wide tunnel follows. There is a narrow tunnel on the side."),
			"4": _segment("grotto", "big_grotto", 1, "A big grotto. The wide tunnel goes forward."),
			"5": _segment("wide_tunnel", "wide_tunnel", 1, "Wide tunnel goes forward."),
			"6": _segment("wide_tunnel", "wide_tunnel", 1, "Wide tunnel goes forward."),
		},
		"from_narrow_tunnel": {
			"1": _segment("grotto", "small_grotto", 0, "It ends up in a small grotto."),
			"2": _segment("grotto", "big_grotto", 0, "It ends up in a big grotto."),
			"3": _segment("grotto", "small_grotto", 1, "A small grotto. Narrow tunnel goes on."),
			"4": _segment("grotto", "big_grotto", 1, "A big grotto. Narrow tunnel goes on."),
			"5": _segment("narrow_tunnel", "narrow_tunnel", 1, "Narrow tunnel goes on."),
			"6": _segment("narrow_tunnel", "narrow_tunnel", 1, "Narrow tunnel goes on."),
		},
		"from_room": {
			"1": _segment("wide_tunnel", "wide_tunnel", 1, "Wide tunnel goes forward."),
			"2": _segment("wide_tunnel", "wide_tunnel", 1, "Wide tunnel goes forward."),
			"3": _segment("narrow_tunnel", "narrow_tunnel", 1, "Narrow tunnel goes on."),
			"4": _segment("narrow_tunnel", "narrow_tunnel", 1, "Narrow tunnel goes on."),
			"5": _segment("room", "hidden_prison_door", 0, "A hidden door that leads to a Prison."),
			"6": _segment("wide_tunnel", "lower_complex", 1, "A hole to a new cave complex below."),
		},
	}

static func roll_mega_dungeon_faction() -> Dictionary:
	var roll = randi() % 6 + 1
	var factions := {
		"1": {
			"name": "The Bloody Court",
			"common": [_group("Cursed Elf", "3", 5, 2, ["Loot"])],
			"unusual": [_monster("Hell Hound", 15, 4, ["Firebreath"])],
			"rare": [_monster("Vampire Elven King", 23, 4, ["Regeneration"])],
		},
		"2": {
			"name": "The Flatulents",
			"common": [_group("Goblin", "1d6", 3, 1, ["Explosive"])],
			"unusual": [_monster("Troll", 20, 4, ["Regeneration"])],
			"rare": [_monster("Goblin King", 20, 1, ["Explosive"])],
		},
		"3": {
			"name": "Green Legion",
			"common": [_group("Orc Soldier", "2", 7, 3, ["Loot"])],
			"unusual": [_monster("Orc General", 9, 5, ["Horde"])],
			"rare": [_monster("Orc War Hero", 19, 5, ["Horde"])],
		},
		"4": {
			"name": "Fungi Kingdom",
			"common": [_group("Fungoid", "3", 4, 2, ["Regeneration"])],
			"unusual": [_monster("Fungomaster", 20, 2, ["Regeneration"])],
			"rare": [_monster("Giant Mushroom", 100, 6, ["Paralyze"])],
		},
		"5": {
			"name": "Devotees of Death",
			"common": [_group("Skeleton", "1d6", 4, 1, ["Undead"])],
			"unusual": [_monster("Cleric of Death", 10, 5, ["Necromancy"])],
			"rare": [_monster("Avatar of Death", 50, 6, ["Deathtouch"])],
		},
		"6": {
			"name": "Cult of the Dragon",
			"common": [_group("Dragon Cultist", "3", 5, 2, ["Loot"])],
			"unusual": [_monster("Dragon", 30, 7, ["Firebreath"])],
			"rare": [_monster("Ancient Dragon", 70, 8, ["Firebreath"])],
		},
	}
	var faction = factions.get(str(roll), {}).duplicate(true)
	faction["roll"] = roll
	return faction

static func roll_monster_encounter(dungeon_type: String, segment_kind: String, dungeon_state: Dictionary) -> Dictionary:
	if segment_kind == "final_room":
		return _roll_final_room_boss(dungeon_type)
	if not can_roll_monsters(segment_kind):
		return {"roll": 0, "monsters": [], "summary": "No monster roll in this segment."}

	if dungeon_type == "Mega Dungeon":
		return _roll_mega_dungeon_monsters(dungeon_state)

	var table = _get_monster_table(dungeon_type)
	var roll = _roll_2d6()
	var entry = table.get(str(roll), [])
	var monsters = _expand_monster_group(entry)

	if dungeon_type == "Underwater Cave" and roll >= 9:
		monsters = _expand_monster_group([
			_monster("Killer Octopus", 50, 5, ["Paralyze"])
		])
	elif dungeon_type == "Volcanic Cave" and roll >= 9:
		monsters = _expand_monster_group([
			_monster("Magma Monster", 30, 3, ["Firebreath"])
		])

	return {
		"roll": roll,
		"monsters": monsters,
		"summary": _build_monster_summary(monsters),
	}

static func _roll_final_room_boss(dungeon_type: String) -> Dictionary:
	match dungeon_type:
		"Palace":
			return _build_boss_result(randi() % 6 + 1, {
				1: [_monster("Zombie Baron", 30, 4, ["Undead"])],
				2: [_monster("Mad King", 22, 2, ["Explosive"])],
				3: [_monster("Ghost Lady", 13, 3, ["Intangible"])],
				4: [_group("Unholy Gargoyle", "2", 12, 3, ["Stoneskin"])],
				5: [_monster("Necromancer", 16, 7, ["Necromancy"])],
				6: [_monster("Orc King", 24, 5, ["Horde"])],
			})
		"Crypt":
			return _build_boss_result(randi() % 6 + 1, {
				1: [_monster("Spider Queen", 20, 3, ["Paralyze"])],
				2: [_monster("Death Dessert", 30, 2)],
				3: [_monster("Death Boatman", 20, 2, ["Deathtouch"])],
				4: [_monster("Master Vampire", 20, 5, ["Regeneration"])],
				5: [_monster("Eternal Warrior", 10, 5, ["Intangible"])],
				6: [_monster("Vampiric Beast", 19, 7)],
			})
		"Tomb":
			return _build_boss_result(randi() % 6 + 1, {
				1: [_monster("Emperor Scorpio", 20, 3, ["Poison"])],
				2: [_monster("Skeleton King", 12, 7, ["Undead"])],
				3: [_monster("Queen of Bladed Hands", 11, 10)],
				4: [_monster("Ghost King of the Lost Swamp", 10, 4, ["Intangible"])],
				5: [_group("Necrotic King", "7", 4, 1, ["Undead"])],
				6: [_monster("Lich King of the Ethernal Wars", 22, 6, ["Necromancy", "Undead"])],
			})
		"Sanctuary":
			return _build_boss_result(randi() % 6 + 1, {
				1: [_monster("Rat God", 30, 5, ["Poison"])],
				2: [_group("Nether Guardian", "2", 9, 3, ["Intangible"])],
				3: [_monster("Aberration", 29, 4, ["Weakness"])],
				4: [_monster("Faceless Goddess", 40, 7, ["Sorcery"])],
				5: [_monster("God of Destruction", 40, 8)],
				6: [_monster("Fallen Angel of Vengeance", 25, 8, ["Sorcery"])],
			})
		"Temple":
			return _build_boss_result(randi() % 6 + 1, {
				1: [_monster("Tentacle God", 20, 6, ["Regeneration"])],
				2: [_monster("Bloody Beast", 23, 4, ["Weakness"])],
				3: [_monster("Meow Horror", 40, 2)],
				4: [_group("Watcher", "3", 10, 3)],
				5: [_monster("Demon Lord", 30, 6, ["Firebreath"])],
				6: [_monster("Serpent God", 30, 3, ["Poison"])],
			})
		"Prison":
			return _build_boss_result(randi() % 6 + 1, {
				1: [_monster("Fire Serpent", 20, 3, ["Firebreath"])],
				2: [_monster("Deadly Stinger Giant Wasp", 22, 4, ["Poison"])],
				3: [_group("Hell Hound", "2", 10, 3, ["Firebreath"])],
				4: [_monster("Medusa", 20, 4, ["Paralyze"])],
				5: [_monster("Cursed Ogre", 20, 7)],
				6: [_monster("Dragon", 28, 7, ["Firebreath"])],
			})
		"Citadel":
			return _build_boss_result(randi() % 6 + 1, {
				1: [_monster("Grim Reaper", 50, 3, ["Deathtouch"])],
				2: [_monster("Bolrag", 40, 6, ["Firebreath"])],
				3: [_monster("Minotaur", 30, 7, ["Horde"])],
				4: [_monster("Ghost of the Dwarf King", 20, 5, ["Intangible"])],
				5: [_monster("Orc Shaman Leader", 20, 2, ["Sorcery", "Horde"]), _group("Orc", "3", 6, 3, ["Loot"])],
				6: [_monster("Cursed King", 30, 7, ["Necromancy"])],
			})
		"Pyramid":
			return _build_boss_result(randi() % 6 + 1, {
				1: [_monster("Emperor Scorpio", 30, 3, ["Poison"])],
				2: [_monster("Desert King", 20, 7, ["Undead"])],
				3: [_monster("Eternal Queen", 12, 1, ["Sorcery"]), _group("Mummified Soldier", "10", 5, 2, ["Undead"])],
				4: [_monster("Evil Mirage", 12, 5, ["Intangible"])],
				5: [_monster("Giant Winged Scarab", 60, 3, ["Firebreath"])],
				6: [_monster("Jackal God", 50, 7, ["Necromancy"])],
			})
		"Ziggurat":
			return _build_boss_result(randi() % 6 + 1, {
				1: [_monster("Medusa", 20, 7, ["Paralyze"])],
				2: [_monster("Sacred Skull", 20, 6, ["Regeneration"])],
				3: [_monster("Hagork, God of Orcs", 30, 7, ["Horde"])],
				4: [_monster("Mysterious Peacock", 17, 5, ["Sorcery"])],
				5: [_monster("Feathered Priestess", 50, 2, ["Sorcery"])],
				6: [_monster("Sun God of the Feathered Spear", 80, 8, ["Weakness"])],
			})
		"Laboratory":
			return _build_boss_result(randi() % 6 + 1, {
				1: [_monster("Undead Alchemist King", 20, 5, ["Undead", "Poison"])],
				2: [_monster("Alchemical Abomination", 50, 3, ["Poison", "Paralyze"])],
				3: [_monster("Explosive Blob", 60, 2, ["Poison", "Explosive"])],
				4: [_monster("Toxic Beast", 40, 3, ["Poison"])],
				5: [_monster("Flammable Monster", 35, 4, ["Firebreath"])],
				6: [_monster("Undead Alchemist King", 30, 5, ["Undead", "Poison"])],
			})
		"Necropolis":
			return _roll_necropolis_boss()
		_:
			return {"roll": 0, "monsters": [], "summary": "The Final Room is empty."}

static func _build_boss_result(roll: int, entries: Dictionary) -> Dictionary:
	var monsters = _expand_monster_group(entries.get(roll, []))
	return {
		"roll": roll,
		"monsters": monsters,
		"summary": _build_monster_summary(monsters),
	}

static func _roll_necropolis_boss() -> Dictionary:
	var part_1_roll = randi() % 6 + 1
	var part_2_roll = randi() % 6 + 1
	var part_3_roll = randi() % 6 + 1

	var prefix_data = {
		1: {"prefix": "Colossal", "hp_bonus": 30, "damage_bonus": 0, "traits": []},
		2: {"prefix": "Giant", "hp_bonus": 15, "damage_bonus": 0, "traits": []},
		3: {"prefix": "Monstrous", "hp_bonus": 0, "damage_bonus": 2, "traits": []},
		4: {"prefix": "Poisonous", "hp_bonus": 0, "damage_bonus": 0, "traits": ["Poison"]},
		5: {"prefix": "Dying", "hp_bonus": -5, "damage_bonus": 0, "traits": []},
		6: {"prefix": "Stone", "hp_bonus": 0, "damage_bonus": 0, "traits": ["Stoneskin"]},
	}
	var core_data = {
		1: {"name": "Animal", "hp": 20, "damage": 3, "traits": []},
		2: {"name": "Skeleton", "hp": 12, "damage": 4, "traits": ["Undead"]},
		3: {"name": "Zombie", "hp": 15, "damage": 5, "traits": ["Undead"]},
		4: {"name": "Ghost", "hp": 12, "damage": 4, "traits": ["Intangible"]},
		5: {"name": "Necromancer", "hp": 20, "damage": 4, "traits": ["Necromancy"]},
		6: {"name": "Lich", "hp": 25, "damage": 6, "traits": ["Necromancy", "Undead"]},
	}
	var suffix_data = {
		1: {"suffix": "of Death", "hp_bonus": 0, "damage_bonus": 0, "traits": ["Deathtouch"]},
		2: {"suffix": "of the Blades", "hp_bonus": 0, "damage_bonus": 2, "traits": []},
		3: {"suffix": "from Hell", "hp_bonus": 0, "damage_bonus": 0, "traits": ["Firebreath"]},
		4: {"suffix": "from the Ice", "hp_bonus": 0, "damage_bonus": 0, "traits": ["Paralyze"]},
		5: {"suffix": "of Ancient Times", "hp_bonus": 30, "damage_bonus": 0, "traits": []},
		6: {"suffix": "Forgotten by the Gods", "hp_bonus": 40, "damage_bonus": 0, "traits": []},
	}

	var prefix = prefix_data.get(part_1_roll, {})
	var core = core_data.get(part_2_roll, {})
	var suffix = suffix_data.get(part_3_roll, {})
	var traits = _merge_traits([
		prefix.get("traits", []),
		core.get("traits", []),
		suffix.get("traits", []),
	])
	var boss = _monster(
		"%s %s %s" % [str(prefix.get("prefix", "")), str(core.get("name", "Boss")), str(suffix.get("suffix", ""))],
		max(1, int(core.get("hp", 1)) + int(prefix.get("hp_bonus", 0)) + int(suffix.get("hp_bonus", 0))),
		max(0, int(core.get("damage", 0)) + int(prefix.get("damage_bonus", 0)) + int(suffix.get("damage_bonus", 0))),
		traits
	)
	var monsters = _expand_monster_group([boss])
	return {
		"roll": part_1_roll * 100 + part_2_roll * 10 + part_3_roll,
		"monsters": monsters,
		"summary": _build_monster_summary(monsters),
	}

static func _merge_traits(trait_sets: Array) -> Array:
	var merged: Array = []
	for trait_list in trait_sets:
		for trait_name in trait_list:
			if not merged.has(trait_name):
				merged.append(trait_name)
	return merged

static func _roll_mega_dungeon_monsters(dungeon_state: Dictionary) -> Dictionary:
	var current_depth = int(dungeon_state.get("current_depth", 1))
	var faction_state = dungeon_state.get("faction_state", {})
	var faction = faction_state.get(str(current_depth), {})
	if faction.is_empty():
		faction = roll_mega_dungeon_faction()

	var roll = _roll_2d6()
	var monsters: Array = []
	match roll:
		2:
			monsters = _expand_monster_group([_monster("Faction Mercenary Ogre", 40, 3, ["Weakness"])])
		3:
			monsters = _expand_monster_group(faction.get("rare", []))
		4:
			monsters = _expand_monster_group(faction.get("unusual", []))
		5:
			monsters = _expand_monster_group([_monster("Floating Evil Eye", 20, 2, ["Paralyze"])])
		6:
			monsters = _expand_monster_group(faction.get("common", []))
		7, 8:
			monsters = []
		9:
			monsters = _expand_monster_group(faction.get("common", []))
		10:
			monsters = _expand_monster_group([_monster("Giant Spider", 10, 4, ["Paralyze"])])
		11:
			monsters = _expand_monster_group(faction.get("unusual", []))
		12:
			monsters = _expand_monster_group(faction.get("rare", []))

	return {
		"roll": roll,
		"monsters": monsters,
		"summary": "%s: %s" % [str(faction.get("name", "Unknown Faction")), _build_monster_summary(monsters)],
		"faction": faction,
	}

static func _get_monster_table(dungeon_type: String) -> Dictionary:
	match dungeon_type:
		"Palace":
			return {
				"2": [_monster("Minotaur", 12, 5)],
				"3": [_group("Orc", "2", 6, 3, ["Loot"])],
				"4": [_group("Orc", "1", 6, 3, ["Loot"])],
				"5": [_group("Giant Rat", "1d6", 2, 1)],
				"6": [_group("Goblin", "1d6", 3, 1, ["Explosive"])],
				"7": [],
				"8": [],
				"9": [_group("Living Armor", "2", 8, 3)],
				"10": [_group("Fungoid", "3", 4, 2, ["Loot", "Regeneration"])],
				"11": [_monster("Bone Golem", 12, 5, ["Undead"])],
				"12": [_monster("Walking Slime", 10, 1, ["Loot", "Regeneration"])],
			}
		"Crypt":
			return {
				"2": [_monster("Vampire Servant", 9, 4, ["Regeneration"])],
				"3": [_monster("Giant Leech", 10, 4)],
				"4": [_group("Skeleton", "3", 4, 1, ["Undead"])],
				"5": [_monster("Ghoul", 6, 3, ["Regeneration"])],
				"6": [_group("Goblin", "1d6", 3, 1, ["Explosive"])],
				"7": [],
				"8": [],
				"9": [_group("Bat", "1d6", 1, 1, ["Poison"])],
				"10": [_monster("Giant Spider", 10, 4, ["Paralyze"])],
				"11": [_group("Fungoid", "3", 4, 2, ["Loot", "Regeneration"])],
				"12": [_group("Giant Spider", "2", 10, 4, ["Paralyze"])],
			}
		"Tomb":
			return {
				"2": [_monster("Ghost of the Prince", 6, 4, ["Intangible"])],
				"3": [_monster("Bone Golem", 12, 5, ["Undead"])],
				"4": [_group("Skeleton Soldier", "2", 4, 2, ["Undead"])],
				"5": [_group("Living Armor", "1", 8, 3)],
				"6": [_group("Goblin", "1d6", 3, 1, ["Explosive"])],
				"7": [],
				"8": [],
				"9": [_group("Scorpion", "1d6", 2, 1, ["Poison"])],
				"10": [_group("Living Armor", "2", 8, 3)],
				"11": [_group("Fungoid", "3", 4, 2, ["Loot", "Regeneration"])],
				"12": [_monster("Giant Spider", 10, 4, ["Paralyze"])],
			}
		"Sanctuary":
			return {
				"2": [_group("Wisp", "8", 2, 1)],
				"3": [_group("Fungoid", "3", 4, 2, ["Loot", "Regeneration"])],
				"4": [_group("Warrior Angel", "3", 4, 2)],
				"5": [_monster("Sentinel Angel", 5, 3, ["Sorcery"])],
				"6": [_group("Goblin", "1d6", 3, 1, ["Explosive"])],
				"7": [],
				"8": [],
				"9": [_group("Orc", "2", 6, 3, ["Loot"])],
				"10": [_monster("Giant Angel Statue", 10, 5, ["Stoneskin"])],
				"11": [_monster("Giant Spider", 10, 4, ["Paralyze"])],
				"12": [_monster("Fallen Angel of Putrification", 18, 4, ["Poison"])],
			}
		"Temple":
			return {
				"2": [_group("Imp", "4", 2, 1)],
				"3": [_group("Fungoid", "3", 4, 2, ["Loot", "Regeneration"])],
				"4": [_group("Cultist", "1d6", 4, 1)],
				"5": [_group("Serpent", "1d6", 2, 1, ["Poison"])],
				"6": [_group("Goblin", "1d6", 3, 1, ["Explosive"])],
				"7": [],
				"8": [],
				"9": [_group("Orc", "2", 6, 3, ["Loot"])],
				"10": [_monster("Serpent Golem", 10, 5, ["Poison"])],
				"11": [_monster("Giant Serpent", 17, 3, ["Paralyze"])],
				"12": [_monster("Gargoyle", 12, 3, ["Stoneskin"])],
			}
		"Prison":
			return {
				"2": [_monster("Cave Troll", 18, 5, ["Regeneration"])],
				"3": [_monster("Orc Leader", 10, 3, ["Loot", "Horde"])],
				"4": [_group("Orc", "2", 6, 3, ["Loot"])],
				"5": [_group("Orc", "1", 6, 3, ["Loot"])],
				"6": [_group("Goblin", "1d6", 3, 1, ["Explosive"])],
				"7": [],
				"8": [],
				"9": [_group("Living Armor", "2", 8, 3)],
				"10": [_group("Fungoid", "3", 4, 2, ["Loot", "Regeneration"])],
				"11": [_monster("Bone Golem", 12, 5, ["Undead"])],
				"12": [_monster("Giant Magic Turtle", 30, 2, ["Sorcery"])],
			}
		"Sewers":
			return {
				"2": [_monster("Rat Swarm", 20, 2, ["Regeneration"])],
				"3": [_monster("Cockroaches Swarm", 26, 1, ["Regeneration"])],
				"4": [_group("Goblin", "1d6", 3, 1, ["Explosive"])],
				"5": [_monster("Sewer Worm", 10, 3, ["Poison"])],
				"6": [_group("Giant Rat", "1d6", 2, 1)],
				"7": [],
				"8": [],
				"9": [_monster("Trash Golem", 15, 4, ["Weakness"])],
				"10": [_group("Bandit", "4", 5, 2, ["Loot"])],
				"11": [_monster("Walking Slime", 10, 1, ["Loot", "Regeneration"])],
				"12": [_monster("Giant Crocodile", 30, 5)],
			}
		"Citadel":
			return {
				"2": [_monster("Orc Leader", 12, 5, ["Loot", "Horde"])],
				"3": [_group("Orc", "3", 6, 3, ["Loot"])],
				"4": [_group("Orc", "2", 6, 3, ["Loot"])],
				"5": [_group("Orc", "1", 6, 3, ["Loot"])],
				"6": [_group("Goblin", "1d6", 3, 1, ["Explosive"])],
				"7": [],
				"8": [],
				"9": [_group("Dwarf Skeleton", "2", 4, 3, ["Undead"])],
				"10": [_monster("Dwarf Ghost", 6, 4, ["Intangible"])],
				"11": [_monster("Bones and Stone Golem", 15, 6, ["Undead"])],
				"12": [_monster("Walking Slime", 10, 1, ["Loot", "Regeneration"])],
			}
		"Pyramid":
			return {
				"2": [_monster("Mummified Priestess", 7, 2, ["Sorcery"])],
				"3": [_group("Mummified Soldier", "3", 5, 2, ["Undead"])],
				"4": [_group("Mummified Soldier", "2", 5, 2, ["Undead"])],
				"5": [_group("Living Armor", "2", 8, 3)],
				"6": [_group("Giant Scarab", "1d6", 3, 2)],
				"7": [],
				"8": [],
				"9": [_group("Scorpion", "1d6", 2, 1, ["Poison"])],
				"10": [_group("Living Armor", "3", 8, 3)],
				"11": [_monster("Jackal God Living Statue", 10, 3, ["Stoneskin"])],
				"12": [_monster("Giant Spider", 10, 4, ["Paralyze"])],
			}
		"Ziggurat":
			return {
				"2": [_monster("Boar Tribe Leader", 15, 5, ["Loot"])],
				"3": [_group("Boar Soldier", "3", 6, 3, ["Loot"])],
				"4": [_group("Boar Soldier", "2", 6, 3, ["Loot"])],
				"5": [_monster("Goblin Assassin", 3, 3, ["Explosive"])],
				"6": [_group("Goblin", "1d6", 3, 1, ["Explosive"])],
				"7": [],
				"8": [],
				"9": [_monster("Panther", 5, 4)],
				"10": [_monster("Giant Bat", 10, 4, ["Poison"])],
				"11": [_monster("Sun God Living Statue", 15, 6, ["Stoneskin"])],
				"12": [_monster("Giant Feathered Serpent", 12, 3)],
			}
		"Laboratory":
			return {
				"2": [_monster("Sewn Ogre", 40, 3, ["Undead", "Weakness"])],
				"3": [_monster("Floating Evil Eye", 20, 2, ["Paralyze"])],
				"4": [_group("Toxic Zombie", "2", 4, 3, ["Undead", "Poison"])],
				"5": [_group("Toxic Zombie", "1", 4, 3, ["Undead", "Poison"])],
				"6": [_group("Living Chair", "1d6", 2, 1)],
				"7": [],
				"8": [],
				"9": [_monster("Killer Blob", 9, 3, ["Regeneration"])],
				"10": [_group("Mutant Rat", "3", 6, 3)],
				"11": [_group("Toxic Hound", "3", 5, 3, ["Poison"])],
				"12": [_monster("Aberration", 29, 4, ["Weakness"])],
			}
		"Necropolis":
			return {
				"2": [_monster("Lich", 22, 6, ["Necromancy", "Undead"])],
				"3": [_monster("Ghost King", 10, 4, ["Intangible"])],
				"4": [_monster("Bone Golem", 20, 5, ["Undead"])],
				"5": [_group("Living Armor", "2", 8, 3)],
				"6": [_group("Skeleton Soldier", "2", 4, 2, ["Undead"])],
				"7": [],
				"8": [],
				"9": [_group("Living Armor", "2", 8, 3)],
				"10": [_monster("Giant Spider", 10, 4, ["Paralyze"])],
				"11": [_group("Giant Spider", "2", 10, 4, ["Paralyze"])],
				"12": [_monster("Queen of the Blade Hands", 18, 10)],
			}
		"Entrails":
			return {
				"2": [_monster("Poorly Digested Birthday Cake", 80, 5, ["Weakness"])],
				"3": [_monster("Giant Tick", 17, 7, ["Regeneration"])],
				"4": [_monster("Gut Cleaner Orc", 6, 2, ["Loot"])],
				"5": [_monster("Carrion Worm", 18, 4, ["Weakness"])],
				"6": [_group("Hemogoblin", "2d6", 1, 1, ["Explosive"])],
				"7": [],
				"8": [],
				"9": [_monster("Giant Roundworm", 9, 2)],
				"10": [_group("Giant Roundworm", "2", 9, 2)],
				"11": [_group("Giant Roundworm", "3", 9, 2)],
				"12": [_group("Giant Roundworm", "4", 9, 2)],
			}
		"Mega Dungeon":
			return {}
		"Cave", "Mine", "Underwater Cave", "Volcanic Cave":
			return {
				"2": [_monster("Fungomaster", 20, 2, ["Loot", "Regeneration"])],
				"3": [_group("Fungoid", "4", 4, 2, ["Loot", "Regeneration"])],
				"4": [_group("Fungoid", "3", 4, 2, ["Loot", "Regeneration"])],
				"5": [_group("Goblin", "1d6", 3, 1, ["Explosive"])],
				"6": [_group("Bat", "1d6", 1, 1)],
				"7": [],
				"8": [],
				"9": [_monster("Brown Bear", 13, 4)],
				"10": [_monster("Giant Spider", 10, 4, ["Paralyze"])],
				"11": [_group("Bandit", "3", 5, 2, ["Loot"])],
				"12": [_group("Giant Spider", "3", 10, 4, ["Paralyze"])],
			}
		_:
			return {
				"2": [_monster("Dungeon Beast", 12, 4)],
				"3": [_group("Goblin", "2", 3, 1, ["Explosive"])],
				"4": [_group("Goblin", "1", 3, 1, ["Explosive"])],
				"5": [_group("Bat", "1d6", 1, 1)],
				"6": [_group("Rat", "1d6", 2, 1)],
				"7": [],
				"8": [],
				"9": [_monster("Skeleton", 4, 1, ["Undead"])],
				"10": [_monster("Orc", 6, 3, ["Loot"])],
				"11": [_monster("Bone Golem", 12, 5, ["Undead"])],
				"12": [_monster("Giant Spider", 10, 4, ["Paralyze"])],
			}
