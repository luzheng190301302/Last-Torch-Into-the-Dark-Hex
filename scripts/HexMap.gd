extends Node2D
## HexMap - manages the hex grid, camera, hover pathing, and map visibility.

const HexGridMath = preload("res://scripts/core/HexGridMath.gd")
const HexPathfinder = preload("res://scripts/core/HexPathfinder.gd")

signal hex_revealed(coord: Vector2i, data: Dictionary)
signal hex_selected(coord: Vector2i, data: Dictionary)
signal character_moved(coord: Vector2i, move_result: Dictionary)

const HEX_CELL_SCENE_PATH = "res://scripts/HexCell.gd"
const HEX_SIZE: float = 50.0
const ZOOM_MIN: float = 0.3
const ZOOM_MAX: float = 3.0
const ZOOM_STEP: float = 0.12

const NEIGHBORS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0),
	Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, -1), Vector2i(-1, 1)
]

const ASK_CLOCKWISE_NEIGHBORS: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, -1),
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 1),
	Vector2i(-1, 0),
]

var hex_data: Dictionary = {}
var hex_nodes: Dictionary = {}

var climate: String = "hot"
var character_pos: Vector2i = Vector2i.ZERO

var _camera: Camera2D
var _is_dragging: bool = false
var _drag_start_mouse: Vector2
var _drag_start_cam: Vector2
var _click_moved: bool = false
var _camera_tween: Tween
var _hover_path: Array[Vector2i] = []
var _hover_costs: Dictionary = {}
var _hover_target: Variant = null
var _last_hover_coord: Variant = null
var _selected_target: Variant = null
var _allow_water_travel: bool = false

func _ready() -> void:
	_camera = Camera2D.new()
	_camera.zoom = Vector2.ONE
	add_child(_camera)

func init_map(p_climate: String = "hot") -> void:
	climate = p_climate
	_clear_map_nodes()

	var start_data = {"terrain": "plain", "location": "Human City", "state": "revealed"}
	hex_data[Vector2i.ZERO] = start_data
	hex_nodes[Vector2i.ZERO] = _create_hex_node(Vector2i.ZERO, hex_data[Vector2i.ZERO])

	character_pos = Vector2i.ZERO
	_reveal_visible_ring(character_pos, false)
	_update_character_display()
	_camera.zoom = Vector2.ONE
	_center_on_character(false)

func load_map(saved_hex_data: Dictionary, char_pos: Vector2i, p_climate: String) -> void:
	climate = p_climate
	_clear_map_nodes()
	hex_data = saved_hex_data
	for coord in hex_data.keys():
		var data = hex_data[coord]
		data.erase("tile_base")
		data.erase("tile_decor")
		hex_data[coord] = data

	for coord in hex_data:
		hex_nodes[coord] = _create_hex_node(coord, hex_data[coord])

	character_pos = char_pos
	_reveal_visible_ring(character_pos, false)
	_update_character_display()
	_camera.zoom = Vector2.ONE
	_center_on_character(false)

func reveal_hex(coord: Vector2i) -> Dictionary:
	return _reveal_hex_internal(coord, true)

func move_character(to: Vector2i) -> Dictionary:
	if not hex_data.has(to):
		return {"moved": false}

	var data = hex_data[to]
	if data.get("state", "unknown") != "revealed":
		return {"moved": false}

	var cost = _get_move_cost_to(to)
	if cost == null:
		return {"moved": false, "reason": "water"}

	var result = {"moved": true, "cost": cost, "provision_deficit": 0, "event": null}
	character_pos = to
	_reveal_visible_ring(character_pos, false)
	_update_character_display()
	_center_on_character(true)
	_update_hover_path_for_current_target()

	if data.get("location", "") == "" and str(data.get("dungeon_id", "")) == "":
		result["event"] = _resolve_travel_event_once(to)

	character_moved.emit(to, result)
	return result

func update_hex_metadata(coord: Vector2i, updates: Dictionary) -> Dictionary:
	if not hex_data.has(coord):
		return {}

	var data = hex_data[coord]
	for key in updates.keys():
		data[key] = updates[key]
	hex_data[coord] = data

	if hex_nodes.has(coord):
		var cell = hex_nodes[coord]
		cell.status_tag = data.get("status_tag", "")
		cell.dungeon_id = str(data.get("dungeon_id", ""))
		cell.dungeon_name = str(data.get("dungeon_name", ""))
		cell.dungeon_type = str(data.get("dungeon_type", ""))
		cell.refresh()

	return _decorate_selected_data(coord, data)

func seed_planned_hex(coord: Vector2i, planned_updates: Dictionary) -> Dictionary:
	if not hex_data.has(coord):
		_create_unknown_hex(coord)
	var data = hex_data[coord]
	for key in planned_updates.keys():
		data[key] = planned_updates[key]
	if data.get("state", "unknown") == "revealed":
		var planned_terrain = str(data.get("planned_terrain", "")).strip_edges()
		if planned_terrain != "":
			data["terrain"] = planned_terrain
		if data.has("planned_location"):
			data["location"] = str(data.get("planned_location", ""))
	hex_data[coord] = data
	if hex_nodes.has(coord):
		var cell = hex_nodes[coord]
		cell.terrain = str(data.get("terrain", cell.terrain))
		cell.location = str(data.get("location", cell.location))
		cell.status_tag = data.get("status_tag", "")
		cell.dungeon_id = str(data.get("dungeon_id", ""))
		cell.dungeon_name = str(data.get("dungeon_name", ""))
		cell.dungeon_type = str(data.get("dungeon_type", ""))
		cell.refresh()
	return data.duplicate(true)

func discover_dungeon_entrance(source_coord: Vector2i, dungeon_name: String, dungeon_type: String) -> Dictionary:
	var existing_coord = find_adjacent_dungeon_entrance(source_coord)
	if existing_coord != null:
		return {
			"coord": existing_coord,
			"data": _decorate_selected_data(existing_coord, hex_data.get(existing_coord, {})),
			"existing": true,
		}

	var entrance_coord = _find_dungeon_entrance_coord(source_coord)
	if entrance_coord == null:
		return {}

	var coord = entrance_coord
	var data = hex_data.get(coord, {})
	if data.get("state", "unknown") != "revealed":
		data = _reveal_dungeon_hex(coord)

	var updates = {
		"dungeon_name": dungeon_name,
		"dungeon_type": dungeon_type,
	}
	var updated = update_hex_metadata(coord, updates)
	return {
		"coord": coord,
		"data": updated,
		"existing": false,
	}

func find_adjacent_dungeon_entrance(source_coord: Vector2i):
	for offset in ASK_CLOCKWISE_NEIGHBORS:
		var coord = source_coord + offset
		var data = hex_data.get(coord, {})
		if str(data.get("dungeon_id", "")) != "" or str(data.get("dungeon_type", "")) != "" or str(data.get("dungeon_name", "")) != "":
			return coord
	return null

func focus_hex(coord: Vector2i, smooth: bool = true, emit_selected_signal: bool = true) -> void:
	if not hex_data.has(coord):
		return
	_set_selected_target(coord)
	if emit_selected_signal:
		hex_selected.emit(coord, _decorate_selected_data(coord, hex_data.get(coord, {})))
	_center_on_coord(coord, smooth)

func teleport_character(to: Vector2i) -> void:
	if not hex_data.has(to):
		return
	character_pos = to
	_reveal_visible_ring(character_pos, false)
	_update_character_display()
	_center_on_character(true)
	_update_hover_path_for_current_target()

func find_random_revealed_hex(origin: Vector2i, max_radius: int = 2, excluded_terrains: Array = []) -> Variant:
	var candidates: Array[Vector2i] = []
	for radius in range(1, max_radius + 1):
		for coord in _get_ring_coords(origin, radius):
			var data = hex_data.get(coord, {})
			if data.get("state", "unknown") != "revealed":
				continue
			if excluded_terrains.has(str(data.get("terrain", "unknown"))):
				continue
			candidates.append(coord)
		if not candidates.is_empty():
			break
	if candidates.is_empty():
		return null
	return candidates[randi() % candidates.size()]

func go_to_start() -> void:
	_camera.zoom = Vector2.ONE
	_center_on_character(true)

func set_climate(new_climate: String) -> void:
	climate = new_climate

func set_water_travel_enabled(enabled: bool) -> void:
	_allow_water_travel = enabled
	_update_hover_path_for_current_target()

func get_hex_data(coord: Vector2i) -> Dictionary:
	return hex_data.get(coord, {})

func get_all_hex_data() -> Dictionary:
	return hex_data

func axial_to_pixel(q: int, r: int) -> Vector2:
	return HexGridMath.axial_to_pixel(HEX_SIZE, q, r)

func pixel_to_axial(pos: Vector2) -> Vector2i:
	return HexGridMath.pixel_to_axial(HEX_SIZE, pos)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event)

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if not key_event.is_action_pressed("ui_accept") and key_event.keycode != KEY_ENTER and key_event.keycode != KEY_KP_ENTER:
		return
	var focus_owner = get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit or focus_owner is TextEdit:
		return
	if trigger_selected_move():
		get_viewport().set_input_as_handled()

func _handle_mouse_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				_click_moved = false
		MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				_is_dragging = true
				_drag_start_mouse = event.global_position
				_drag_start_cam = _camera.position
				_click_moved = false
			else:
				_is_dragging = false
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed and not _is_pointer_over_ui():
				var new_zoom = clamp(_camera.zoom.x + ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
				_camera.zoom = Vector2(new_zoom, new_zoom)
				_update_hover_target_from_mouse()
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed and not _is_pointer_over_ui():
				var new_zoom = clamp(_camera.zoom.x - ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
				_camera.zoom = Vector2(new_zoom, new_zoom)
				_update_hover_target_from_mouse()

func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if _is_dragging:
		var delta = event.global_position - _drag_start_mouse
		if delta.length() > 5.0:
			_click_moved = true
		_camera.position = _drag_start_cam - delta / _camera.zoom
	_update_hover_target_from_mouse()

func _is_pointer_over_ui() -> bool:
	var hovered = get_viewport().gui_get_hovered_control()
	while hovered is Control:
		var control := hovered as Control
		if control.visible and control.mouse_filter == Control.MOUSE_FILTER_STOP:
			return true
		hovered = control.get_parent()
	return false

func _clear_map_nodes() -> void:
	hex_data.clear()
	for child in get_children():
		if child is not Camera2D:
			child.queue_free()
	hex_nodes.clear()
	_hover_path.clear()
	_hover_costs.clear()
	_hover_target = null
	_last_hover_coord = null
	_selected_target = null

func _create_unknown_hex(coord: Vector2i) -> void:
	if hex_data.has(coord):
		return
	var data = {"terrain": "unknown", "location": "", "state": "unknown"}
	hex_data[coord] = data
	hex_nodes[coord] = _create_hex_node(coord, data)

func _ensure_unknown_neighbors(coord: Vector2i) -> void:
	for dir in NEIGHBORS:
		_create_unknown_hex(coord + dir)

func _generate_terrain_for(coord: Vector2i) -> String:
	for dir in NEIGHBORS:
		var neighbor = coord + dir
		if hex_data.has(neighbor) and hex_data[neighbor].get("state", "unknown") == "revealed":
			return GameData.roll_terrain(hex_data[neighbor]["terrain"], climate)
	return "plain"

func _reveal_hex_internal(coord: Vector2i, emit_signal: bool) -> Dictionary:
	if not hex_data.has(coord):
		_create_unknown_hex(coord)

	var data = hex_data[coord]
	if data.get("state", "unknown") == "revealed":
		return data

	var planned_terrain = str(data.get("planned_terrain", "")).strip_edges()
	data["terrain"] = planned_terrain if planned_terrain != "" else _generate_terrain_for(coord)
	data["state"] = "revealed"
	if data.has("planned_location"):
		data["location"] = str(data.get("planned_location", ""))
	else:
		var location = GameData.roll_location(data["terrain"], climate)
		data["location"] = location if location != null else ""
	data.erase("tile_base")
	data.erase("tile_decor")
	hex_data[coord] = data

	if hex_nodes.has(coord):
		var cell = hex_nodes[coord]
		cell.terrain = data["terrain"]
		cell.location = data["location"]
		cell.dungeon_id = str(data.get("dungeon_id", ""))
		cell.dungeon_name = str(data.get("dungeon_name", ""))
		cell.dungeon_type = str(data.get("dungeon_type", ""))
		cell.state = "revealed"
		cell.status_tag = data.get("status_tag", "")
		cell.refresh()

	_ensure_unknown_neighbors(coord)
	if emit_signal:
		hex_revealed.emit(coord, data)
	return data

func _reveal_visible_ring(center: Vector2i, emit_signal: bool) -> void:
	_ensure_unknown_neighbors(center)
	for dir in NEIGHBORS:
		_reveal_hex_internal(center + dir, emit_signal)

	for dir in NEIGHBORS:
		var first_ring = center + dir
		_ensure_unknown_neighbors(first_ring)

func _create_hex_node(coord: Vector2i, data: Dictionary) -> Area2D:
	var HexCellScript = load(HEX_CELL_SCENE_PATH)
	var cell = Area2D.new()
	cell.set_script(HexCellScript)
	cell.coord = coord
	cell.terrain = data.get("terrain", "unknown")
	cell.location = data.get("location", "")
	cell.dungeon_id = str(data.get("dungeon_id", ""))
	cell.dungeon_name = str(data.get("dungeon_name", ""))
	cell.dungeon_type = str(data.get("dungeon_type", ""))
	cell.state = data.get("state", "unknown")
	cell.status_tag = data.get("status_tag", "")
	cell.position = axial_to_pixel(coord.x, coord.y)
	cell.z_as_relative = false
	cell.z_index = _visual_z_index(coord)
	add_child(cell)
	cell.clicked.connect(_on_hex_clicked)
	cell.hover_changed.connect(_on_hex_hover_changed)
	return cell

func _on_hex_clicked(coord: Vector2i, state: String) -> void:
	if _click_moved:
		return
	_set_selected_target(coord)
	if state == "unknown":
		var revealed = reveal_hex(coord)
		hex_selected.emit(coord, _decorate_selected_data(coord, revealed))
	else:
		hex_selected.emit(coord, _decorate_selected_data(coord, hex_data.get(coord, {})))

func _on_hex_hover_changed(coord: Vector2i, entered: bool) -> void:
	if entered:
		_last_hover_coord = coord
	elif _last_hover_coord == coord:
		_last_hover_coord = null

func _update_hover_target_from_mouse() -> void:
	if _is_dragging:
		return
	var hover_coord = pixel_to_axial(get_global_mouse_position())
	if _last_hover_coord != hover_coord:
		_last_hover_coord = hover_coord
	_set_hover_path(hover_coord)

func _update_character_display() -> void:
	for coord in hex_nodes:
		var cell = hex_nodes[coord]
		var was_here = cell.is_character_here
		cell.is_character_here = (coord == character_pos)
		if cell.is_character_here != was_here:
			cell.refresh()
		elif cell.is_selected_target == (coord == _selected_target):
			continue
		cell.is_selected_target = (coord == _selected_target and coord != character_pos)
		cell.refresh()

func _center_on_character(smooth: bool) -> void:
	_center_on_coord(character_pos, smooth)

func _center_on_coord(coord: Vector2i, smooth: bool) -> void:
	var target = axial_to_pixel(coord.x, coord.y)
	if _camera_tween and _camera_tween.is_valid():
		_camera_tween.kill()
	if not smooth:
		_camera.position = target
		return
	_camera_tween = create_tween()
	_camera_tween.set_trans(Tween.TRANS_SINE)
	_camera_tween.set_ease(Tween.EASE_OUT)
	_camera_tween.tween_property(_camera, "position", target, 0.28)

func _set_hover_path(target: Vector2i) -> void:
	if target == character_pos:
		_clear_hover_path()
		return
	if not hex_data.has(target):
		_clear_hover_path()
		return
	var target_data = hex_data[target]
	if target_data.get("state", "unknown") != "revealed":
		_clear_hover_path()
		return

	var result = _find_lowest_cost_path(character_pos, target)
	if result.is_empty():
		_clear_hover_path()
		return

	_hover_target = target
	_hover_path = result["path"]
	_hover_costs = result["costs"]
	_apply_path_overlay()

func _get_move_cost_to(target: Vector2i):
	if _hover_target != null and _hover_target == target and _hover_costs.has(target):
		return _hover_costs[target]

	var result = _find_lowest_cost_path(character_pos, target)
	if result.is_empty():
		return null
	return result["costs"].get(target, null)

func _decorate_selected_data(coord: Vector2i, data: Dictionary) -> Dictionary:
	var enriched = data.duplicate(true)
	enriched["path_cost"] = _get_move_cost_to(coord)
	enriched["borders_water"] = _borders_water(coord)
	return enriched

func get_selected_target() -> Variant:
	return _selected_target

func can_move_to_selected_target() -> bool:
	if _selected_target == null:
		return false
	var target = _selected_target as Vector2i
	if target == character_pos:
		return false
	if not hex_data.has(target):
		return false
	var data = hex_data.get(target, {})
	if data.get("state", "unknown") != "revealed":
		return false
	return _get_move_cost_to(target) != null

func trigger_selected_move() -> bool:
	if not can_move_to_selected_target():
		return false
	move_character(_selected_target)
	return true

func _set_selected_target(coord: Vector2i) -> void:
	_selected_target = coord
	for node_coord in hex_nodes:
		var cell = hex_nodes[node_coord]
		var selected = (node_coord == _selected_target and node_coord != character_pos)
		if cell.is_selected_target != selected:
			cell.is_selected_target = selected
			cell.refresh()

func _clear_hover_path() -> void:
	_hover_target = null
	if _hover_path.is_empty() and _hover_costs.is_empty():
		return
	for cell in hex_nodes.values():
		cell.clear_path_overlay()
	_hover_path.clear()
	_hover_costs.clear()

func _update_hover_path_for_current_target() -> void:
	if _hover_target == null:
		return
	_set_hover_path(_hover_target)

func _apply_path_overlay() -> void:
	for cell in hex_nodes.values():
		cell.clear_path_overlay()

	for i in range(_hover_path.size()):
		var coord = _hover_path[i]
		if not hex_nodes.has(coord):
			continue
		var prev_world = axial_to_pixel(_hover_path[i - 1].x, _hover_path[i - 1].y) if i > 0 else null
		var next_world = axial_to_pixel(_hover_path[i + 1].x, _hover_path[i + 1].y) if i < _hover_path.size() - 1 else null
		hex_nodes[coord].set_path_overlay(prev_world, next_world, str(_hover_costs.get(coord, 0)), i == _hover_path.size() - 1)

func _find_lowest_cost_path(start: Vector2i, target: Vector2i) -> Dictionary:
	return HexPathfinder.find_lowest_cost_path(start, target, hex_data, NEIGHBORS, {
		"allow_water": _allow_water_travel,
		"water_cost": 2
	})

func _resolve_travel_event_once(coord: Vector2i):
	if not hex_data.has(coord):
		return null

	var data = hex_data[coord]
	if data.get("travel_event_checked", false):
		return null

	var event_result = GameData.roll_travel_event(data.get("terrain", "plain"))
	data["travel_event_checked"] = true
	data["travel_event_result"] = event_result
	hex_data[coord] = data
	return event_result

func _find_dungeon_entrance_coord(source_coord: Vector2i):
	var start_index = randi() % ASK_CLOCKWISE_NEIGHBORS.size()
	for step in range(ASK_CLOCKWISE_NEIGHBORS.size()):
		var coord = source_coord + ASK_CLOCKWISE_NEIGHBORS[(start_index + step) % ASK_CLOCKWISE_NEIGHBORS.size()]
		if _is_valid_city_dungeon_hex(coord):
			return coord
	return null

func _is_valid_city_dungeon_hex(coord: Vector2i) -> bool:
	var data = hex_data.get(coord, {})
	if str(data.get("dungeon_id", "")) != "" or str(data.get("dungeon_type", "")) != "" or str(data.get("dungeon_name", "")) != "":
		return false

	var terrain_name = ""
	var location_name = ""
	if data.is_empty() or data.get("state", "unknown") != "revealed":
		terrain_name = _generate_terrain_for(coord)
	else:
		terrain_name = str(data.get("terrain", "unknown"))
		location_name = str(data.get("location", ""))

	if terrain_name == "water" or terrain_name == "unknown":
		return false
	if location_name != "":
		return false
	return true

func _borders_water(coord: Vector2i) -> bool:
	for offset in NEIGHBORS:
		var neighbor = coord + offset
		if str(hex_data.get(neighbor, {}).get("terrain", "")) == "water":
			return true
	return false

func _get_ring_coords(center: Vector2i, radius: int) -> Array[Vector2i]:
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

func _reveal_dungeon_hex(coord: Vector2i) -> Dictionary:
	if not hex_data.has(coord):
		_create_unknown_hex(coord)

	var data = hex_data[coord]
	if data.get("state", "unknown") == "revealed":
		return data

	data["terrain"] = _generate_terrain_for(coord)
	data["state"] = "revealed"
	data["location"] = ""
	hex_data[coord] = data

	if hex_nodes.has(coord):
		var cell = hex_nodes[coord]
		cell.terrain = data["terrain"]
		cell.location = ""
		cell.dungeon_id = str(data.get("dungeon_id", ""))
		cell.dungeon_name = str(data.get("dungeon_name", ""))
		cell.dungeon_type = str(data.get("dungeon_type", ""))
		cell.state = "revealed"
		cell.status_tag = data.get("status_tag", "")
		cell.refresh()

	_ensure_unknown_neighbors(coord)
	hex_revealed.emit(coord, data)
	return data

func _visual_z_index(coord: Vector2i) -> int:
	var world_y = axial_to_pixel(coord.x, coord.y).y
	return roundi(world_y * 100.0)
