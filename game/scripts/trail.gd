class_name Trail
extends RefCounted

const STOPS := [Vector2(-38.4, -80.6), Vector2(-43.0, -82.4), Vector2(-47.4, -87.4), Vector2(-49.2, -94.0), Vector2(-53.4, -100.0), Vector2(-60.0, -104.4), Vector2(-66.4, -111.0), Vector2(-72.3, -116.9), Vector2(-77.6, -117.4), Vector2(-81.2, -119.8), Vector2(-82.0, -124.0), Vector2(-85.5, -126.8)]
const AREA := Rect2(-92, -134, 60, 60)
const CELL := 0.5
const REACH := 4.0

static var line := PackedVector2Array()


static func points() -> PackedVector2Array:
	if line.is_empty():
		var many := STOPS.size()
		for i in many - 1:
			var a: Vector2 = STOPS[i]
			var b: Vector2 = STOPS[i + 1]
			var before: Vector2 = STOPS[i - 1] if i else a * 2.0 - b
			var after: Vector2 = STOPS[i + 2] if i + 2 < many else b * 2.0 - a
			for k in 5:
				line.append(a.cubic_interpolate(b, before, after, k / 5.0))
		line.append(STOPS[-1])
	return line


static func away(p: Vector2) -> float:
	if not AREA.has_point(p):
		return INF
	var all := points()
	var best := INF
	for i in all.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, all[i], all[i + 1]).distance_squared_to(p))
	return sqrt(best)


static func bind() -> void:
	var size := Vector2i(AREA.size / CELL)
	var picture := Image.create(size.x, size.y, false, Image.FORMAT_R8)
	for y in size.y:
		for x in size.x:
			var near := away(AREA.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL)
			picture.set_pixel(x, y, Color(clampf(near / REACH, 0.0, 1.0), 0, 0))
	Look.set_global("trail_map", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, ImageTexture.create_from_image(picture))
	Look.set_global("trail_area", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(AREA.position.x, AREA.position.y, AREA.size.x, AREA.size.y))
