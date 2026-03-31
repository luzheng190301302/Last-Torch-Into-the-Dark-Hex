extends RefCounted
## SigilTrailRules - directed main-story trail planning with guaranteed world patterns.

const WorldGoalRules = preload("res://scripts/core/WorldGoalRules.gd")

const IRON_REGION_MIN_DISTANCE := 6
const IRON_REGION_MAX_DISTANCE := 10
const IRON_REGION_RADIUS := 2
const GRAVE_REGION_MIN_DISTANCE := 8
const GRAVE_REGION_MAX_DISTANCE := 12
const GRAVE_REGION_RADIUS := 2
const RIFT_REGION_MIN_DISTANCE := 10
const RIFT_REGION_MAX_DISTANCE := 14
const RIFT_REGION_RADIUS := 2

const AXIAL_DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
]

const DIRECTION_LABELS := [
	"east",
	"north-east",
	"north-west",
	"west",
	"south-west",
	"south-east",
]

static func ensure_iron_trail(world_goal: Dictionary, world_hex_data: Dictionary, origin_hex: Vector2i, climate: String = "hot") -> Dictionary:
	return ensure_trail(world_goal, world_hex_data, origin_hex, climate, "iron")

static func ensure_trail(world_goal: Dictionary, world_hex_data: Dictionary, origin_hex: Vector2i, climate: String, sigil_id: String) -> Dictionary:
	var updated_world_goal = WorldGoalRules.normalize_world_goal_state(world_goal)
	var sigil = WorldGoalRules.get_sigil_state(updated_world_goal, sigil_id)
	var existing_plan: Dictionary = sigil.get("trail_plan", {}).duplicate(true)
	if not existing_plan.is_empty():
		return {
			"world_goal": updated_world_goal,
			"trail_plan": existing_plan,
			"seed_hexes": [],
			"created": false,
		}

	var plan = _build_trail_plan(sigil_id, world_hex_data, origin_hex, climate)
	updated_world_goal = WorldGoalRules.set_sigil_trail_plan(updated_world_goal, sigil_id, plan)
	return {
		"world_goal": updated_world_goal,
		"trail_plan": plan.duplicate(true),
		"seed_hexes": plan.get("seed_hexes", []).duplicate(true),
		"created": true,
	}

static func build_iron_knowledge_follow_up(plan: Dictionary) -> Dictionary:
	return build_knowledge_follow_up("iron", plan)

static func build_knowledge_follow_up(sigil_id: String, plan: Dictionary) -> Dictionary:
	var summary = str(plan.get("region_hint_summary", "")).strip_edges()
	var artifact_hint = str(plan.get("artifact_hint_summary", "")).strip_edges()
	var intro = "Start with the lay of the land."
	match sigil_id:
		"grave":
			intro = "Do not look for towers. Look for the mire that refuses to forget its dead."
		"rift":
			intro = "Find the place where the land buckles around a gate that should not be there."
	return {
		"body_append": "They open a side ledger and trace a rough arc away from the city.\n\n\"%s\n%s\n%s\"\n\nThe first real trail has been added to your journal." % [intro, summary, artifact_hint],
		"status_append": "A directed %s trail has been recorded in your journal." % _sigil_label(sigil_id),
	}

static func build_iron_geography_discovery(plan: Dictionary) -> Dictionary:
	return build_geography_discovery("iron", plan)

static func build_geography_discovery(sigil_id: String, plan: Dictionary) -> Dictionary:
	var clue_name = "Geography Clue Found"
	var lead_text = "The land matches the old description exactly."
	match sigil_id:
		"grave":
			clue_name = "Mire Clue Found"
			lead_text = "The swamp holds exactly the kind of silence the old warning described."
		"rift":
			clue_name = "Rift Clue Found"
			lead_text = "The ground and the gate align with the oldest account of the breach."
	return {
		"title": clue_name,
		"message": "%s\n\n%s\n%s" % [
			lead_text,
			str(plan.get("region_hint_summary", "")),
			str(plan.get("artifact_hint_summary", "")),
		],
		"status_text": "You confirmed the %s geography clue." % _sigil_label(sigil_id),
	}

static func build_iron_artifact_discovery(plan: Dictionary) -> Dictionary:
	return build_artifact_discovery("iron", plan)

static func build_artifact_discovery(sigil_id: String, plan: Dictionary) -> Dictionary:
	var title = "Artifact Clue Found"
	var message = "Inside the ruin, you recover an iron tally-seal and a cracked survey plate.\n\nBoth point to a sealed stronghold nearby.\nThe final entrance can now be fixed on your map."
	var status_text = "You recovered the Iron Sigil artifact clue."
	match sigil_id:
		"grave":
			title = "Relic Clue Found"
			message = "Inside the mire-soaked ruin, you recover a funerary token wrapped in black reeds.\n\nThe token names the drowned necropolis nearby.\nThe final entrance can now be fixed on your map."
			status_text = "You recovered the Grave Sigil artifact clue."
		"rift":
			title = "Anchor Fragment Found"
			message = "Near the impossible gate, you recover a warped anchor shard and a survey cipher.\n\nTogether they identify the hidden breach-laboratory nearby.\nThe final entrance can now be fixed on your map."
			status_text = "You recovered the Rift Sigil artifact clue."
	return {
		"title": title,
		"message": message,
		"status_text": status_text,
	}

static func build_iron_region_intel(plan: Dictionary) -> Dictionary:
	return build_region_intel("iron", plan)

static func build_region_intel(sigil_id: String, plan: Dictionary) -> Dictionary:
	return {
		"id": "%s_region_hint" % sigil_id,
		"summary": str(plan.get("region_hint_summary", "")),
		"source": "%s_sigil_knowledge" % sigil_id,
		"coord": plan.get("region_center", null),
	}

static func build_iron_anchor_intel(plan: Dictionary, anchor_hex) -> Dictionary:
	return build_anchor_intel("iron", plan, anchor_hex)

static func build_anchor_intel(sigil_id: String, plan: Dictionary, anchor_hex) -> Dictionary:
	return {
		"id": "%s_anchor_marker" % sigil_id,
		"summary": "The exact entrance to the %s anchor dungeon has been identified." % _sigil_label(sigil_id),
		"source": "%s_sigil_artifact" % sigil_id,
		"coord": anchor_hex,
		"name": str(plan.get("anchor_name", "%s Anchor" % _sigil_label(sigil_id))),
	}

static func is_iron_geography_hex(plan: Dictionary, coord) -> bool:
	return is_geography_hex("iron", plan, coord)

static func is_geography_hex(_sigil_id: String, plan: Dictionary, coord) -> bool:
	return coord is Vector2i and coord == plan.get("geography_hex", plan.get("pattern_center", null))

static func is_iron_artifact_hex(plan: Dictionary, coord) -> bool:
	return is_artifact_hex("iron", plan, coord)

static func is_artifact_hex(_sigil_id: String, plan: Dictionary, coord) -> bool:
	return coord is Vector2i and coord == plan.get("artifact_hex", null)

static func get_iron_anchor_hex(plan: Dictionary):
	return get_anchor_hex(plan)

static func get_anchor_hex(plan: Dictionary):
	return plan.get("anchor_hex", null)

static func build_proximity_event(sigil_id: String) -> Dictionary:
	match sigil_id:
		"grave":
			return {"event": "2 Fen Dead", "hp": 7, "dmg": 2, "traits": ["Undead", "Poison"]}
		"rift":
			return {"event": "Rift Maw", "hp": 14, "dmg": 4, "traits": ["Sorcery"]}
		_:
			return {"event": "2 Iron Wardens", "hp": 8, "dmg": 3, "traits": ["Stoneskin"]}

static func get_proximity_center(plan: Dictionary):
	return plan.get("region_center", null)

static func get_proximity_radius(sigil_id: String, plan: Dictionary) -> int:
	match sigil_id:
		"grave":
			return int(plan.get("region_radius", GRAVE_REGION_RADIUS)) + 1
		"rift":
			return int(plan.get("region_radius", RIFT_REGION_RADIUS)) + 1
		_:
			return int(plan.get("region_radius", IRON_REGION_RADIUS)) + 1

static func _build_trail_plan(sigil_id: String, world_hex_data: Dictionary, origin_hex: Vector2i, climate: String) -> Dictionary:
	match sigil_id:
		"grave":
			return _build_grave_trail_plan(world_hex_data, origin_hex, climate)
		"rift":
			return _build_rift_trail_plan(world_hex_data, origin_hex, climate)
		_:
			return _build_iron_trail_plan(world_hex_data, origin_hex, climate)

static func _build_iron_trail_plan(world_hex_data: Dictionary, origin_hex: Vector2i, _climate: String) -> Dictionary:
	var candidate = _pick_iron_candidate(world_hex_data, origin_hex)
	var center: Vector2i = candidate.get("center", origin_hex + Vector2i(6, 0))
	var radius = int(candidate.get("distance", _hex_distance(origin_hex, center)))
	var rotation = int(candidate.get("rotation", randi() % AXIAL_DIRECTIONS.size()))
	var mountain_ring: Array[Vector2i] = []
	for offset in AXIAL_DIRECTIONS:
		mountain_ring.append(center + offset)

	var artifact_hex: Vector2i = mountain_ring[rotation % mountain_ring.size()]
	var anchor_hex: Vector2i = mountain_ring[(rotation + 3) % mountain_ring.size()]
	var region_direction = _direction_label(origin_hex, center)
	var region_summary = "Search roughly %d hexes to the %s for still water trapped inside a ring of mountains." % [radius, region_direction]
	var artifact_summary = "Within that basin, one ruined watch-site clings to the heights. Its relics should name the final gate."
	var anchor_name = "The Iron Warden Citadel"
	var anchor_type = "Citadel"
	if randi() % 2 == 0:
		anchor_name = "The Iron Warden Gaol"
		anchor_type = "Prison"

	var seed_hexes: Array = []
	seed_hexes.append(_seed_entry(center, {
		"planned_terrain": "water",
		"planned_location": "",
		"planned_sigil_region": "iron",
		"planned_sigil_clue_type": "geography",
		"planned_pattern_role": "ringed_mere",
	}))
	for mountain_coord in mountain_ring:
		seed_hexes.append(_seed_entry(mountain_coord, {
			"planned_terrain": "mountain",
			"planned_location": "",
			"planned_sigil_region": "iron",
		}))
	seed_hexes.append(_seed_entry(artifact_hex, {
		"planned_terrain": "mountain",
		"planned_location": "Ruins",
		"planned_sigil_region": "iron",
		"planned_sigil_clue_type": "artifact",
		"planned_pattern_role": "artifact_ruin",
	}))
	seed_hexes.append(_seed_entry(anchor_hex, {
		"planned_terrain": "mountain",
		"planned_location": "",
		"planned_sigil_region": "iron",
		"planned_pattern_role": "anchor_gate",
	}))

	return {
		"sigil_id": "iron",
		"trail_version": 1,
		"region_center": center,
		"region_radius": IRON_REGION_RADIUS,
		"region_distance": radius,
		"region_direction": region_direction,
		"pattern_center": center,
		"geography_hex": center,
		"pattern_type": "ringed_mere",
		"mountain_ring": mountain_ring.duplicate(true),
		"artifact_hex": artifact_hex,
		"anchor_hex": anchor_hex,
		"anchor_name": anchor_name,
		"anchor_dungeon_type": anchor_type,
		"region_hint_summary": region_summary,
		"artifact_hint_summary": artifact_summary,
		"seed_hexes": seed_hexes,
	}

static func _build_grave_trail_plan(world_hex_data: Dictionary, origin_hex: Vector2i, _climate: String) -> Dictionary:
	var candidate = _pick_candidate_in_band(world_hex_data, origin_hex, GRAVE_REGION_MIN_DISTANCE, GRAVE_REGION_MAX_DISTANCE)
	var center: Vector2i = candidate.get("center", origin_hex + Vector2i(8, 0))
	var radius = int(candidate.get("distance", _hex_distance(origin_hex, center)))
	var rotation = int(candidate.get("rotation", randi() % AXIAL_DIRECTIONS.size()))
	var ring: Array[Vector2i] = []
	for offset in AXIAL_DIRECTIONS:
		ring.append(center + offset)

	var artifact_hex: Vector2i = ring[rotation % ring.size()]
	var anchor_hex: Vector2i = ring[(rotation + 2) % ring.size()]
	var water_hex: Vector2i = ring[(rotation + 4) % ring.size()]
	var region_direction = _direction_label(origin_hex, center)
	var region_summary = "Search roughly %d hexes to the %s for a drowned mire where black water and swamp choke the same hollow." % [radius, region_direction]
	var artifact_summary = "Somewhere on that mire's edge stands a half-sunk funerary ruin. Its tokens should name the buried gate."
	var seed_hexes: Array = []
	seed_hexes.append(_seed_entry(center, {
		"planned_terrain": "swamp",
		"planned_location": "",
		"planned_sigil_region": "grave",
		"planned_sigil_clue_type": "geography",
		"planned_pattern_role": "drowned_mire",
	}))
	for coord in ring:
		seed_hexes.append(_seed_entry(coord, {
			"planned_terrain": "swamp",
			"planned_location": "",
			"planned_sigil_region": "grave",
		}))
	seed_hexes.append(_seed_entry(water_hex, {
		"planned_terrain": "water",
		"planned_location": "",
		"planned_sigil_region": "grave",
		"planned_pattern_role": "dead_pool",
	}))
	seed_hexes.append(_seed_entry(artifact_hex, {
		"planned_terrain": "swamp",
		"planned_location": "Ruins",
		"planned_sigil_region": "grave",
		"planned_sigil_clue_type": "artifact",
		"planned_pattern_role": "funerary_ruin",
	}))
	seed_hexes.append(_seed_entry(anchor_hex, {
		"planned_terrain": "swamp",
		"planned_location": "",
		"planned_sigil_region": "grave",
		"planned_pattern_role": "grave_anchor",
	}))

	return {
		"sigil_id": "grave",
		"trail_version": 1,
		"region_center": center,
		"region_radius": GRAVE_REGION_RADIUS,
		"region_distance": radius,
		"region_direction": region_direction,
		"pattern_center": center,
		"geography_hex": center,
		"pattern_type": "drowned_mire",
		"artifact_hex": artifact_hex,
		"anchor_hex": anchor_hex,
		"anchor_name": "The Drowned Necropolis",
		"anchor_dungeon_type": "Necropolis",
		"region_hint_summary": region_summary,
		"artifact_hint_summary": artifact_summary,
		"seed_hexes": seed_hexes,
	}

static func _build_rift_trail_plan(world_hex_data: Dictionary, origin_hex: Vector2i, climate: String) -> Dictionary:
	var candidate = _pick_candidate_in_band(world_hex_data, origin_hex, RIFT_REGION_MIN_DISTANCE, RIFT_REGION_MAX_DISTANCE)
	var center: Vector2i = candidate.get("center", origin_hex + Vector2i(10, 0))
	var radius = int(candidate.get("distance", _hex_distance(origin_hex, center)))
	var rotation = int(candidate.get("rotation", randi() % AXIAL_DIRECTIONS.size()))
	var ring: Array[Vector2i] = []
	for offset in AXIAL_DIRECTIONS:
		ring.append(center + offset)

	var portal_hex: Vector2i = ring[rotation % ring.size()]
	var artifact_hex: Vector2i = ring[(rotation + 2) % ring.size()]
	var anchor_hex: Vector2i = ring[(rotation + 4) % ring.size()]
	var base_terrain = "swamp" if climate == "hot" else "tundra"
	var region_direction = _direction_label(origin_hex, center)
	var region_summary = "Search roughly %d hexes to the %s for a broken basin where a lone portal still gnaws at the land." % [radius, region_direction]
	var artifact_summary = "Near that gate, one abandoned survey site still holds the cipher that can fix the hidden breach."
	var seed_hexes: Array = []
	seed_hexes.append(_seed_entry(center, {
		"planned_terrain": base_terrain,
		"planned_location": "",
		"planned_sigil_region": "rift",
		"planned_pattern_role": "rift_basin",
	}))
	for coord in ring:
		seed_hexes.append(_seed_entry(coord, {
			"planned_terrain": base_terrain,
			"planned_location": "",
			"planned_sigil_region": "rift",
		}))
	seed_hexes.append(_seed_entry(portal_hex, {
		"planned_terrain": base_terrain,
		"planned_location": "Portal",
		"planned_sigil_region": "rift",
		"planned_sigil_clue_type": "geography",
		"planned_pattern_role": "lone_gate",
	}))
	seed_hexes.append(_seed_entry(artifact_hex, {
		"planned_terrain": base_terrain,
		"planned_location": "Ruins",
		"planned_sigil_region": "rift",
		"planned_sigil_clue_type": "artifact",
		"planned_pattern_role": "survey_ruin",
	}))
	seed_hexes.append(_seed_entry(anchor_hex, {
		"planned_terrain": base_terrain,
		"planned_location": "",
		"planned_sigil_region": "rift",
		"planned_pattern_role": "rift_anchor",
	}))

	return {
		"sigil_id": "rift",
		"trail_version": 1,
		"region_center": center,
		"region_radius": RIFT_REGION_RADIUS,
		"region_distance": radius,
		"region_direction": region_direction,
		"pattern_center": center,
		"geography_hex": portal_hex,
		"pattern_type": "lone_gate_basin",
		"artifact_hex": artifact_hex,
		"anchor_hex": anchor_hex,
		"anchor_name": "The Rift Anchor Laboratory",
		"anchor_dungeon_type": "Laboratory",
		"region_hint_summary": region_summary,
		"artifact_hint_summary": artifact_summary,
		"seed_hexes": seed_hexes,
	}

static func _pick_candidate_in_band(world_hex_data: Dictionary, origin_hex: Vector2i, min_distance: int, max_distance: int) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for distance in range(min_distance, max_distance + 1):
		for center in _get_ring_coords(origin_hex, distance):
			for rotation in range(AXIAL_DIRECTIONS.size()):
				if _iron_footprint_is_available(world_hex_data, center):
					candidates.append({
						"center": center,
						"distance": distance,
						"rotation": rotation,
					})
	if candidates.is_empty():
		for distance in range(min_distance - 1, max_distance + 4):
			for center in _get_ring_coords(origin_hex, maxi(4, distance)):
				for rotation in range(AXIAL_DIRECTIONS.size()):
					if _iron_footprint_is_soft_available(world_hex_data, center):
						candidates.append({
							"center": center,
							"distance": _hex_distance(origin_hex, center),
							"rotation": rotation,
						})
	if candidates.is_empty():
		return {
			"center": origin_hex + Vector2i(min_distance, 0),
			"distance": min_distance,
			"rotation": 0,
		}
	return candidates[randi() % candidates.size()]

static func _pick_iron_candidate(world_hex_data: Dictionary, origin_hex: Vector2i) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for distance in range(IRON_REGION_MIN_DISTANCE, IRON_REGION_MAX_DISTANCE + 1):
		for center in _get_ring_coords(origin_hex, distance):
			for rotation in range(AXIAL_DIRECTIONS.size()):
				if _iron_footprint_is_available(world_hex_data, center):
					candidates.append({
						"center": center,
						"distance": distance,
						"rotation": rotation,
					})
	if candidates.is_empty():
		for distance in range(IRON_REGION_MIN_DISTANCE - 1, IRON_REGION_MAX_DISTANCE + 4):
			for center in _get_ring_coords(origin_hex, maxi(4, distance)):
				for rotation in range(AXIAL_DIRECTIONS.size()):
					if _iron_footprint_is_soft_available(world_hex_data, center):
						candidates.append({
							"center": center,
							"distance": _hex_distance(origin_hex, center),
							"rotation": rotation,
						})
	if candidates.is_empty():
		return {
			"center": origin_hex + Vector2i(IRON_REGION_MIN_DISTANCE, 0),
			"distance": IRON_REGION_MIN_DISTANCE,
			"rotation": 0,
		}
	return candidates[randi() % candidates.size()]

static func _iron_footprint_is_available(world_hex_data: Dictionary, center: Vector2i) -> bool:
	var footprint: Array[Vector2i] = [center]
	for offset in AXIAL_DIRECTIONS:
		footprint.append(center + offset)
	for coord in footprint:
		if not _coord_can_be_repurposed(world_hex_data, coord, false):
			return false
	return true

static func _iron_footprint_is_soft_available(world_hex_data: Dictionary, center: Vector2i) -> bool:
	var footprint: Array[Vector2i] = [center]
	for offset in AXIAL_DIRECTIONS:
		footprint.append(center + offset)
	for coord in footprint:
		if not _coord_can_be_repurposed(world_hex_data, coord, true):
			return false
	return true

static func _coord_can_be_repurposed(world_hex_data: Dictionary, coord: Vector2i, allow_revealed_empty: bool) -> bool:
	var data: Dictionary = world_hex_data.get(coord, {})
	if data.is_empty():
		return true
	var location = str(data.get("location", ""))
	var state = str(data.get("state", "unknown"))
	var has_dungeon = str(data.get("dungeon_id", "")) != "" or str(data.get("dungeon_type", "")) != ""
	if location.ends_with("City") or location.ends_with("Fortress") or location == "Portal" or location == "Volcano" or has_dungeon:
		return false
	if state == "revealed" and not allow_revealed_empty:
		return false
	return true

static func _seed_entry(coord: Vector2i, data: Dictionary) -> Dictionary:
	return {
		"coord": coord,
		"data": data.duplicate(true),
	}

static func _direction_label(origin_hex: Vector2i, target_hex: Vector2i) -> String:
	var delta = target_hex - origin_hex
	var best_index := 0
	var best_score := -INF
	for i in range(AXIAL_DIRECTIONS.size()):
		var direction = AXIAL_DIRECTIONS[i]
		var score = float(delta.x * direction.x + delta.y * direction.y)
		if score > best_score:
			best_score = score
			best_index = i
	return DIRECTION_LABELS[best_index]

static func _sigil_label(sigil_id: String) -> String:
	match sigil_id:
		"grave":
			return "Grave Sigil"
		"rift":
			return "Rift Sigil"
		_:
			return "Iron Sigil"

static func _hex_distance(a: Vector2i, b: Vector2i) -> int:
	return int((abs(a.x - b.x) + abs(a.x + a.y - b.x - b.y) + abs(a.y - b.y)) / 2)

static func _get_ring_coords(center: Vector2i, radius: int) -> Array[Vector2i]:
	if radius <= 0:
		return [center]
	var results: Array[Vector2i] = []
	var cube_directions: Array[Vector3i] = [
		Vector3i(1, -1, 0),
		Vector3i(1, 0, -1),
		Vector3i(0, 1, -1),
		Vector3i(-1, 1, 0),
		Vector3i(-1, 0, 1),
		Vector3i(0, -1, 1),
	]
	var cube = Vector3i(center.x, -center.x - center.y, center.y) + cube_directions[4] * radius
	for direction in cube_directions:
		for _step in range(radius):
			results.append(Vector2i(cube.x, cube.z))
			cube += direction
	return results
