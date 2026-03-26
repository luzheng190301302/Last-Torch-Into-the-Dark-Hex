extends Node2D
## HexMap — manages the hex grid, camera, and all map-level game logic.

signal hex_revealed(coord: Vector2i, data: Dictionary)
signal hex_selected(coord: Vector2i, data: Dictionary)
signal character_moved(coord: Vector2i, move_result: Dictionary)

const HEX_CELL_SCENE_PATH = "res://scripts/HexCell.gd"
const HEX_SIZE: float = 50.0
const ZOOM_MIN: float = 0.3
const ZOOM_MAX: float = 3.0
const ZOOM_STEP: float = 0.12

# Axial neighbor directions (flat-top)
const NEIGHBORS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0),
	Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, -1), Vector2i(-1, 1)
]

# hex_data: Vector2i → { terrain, location, state }
var hex_data: Dictionary = {}
# hex_nodes: Vector2i → HexCell
var hex_nodes: Dictionary = {}

var climate: String = "hot"
var character_pos: Vector2i = Vector2i.ZERO

var _camera: Camera2D
var _is_dragging: bool = false
var _drag_start_mouse: Vector2
var _drag_start_cam: Vector2
var _click_moved: bool = false   # true if mouse moved enough to be a drag

func _ready() -> void:
	_camera = Camera2D.new()
	_camera.zoom = Vector2(1.0, 1.0)
	add_child(_camera)

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Initialize a fresh map. Clears existing data.
func init_map(p_climate: String = "hot") -> void:
	climate = p_climate
	hex_data.clear()
	for child in get_children():
		if child is not Camera2D:
			child.queue_free()
	hex_nodes.clear()

	# Starting hex: (0,0) = plain + Human City, always revealed
	var start_data = {"terrain": "plain", "location": "Human City", "state": "revealed"}
	hex_data[Vector2i.ZERO] = start_data
	var start_cell = _create_hex_node(Vector2i.ZERO, start_data)
	hex_nodes[Vector2i.ZERO] = start_cell

	# Generate unknown neighbors
	_ensure_unknown_neighbors(Vector2i.ZERO)

	character_pos = Vector2i.ZERO
	_update_character_display()
	go_to_start()

## Load map from saved hex_data dict and character position.
func load_map(saved_hex_data: Dictionary, char_pos: Vector2i, p_climate: String) -> void:
	climate = p_climate
	hex_data = saved_hex_data
	for child in get_children():
		if child is not Camera2D:
			child.queue_free()
	hex_nodes.clear()

	for coord in hex_data:
		var data = hex_data[coord]
		var cell = _create_hex_node(coord, data)
		hex_nodes[coord] = cell

	character_pos = char_pos
	_update_character_display()
	go_to_start()

## Reveal a hex at coord (must currently be "unknown").
## Returns the data dict for the hex, or null if already revealed.
func reveal_hex(coord: Vector2i) -> Dictionary:
	if not hex_data.has(coord):
		return {}
	var data = hex_data[coord]
	if data["state"] == "revealed":
		return data

	# Determine terrain from a revealed neighbor
	var terrain = _generate_terrain_for(coord)
	data["terrain"] = terrain
	data["state"] = "revealed"

	# Generate location
	var location = GameData.roll_location(terrain, climate)
	data["location"] = location if location != null else ""
	hex_data[coord] = data

	# Update visual
	if hex_nodes.has(coord):
		var cell = hex_nodes[coord]
		cell.terrain = data["terrain"]
		cell.location = data["location"]
		cell.state = "revealed"
		cell.refresh()

	# Ensure all neighbors exist as unknown
	_ensure_unknown_neighbors(coord)

	hex_revealed.emit(coord, data)
	return data

## Move character to target coord. Returns result dict with:
## { moved: bool, cost: int, provision_deficit: int, event: dict/null }
func move_character(to: Vector2i) -> Dictionary:
	if not hex_data.has(to):
		return {"moved": false}
	var data = hex_data[to]
	if data["state"] != "revealed":
		return {"moved": false}

	var cost = GameData.get_travel_cost(data["terrain"])
	if cost == null:
		return {"moved": false, "reason": "water"}

	var result = {"moved": true, "cost": cost, "provision_deficit": 0, "event": null}

	# Move character
	var old_pos = character_pos
	character_pos = to
	_update_character_display()

	# Roll travel event (only if no location)
	if data["location"] == "" or data["location"] == null:
		var event = GameData.roll_travel_event(data["terrain"])
		result["event"] = event

	character_moved.emit(to, result)
	return result

## Teleport character without resource cost (for portal/special effects).
func teleport_character(to: Vector2i) -> void:
	if not hex_data.has(to):
		return
	character_pos = to
	_update_character_display()

func go_to_start() -> void:
	_camera.position = axial_to_pixel(0, 0)
	_camera.zoom = Vector2(1.0, 1.0)

func set_climate(new_climate: String) -> void:
	climate = new_climate

func get_hex_data(coord: Vector2i) -> Dictionary:
	return hex_data.get(coord, {})

# ---------------------------------------------------------------------------
# Hex math
# ---------------------------------------------------------------------------

func axial_to_pixel(q: int, r: int) -> Vector2:
	var x = HEX_SIZE * 1.5 * q
	var y = HEX_SIZE * sqrt(3.0) * (r + q * 0.5)
	return Vector2(x, y)

func pixel_to_axial(pos: Vector2) -> Vector2i:
	var q = (pos.x * 2.0 / 3.0) / HEX_SIZE
	var r = (-pos.x / 3.0 + sqrt(3.0) / 3.0 * pos.y) / HEX_SIZE
	return _axial_round(q, r)

func _axial_round(q: float, r: float) -> Vector2i:
	var s = -q - r
	var rq = roundi(q)
	var rr = roundi(r)
	var rs = roundi(s)
	var dq = abs(rq - q)
	var dr = abs(rr - r)
	var ds = abs(rs - s)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(rq, rr)

# ---------------------------------------------------------------------------
# Input handling
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event)

func _handle_mouse_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				_is_dragging = true
				_drag_start_mouse = event.global_position
				_drag_start_cam = _camera.position
				_click_moved = false
			else:
				_is_dragging = false
				# If mouse barely moved, treat as click — handled by HexCell signals
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				var new_zoom = clamp(_camera.zoom.x + ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
				_camera.zoom = Vector2(new_zoom, new_zoom)
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				var new_zoom = clamp(_camera.zoom.x - ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
				_camera.zoom = Vector2(new_zoom, new_zoom)

func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if _is_dragging:
		var delta = event.global_position - _drag_start_mouse
		if delta.length() > 5.0:
			_click_moved = true
		_camera.position = _drag_start_cam - delta / _camera.zoom

# ---------------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------------

func _generate_terrain_for(coord: Vector2i) -> String:
	# Find a revealed neighbor to base terrain generation on
	for dir in NEIGHBORS:
		var neighbor = coord + dir
		if hex_data.has(neighbor) and hex_data[neighbor]["state"] == "revealed":
			var source = hex_data[neighbor]["terrain"]
			return GameData.roll_terrain(source, climate)
	# Fallback
	return "plain"

func _ensure_unknown_neighbors(coord: Vector2i) -> void:
	for dir in NEIGHBORS:
		var neighbor = coord + dir
		if not hex_data.has(neighbor):
			var unknown_data = {"terrain": "unknown", "location": "", "state": "unknown"}
			hex_data[neighbor] = unknown_data
			var cell = _create_hex_node(neighbor, unknown_data)
			hex_nodes[neighbor] = cell

func _create_hex_node(coord: Vector2i, data: Dictionary) -> Area2D:
	var HexCellScript = load(HEX_CELL_SCENE_PATH)
	var cell = Area2D.new()
	cell.set_script(HexCellScript)
	cell.coord = coord
	cell.terrain = data.get("terrain", "unknown")
	cell.location = data.get("location", "")
	cell.state = data.get("state", "unknown")
	cell.position = axial_to_pixel(coord.x, coord.y)
	add_child(cell)
	# Connect click signal
	cell.clicked.connect(_on_hex_clicked)
	return cell

func _on_hex_clicked(coord: Vector2i, state: String) -> void:
	if _click_moved:
		return  # Was a drag, not a click
	if state == "unknown":
		var data = reveal_hex(coord)
		hex_selected.emit(coord, data)
	else:
		var data = hex_data.get(coord, {})
		hex_selected.emit(coord, data)

func _update_character_display() -> void:
	for coord in hex_nodes:
		var cell = hex_nodes[coord]
		var was_here = cell.is_character_here
		cell.is_character_here = (coord == character_pos)
		if cell.is_character_here != was_here:
			cell.refresh()

## Get all revealed hex coords for minimap or save purposes.
func get_all_hex_data() -> Dictionary:
	return hex_data
