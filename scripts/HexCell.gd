extends Area2D
## HexCell — represents a single hexagonal tile on the map.
## Handles its own drawing and emits a signal when clicked.

signal clicked(coord: Vector2i, state: String)

const HEX_SIZE: float = 50.0

# Terrain fill colors
const TERRAIN_COLORS: Dictionary = {
	"unknown":  Color("#1E1E2E"),
	"plain":    Color("#7CB87C"),
	"mountain": Color("#909090"),
	"forest":   Color("#2D6A2D"),
	"swamp":    Color("#4A6741"),
	"desert":   Color("#D4A855"),
	"water":    Color("#4472CA"),
	"glacier":  Color("#A8D8EA"),
	"tundra":   Color("#D8D4B8"),
}

# Terrain text icons (drawn at center)
const TERRAIN_ICONS: Dictionary = {
	"unknown":  "?",
	"plain":    "草",
	"mountain": "山",
	"forest":   "林",
	"swamp":    "沼",
	"desert":   "漠",
	"water":    "水",
	"glacier":  "冰",
	"tundra":   "原",
}

# Location short icons
const LOCATION_ICONS: Dictionary = {
	"Human City": "城", "Human Fortress": "堡",
	"Orc City": "兽城", "Orc Fortress": "兽堡",
	"Goblin City": "妖城", "Dwarven City": "矮城",
	"Dwarven Fortress": "矮堡", "Elven City": "精城",
	"Elven Fortress": "精堡", "Gnome City": "侏城",
	"Ruins": "废", "Portal": "门", "Oasis": "绿",
	"Volcano": "火", "Thin Ice": "冰", "Reef": "礁", "Rocks": "石",
}

var coord: Vector2i = Vector2i.ZERO
var terrain: String = "unknown"
var location: String = ""   # empty string means no location
var state: String = "unknown"  # "unknown" | "revealed"
var is_character_here: bool = false

var _hovered: bool = false

func _ready() -> void:
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	input_event.connect(_on_input_event)
	_build_collision()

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
	queue_redraw()

func _draw() -> void:
	var verts = _get_hex_vertices(Vector2.ZERO)

	# Fill color
	var fill_color = TERRAIN_COLORS.get(terrain if state == "revealed" else "unknown",
	                                    Color("#1E1E2E"))
	if _hovered and state != "unknown":
		fill_color = fill_color.lightened(0.15)

	draw_colored_polygon(verts, PackedColorArray([fill_color]))

	# Border
	var border_color = Color.WHITE if is_character_here else Color(0.1, 0.1, 0.1, 0.8)
	var border_width = 3.0 if is_character_here else 1.5
	# Close the polygon
	var border_pts = PackedVector2Array(verts)
	border_pts.append(verts[0])
	draw_polyline(border_pts, border_color, border_width)

	# Character highlight ring
	if is_character_here:
		draw_arc(Vector2.ZERO, HEX_SIZE * 0.55, 0, TAU, 32, Color("#FFD700"), 3.0)

	if state == "revealed":
		_draw_revealed_content()

func _draw_revealed_content() -> void:
	# Terrain icon (center)
	var icon = TERRAIN_ICONS.get(terrain, terrain)
	var font = ThemeDB.fallback_font
	var font_size = 20
	var text_size = font.get_string_size(icon, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	draw_string(font, Vector2(-text_size.x * 0.5, text_size.y * 0.35), icon,
	            HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)

	# Location icon (top area)
	if location != "":
		var loc_icon = LOCATION_ICONS.get(location, "★")
		var lf_size = 14
		var lt_size = font.get_string_size(loc_icon, HORIZONTAL_ALIGNMENT_CENTER, -1, lf_size)
		draw_string(font, Vector2(-lt_size.x * 0.5, -HEX_SIZE * 0.5 + 2),
		            loc_icon, HORIZONTAL_ALIGNMENT_LEFT, -1, lf_size, Color("#FFD700"))

	# Character marker
	if is_character_here:
		var marker = "★"
		var mf_size = 18
		var mt_size = font.get_string_size(marker, HORIZONTAL_ALIGNMENT_CENTER, -1, mf_size)
		draw_string(font, Vector2(-mt_size.x * 0.5, HEX_SIZE * 0.5 - 4),
		            marker, HORIZONTAL_ALIGNMENT_LEFT, -1, mf_size, Color("#FF4444"))

func _on_mouse_entered() -> void:
	_hovered = true
	queue_redraw()

func _on_mouse_exited() -> void:
	_hovered = false
	queue_redraw()

func _on_input_event(_viewport, event, _shape_idx) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			clicked.emit(coord, state)
