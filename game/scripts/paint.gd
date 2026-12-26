class_name Paint
extends Node3D

const COLOURS := [Color("d8342c"), Color("f2b01e"), Color("2f9e4f"), Color("2f6fd0"), Color("f1ece0")]
const NAMES := ["red", "yellow", "green", "blue", "white"]
const SETS := [Vector3(4.8, 0.6, 2.4), Vector3(-21.0, 0.6, -47.0), Vector3(-28.0, 0.6, -79.2)]
const REACH := 2.6
const STEP := 0.035
const JOIN := 0.4
const WIDTH := 0.035
const MOST := 16
const KEPT := 400
const PAUSE := 0.35

var main: Node3D
var cans: Array[Dictionary] = []
var pieces := {}
var held := -1
var spraying := false
var points := PackedVector3Array()
var normal := Vector3.ZERO
var idle := 0.0
var line: MeshInstance3D
var hiss: AudioStreamPlayer3D
var can: MeshInstance3D
var carried := {}


func _ready() -> void:
	hiss = AudioStreamPlayer3D.new()
	hiss.stream = noise()
	hiss.unit_size = 3.0
	hiss.max_distance = 18.0
	hiss.volume_db = -14.0
	add_child(hiss)
	set_out.call_deferred()


func noise() -> AudioStreamWAV:
	var data := PackedByteArray()
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var last := 0.0
	data.resize(22050 * 2)
	for i in 22050:
		var v := dice.randf_range(-1.0, 1.0)
		data.encode_s16(i * 2, int((v - last) * 7000.0))
		last = v
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = 22050
	return stream


func set_out() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for middle: Vector3 in SETS:
		set_down(middle)


func set_down(middle: Vector3) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for i in COLOURS.size():
		var from := middle + Vector3(0.17 * (i - 2), 0, 0.03 * (i % 2))
		var hit: Dictionary = main.player.cast(from + Vector3(0, 0.6, 0), from - Vector3(0, 4.0, 0))
		if hit.is_empty():
			continue
		var node := tin(i)
		node.position = hit.position
		add_child(node)
		cans.append({"node": node, "colour": i})


func tin(colour: int) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in [[0.033, 0.0, 0.165, COLOURS[colour]], [0.026, 0.165, 0.18, Color(0.62, 0.62, 0.6)], [0.012, 0.18, 0.2, Color(0.9, 0.9, 0.86)]]:
		var shape := CylinderMesh.new()
		shape.top_radius = part[0]
		shape.bottom_radius = part[0]
		shape.height = part[2] - part[1]
		shape.radial_segments = 12
		shape.rings = 0
		var arrays := shape.get_mesh_arrays()
		var shade: Color = part[3]
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			tool.set_color(shade.srgb_to_linear())
			tool.set_normal(arrays[Mesh.ARRAY_NORMAL][i])
			tool.add_vertex(arrays[Mesh.ARRAY_VERTEX][i] + Vector3(0, (part[1] + part[2]) / 2.0, 0))
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = main.hunt.paint(Color.WHITE)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func aimed() -> int:
	var eye: Camera3D = main.player.camera
	var best := -1
	var least := 0.22
	for i in cans.size():
		var at: Vector3 = cans[i].node.global_position + Vector3(0, 0.1, 0)
		if at.distance_to(main.player.global_position + Vector3(0, 0.5, 0)) > 1.7:
			continue
		var angle := (-eye.global_basis.z).angle_to(at - eye.global_position)
		if angle < least:
			least = angle
			best = i
	return best


func take(which: int) -> void:
	hold(cans[which].colour)
	main.ears.at("pick", main.player.global_position, -4.0)


func hold(colour: int) -> void:
	finish()
	if colour >= 0:
		main.bottles.put_down()
	held = colour
	if can:
		can.queue_free()
		can = null
	if colour >= 0:
		can = tin(colour)
		main.player.body.give(can)
	main.stones.news.append({"k": "hold", "c": colour})


func target() -> Dictionary:
	var eye: Camera3D = main.player.camera
	var ahead := -eye.global_basis.z
	var chest: Vector3 = main.player.global_position + Vector3(0, 1.35, 0)
	var far := ray(eye.global_position + ahead * maxf(0.0, main.player.reach - 0.2), eye.global_position + ahead * (main.player.reach + REACH + 1.0))
	if far.is_empty() or far.position.distance_to(chest) > REACH:
		return {}
	var hit := ray(chest, far.position + (far.position - chest).normalized() * 0.05)
	if hit.is_empty() or hit.collider.collision_layer & Glass.LAYER or hit.collider is CharacterBody3D or main.wreck.of_body(hit.collider):
		return {}
	return hit


func ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | Glass.LAYER)
	query.exclude = [main.player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


func _physics_process(delta: float) -> void:
	idle += delta
	if held < 0:
		spraying = false
	main.player.painting = spraying
	if spraying:
		var ahead: Vector3 = -main.player.camera.global_basis.z
		if main.player.state == "ground" and main.player.wish.length() < 0.1:
			main.player.body.rotation.y = lerp_angle(main.player.body.rotation.y, atan2(ahead.x, ahead.z), 1.0 - exp(-delta * 12.0))
		var hit := target()
		if hit.is_empty():
			finish()
		else:
			dab(hit.position, hit.normal)
	elif points:
		finish()
	if spraying != hiss.playing:
		hiss.playing = spraying
	hiss.global_position = main.player.global_position + Vector3(0, 1.3, 0)


func dab(at: Vector3, facing: Vector3) -> void:
	if points and (points[-1].distance_to(at) > JOIN or normal.dot(facing) < 0.95 or points.size() >= MOST or idle > PAUSE):
		var last := points[-1]
		var joins := last.distance_to(at) < JOIN and normal.dot(facing) > 0.95 and idle < PAUSE
		finish()
		if joins:
			points.append(last)
	if points and points[-1].distance_to(at) < STEP:
		return
	idle = 0.0
	if points.is_empty() or points.size() == 1:
		normal = facing
	points.append(at)
	if not line:
		line = stroke()
	line.mesh = shape(points, normal, held)


func stroke() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = main.hunt.paint(Color.WHITE)
	add_child(node)
	return node


func finish() -> void:
	if points.is_empty():
		return
	var raw := pack(points, normal, held)
	points = PackedVector3Array()
	if line:
		line.queue_free()
		line = null
	if keep(raw):
		main.stones.news.append(raw)


static func side_of(facing: Vector3) -> Vector3:
	return facing.cross(Vector3.UP if absf(facing.y) < 0.9 else Vector3.RIGHT).normalized()


func pack(all: PackedVector3Array, facing: Vector3, colour: int) -> Dictionary:
	facing = facing.snappedf(0.001).normalized()
	var side := side_of(facing)
	var up := side.cross(facing)
	var flat: Array = []
	for p in all:
		flat.append(roundi((p - all[0]).dot(side) * 100.0))
		flat.append(roundi((p - all[0]).dot(up) * 100.0))
	return {"k": "paint", "c": colour, "o": main.stones.cut(all[0]), "n": [snappedf(facing.x, 0.001), snappedf(facing.y, 0.001), snappedf(facing.z, 0.001)], "p": flat}


func key(raw: Dictionary) -> int:
	return hash(str([int(raw.c), raw.o.map(func(v: float) -> int: return roundi(v * 100.0)), raw.p.map(func(v: float) -> int: return roundi(v))]))


func sound(raw: Dictionary) -> bool:
	var number := func(v: Variant) -> bool: return (v is float or v is int) and is_finite(v)
	if not number.call(raw.get("c")) or int(raw.c) < 0 or int(raw.c) >= COLOURS.size():
		return false
	var from: Vector3 = main.stones.vector(raw.get("o"))
	var facing: Vector3 = main.stones.vector(raw.get("n"))
	if not from.is_finite() or from.length() > 1000.0 or not facing.is_finite() or absf(facing.length() - 1.0) > 0.01:
		return false
	var flat: Variant = raw.get("p")
	return flat is Array and flat.size() >= 2 and flat.size() <= (MOST + 1) * 2 and flat.size() % 2 == 0 and flat.all(func(v: Variant) -> bool: return number.call(v) and absf(v) <= MOST * JOIN * 100.0)


func keep(raw: Dictionary) -> bool:
	if not sound(raw):
		return false
	var id := key(raw)
	if pieces.has(id):
		return false
	while pieces.size() >= KEPT:
		var oldest: int = pieces.keys()[0]
		pieces[oldest].node.queue_free()
		pieces.erase(oldest)
	var facing: Vector3 = main.stones.vector(raw.n).normalized()
	var side := side_of(facing)
	var up := side.cross(facing)
	var from: Vector3 = main.stones.vector(raw.o)
	var all := PackedVector3Array()
	for i in range(0, raw.p.size(), 2):
		all.append(from + side * raw.p[i] / 100.0 + up * raw.p[i + 1] / 100.0)
	var node := stroke()
	node.mesh = shape(all, facing, int(raw.c))
	pieces[id] = {"node": node, "raw": raw}
	return true


func shape(all: PackedVector3Array, facing: Vector3, colour: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(facing)
	tool.set_color(COLOURS[colour].srgb_to_linear())
	var side := side_of(facing)
	var lift := facing * (0.007 + colour * 0.0006)
	for i in all.size():
		var at := all[i] + lift
		for corner in 10:
			tool.add_vertex(at)
			tool.add_vertex(at + side.rotated(facing, (corner + 1) * TAU / 10.0) * WIDTH)
			tool.add_vertex(at + side.rotated(facing, corner * TAU / 10.0) * WIDTH)
		if i == 0:
			continue
		var from := all[i - 1] + lift
		var across := (at - from).cross(facing).normalized() * WIDTH
		for vertex: Vector3 in [from - across, at + across, from + across, from - across, at - across, at + across]:
			tool.add_vertex(vertex)
	return tool.commit()


func show_held(id: String, one: Dictionary, colour: int) -> void:
	if is_instance_valid(carried.get(id)):
		carried[id].queue_free()
	carried.erase(id)
	if colour >= 0 and colour < COLOURS.size():
		carried[id] = tin(colour)
		one.body.give(carried[id])
