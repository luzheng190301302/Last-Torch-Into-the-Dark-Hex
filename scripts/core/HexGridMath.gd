extends RefCounted
## HexGridMath - axial hex coordinate helpers for flat-top layouts.

static func neighbors() -> Array[Vector2i]:
	return [
		Vector2i(1, 0), Vector2i(-1, 0),
		Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, -1), Vector2i(-1, 1)
	]

static func axial_to_pixel(hex_size: float, q: int, r: int) -> Vector2:
	var x = hex_size * 1.5 * q
	var y = hex_size * sqrt(3.0) * (r + q * 0.5)
	return Vector2(x, y)

static func pixel_to_axial(hex_size: float, pos: Vector2) -> Vector2i:
	var q = (pos.x * 2.0 / 3.0) / hex_size
	var r = (-pos.x / 3.0 + sqrt(3.0) / 3.0 * pos.y) / hex_size
	return axial_round(q, r)

static func axial_round(q: float, r: float) -> Vector2i:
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
