extends Node2D
## HexCellOverlay - draws labels, path overlays, and selection frames above decor.

const HEX_SIZE: float = 50.0
const UIModeTheme = preload("res://scripts/core/UIModeTheme.gd")
const UIControlScaler = preload("res://scripts/core/UIControlScaler.gd")

var cell: Node = null

func _draw() -> void:
	if cell == null:
		return

	if cell.state == "revealed":
		_draw_revealed_content()
		_draw_status_marker()

	_draw_path_overlay()

	var verts = cell._get_hex_vertices(Vector2.ZERO)
	if cell.is_character_here:
		_draw_character_frame(verts)
	elif cell.is_selected_target:
		_draw_target_frame(verts)

func _draw_revealed_content() -> void:
	var font = ThemeDB.fallback_font
	var icon = cell.TERRAIN_ICONS.get(cell.terrain, cell.terrain)
	var terrain_font_size = UIControlScaler.scale_font_size(15, 1.0)
	var terrain_size = font.get_string_size(icon, HORIZONTAL_ALIGNMENT_CENTER, -1, terrain_font_size)
	draw_string(
		font,
		Vector2(-terrain_size.x * 0.5, terrain_size.y * 0.35),
		icon,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		terrain_font_size,
		Color.WHITE
	)

	if cell.location != "":
		var loc_icon = cell.LOCATION_ICONS.get(cell.location, "*")
		var location_font_size = UIControlScaler.scale_font_size(10, 1.0)
		var location_size = font.get_string_size(loc_icon, HORIZONTAL_ALIGNMENT_CENTER, -1, location_font_size)
		draw_string(
			font,
			Vector2(-location_size.x * 0.5, -HEX_SIZE * 0.5 + 4),
			loc_icon,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			location_font_size,
			Color("#FFD700")
		)
		if cell.dungeon_id != "":
			var anchor_icon = "DG"
			var anchor_font_size = UIControlScaler.scale_font_size(9, 1.0)
			var anchor_size = font.get_string_size(anchor_icon, HORIZONTAL_ALIGNMENT_CENTER, -1, anchor_font_size)
			draw_string(
				font,
				Vector2(cell.HEX_SIZE * 0.18 - anchor_size.x * 0.5, cell.HEX_SIZE * 0.38),
				anchor_icon,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				anchor_font_size,
				Color("#8FD7FF")
			)
	elif cell.dungeon_id != "":
		var dungeon_icon = "DG"
		var dungeon_font_size = UIControlScaler.scale_font_size(10, 1.0)
		var dungeon_size = font.get_string_size(dungeon_icon, HORIZONTAL_ALIGNMENT_CENTER, -1, dungeon_font_size)
		draw_string(
			font,
			Vector2(-dungeon_size.x * 0.5, -HEX_SIZE * 0.5 + 4),
			dungeon_icon,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			dungeon_font_size,
			Color("#8FD7FF")
		)

func _draw_status_marker() -> void:
	if not cell.STATUS_TEXTS.has(cell.status_tag):
		return

	var marker_text = cell.STATUS_TEXTS.get(cell.status_tag, "")
	if marker_text == "":
		return

	var font = ThemeDB.fallback_font
	var font_size = UIControlScaler.scale_font_size(10, 1.0)
	var text_size = font.get_string_size(marker_text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	var box_size = text_size + Vector2(10, 6)
	var box_pos = Vector2(cell.HEX_SIZE * 0.18, cell.HEX_SIZE * 0.10)
	var color = cell.STATUS_COLORS.get(cell.status_tag, Color("#888888"))
	var fill_color = Color(color.r, color.g, color.b, 0.95)

	draw_rect(Rect2(box_pos, box_size), fill_color, true)
	draw_rect(Rect2(box_pos, box_size), Color.WHITE, false, 1.5)
	draw_string(
		font,
		box_pos + Vector2(5, text_size.y),
		marker_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		Color.BLACK
	)

func _draw_path_overlay() -> void:
	if cell.path_prev_offset != null:
		draw_line(Vector2.ZERO, cell.path_prev_offset, Color(1.0, 0.55, 0.15, 0.45), 8.0)
		draw_line(Vector2.ZERO, cell.path_prev_offset, Color(1.0, 0.92, 0.35, 0.95), 4.5)
	if cell.path_next_offset != null:
		draw_line(Vector2.ZERO, cell.path_next_offset, Color(1.0, 0.55, 0.15, 0.45), 8.0)
		draw_line(Vector2.ZERO, cell.path_next_offset, Color(1.0, 0.92, 0.35, 0.95), 4.5)

	if cell.path_cost_text == "":
		return

	var font = ThemeDB.fallback_font
	var font_size = UIControlScaler.scale_font_size(18, 1.0)
	var text_size = font.get_string_size(cell.path_cost_text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	var bg_size = text_size + Vector2(18, 10)
	var bg_pos = Vector2(-bg_size.x * 0.5, -bg_size.y * 0.55)
	var text_pos = Vector2(-text_size.x * 0.5, text_size.y * 0.35)
	var bg_color = Color("#892626") if cell.is_path_target else Color(0.07, 0.07, 0.09, 0.82)

	draw_rect(Rect2(bg_pos, bg_size), bg_color, true)
	draw_rect(Rect2(bg_pos, bg_size), Color("#FFD66B"), false, 2.0)
	draw_string(font, text_pos, cell.path_cost_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)

func _draw_character_frame(verts: PackedVector2Array) -> void:
	_draw_styled_frame(
		verts,
		Color(UIModeTheme.COLOR_INFO.r, UIModeTheme.COLOR_INFO.g, UIModeTheme.COLOR_INFO.b, 0.22),
		UIModeTheme.COLOR_INFO,
		Color("#F2F6FC"),
		Color("#66788E"),
		Color("#D7E0EC")
	)

func _draw_target_frame(verts: PackedVector2Array) -> void:
	_draw_styled_frame(
		verts,
		Color(UIModeTheme.COLOR_ACTION.r, UIModeTheme.COLOR_ACTION.g, UIModeTheme.COLOR_ACTION.b, 0.20),
		UIModeTheme.COLOR_ACTION,
		Color("#FFF6D8"),
		Color("#8A6A12"),
		Color("#FFE8A0")
	)

func _draw_styled_frame(
	verts: PackedVector2Array,
	glow_color: Color,
	main_color: Color,
	inner_color: Color,
	core_color: Color,
	accent_color: Color
) -> void:
	var mid = PackedVector2Array()
	var inner = PackedVector2Array()
	var core = PackedVector2Array()
	for v in verts:
		mid.append(v * 0.97)
		inner.append(v * 0.92)
		core.append(v * 0.86)
	mid.append(mid[0])
	inner.append(inner[0])
	core.append(core[0])

	draw_polyline(mid, glow_color, 9.0)
	draw_polyline(mid, main_color, 4.5)
	draw_polyline(inner, inner_color, 2.0)
	draw_polyline(core, core_color, 1.4)

	for i in range(verts.size()):
		var direction = mid[i].normalized()
		var accent_start = inner[i]
		var accent_end = mid[i] + direction.orthogonal() * 3.0
		draw_line(accent_start, accent_end, accent_color, 2.5)
