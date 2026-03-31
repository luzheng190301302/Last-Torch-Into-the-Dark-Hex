extends Control
## DungeonMapView - stable left-to-right dungeon branch graph.

const UIControlScaler = preload("res://scripts/core/UIControlScaler.gd")

const BASE_CANVAS_SIZE := Vector2(1180, 760)
const MAP_ZOOM_MIN := 0.65
const MAP_ZOOM_MAX := 2.4
const MAP_ZOOM_STEP := 0.15

var _dungeon_state: Dictionary = {}
var _current_segment_id: String = ""
var _ui_scale: float = 1.0
var _map_zoom: float = 1.0
var _is_dragging_map: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	UIControlScaler.set_base_min_size(self, BASE_CANVAS_SIZE)
	_refresh_canvas_size()

func set_ui_scale(scale: float) -> void:
	_ui_scale = scale
	_refresh_canvas_size()
	queue_redraw()

func set_dungeon_state(dungeon_state: Dictionary) -> void:
	_dungeon_state = dungeon_state.duplicate(true)
	_current_segment_id = str(_dungeon_state.get("current_segment_id", ""))
	_refresh_canvas_size()
	queue_redraw()
	call_deferred("_center_on_current_segment")

func zoom_in() -> void:
	_set_map_zoom(_map_zoom + MAP_ZOOM_STEP)

func zoom_out() -> void:
	_set_map_zoom(_map_zoom - MAP_ZOOM_STEP)

func reset_zoom() -> void:
	_set_map_zoom(1.0)

func get_zoom_percent_text() -> String:
	return "%d%%" % roundi(_map_zoom * 100.0)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		match mouse_event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mouse_event.pressed:
					zoom_in()
					accept_event()
			MOUSE_BUTTON_WHEEL_DOWN:
				if mouse_event.pressed:
					zoom_out()
					accept_event()
			MOUSE_BUTTON_MIDDLE:
				_is_dragging_map = mouse_event.pressed
				accept_event()
	elif event is InputEventMouseMotion and _is_dragging_map:
		var motion_event := event as InputEventMouseMotion
		var scroll = _get_scroll_container()
		if scroll != null:
			scroll.scroll_horizontal = int(clamp(float(scroll.scroll_horizontal) - motion_event.relative.x, 0.0, max(0.0, custom_minimum_size.x - scroll.size.x)))
			scroll.scroll_vertical = int(clamp(float(scroll.scroll_vertical) - motion_event.relative.y, 0.0, max(0.0, custom_minimum_size.y - scroll.size.y)))
			accept_event()

func _draw() -> void:
	var layout = _build_layout_data()
	if layout.is_empty():
		return
	var segments: Dictionary = layout.get("segments", {})
	var children_by_parent: Dictionary = layout.get("children_by_parent", {})
	var canvas_positions = _convert_to_canvas_positions(layout.get("logical_positions", {}))

	for parent_id in children_by_parent.keys():
		var from_pos = canvas_positions.get(parent_id, Vector2.ZERO)
		for child_id in children_by_parent.get(parent_id, []):
			if not canvas_positions.has(child_id):
				continue
			_draw_passage(from_pos, canvas_positions[child_id], Color("#6C7694"))

	_draw_rift_links(segments, canvas_positions)

	for segment_id in segments.keys():
		_draw_preview_exits(segments.get(segment_id, {}), canvas_positions.get(segment_id, Vector2.ZERO))

	for segment_id in segments.keys():
		_draw_segment_node(segments.get(segment_id, {}), canvas_positions.get(segment_id, Vector2.ZERO))

func _build_children_map(segments: Dictionary, root_id: String) -> Dictionary:
	var children_by_parent: Dictionary = {}
	for segment_id in segments.keys():
		children_by_parent[segment_id] = []

	for segment_id in segments.keys():
		if str(segment_id) == root_id:
			continue
		var parent_id = _find_parent_segment_id(segments.get(segment_id, {}))
		if parent_id == "":
			continue
		if not children_by_parent.has(parent_id):
			children_by_parent[parent_id] = []
		children_by_parent[parent_id].append(str(segment_id))

	for parent_id in children_by_parent.keys():
		var sorted_children: Array = children_by_parent[parent_id]
		sorted_children.sort_custom(Callable(self, "_sort_segment_ids"))
		children_by_parent[parent_id] = sorted_children
	return children_by_parent

func _build_layout_data() -> Dictionary:
	if _dungeon_state.is_empty():
		return {}

	var segments: Dictionary = _dungeon_state.get("segments", {})
	if segments.is_empty():
		return {}

	var root_id = _find_root_segment_id(segments)
	if root_id == "":
		return {}

	var children_by_parent = _build_children_map(segments, root_id)
	var logical_positions: Dictionary = {}
	var layout_state = {"next_row": 0.0}
	_layout_tree(root_id, 0, children_by_parent, logical_positions, layout_state)
	var max_depth = 0.0
	var max_row = 0.0
	for logical_pos in logical_positions.values():
		max_depth = max(max_depth, float(logical_pos.x))
		max_row = max(max_row, float(logical_pos.y))
	return {
		"segments": segments,
		"root_id": root_id,
		"children_by_parent": children_by_parent,
		"logical_positions": logical_positions,
		"max_depth": max_depth,
		"max_row": max_row,
	}

func _find_root_segment_id(segments: Dictionary) -> String:
	for segment_id in segments.keys():
		if bool(segments.get(segment_id, {}).get("flags", {}).get("is_entrance", false)):
			return str(segment_id)
	return str(_current_segment_id)

func _find_parent_segment_id(segment: Dictionary) -> String:
	for exit_data in segment.get("exits", []):
		if bool(exit_data.get("is_back", false)):
			return str(exit_data.get("target_segment_id", ""))
	return ""

func _layout_tree(segment_id: String, depth: int, children_by_parent: Dictionary, logical_positions: Dictionary, layout_state: Dictionary) -> float:
	var children: Array = children_by_parent.get(segment_id, [])
	if children.is_empty():
		var row = float(layout_state.get("next_row", 0.0))
		layout_state["next_row"] = row + 1.0
		logical_positions[segment_id] = Vector2(float(depth), row)
		return row

	var child_rows: Array = []
	for child_id in children:
		child_rows.append(_layout_tree(str(child_id), depth + 1, children_by_parent, logical_positions, layout_state))

	var min_row = float(child_rows[0])
	var max_row = float(child_rows[0])
	for row in child_rows:
		min_row = min(min_row, float(row))
		max_row = max(max_row, float(row))
	var center_row = (min_row + max_row) * 0.5
	logical_positions[segment_id] = Vector2(float(depth), center_row)
	return center_row

func _convert_to_canvas_positions(logical_positions: Dictionary) -> Dictionary:
	var canvas_positions: Dictionary = {}
	var max_depth = 0.0
	var max_row = 0.0
	for logical_pos in logical_positions.values():
		max_depth = max(max_depth, float(logical_pos.x))
		max_row = max(max_row, float(logical_pos.y))

	var canvas_size = size if size.x > 0.0 and size.y > 0.0 else custom_minimum_size
	var horizontal_margin = 72.0 * _ui_scale * _map_zoom
	var vertical_margin = 44.0 * _ui_scale * _map_zoom
	var available_width = max(180.0 * _ui_scale, canvas_size.x - horizontal_margin * 2.0)
	var available_height = max(140.0 * _ui_scale, canvas_size.y - vertical_margin * 2.0)
	var spacing_x = clamp(available_width / max(1.0, max_depth), 164.0 * _ui_scale * _map_zoom, 228.0 * _ui_scale * _map_zoom) if max_depth > 0.0 else 0.0
	var spacing_y = clamp(available_height / max(1.0, max_row), 82.0 * _ui_scale * _map_zoom, 128.0 * _ui_scale * _map_zoom) if max_row > 0.0 else 0.0
	var used_height = spacing_y * max_row
	var y_offset = (canvas_size.y - used_height) * 0.5

	for segment_id in logical_positions.keys():
		var logical_pos: Vector2 = logical_positions[segment_id]
		var x = canvas_size.x * 0.5 if max_depth <= 0.0 else horizontal_margin + logical_pos.x * spacing_x
		var y = canvas_size.y * 0.5 if max_row <= 0.0 else y_offset + logical_pos.y * spacing_y
		canvas_positions[segment_id] = Vector2(x, y)
	return canvas_positions

func _draw_preview_exits(segment: Dictionary, center: Vector2) -> void:
	if center == Vector2.ZERO:
		return

	var preview_exits: Array = []
	for exit_data in segment.get("exits", []):
		if str(exit_data.get("target_segment_id", "")) == "" and not bool(exit_data.get("is_back", false)):
			preview_exits.append(exit_data)

	if preview_exits.is_empty():
		return

	var preview_color = Color("#50617E")
	var node_half_width = _node_size().x * 0.5
	var preview_x = center.x + node_half_width + 24.0 * _ui_scale * _map_zoom
	var step_y = 18.0 * _ui_scale * _map_zoom
	var font = ThemeDB.fallback_font
	var font_size = UIControlScaler.scale_font_size(10, _ui_scale * _map_zoom)
	var start_y = center.y - ((preview_exits.size() - 1) * step_y * 0.5)

	for i in range(preview_exits.size()):
		var preview_center = Vector2(preview_x, start_y + i * step_y)
		var start = Vector2(center.x + node_half_width - 4.0 * _ui_scale * _map_zoom, center.y)
		var bend = Vector2(start.x + 10.0 * _ui_scale * _map_zoom, preview_center.y)
		draw_line(start, bend, preview_color, max(3.0, 4.0 * _ui_scale * _map_zoom))
		draw_line(bend, preview_center, preview_color, max(3.0, 4.0 * _ui_scale * _map_zoom))
		draw_circle(preview_center, 8.0 * _ui_scale * _map_zoom, preview_color)
		draw_string(font, preview_center + Vector2(-3.0 * _ui_scale * _map_zoom, 4.0 * _ui_scale * _map_zoom), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)

func _draw_segment_node(segment: Dictionary, center: Vector2) -> void:
	if center == Vector2.ZERO:
		return

	var kind = str(segment.get("kind", "room"))
	var is_current = str(segment.get("id", "")) == _current_segment_id
	var is_final = bool(segment.get("flags", {}).get("is_final_room", false))
	var is_visited = bool(segment.get("flags", {}).get("visited", false))
	var encounter = segment.get("encounter", {})
	var node_size = _node_size()
	var rect = Rect2(center - node_size * 0.5, node_size)

	var fill = _base_fill_for_segment(kind, is_final)
	if not is_visited:
		fill = fill.darkened(0.32)
	elif not bool(encounter.get("cleared", true)) and encounter.get("monsters", []).size() > 0:
		fill = fill.lightened(0.08)

	draw_rect(rect, fill, true)
	draw_rect(rect, Color("#A8B5D1") if is_visited else Color("#68738E"), false, 2.0 * _map_zoom)
	if is_current:
		draw_rect(rect.grow(5.0 * _ui_scale * _map_zoom), Color("#FFD37A"), false, 3.0 * _map_zoom)

	var font = ThemeDB.fallback_font
	var title_font_size = UIControlScaler.scale_font_size(12, _ui_scale * _map_zoom)
	var detail_font_size = UIControlScaler.scale_font_size(9, _ui_scale * _map_zoom)
	var title = _clip_text(str(segment.get("title", "Room")), 16)
	var detail = _clip_text(_segment_detail_text(segment), 20)

	var title_size = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_font_size)
	draw_string(
		font,
		center + Vector2(-title_size.x * 0.5, -4.0 * _ui_scale * _map_zoom),
		title,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		title_font_size,
		Color.WHITE
	)

	var detail_color = Color("#E5ECFF") if is_visited else Color("#ADB7CF")
	var detail_size = font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, detail_font_size)
	draw_string(
		font,
		center + Vector2(-detail_size.x * 0.5, 15.0 * _ui_scale * _map_zoom),
		detail,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		detail_font_size,
		detail_color
	)

	if kind == "staircase":
		_draw_stair_badge(rect)

func _draw_stair_badge(rect: Rect2) -> void:
	var badge_radius = 12.0 * _ui_scale * _map_zoom
	var badge_center = Vector2(rect.end.x - badge_radius - 8.0 * _ui_scale * _map_zoom, rect.position.y + badge_radius + 8.0 * _ui_scale * _map_zoom)
	draw_circle(badge_center, badge_radius, Color("#172236"))
	draw_arc(badge_center, badge_radius, 0.0, TAU, 24, Color("#9FC1FF"), 2.0 * _map_zoom)
	var font = ThemeDB.fallback_font
	var icon = "v"
	var font_size = UIControlScaler.scale_font_size(16, _ui_scale * _map_zoom)
	var icon_size = font.get_string_size(icon, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	draw_string(
		font,
		badge_center + Vector2(-icon_size.x * 0.5, icon_size.y * 0.35),
		icon,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		Color("#EAF2FF")
	)

func _base_fill_for_segment(kind: String, is_final: bool) -> Color:
	if is_final:
		return Color("#6A4020")
	match kind:
		"staircase":
			return Color("#345280")
		"corridor":
			return Color("#444A62")
		"wide_tunnel", "narrow_tunnel":
			return Color("#544632")
		"organ":
			return Color("#612A36")
		"grotto":
			return Color("#395038")
		"dead_end":
			return Color("#45414A")
		_:
			return Color("#31364A")

func _segment_detail_text(segment: Dictionary) -> String:
	if not bool(segment.get("flags", {}).get("visited", false)):
		return "Discovered"

	var encounter = segment.get("encounter", {})
	var summary = str(encounter.get("summary", ""))
	if summary == "":
		return "Unknown"
	if summary == "No monster roll in this segment.":
		return "No encounter"
	if summary == "The Final Room awaits its dungeon boss.":
		return "Boss chamber"
	if bool(encounter.get("cleared", true)):
		return "Clear"
	return summary

func _draw_passage(from_center: Vector2, to_center: Vector2, color: Color) -> void:
	if from_center == Vector2.ZERO or to_center == Vector2.ZERO:
		return
	var node_half = _node_size() * 0.5
	var start = from_center + Vector2(node_half.x - 4.0 * _ui_scale * _map_zoom, 0)
	var end = to_center - Vector2(node_half.x - 4.0 * _ui_scale * _map_zoom, 0)
	var thickness = max(4.0, 5.0 * _ui_scale * _map_zoom)
	if absf(start.y - end.y) < 3.0 * _ui_scale * _map_zoom:
		draw_line(start, end, color, thickness)
		return
	var mid_x = lerpf(start.x, end.x, 0.5)
	var bend_a = Vector2(mid_x, start.y)
	var bend_b = Vector2(mid_x, end.y)
	draw_line(start, bend_a, color, thickness)
	draw_line(bend_a, bend_b, color, thickness)
	draw_line(bend_b, end, color, thickness)

func _draw_rift_links(segments: Dictionary, canvas_positions: Dictionary) -> void:
	var drawn_pairs: Dictionary = {}
	for segment_id in segments.keys():
		var from_center = canvas_positions.get(segment_id, Vector2.ZERO)
		if from_center == Vector2.ZERO:
			continue
		for exit_data in segments.get(segment_id, {}).get("exits", []):
			if not bool(exit_data.get("is_rift_link", false)):
				continue
			var target_id = str(exit_data.get("target_segment_id", ""))
			if target_id == "" or not canvas_positions.has(target_id):
				continue
			var pair = [str(segment_id), target_id]
			pair.sort()
			var pair_key = "%s<->%s" % [pair[0], pair[1]]
			if drawn_pairs.has(pair_key):
				continue
			drawn_pairs[pair_key] = true
			var to_center = canvas_positions.get(target_id, Vector2.ZERO)
			var lift = 26.0 * _ui_scale * _map_zoom
			var start = from_center + Vector2(0.0, -6.0 * _ui_scale * _map_zoom)
			var end = to_center + Vector2(0.0, -6.0 * _ui_scale * _map_zoom)
			var mid_x = lerpf(start.x, end.x, 0.5)
			var bend_a = Vector2(mid_x, start.y - lift)
			var bend_b = Vector2(mid_x, end.y - lift)
			var color = Color("#5DD1D4")
			var thickness = max(2.0, 3.0 * _map_zoom)
			draw_line(start, bend_a, color, thickness)
			draw_line(bend_a, bend_b, color, thickness)
			draw_line(bend_b, end, color, thickness)

func _node_size() -> Vector2:
	return Vector2(136, 58) * _ui_scale * _map_zoom

func _sort_segment_ids(a: Variant, b: Variant) -> bool:
	return _segment_numeric_id(str(a)) < _segment_numeric_id(str(b))

func _segment_numeric_id(segment_id: String) -> int:
	var parts = segment_id.split("_")
	if parts.is_empty():
		return 0
	var tail = parts[parts.size() - 1]
	return int(tail) if tail.is_valid_int() else 0

func _clip_text(text: String, max_chars: int) -> String:
	if text.length() <= max_chars:
		return text
	return "%s..." % text.substr(0, max(0, max_chars - 3))

func _set_map_zoom(new_zoom: float) -> void:
	var clamped = clamp(new_zoom, MAP_ZOOM_MIN, MAP_ZOOM_MAX)
	if is_equal_approx(clamped, _map_zoom):
		return
	_map_zoom = clamped
	_refresh_canvas_size()
	queue_redraw()
	call_deferred("_center_on_current_segment")

func _refresh_canvas_size() -> void:
	var layout = _build_layout_data()
	var max_depth = float(layout.get("max_depth", 0.0))
	var max_row = float(layout.get("max_row", 0.0))
	var depth_count = max_depth + 1.0
	var row_count = max_row + 1.0
	var base_size = Vector2(
		max(BASE_CANVAS_SIZE.x, 200.0 + depth_count * 220.0),
		max(BASE_CANVAS_SIZE.y, 160.0 + row_count * 132.0)
	)
	custom_minimum_size = base_size * _ui_scale * _map_zoom

func _center_on_current_segment() -> void:
	if _dungeon_state.is_empty() or _current_segment_id == "":
		return
	var scroll = _get_scroll_container()
	if scroll == null:
		return
	var layout = _build_layout_data()
	if layout.is_empty():
		return
	var positions = _convert_to_canvas_positions(layout.get("logical_positions", {}))
	if not positions.has(_current_segment_id):
		return
	var center: Vector2 = positions[_current_segment_id]
	scroll.scroll_horizontal = int(clamp(center.x - scroll.size.x * 0.5, 0.0, max(0.0, custom_minimum_size.x - scroll.size.x)))
	scroll.scroll_vertical = int(clamp(center.y - scroll.size.y * 0.5, 0.0, max(0.0, custom_minimum_size.y - scroll.size.y)))

func _get_scroll_container() -> ScrollContainer:
	var parent = get_parent()
	while parent != null:
		if parent is ScrollContainer:
			return parent as ScrollContainer
		parent = parent.get_parent()
	return null
