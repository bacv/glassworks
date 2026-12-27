class_name Burrow
extends Node3D

const FOLDER := "res://tunnel/"
const LOOKS := [["dirt", 0.55, 1.0], ["brick", 0.95, 0.55], ["concrete", 0.33, 0.45], ["plaster", 0.6, 0.35], ["cement", 0.5, 0.3], ["checker", 0.5, 0.5], ["wood", 0.7, 0.3], ["concrete", 0.7, 0.6]]
const RINGS := 6

static var head: Dictionary
static var blob: PackedByteArray
static var plan: Dictionary

var faces := PackedVector3Array()
var lines: Array = []
var pools: Array[ShaderMaterial] = []
var rings: Array[Vector4] = []
var turn := 0


static func read() -> void:
	if head:
		return
	head = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "shell.json"))
	plan = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "plan.json"))
	blob = FileAccess.get_file_as_bytes(FOLDER + "shell.bin")
	if head.has("full"):
		blob = blob.decompress(int(head.full), FileAccess.COMPRESSION_ZSTD)


static func part(at: Array) -> PackedByteArray:
	return blob.slice(int(at[0]), int(at[0]) + int(at[1]))


static func points(at: Array) -> PackedVector3Array:
	var raw := PackedByteArray()
	raw.resize(8)
	raw.encode_u32(0, TYPE_PACKED_VECTOR3_ARRAY)
	raw.encode_u32(4, int(at[1]) / 12)
	raw.append_array(part(at))
	return bytes_to_var(raw)


static func pairs(at: Array) -> PackedVector2Array:
	var raw := PackedByteArray()
	raw.resize(8)
	raw.encode_u32(0, TYPE_PACKED_VECTOR2_ARRAY)
	raw.encode_u32(4, int(at[1]) / 8)
	raw.append_array(part(at))
	return bytes_to_var(raw)


static func volume(at: Array) -> ImageTexture3D:
	var d: Array = head.dims
	var stride := int(d[0]) * int(d[1]) * 8
	var slices: Array[Image] = []
	for z in int(d[2]):
		slices.append(Image.create_from_data(int(d[0]), int(d[1]), false, Image.FORMAT_RGBAH, blob.slice(int(at[0]) + z * stride, int(at[0]) + (z + 1) * stride)))
	var texture := ImageTexture3D.new()
	texture.create(Image.FORMAT_RGBAH, int(d[0]), int(d[1]), int(d[2]), false, slices)
	return texture


static func bind(origin: Vector3) -> void:
	read()
	var step := float(head.step)
	var size := Vector3(head.dims[0], head.dims[1], head.dims[2]) * step
	Look.set_global("deep_lamps", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER3D, volume(head.lamps))
	Look.set_global("deep_rest", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER3D, volume(head.rest))
	Look.set_global("deep_aim", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER3D, volume(head.aim))
	Look.set_global("deep_low", RenderingServer.GLOBAL_VAR_TYPE_VEC3, origin + Vector3(head.low[0], head.low[1], head.low[2]) - Vector3.ONE * step * 0.5)
	Look.set_global("deep_size", RenderingServer.GLOBAL_VAR_TYPE_VEC3, size)
	Look.set_global("deep_power", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)


func _ready() -> void:
	read()
	for way: Dictionary in plan.ways:
		lines.append(smooth(way.points))
	put_up()
	flood()


static func smooth(raw: Array) -> PackedVector2Array:
	var p: Array[Vector2] = []
	for one: Array in raw:
		p.append(Vector2(one[0], one[1]))
	p.push_front(p[0] * 2.0 - p[1])
	p.append(p[-1] * 2.0 - p[-2])
	var out := PackedVector2Array()
	for i in range(1, p.size() - 2):
		for k in 12:
			out.append(p[i].cubic_interpolate(p[i + 1], p[i - 1], p[i + 2], k / 12.0))
	out.append(p[-2])
	return out


func put_up() -> void:
	var shader: Shader = load("res://shaders/burrow.gdshader")
	var skins: Array = []
	for kind in LOOKS.size():
		var skin := ShaderMaterial.new()
		skin.shader = shader
		skin.set_shader_parameter("albedo_map", load("res://textures/%s.png" % LOOKS[kind][0]))
		var tint: Array = head.tints[kind]
		skin.set_shader_parameter("tint", Vector3(tint[0], tint[1], tint[2]))
		skin.set_shader_parameter("grain", LOOKS[kind][1])
		skin.set_shader_parameter("damp", LOOKS[kind][2])
		skin.set_shader_parameter("kind", kind)
		skins.append(skin)
	var format := Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT
	for one: Dictionary in head.parts:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points(one.p)
		arrays[Mesh.ARRAY_NORMAL] = points(one.n)
		arrays[Mesh.ARRAY_TEX_UV] = pairs(one.u)
		arrays[Mesh.ARRAY_CUSTOM0] = part(one.a)
		arrays[Mesh.ARRAY_CUSTOM1] = part(one.b)
		arrays[Mesh.ARRAY_CUSTOM2] = part(one.c)
		arrays[Mesh.ARRAY_INDEX] = part(one.i).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = skins[int(one.kind)]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		add_child(node)
	faces = points(head.solid)
	var body := StaticBody3D.new()
	var holder := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	holder.shape = shape
	body.add_child(holder)
	add_child(body)


func flood() -> void:
	for i in RINGS:
		rings.append(Vector4(0, 0, -100, 0))
	for i in head.water.size():
		var one: Dictionary = head.water[i]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points(one.p)
		var deep := part(one.d).to_float32_array()
		var uv := PackedVector2Array()
		uv.resize(deep.size())
		for k in deep.size():
			uv[k] = Vector2(deep[k], 0.0)
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = part(one.i).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var skin := ShaderMaterial.new()
		skin.shader = load("res://shaders/puddle.gdshader")
		skin.set_shader_parameter("lake", float(i))
		skin.set_shader_parameter("rings", rings)
		pools.append(skin)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = skin
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func ring(at: Vector3, size := 1.0) -> void:
	rings[turn] = Vector4(at.x, at.z, Time.get_ticks_msec() / 1000.0, size)
	turn = (turn + 1) % RINGS
	for one in pools:
		one.set_shader_parameter("rings", rings)


func ground(x: float, z: float) -> float:
	var wide: Array = head.wide
	var fx := clampf(x * 4.0, 0.0, float(wide[0]) - 1.01)
	var fz := clampf(z * 4.0, 0.0, float(wide[1]) - 1.01)
	var ix := int(fx)
	var iz := int(fz)
	var near := func(a: int, b: int) -> float: return blob.decode_float(int(head.ground[0]) + 4 * (a * int(wide[1]) + b))
	return lerpf(lerpf(near.call(ix, iz), near.call(ix + 1, iz), fx - ix), lerpf(near.call(ix, iz + 1), near.call(ix + 1, iz + 1), fx - ix), fz - iz)


func water(p: Vector3) -> float:
	var level: float = plan.water[1 if p.z > 38.0 else 0]
	return maxf(0.0, level - ground(p.x, p.z)) if p.y < level + 0.12 else 0.0


func follow(way: int, s: float) -> Array:
	var line: PackedVector2Array = lines[way]
	var left := s
	for i in line.size() - 1:
		var long := line[i].distance_to(line[i + 1])
		if left <= long or i == line.size() - 2:
			return [line[i].lerp(line[i + 1], left / long), (line[i + 1] - line[i]).normalized()]
		left -= long
	return []


func on_floor(way: int, s: float, off := 0.0) -> Vector3:
	var here := follow(way, s)
	var p: Vector2 = here[0] + Vector2(-here[1].y, here[1].x) * off
	return Vector3(p.x, ground(p.x, p.y), p.y)


func on_wall(way: int, s: float, side: float, y: float, out := 0.07) -> Transform3D:
	var here := follow(way, s)
	var of: Dictionary = plan.ways[way]
	var half := float(of.wide)
	if y > float(of.spring):
		half *= sqrt(maxf(0.05, 1.0 - pow((y - float(of.spring)) / float(of.rise), 2.0)))
	var across: Vector2 = Vector2(-here[1].y, here[1].x) * side
	var p: Vector2 = here[0] + across * (half - out)
	var inward := Vector3(-across.x, 0, -across.y)
	return Transform3D(Basis(Vector3.UP.cross(inward), Vector3.UP, inward), Vector3(p.x, y, p.y))


func name_of(p: Vector3) -> String:
	for called: String in plan.rooms:
		var room: Dictionary = plan.rooms[called]
		var off := Vector2(p.x - room.at[0], p.z - room.at[1]).rotated(deg_to_rad(room.yaw))
		var half: Array = room.get("half", [room.get("round", 0.0), room.get("round", 0.0)])
		if absf(off.x) < half[0] + 0.1 and absf(off.y) < half[1] + 0.1:
			return room.name
	var hall: Dictionary = plan.hall
	var away := Vector2(p.x - hall.at[0], p.z - hall.at[1]).rotated(deg_to_rad(hall.yaw))
	if absf(away.x) < hall.bays[0] * hall.bay / 2.0 and absf(away.y) < hall.bays[1] * hall.bay / 2.0:
		return hall.name
	if p.z > 39.8:
		return plan.cave.name
	var best := 1e9
	var out := "tunnel"
	for i in lines.size():
		for at: Vector2 in lines[i]:
			var d := at.distance_squared_to(Vector2(p.x, p.z))
			if d < best:
				best = d
				out = plan.ways[i].name
	return out


func light_at(p: Vector3, power: float) -> Color:
	var step := float(head.step)
	var d: Array = head.dims
	var cell := Vector3i(((p - Vector3(head.low[0], head.low[1], head.low[2])) / step).round())
	cell = cell.clamp(Vector3i.ZERO, Vector3i(int(d[0]) - 1, int(d[1]) - 1, int(d[2]) - 1))
	var at := 8 * (cell.x + int(d[0]) * (cell.y + int(d[1]) * cell.z))
	var out := Color(0, 0, 0)
	for c in 3:
		out[c] = blob.decode_half(int(head.lamps[0]) + at + c * 2) * power + blob.decode_half(int(head.rest[0]) + at + c * 2)
	return out
