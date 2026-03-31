extends Area2D
## HexCell - represents a single hex tile on the map.

const UIModeTheme = preload("res://scripts/core/UIModeTheme.gd")

signal clicked(coord: Vector2i, state: String)
signal hover_changed(coord: Vector2i, entered: bool)

const HEX_SIZE: float = 50.0
const HEX_HALF_HEIGHT: float = HEX_SIZE * 0.8660254

const TERRAIN_COLORS: Dictionary = {
	"unknown": Color("#1E1E2E"),
	"plain": Color("#7CB87C"),
	"mountain": Color("#909090"),
	"forest": Color("#2D6A2D"),
	"swamp": Color("#4A6741"),
	"desert": Color("#D4A855"),
	"water": Color("#4472CA"),
	"glacier": Color("#A8D8EA"),
	"tundra": Color("#D8D4B8"),
}

const TERRAIN_ICONS: Dictionary = {
	"unknown": "?",
	"plain": "PLN",
	"mountain": "MTN",
	"forest": "FOR",
	"swamp": "SWP",
	"desert": "DES",
	"water": "SEA",
	"glacier": "ICE",
	"tundra": "TUN",
}

const LOCATION_ICONS: Dictionary = {
	"Human City": "HC",
	"Human Fortress": "HF",
	"Orc City": "OC",
	"Orc Fortress": "OF",
	"Goblin City": "GC",
	"Dwarven City": "DC",
	"Dwarven Fortress": "DF",
	"Elven City": "EC",
	"Elven Fortress": "EF",
	"Gnome City": "GN",
	"Ruins": "RU",
	"Portal": "PT",
	"Oasis": "OA",
	"Volcano": "VO",
	"Thin Ice": "TI",
	"Reef": "RF",
	"Rocks": "RK",
}

const STATUS_TEXTS: Dictionary = {
	"": "",
	"todo": "TODO",
	"cleared": "CLR",
	"danger": "!",
	"loot": "$",
	"revisit": "REV",
}

const STATUS_COLORS: Dictionary = {
	"todo": UIModeTheme.COLOR_INFO,
	"cleared": UIModeTheme.COLOR_SUCCESS,
	"danger": UIModeTheme.COLOR_DANGER,
	"loot": UIModeTheme.COLOR_WARNING,
	"revisit": UIModeTheme.COLOR_INFO,
}

var coord: Vector2i = Vector2i.ZERO
var terrain: String = "unknown"
var location: String = ""
var dungeon_id: String = ""
var dungeon_name: String = ""
var dungeon_type: String = ""
var state: String = "unknown"
var status_tag: String = ""
var is_character_here: bool = false
var is_selected_target: bool = false
var path_prev_offset: Variant = null
var path_next_offset: Variant = null
var path_cost_text: String = ""
var is_path_target: bool = false

var _hovered: bool = false
var _overlay_node: Node2D

func _ready() -> void:
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	input_event.connect(_on_input_event)
	_build_collision()
	_build_overlay_node()
	_update_overlay_node()

func _build_collision() -> void:
	var cp = CollisionPolygon2D.new()
	cp.polygon = _get_hex_vertices(Vector2.ZERO)
	add_child(cp)

func _get_hex_vertices(center: Vector2) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in 6:
		var angle = PI / 3.0 * i
		pts.append(center + Vector2(cos(angle), sin(angle)) * HEX_SIZE)
	return pts

func refresh() -> void:
	_update_overlay_node()
	queue_redraw()

func clear_path_overlay() -> void:
	path_prev_offset = null
	path_next_offset = null
	path_cost_text = ""
	is_path_target = false
	_update_overlay_node()
	queue_redraw()

func set_path_overlay(prev_world: Variant, next_world: Variant, cost_text: String, target: bool) -> void:
	path_prev_offset = prev_world - position if prev_world != null else null
	path_next_offset = next_world - position if next_world != null else null
	path_cost_text = cost_text
	is_path_target = target
	_update_overlay_node()
	queue_redraw()

func _draw() -> void:
	var verts = _get_hex_vertices(Vector2.ZERO)
	var fill_key = terrain if state == "revealed" else "unknown"
	var fill_color = TERRAIN_COLORS.get(fill_key, Color("#1E1E2E"))
	if _hovered and state != "unknown":
		fill_color = fill_color.lightened(0.15)

	draw_colored_polygon(verts, fill_color)
	var border_pts = PackedVector2Array(verts)
	border_pts.append(verts[0])
	draw_polyline(border_pts, Color(0.1, 0.1, 0.1, 0.82), 1.5)

func _build_overlay_node() -> void:
	var OverlayScript = load("res://scripts/HexCellOverlay.gd")
	_overlay_node = Node2D.new()
	_overlay_node.set_script(OverlayScript)
	_overlay_node.top_level = true
	_overlay_node.z_as_relative = false
	_overlay_node.cell = self
	add_child(_overlay_node)

func _update_overlay_node() -> void:
	if _overlay_node == null:
		return
	_overlay_node.global_position = global_position
	_overlay_node.z_index = 1000000 + z_index
	_overlay_node.queue_redraw()

func _on_mouse_entered() -> void:
	_hovered = true
	hover_changed.emit(coord, true)
	queue_redraw()

func _on_mouse_exited() -> void:
	_hovered = false
	hover_changed.emit(coord, false)
	queue_redraw()

func _on_input_event(_viewport, event, _shape_idx) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		clicked.emit(coord, state)
