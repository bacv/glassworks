class_name Birds
extends Node3D

const FLOCKS := [Vector3(9, 0, 19.0), Vector3(-24, 0, 19.0), Vector3(-26.4, 21.35, -46.4), Vector3(-33.0, 0, -76.5), Vector3(26, 0, 18.8), Vector3(-13.6, 21.35, -47.4), Vector3(-11.2, 21.35, -47.2)]
const MANY := 6
const SHY := 3.6
const LOUD := 16.0
const AWAY := 26.0
const SEEN := 55.0

var main: Node3D
var all: Array[Dictionary] = []
var dice := RandomNumberGenerator.new()
var body: ArrayMesh
var wing: ArrayMesh


func _ready() -> void:
	dice.seed = 11
	body = shape([[Vector3(0, 0.10, 0), Vector3(0.055, 0.055, 0.105), Color(0.30, 0.31, 0.35)], [Vector3(0, 0.185, 0.085), Vector3(0.032, 0.036, 0.036), Color(0.16, 0.24, 0.23)],
		[Vector3(0, 0.145, 0.065), Vector3(0.036, 0.05, 0.036), Color(0.20, 0.27, 0.27)], [Vector3(0, 0.178, 0.125), Vector3(0.009, 0.008, 0.022), Color(0.42, 0.36, 0.28)],
		[Vector3(0, 0.095, -0.13), Vector3(0.03, 0.012, 0.07), Color(0.12, 0.12, 0.14)], [Vector3(0.02, 0.03, 0.0), Vector3(0.005, 0.03, 0.005), Color(0.6, 0.25, 0.2)], [Vector3(-0.02, 0.03, 0.0), Vector3(0.005, 0.03, 0.005), Color(0.6, 0.25, 0.2)]])
	wing = shape([[Vector3(0.095, 0.0, -0.01), Vector3(0.10, 0.008, 0.05), Color(0.40, 0.41, 0.45)]])
	settle.call_deferred()


func shape(parts: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 8
	ball.rings = 4
	var arrays := ball.get_mesh_arrays()
	for part: Array in parts:
		tool.set_color(part[2])
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			tool.set_normal((arrays[Mesh.ARRAY_NORMAL][i] / part[1]).normalized())
			tool.add_vertex(arrays[Mesh.ARRAY_VERTEX][i] * part[1] + part[0])
	return tool.commit()


func settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var paint: ShaderMaterial = main.hunt.paint(Color.WHITE)
	for flock in FLOCKS.size():
		for i in MANY:
			var home: Vector3 = FLOCKS[flock] + Vector3(dice.randf_range(-1.3, 1.3), 0, dice.randf_range(-1.3, 1.3))
			var hit: Dictionary = main.player.cast(home + Vector3(0, 2, 0), home - Vector3(0, 2, 0))
			if hit.is_empty():
				continue
			var node := MeshInstance3D.new()
			node.mesh = body
			node.material_override = paint
			node.position = hit.position
			node.rotation.y = dice.randf() * TAU
			add_child(node)
			var wings: Array[MeshInstance3D] = []
			for left in [1.0, -1.0]:
				var one := MeshInstance3D.new()
				one.mesh = wing
				one.material_override = paint
				one.position = Vector3(0.03 * left, 0.13, 0)
				one.scale.x = left * 0.32
				one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.add_child(one)
				wings.append(one)
			all.append({"node": node, "wings": wings, "home": hit.position, "flock": flock, "state": "ground", "time": dice.randf() * 9.0, "from": Vector3.ZERO, "to": Vector3.ZERO, "wait": 0.0, "real": hit.position, "fed": 0.0})


func scare(at: Vector3, far: float, mine: bool) -> void:
	var flown := {}
	for one in all:
		if one.state == "ground" and one.node.position.distance_to(at) < far:
			flown[one.flock] = true
	var count := 0
	for one in all:
		if one.state == "ground" and flown.has(one.flock):
			count += 1
			var out: Vector3 = (one.home - at) * Vector3(1, 0, 1)
			out = out.normalized().rotated(Vector3.UP, dice.randf_range(-0.7, 0.7)) if out.length() > 0.1 else Vector3.RIGHT
			one.fed = 0.0
			one.home = one.real
			one.state = "waits"
			one.wait = dice.randf_range(0.0, 0.35)
			one.from = one.node.position
			one.to = one.node.position + out * dice.randf_range(26.0, 40.0) + Vector3(0, dice.randf_range(14.0, 22.0), 0)
	if count:
		main.ears.at("flap%d" % randi_range(0, 1), FLOCKS[flown.keys()[0]] + Vector3(0, 1, 0), 0.0)
		if mine:
			main.feats.count("birds", count)


func feed(at: Vector3, many: int, seconds: float) -> void:
	var near := all.duplicate()
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.real.distance_squared_to(at) < b.real.distance_squared_to(at))
	for one: Dictionary in near.slice(0, many):
		var out := Vector2.from_angle(dice.randf() * TAU) * sqrt(dice.randf()) * 1.15
		one.home = at + Vector3(out.x, 0, out.y * 0.75)
		one.fed = seconds + dice.randf_range(-4.0, 6.0)
		if one.state == "ground" and one.node.position.distance_to(one.home) < 1.0:
			continue
		one.from = one.node.position if one.state != "gone" else at + Vector3(dice.randf_range(-22.0, 22.0), dice.randf_range(8.0, 14.0), dice.randf_range(10.0, 24.0))
		one.to = one.home
		one.state = "back"
		one.time = -dice.randf_range(0.0, 2.2)
	main.ears.at("flap%d" % randi_range(0, 1), at + Vector3(0, 1, 0), -4.0)


func sated(one: Dictionary, delta: float) -> void:
	if one.fed <= 0.0:
		return
	one.fed -= delta
	if one.fed > 0.0:
		return
	one.home = one.real
	if one.state == "ground":
		one.state = "back"
		one.time = 0.0
		one.from = one.node.position
		one.to = one.real


func _process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if not eye:
		return
	var people: Array = main.folk.bodies()
	if main.jogger.form:
		people.append(main.jogger.form)
	for one in all:
		var node: Node3D = one.node
		node.visible = one.state != "gone" and eye.global_position.distance_to(node.position) < SEEN
		one.time += delta
		sated(one, delta)
		match one.state:
			"ground":
				if not node.visible:
					continue
				var beat := fmod(one.time, 4.2)
				node.rotation.x = 0.75 * absf(sin(beat * 7.0)) if beat < (2.3 if one.fed > 0.0 else 1.1) else 0.0
				if beat > 2.4 and beat < 2.9:
					var step := node.position + node.basis.z * delta * 0.22
					if step.distance_to(one.home) < 1.0:
						node.position = step
				elif beat > 3.6:
					node.rotation.y += delta * sin(one.time * 0.7 + one.home.x) * 2.2
				for person: Node3D in people:
					if person.global_position.distance_to(node.position) < (0.45 if one.fed > 0.0 else SHY):
						scare(person.global_position, SHY, person == main.player)
						break
			"waits":
				one.wait -= delta
				if one.wait < 0.0:
					one.state = "away"
					one.time = 0.0
			"away", "back":
				var share := clampf(one.time / 4.5, 0.0, 1.0)
				var a: Vector3 = one.from
				var b: Vector3 = one.to
				var next := a.lerp(b, share)
				next.y = lerpf(a.y, b.y, sin(share * PI / 2.0) if one.state == "away" else 1.0 - cos(share * PI / 2.0))
				node.rotation = Vector3(0.0, atan2(b.x - a.x, b.z - a.z), 0.0)
				node.position = next
				var beat: float = sin(one.time * 34.0 + one.home.z)
				for k in 2:
					one.wings[k].scale.x = 1.0 if k == 0 else -1.0
					one.wings[k].rotation.z = beat * 0.95 * (1.0 if k == 0 else -1.0)
				if share >= 1.0:
					one.time = 0.0
					if one.state == "away":
						one.state = "gone"
						one.wait = AWAY + dice.randf_range(0.0, 5.0)
					else:
						one.state = "ground"
						node.position = one.home
						for k in 2:
							one.wings[k].scale.x = 0.32 if k == 0 else -0.32
							one.wings[k].rotation.z = 0.0
			"gone":
				one.wait -= delta
				if one.wait < 0.0 and not people.any(func(person: Node3D) -> bool: return person.global_position.distance_to(one.home) < SHY * 2.0):
					one.state = "back"
					one.time = 0.0
					one.from = one.to
					one.to = one.home
