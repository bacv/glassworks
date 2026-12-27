class_name Beach
extends Node3D

const SKIN := Color(0.37, 0.215, 0.145)
const COAT := Color(0.23, 0.25, 0.16)
const CLOTH := Color(0.13, 0.12, 0.11)
const DARK := Color(0.07, 0.05, 0.04)
const GLOVE := Color(0.10, 0.08, 0.06)
const HAIR := Color(0.17, 0.10, 0.07)
const FACE := Color(0.50, 0.33, 0.24)
const NAPE := Color(0.06, 0.04, 0.03)
const HEM := -0.07
const OUT := Vector3(716.0, -0.08, -140.0)
const DRIFT := 5.0
const ROUND := 70.0

var main: Node3D
var swimmers: Array[Dictionary] = []
var time := 0.0


static func undress(body: Body, shorts: Color, hair: Color) -> void:
	for called: String in body.parts:
		var node: MeshInstance3D = body.parts[called]
		var swap := {COAT: SKIN, GLOVE: SKIN, FACE: SKIN, HAIR: hair, NAPE: hair, CLOTH: shorts if called == "Pelvis" else SKIN, DARK: shorts if called == "Pelvis" else (SKIN if called.begins_with("Shin") else Color.TRANSPARENT)}
		var arrays := node.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var keep := PackedByteArray()
		keep.resize(points.size())
		for i in points.size():
			var best := COAT
			var least := 0.06
			for from: Color in swap:
				var off := absf(colours[i].r - from.r) + absf(colours[i].g - from.g) + absf(colours[i].b - from.b)
				if off < least:
					least = off
					best = from
			if least < 0.06:
				keep[i] = int(swap[best].a > 0.0 and (called != "Torso" or points[i].y > HEM))
				colours[i] = swap[best]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
		var left := PackedInt32Array()
		for i in range(0, index.size(), 3):
			if keep[index[i]] and keep[index[i + 1]] and keep[index[i + 2]]:
				left.append_array(index.slice(i, i + 3))
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_INDEX] = left
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		node.mesh = mesh
		(node.material_override as ShaderMaterial).set_shader_parameter("cloth", 0.0)


func leg(body: Body, shorts: Color) -> void:
	for part: String in ["ThighL", "ThighR"]:
		Toys.tube(body.parts[part], Vector3(0, -0.10, 0), 0.105, 0.24, main.toys.paint(shorts), 0.092)


func settle(form: Body) -> void:
	var shorts := Color(0.05, 0.20, 0.42)
	undress(form, shorts, Color(0.10, 0.07, 0.05))
	leg(form, shorts)
	towel(form.parts["Torso"])
	for x: float in [-0.036, 0.036]:
		Toys.box(form.parts["Head"], Vector3(x, 0.128, 0.106), Vector3(0.052, 0.034, 0.012), main.toys.paint(Color(0.015, 0.015, 0.02)))
	Toys.box(form.parts["Head"], Vector3(0, 0.138, 0.106), Vector3(0.12, 0.008, 0.01), main.toys.paint(Color(0.015, 0.015, 0.02)))
	cards(form)


func towel(torso: Node3D) -> void:
	var middle := [Vector3(0.115, 0.06, 0.175), Vector3(0.125, 0.22, 0.178), Vector3(0.135, 0.36, 0.155), Vector3(0.145, 0.46, 0.085), Vector3(0.145, 0.495, -0.01), Vector3(0.10, 0.475, -0.10), Vector3(0.0, 0.455, -0.145)]
	var across := [Vector3(0.075, 0, -0.012), Vector3(0.075, 0, -0.015), Vector3(0.075, -0.01, -0.02), Vector3(0.072, -0.035, 0), Vector3(0.07, -0.04, 0), Vector3(0.055, -0.06, -0.035), Vector3(0, -0.10, -0.035)]
	for i in range(5, -1, -1):
		middle.append(middle[i] * Vector3(-1, 1, 1))
		across.append(across[i] * Vector3(-1, 1, 1))
	var curve: Array[Vector3] = []
	var wide: Array[Vector3] = []
	for i in middle.size() - 1:
		var a := maxi(i - 1, 0)
		var d := mini(i + 2, middle.size() - 1)
		for k in 4:
			curve.append(middle[i].cubic_interpolate(middle[i + 1], middle[a], middle[d], k / 4.0))
			wide.append(across[i].cubic_interpolate(across[i + 1], across[a], across[d], k / 4.0))
	curve.append(middle[-1])
	wide.append(across[-1])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in curve.size() - 1:
		var stripe := Color(0.80, 0.24, 0.14) if i % 6 in [1, 2] else Color(0.86, 0.82, 0.72)
		var corners := [curve[i] - wide[i], curve[i] + wide[i], curve[i + 1] + wide[i + 1], curve[i + 1] - wide[i + 1]]
		var normal: Vector3 = (corners[1] - corners[0]).cross(corners[3] - corners[0]).normalized()
		if normal.dot((curve[i] - Vector3(0, 0.25, 0)) * Vector3(1, 1, 1)) < 0.0:
			normal = -normal
		for side: float in [1.0, -1.0]:
			for k: int in ([0, 1, 2, 0, 2, 3] if side > 0.0 else [0, 2, 1, 0, 3, 2]):
				tool.set_color(stripe)
				tool.set_normal(normal)
				tool.add_vertex(corners[k] + normal * 0.012)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = main.hunt.paint(Color.WHITE)
	torso.add_child(node)


func cards(form: Body) -> void:
	var colours := [Color(0.72, 0.07, 0.05), Color(0.85, 0.62, 0.05), Color(0.08, 0.42, 0.14), Color(0.05, 0.22, 0.60)]
	var spot := Node3D.new()
	spot.position = Vector3(-0.68, 0.02, 0.35)
	form.add_child(spot)
	Toys.box(spot, Vector3(0, 0.005, 0), Vector3(0.62, 0.01, 0.50), main.toys.paint(Color(0.75, 0.68, 0.52)))
	Toys.box(spot, Vector3(-0.05, 0.035, 0.0), Vector3(0.09, 0.05, 0.13), main.toys.paint(Color(0.03, 0.03, 0.035)))
	for i in 7:
		var card := Node3D.new()
		card.position = Vector3(0.12 + 0.05 * sin(i * 2.4), 0.012 + i * 0.0022, 0.06 * cos(i * 1.9))
		card.rotation.y = i * 1.3
		spot.add_child(card)
		Toys.box(card, Vector3.ZERO, Vector3(0.09, 0.002, 0.13), main.toys.paint(Color(0.88, 0.87, 0.83)))
		Toys.box(card, Vector3(0, 0.0008, 0), Vector3(0.074, 0.002, 0.114), main.toys.paint(colours[i % 4]))
		Toys.words(card, str([7, 2, 4, 9, 0, 5, 3][i]), Vector3(0, 0.003, 0), 0.0012, Color.WHITE).rotation.x = -PI / 2.0


func swim() -> void:
	for i in 2:
		var body := Body.new(Color.WHITE)
		add_child(body)
		var shorts: Color = [Color(0.55, 0.08, 0.06), Color(0.08, 0.30, 0.12)][i]
		undress(body, shorts, Color(0.03, 0.025, 0.02))
		leg(body, shorts)
		Toys.ball(body.parts["Head"], Vector3(0, 0.175, -0.012), Vector3(0.21, 0.24, 0.24), main.toys.paint([Color(0.95, 0.75, 0.08), Color(0.92, 0.18, 0.08)][i]))
		var spray: Array[CPUParticles3D] = []
		for k in 3:
			var foam := CPUParticles3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2.ONE * 0.11
			foam.mesh = quad
			var look: StandardMaterial3D = main.toys.spark().duplicate()
			look.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			foam.material_override = look
			foam.amount = 60
			foam.lifetime = 0.75
			foam.direction = Vector3.UP
			foam.spread = 42.0
			foam.initial_velocity_min = 0.8
			foam.initial_velocity_max = 2.4 if i else 1.8
			foam.gravity = Vector3(0, -6.0, 0)
			foam.scale_amount_min = 0.5
			foam.scale_amount_max = 1.5
			foam.color = Color(0.92, 0.96, 1.0, 0.8)
			foam.position = [Vector3(-0.32, 0.1, -1.75), Vector3(0.32, 0.1, -1.75), Vector3(0, 0.1, 0.1)][k]
			spray.append(foam)
			add_child(foam)
		swimmers.append({"body": body, "spray": spray})


func _process(delta: float) -> void:
	var there: bool = main.dunes.map != null and main.dunes.map.visible
	visible = there
	if not there:
		return
	if swimmers.is_empty():
		swim()
	time = fmod(Time.get_unix_time_from_system(), 100000.0)
	for i in 2:
		var body: Body = swimmers[i].body
		var beat := time * (2.7 if i == 0 else 3.4)
		var ahead := DRIFT * sin(time * TAU / ROUND + i * 0.9) + 0.25 * sin(beat)
		var place := OUT + Vector3(i * 4.2 - 2.1, 0.05 * sin(time * 0.8 + i), -ahead - i * 1.6)
		var lift := 0.0 if i == 0 else 0.22 * sin(beat + 0.6)
		body.basis = Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)) * Basis(Vector3.RIGHT, -0.05 - lift)
		body.position = place + Vector3(0, lift * 0.5, 0)
		var pose: Dictionary = body.parts
		pose.Head.rotation = Vector3(-0.55, 0.55 * sin(beat) if i == 0 else 0.0, 0)
		pose.Torso.rotation = Vector3(0, 0.38 * sin(beat) if i == 0 else 0.0, 0)
		pose.UpperArmL.rotation = Vector3(fposmod(beat, TAU) - PI, 0, 0.25)
		pose.UpperArmR.rotation = Vector3(fposmod(beat + (PI if i == 0 else 0.0), TAU) - PI, 0, -0.25)
		for part: String in ["ForeArmL", "ForeArmR"]:
			pose[part].rotation = Vector3(-0.35, 0, 0)
		var kick := 0.28 * sin(time * (13.0 if i == 0 else 3.4))
		pose.ThighL.rotation.x = kick
		pose.ThighR.rotation.x = -kick if i == 0 else kick
		pose.ShinL.rotation.x = 0.25 + maxf(0.0, -kick)
		pose.ShinR.rotation.x = 0.25 + maxf(0.0, kick if i == 0 else -kick)
		for k in 3:
			var foam: CPUParticles3D = swimmers[i].spray[k]
			foam.position = place * Vector3(1, 0, 1) + [Vector3(-0.35, 0.05, -1.9), Vector3(0.35, 0.05, -1.9), Vector3(0, 0.05, 0.0)][k]
