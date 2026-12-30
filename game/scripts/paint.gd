class_name Paint
extends Node3D

const COLOURS := [Color("d8342c"), Color("f2b01e"), Color("2f9e4f"), Color("2f6fd0"), Color("f1ece0"), Color("f26a1b"), Color("ff4f8b"), Color("8e3fc4"), Color("3b2a86"), Color("19b5c9"), Color("8fd14f"), Color("145c3a"), Color("7a1f2b"), Color("6b4226"), Color("8b9096"), Color("15161a")]
const NAMES := ["red", "yellow", "green", "blue", "white", "orange", "pink", "purple", "indigo", "turquoise", "lime", "dark green", "wine", "brown", "grey", "black"]
const TAP := 250
const SLIDE := 1.2
const WHEEL := [0, 5, 1, 10, 2, 11, 9, 3, 8, 7, 6, 12, 13, 15, 14, 4]
const ON_FLOOR := 5
const SETS := [Vector3(4.8, 0.6, 2.4), Vector3(-21.0, 0.6, -47.0), Vector3(-28.0, 0.6, -79.2)]
const REACH := 5.5
const STEP := 0.035
const JOIN := 0.4
const LEAP := 0.12
const SEEK := 0.3
const BENT := 0.95
const WIDTH := 0.035
const WIDEST := 0.22
const MOST := 16
const KEPT := 400
const PAUSE := 0.35

var score := INF
var tapped := -TAP
var slid := 0.0
var main: Node3D
var cans: Array[Dictionary] = []
var pieces := {}
var held := -1
var spraying := false
var points := PackedVector3Array()
var widths := PackedFloat32Array()
var covers := PackedFloat32Array()
var turned := 0.0
var normal := Vector3.ZERO
var faces := PackedVector3Array()
var order := 0
var mist: ShaderMaterial
var idle := 0.0
var line: MeshInstance3D
var hiss: AudioStreamPlayer3D
var can: MeshInstance3D
var carried := {}


func _ready() -> void:
	mist = ShaderMaterial.new()
	mist.shader = load("res://shaders/spray.gdshader")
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
	for i in ON_FLOOR:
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


func aimed(sight: Sight) -> int:
	var best := -1
	score = INF
	for i in cans.size():
		var at: Vector3 = cans[i].node.global_position + Vector3(0, 0.1, 0)
		if at.distance_to(main.player.global_position + Vector3(0, 0.5, 0)) > 1.7:
			continue
		var s := sight.ball(at, 0.10)
		if s < score:
			score = s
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


func slide(by: float) -> void:
	if held < 0:
		return
	slid += by
	if absf(slid) >= SLIDE:
		shift(1 if slid > 0.0 else -1)
		slid = 0.0


func shift(by: int) -> void:
	if held < 0:
		return
	finish()
	held = WHEEL[posmod(WHEEL.find(held) + by, WHEEL.size())]
	if can:
		can.queue_free()
	can = tin(held)
	main.player.body.give(can)
	turned = 0.35


func target() -> Dictionary:
	var eye: Camera3D = main.player.camera
	var ahead := -eye.global_basis.z
	var chest: Vector3 = main.player.global_position + Vector3(0, 1.35, 0)
	var far := ray(eye.global_position + ahead * maxf(0.0, main.player.reach - 0.2), eye.global_position + ahead * (main.player.reach + REACH + 1.0))
	if far.is_empty() or far.position.distance_to(chest) > REACH:
		return {}
	var hit := ray(chest, far.position + (far.position - chest).normalized() * 0.05)
	if hit.is_empty() or hit.collider.collision_layer & Glass.LAYER or hit.collider is CharacterBody3D or moves(hit.collider) or main.wreck.of_body(hit.collider):
		return {}
	return hit


func moves(body: Node) -> bool:
	return [main.play.booth, main.play.seat, main.play.ball, main.explorer.form, main.under.cave.cart].any(func(one: Node) -> bool: return one and (one == body or one.is_ancestor_of(body)))


func ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | Glass.LAYER)
	query.exclude = [main.player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


func _physics_process(delta: float) -> void:
	idle += delta
	if turned > 0.0:
		turned -= delta
		if turned <= 0.0 and held >= 0:
			main.stones.news.append({"k": "hold", "c": held})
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
			dab(hit.position, hit.normal, hit.position.distance_to(main.player.global_position + Vector3(0, 1.35, 0)))
	elif points:
		finish()
	if spraying != hiss.playing:
		hiss.playing = spraying
	hiss.global_position = main.player.global_position + Vector3(0, 1.3, 0)


static func breadth(far: float) -> float:
	return clampf(0.03 + maxf(0.0, far - 0.75) * 0.075, 0.03, WIDEST)


static func strength(wide: float) -> float:
	return clampf(1.0 - (wide - 0.036) * 6.6, 0.13, 1.0)


static func cover(speed: float) -> float:
	return lerpf(1.0, 0.34, smoothstep(0.8, 7.0, speed))


func dab(at: Vector3, facing: Vector3, far := 0.95) -> void:
	var wide := breadth(far)
	if points and (points[-1].distance_to(at) > JOIN or faces[-1].dot(facing) < BENT or faces[0].dot(facing) < BENT or absf((at - points[-1]).dot(facing)) > LEAP or points.size() >= MOST or idle > PAUSE):
		var last := points[-1]
		var last_wide := widths[-1]
		var last_cover := covers[-1]
		var last_face := faces[-1]
		var joins := last.distance_to(at) < JOIN and faces[-1].dot(facing) > BENT and absf((at - last).dot(facing)) < LEAP and idle < PAUSE
		finish()
		if joins:
			points.append(last)
			widths.append(last_wide)
			covers.append(last_cover)
			faces.append(last_face)
	if points and points[-1].distance_to(at) < maxf(STEP, wide * 0.6):
		return
	var full := cover(points[-1].distance_to(at) / idle) if points and idle > 0.001 else 1.0
	if covers:
		full = lerpf(covers[-1], full, 0.55)
		if covers.size() == 1:
			covers[0] = full
	idle = 0.0
	points.append(at)
	faces.append(facing)
	normal = middle_of(faces)
	widths.append(wide)
	covers.append(full)
	if not line:
		line = stroke()
	line.mesh = shape(points, normal, held, widths, covers)


static func middle_of(all: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for one in all:
		sum += one
	return sum.normalized()


func stroke() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = mist
	order += 1
	node.sorting_use_aabb_center = false
	node.sorting_offset = order * 0.001
	add_child(node)
	return node


func finish() -> void:
	if points.is_empty():
		return
	var raw := pack(points, normal, held, widths)
	raw.a = Array(covers).map(func(v: float) -> int: return roundi(v * 100.0))
	for i in points.size() - 1:
		main.feats.measure("painted", points[i].distance_to(points[i + 1]))
	points = PackedVector3Array()
	widths = PackedFloat32Array()
	covers = PackedFloat32Array()
	faces = PackedVector3Array()
	if line:
		line.queue_free()
		line = null
	if keep(raw):
		main.stones.news.append(raw)


static func side_of(facing: Vector3) -> Vector3:
	return facing.cross(Vector3.UP if absf(facing.y) < 0.9 else Vector3.RIGHT).normalized()


func pack(all: PackedVector3Array, facing: Vector3, colour: int, wide: PackedFloat32Array) -> Dictionary:
	facing = facing.snappedf(0.001).normalized()
	var side := side_of(facing)
	var up := side.cross(facing)
	var flat: Array = []
	var deep: Array = []
	for p in all:
		deep.append(roundi((p - all[0]).dot(facing) * 1000.0))
		flat.append(roundi((p - all[0]).dot(side) * 100.0))
		flat.append(roundi((p - all[0]).dot(up) * 100.0))
	return {"k": "paint", "c": colour, "o": main.stones.cut(all[0]), "n": [snappedf(facing.x, 0.001), snappedf(facing.y, 0.001), snappedf(facing.z, 0.001)], "p": flat, "d": deep, "w": Array(wide).map(func(v: float) -> int: return roundi(v * 1000.0))}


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
	var wide: Variant = raw.get("w")
	if wide != null and not (wide is Array and flat is Array and wide.size() * 2 == flat.size() and wide.all(func(v: Variant) -> bool: return number.call(v) and v >= 5 and v <= WIDEST * 1000.0 + 1.0)):
		return false
	var full: Variant = raw.get("a")
	if full != null and not (full is Array and flat is Array and full.size() * 2 == flat.size() and full.all(func(v: Variant) -> bool: return number.call(v) and v >= 1 and v <= 100)):
		return false
	var deep: Variant = raw.get("d")
	if deep != null and not (deep is Array and flat is Array and deep.size() * 2 == flat.size() and deep.all(func(v: Variant) -> bool: return number.call(v) and absf(v) <= MOST * JOIN * 1000.0)):
		return false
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
		all.append(from + side * raw.p[i] / 100.0 + up * raw.p[i + 1] / 100.0 + facing * (raw.d[i / 2] / 1000.0 if raw.get("d") else 0.0))
	var gone := {} if raw.get("d") else settle(all, facing)
	var node := stroke()
	var wide := PackedFloat32Array()
	var full := PackedFloat32Array()
	for i in all.size():
		full.append(raw.a[i] / 100.0 if raw.get("a") else 1.0)
		wide.append(raw.w[i] / 1000.0 if raw.get("w") else WIDTH)
	node.mesh = shape(all, facing, int(raw.c), wide, full, gone)
	pieces[id] = {"node": node, "raw": raw}
	return true


func settle(all: PackedVector3Array, facing: Vector3) -> Dictionary:
	var gone := {}
	if Dunes.over_there(all[0]) or Under.below(all[0]):
		return gone
	for i in all.size():
		var hit := ray(all[i] + facing * SEEK, all[i] - facing * SEEK)
		if hit:
			all[i] = hit.position
		else:
			gone[i] = true
	return gone


func shape(all: PackedVector3Array, facing: Vector3, colour: int, wide: PackedFloat32Array, full: PackedFloat32Array, gone := {}) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(facing)
	var side := side_of(facing)
	var up := side.cross(facing)
	var lift := facing * 0.008
	var tone: Color = COLOURS[colour].srgb_to_linear()
	var own := fposmod(floorf(all[0].x * 10.0) * 0.37 + floorf(all[0].y * 10.0) * 0.61 + floorf(all[0].z * 10.0) * 0.83, 1.0)
	for i in all.size():
		if gone.has(i) or gone.has(i - 1):
			continue
		var stamps := 1 if i == 0 else maxi(1, ceili(all[i].distance_to(all[i - 1]) / (wide[i] * 0.55)))
		for k in stamps:
			var share := (k + 1) / float(stamps)
			var at := all[i] if i == 0 else all[i - 1].lerp(all[i], share)
			var size := wide[i] if i == 0 else lerpf(wide[i - 1], wide[i], share)
			var thick := full[i] if i == 0 else lerpf(full[i - 1], full[i], share)
			tool.set_color(Color(tone, 1.0 - pow(1.0 - minf(thick, 0.995), 0.36)))
			tool.set_uv2(Vector2(smoothstep(0.055, 0.15, size), own))
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				tool.set_uv(corner)
				tool.add_vertex(at + lift + (side * corner.x + up * corner.y) * size)
	return tool.commit()


func show_held(id: String, one: Dictionary, colour: int) -> void:
	if is_instance_valid(carried.get(id)):
		carried[id].queue_free()
	carried.erase(id)
	if colour >= 0 and colour < COLOURS.size():
		carried[id] = tin(colour)
		one.body.give(carried[id])
