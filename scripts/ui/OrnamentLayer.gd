extends Control
## OrnamentLayer - lightweight decorative overlay for UI surfaces.

var _variant: String = "frame"
var _accent_color: Color = Color(1, 1, 1, 0.25)
var _detail_color: Color = Color(1, 1, 1, 0.10)
var _opacity: float = 1.0
var _stretch_full_rect: bool = true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _stretch_full_rect:
		set_anchors_preset(Control.PRESET_FULL_RECT)

func setup(variant: String, accent_color: Color, detail_color: Color, opacity: float = 1.0, stretch_full_rect: bool = true) -> void:
	_variant = variant
	_accent_color = accent_color
	_detail_color = detail_color
	_opacity = opacity
	_stretch_full_rect = stretch_full_rect
	queue_redraw()

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if rect.size.x <= 4.0 or rect.size.y <= 4.0:
		return

	match _variant:
		"paper":
			_draw_paper(rect)
		"sigil":
			_draw_sigil(rect)
		"frame_soft":
			_draw_frame(rect, 7.0, 14.0, 0.65)
		_:
			_draw_frame(rect, 9.0, 18.0, 1.0)

func _draw_frame(rect: Rect2, inset: float, corner_len: float, intensity: float) -> void:
	var color := _accent_color
	color.a *= 0.78 * intensity * _opacity
	var detail := _detail_color
	detail.a *= 1.0 * _opacity
	var inner := rect.grow(-inset)

	draw_rect(inner, Color(0, 0, 0, 0), false, 1.0, true)

	var tl := inner.position
	var tr := Vector2(inner.end.x, inner.position.y)
	var bl := Vector2(inner.position.x, inner.end.y)
	var br := inner.end

	_draw_corner(tl, Vector2.RIGHT, Vector2.DOWN, corner_len, color)
	_draw_corner(tr, Vector2.LEFT, Vector2.DOWN, corner_len, color)
	_draw_corner(bl, Vector2.RIGHT, Vector2.UP, corner_len, color)
	_draw_corner(br, Vector2.LEFT, Vector2.UP, corner_len, color)

	var mid_y_top := inner.position.y + 2.0
	var mid_y_bottom := inner.end.y - 2.0
	var center_x := rect.size.x * 0.5
	draw_line(Vector2(inner.position.x + corner_len + 10.0, mid_y_top), Vector2(center_x - 18.0, mid_y_top), detail, 1.0, true)
	draw_line(Vector2(center_x + 18.0, mid_y_top), Vector2(inner.end.x - corner_len - 10.0, mid_y_top), detail, 1.0, true)
	draw_line(Vector2(inner.position.x + corner_len + 18.0, mid_y_bottom), Vector2(center_x - 22.0, mid_y_bottom), detail, 1.0, true)
	draw_line(Vector2(center_x + 22.0, mid_y_bottom), Vector2(inner.end.x - corner_len - 18.0, mid_y_bottom), detail, 1.0, true)

	draw_circle(Vector2(center_x, mid_y_top), 2.0, color)
	draw_circle(Vector2(center_x, mid_y_bottom), 1.5, detail)

func _draw_paper(rect: Rect2) -> void:
	var tint := _detail_color
	tint.a *= 0.78 * _opacity
	var accent := _accent_color
	accent.a *= 0.52 * _opacity
	var inner := rect.grow(-12.0)

	draw_line(Vector2(inner.position.x, inner.position.y + 18.0), Vector2(inner.end.x, inner.position.y + 18.0), accent, 1.0, true)
	draw_line(Vector2(inner.position.x, inner.end.y - 14.0), Vector2(inner.end.x, inner.end.y - 14.0), accent, 1.0, true)

	var x := inner.position.x + 22.0
	while x < inner.end.x - 18.0:
		draw_line(Vector2(x, inner.position.y + 10.0), Vector2(x + 6.0, inner.position.y + 10.0), tint, 1.0, true)
		draw_line(Vector2(x, inner.end.y - 6.0), Vector2(x + 6.0, inner.end.y - 6.0), tint, 1.0, true)
		x += 18.0

	var y := inner.position.y + 42.0
	while y < inner.end.y - 26.0:
		draw_line(Vector2(inner.position.x + 10.0, y), Vector2(inner.position.x + 22.0, y), tint, 1.0, true)
		draw_line(Vector2(inner.end.x - 22.0, y), Vector2(inner.end.x - 10.0, y), tint, 1.0, true)
		y += 28.0
	var dot_x := inner.position.x + 34.0
	while dot_x < inner.end.x - 24.0:
		draw_circle(Vector2(dot_x, inner.position.y + 18.0), 0.9, tint)
		draw_circle(Vector2(dot_x + 8.0, inner.end.y - 14.0), 0.9, tint)
		dot_x += 24.0

func _draw_sigil(rect: Rect2) -> void:
	var color := _accent_color
	color.a *= 0.6 * _opacity
	var detail := _detail_color
	detail.a *= 0.9 * _opacity
	var mid_y := rect.size.y * 0.5
	var center_x := rect.size.x * 0.5

	draw_line(Vector2(12.0, mid_y), Vector2(center_x - 22.0, mid_y), detail, 1.0, true)
	draw_line(Vector2(center_x + 22.0, mid_y), Vector2(rect.size.x - 12.0, mid_y), detail, 1.0, true)
	draw_circle(Vector2(center_x, mid_y), 3.0, color)
	draw_circle(Vector2(center_x - 10.0, mid_y), 1.5, detail)
	draw_circle(Vector2(center_x + 10.0, mid_y), 1.5, detail)

func _draw_corner(origin: Vector2, dir_a: Vector2, dir_b: Vector2, length: float, color: Color) -> void:
	draw_line(origin, origin + dir_a * length, color, 1.5, true)
	draw_line(origin, origin + dir_b * length, color, 1.5, true)
