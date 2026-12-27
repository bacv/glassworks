class_name Masonry
extends RefCounted

const PARTS := 4
const LOW := 1.22
const EDGE := 2.15
const RISE := 0.85
const THEMES := {
	"tunnel": {"floor": "slab", "low": "green", "wall": "brick", "roof": "brick"},
	"shaft": {"floor": "slab", "low": "concrete", "wall": "concrete", "roof": "concrete"},
	"arcade": {"floor": "checker", "low": "panel", "wall": "plum", "roof": "night"},
	"shop": {"floor": "slab", "low": "corrugated", "wall": "brick", "roof": "timber"},
	"grid": {"floor": "grid", "low": "black", "wall": "black", "roof": "black"},
	"store": {"floor": "boards", "low": "sacking", "wall": "plaster", "roof": "timber"},
	"museum": {"floor": "parquet", "low": "panel", "wall": "sage", "roof": "cream"},
	"secret": {"floor": "slab", "low": "brick", "wall": "brick", "roof": "concrete"},
	"rock": {"floor": "dirt", "low": "rock", "wall": "rock", "roof": "rock"},
	"door": {"floor": "slab", "low": "concrete", "wall": "concrete", "roof": "concrete"},
}
const SKINS := {
	"slab": ["concrete", Color(0.80, 0.78, 0.74), 0.7, 0.75],
	"brick": ["brick", Color(0.78, 0.74, 0.72), 0.95, 0.95],
	"green": ["plaster", Color(0.34, 0.46, 0.39), 0.6, 0.55],
	"concrete": ["cement", Color(0.74, 0.73, 0.70), 0.5, 0.9],
	"checker": ["checker", Color(0.62, 0.56, 0.62), 0.5, 0.35],
	"panel": ["timber", Color(0.62, 0.42, 0.30), 0.8, 0.5],
	"plum": ["plaster", Color(0.30, 0.20, 0.36), 0.6, 0.8],
	"night": ["cement", Color(0.20, 0.19, 0.26), 0.5, 0.9],
	"corrugated": ["corrugated", Color(0.62, 0.66, 0.68), 0.8, 0.5],
	"timber": ["timber", Color(0.52, 0.42, 0.32), 0.7, 0.9],
	"boards": ["wood", Color(0.72, 0.60, 0.46), 0.7, 0.85],
	"sacking": ["timber", Color(0.60, 0.50, 0.38), 0.6, 0.95],
	"plaster": ["plaster", Color(0.80, 0.74, 0.62), 0.6, 0.95],
	"parquet": ["parquet", Color(0.66, 0.56, 0.46), 0.6, 0.45],
	"sage": ["plaster", Color(0.44, 0.52, 0.44), 0.6, 0.9],
	"cream": ["plaster", Color(0.84, 0.80, 0.70), 0.5, 0.9],
	"rock": ["cement", Color(0.68, 0.64, 0.65), 0.32, 0.95],
	"plank": ["wood", Color(0.86, 0.74, 0.58), 1.1, 0.85],
	"dirt": ["dirt", Color(0.62, 0.55, 0.50), 0.5, 1.0],
}

var rooms: Array
var owner_of := {}
var noise := FastNoiseLite.new()
var tools := {}
var skins := {}
var faces := PackedVector3Array()
var shades := {}


func _init(own_rooms: Array) -> void:
	rooms = own_rooms
	noise.seed = 7
	noise.frequency = 0.45
	noise.fractal_octaves = 3
	for i in rooms.size():
		var r: Rect2i = rooms[i][0]
		for x in range(r.position.x, r.end.x):
			for z in range(r.position.y, r.end.y):
				var cell := Vector2i(x, z)
				if not owner_of.has(cell) or rooms[owner_of[cell]][1] < rooms[i][1]:
					owner_of[cell] = i


func theme(i: int) -> String:
	return rooms[i][3]


func top(i: int, p: Vector3) -> float:
	if theme(i) == "tunnel":
		var r: Rect2i = rooms[i][0]
		var half := r.size.y / 2.0
		var off := (p.z - r.position.y - half) / half
		return EDGE + RISE * sqrt(maxf(0.0, 1.0 - off * off))
	return rooms[i][1]


func rough(i: int, p: Vector3) -> Vector3:
	if theme(i) != "rock":
		return p
	var calm := 1.0
	for cell: Vector2i in [Vector2i(floori(p.x - 0.01), floori(p.z - 0.01)), Vector2i(floori(p.x + 0.01), floori(p.z - 0.01)), Vector2i(floori(p.x - 0.01), floori(p.z + 0.01)), Vector2i(floori(p.x + 0.01), floori(p.z + 0.01))]:
		if owner_of.has(cell) and owner_of[cell] != i:
			calm = 0.0
	if calm > 0.0:
		for other in rooms.size():
			if other == i or not rooms[other][0].grow(1).intersects(rooms[i][0]):
				continue
			var r := Rect2(rooms[other][0])
			calm = minf(calm, smoothstep(0.0, 1.3, Vector2(p.x, p.z).distance_to(Vector2(p.x, p.z).clamp(r.position, r.end))))
	var room := Rect2(rooms[i][0]).grow(-0.9)
	var flat := Vector2(p.x, p.z).clamp(room.position, room.end)
	var high: float = rooms[i][1]
	var out := Vector3(p.x - flat.x, maxf(0.0, p.y - high + 0.9), p.z - flat.y)
	if p.y < 0.01 or out.length() < 0.01:
		return p
	var size := 0.95 if high > 4.0 else 0.42
	var bulge := 0.5 + 0.5 * noise.get_noise_3d(p.x * 2.4, p.y * 2.4, p.z * 2.4)
	var shelf := 0.5 + 0.5 * noise.get_noise_3d(p.x * 0.7 + 40.0, p.y * 3.0, p.z * 0.7)
	return p + out.normalized() * size * calm * (0.75 * bulge + 0.45 * shelf) * smoothstep(0.0, 0.7, p.y)


func shade(p: Vector3) -> float:
	var key := Vector2i(roundi(p.x * 8.0), roundi(p.z * 8.0))
	if not shades.has(key):
		var shut := 0.0
		for far: float in [0.3, 0.75]:
			for i in 8:
				var q := Vector2(p.x, p.z) + Vector2.from_angle(i * TAU / 8.0 + 0.2) * far
				if not owner_of.has(Vector2i(floori(q.x), floori(q.y))):
					shut += 1.0 / 16.0
		shades[key] = 1.0 - 0.95 * minf(shut, 0.62)
	return shades[key]


func tint(p: Vector3, high: float, wall: bool) -> Color:
	var level := shade(p) if not wall else 0.55 + 0.45 * smoothstep(0.0, 0.45, p.y)
	level *= 0.62 + 0.38 * smoothstep(0.0, 0.8, high - p.y) if wall else 1.0
	level *= 0.86 + 0.22 * noise.get_noise_3d(p.x * 1.3, p.y * 1.3, p.z * 1.3)
	return Color(level, level, level)


func tool(i: int, p: Vector3, kind: String) -> SurfaceTool:
	var key := "%d %d %s" % [i, int(p.x / 8.0), kind]
	if not tools.has(key):
		var one := SurfaceTool.new()
		one.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[key] = [one, kind]
	return tools[key][0]


func quad(to: SurfaceTool, corners: Array, facing: Vector3, colours: Array) -> void:
	var across: Vector3 = (corners[2] - corners[0]).cross(corners[3] - corners[1])
	if across.length() < 0.00001:
		return
	var order := [0, 1, 2, 0, 2, 3] if across.dot(facing) < 0.0 else [0, 2, 1, 0, 3, 2]
	for k in 2:
		var a: Vector3 = corners[order[k * 3]]
		var b: Vector3 = corners[order[k * 3 + 1]]
		var c: Vector3 = corners[order[k * 3 + 2]]
		var normal := (c - a).cross(b - a)
		if normal.length() < 0.000001:
			continue
		normal = normal.normalized()
		for j in 3:
			to.set_normal(normal)
			to.set_color(colours[order[k * 3 + j]])
			to.add_vertex([a, b, c][j])
			faces.append([a, b, c][j])


func build() -> void:
	for cell: Vector2i in owner_of:
		var i: int = owner_of[cell]
		var look: Dictionary = THEMES[theme(i)]
		var step := 1.0 / PARTS
		var middle := Vector3(cell.x + 0.5, 0, cell.y + 0.5)
		for x in PARTS:
			for z in PARTS:
				var corners: Array = []
				var roofs: Array = []
				var floor_tints: Array = []
				var roof_tints: Array = []
				for off: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					var p := Vector3(cell.x + (x + off.x) * step, 0, cell.y + (z + off.y) * step)
					corners.append(p)
					floor_tints.append(tint(p, 9.0, false))
					var high := p + Vector3(0, top(i, p), 0)
					roofs.append(rough(i, high))
					roof_tints.append(tint(high, 99.0, false) * Color(0.8, 0.8, 0.8))
				quad(tool(i, middle, look.floor), corners, Vector3.UP, floor_tints)
				quad(tool(i, middle, look.roof), roofs, Vector3.DOWN, roof_tints)
		for side: Array in [[Vector2i(0, -1), Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3.BACK], [Vector2i(0, 1), Vector3(1, 0, 1), Vector3(0, 0, 1), Vector3.FORWARD], [Vector2i(-1, 0), Vector3(0, 0, 1), Vector3(0, 0, 0), Vector3.RIGHT], [Vector2i(1, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3.LEFT]]:
			var other: int = owner_of.get(cell + side[0], -1)
			if other == i:
				continue
			for part in PARTS:
				var a := Vector3(cell.x, 0, cell.y) + (side[1] as Vector3).lerp(side[2], part * step)
				var b := Vector3(cell.x, 0, cell.y) + (side[1] as Vector3).lerp(side[2], (part + 1) * step)
				wall(i, other, a, b, side[3], middle, look)


func wall(i: int, other: int, a: Vector3, b: Vector3, facing: Vector3, middle: Vector3, look: Dictionary) -> void:
	var low_a := top(other, a) if other >= 0 else 0.0
	var low_b := top(other, b) if other >= 0 else 0.0
	var high_a := top(i, a)
	var high_b := top(i, b)
	if high_a - low_a < 0.002 and high_b - low_b < 0.002:
		return
	var levels: Array = [0.0, 0.3, LOW, 1.9, 99.0]
	if theme(i) == "rock":
		levels = []
		for k in int(maxf(high_a, high_b) / 0.45):
			levels.append(k * 0.45)
		levels.append(99.0)
	for k in levels.size() - 1:
		var from_a := clampf(levels[k], minf(low_a, high_a), high_a)
		var from_b := clampf(levels[k], minf(low_b, high_b), high_b)
		var to_a := clampf(levels[k + 1], minf(low_a, high_a), high_a)
		var to_b := clampf(levels[k + 1], minf(low_b, high_b), high_b)
		if to_a - from_a < 0.001 and to_b - from_b < 0.001:
			continue
		var corners: Array = [a + Vector3(0, from_a, 0), b + Vector3(0, from_b, 0), b + Vector3(0, to_b, 0), a + Vector3(0, to_a, 0)]
		var tints: Array = corners.map(func(p: Vector3) -> Color: return tint(p, maxf(high_a, high_b), true))
		quad(tool(i, middle, look.low if levels[k + 1] <= LOW + 0.01 else look.wall), corners.map(func(p: Vector3) -> Vector3: return rough(i, p)), facing, tints)


func skin(kind: String) -> Material:
	if skins.has(kind):
		return skins[kind]
	if kind in ["grid", "black"]:
		var lines := ShaderMaterial.new()
		lines.shader = load("res://shaders/grid.gdshader")
		lines.set_shader_parameter("strength", 1.0 if kind == "grid" else 0.0)
		skins[kind] = lines
		return lines
	var of: Array = SKINS[kind]
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://textures/%s.png" % of[0])
	material.albedo_color = of[1]
	material.vertex_color_use_as_albedo = true
	material.roughness = of[3]
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * of[2]
	skins[kind] = material
	return material


func put_up(to: Node3D) -> void:
	build()
	for key: String in tools:
		var node := MeshInstance3D.new()
		node.mesh = tools[key][0].commit()
		node.material_override = skin(tools[key][1])
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		to.add_child(node)
	var body := StaticBody3D.new()
	var holder := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	holder.shape = shape
	body.add_child(holder)
	to.add_child(body)
	tools.clear()


func arch(to: Node3D, x: float, z: float, half: float, material: Material, deep := 0.3) -> void:
	var points: Array[Vector3] = [Vector3(x, 0, z - half + 0.05)]
	for i in 13:
		var a := PI - i * PI / 12.0
		points.append(Vector3(x, EDGE - 0.03 + (RISE - 0.04) * sin(a), z + (half - 0.05) * cos(a)))
	points.append(Vector3(x, 0, z + half - 0.05))
	for i in points.size() - 1:
		var way := points[i + 1] - points[i]
		var node := Toys.box(to, (points[i] + points[i + 1]) / 2.0, Vector3(deep, way.length() + 0.03, 0.13), material)
		node.rotation.x = atan2(way.z, way.y)


func frame(to: Node3D, r: Rect2i, high: float, material: Material, along_x: bool) -> void:
	var from := Vector3(r.position.x, 0, r.position.y)
	var to_end := Vector3(r.end.x, 0, r.end.y)
	for side: float in ([from.z - 0.02, to_end.z + 0.02] if along_x else [from.x - 0.02, to_end.x + 0.02]):
		if along_x:
			for x: float in [from.x - 0.05, to_end.x + 0.05]:
				Toys.box(to, Vector3(x, high / 2.0, side), Vector3(0.16, high + 0.1, 0.14), material)
			Toys.box(to, Vector3((from.x + to_end.x) / 2.0, high + 0.06, side), Vector3(to_end.x - from.x + 0.26, 0.16, 0.16), material)
