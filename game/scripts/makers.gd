class_name Makers
extends Node3D

const BENCH := Vector3(0.0, 0.0, 0.62)

var main: Node3D
var clock := 0.0
var shown := -1
var running := false
var panel: MeshInstance3D
var fan: Node3D
var bead: MeshInstance3D
var films: Array = []


func _ready() -> void:
	node_on_the_floor(main.folk.cast.mustache.form)
	laptop(main.folk.cast.bald.form, ["rust0", "rust1"], "sticker", 0.61, 0.53)
	laptop(main.folk.cast.quiff.form, ["bind0", "bind1"], "lambda", 0.61, 0.37)
	quiff(main.folk.cast.quiff.form)
	whiskers(main.folk.cast.mustache.form)
	var tool := Node3D.new()
	Toys.tube(tool, Vector3(0, 0.0, 0), 0.013, 0.10, Relics.plastic(Color("b5521c")))
	Toys.tube(tool, Vector3(0, 0.11, 0), 0.004, 0.13, Relics.metal(Color("b9bcc0"), 0.2))
	main.folk.cast.mustache.form.give(tool)
	tool.position.z += 0.02


func film(names: Array) -> StandardMaterial3D:
	var frames := names.map(func(called: String) -> Texture2D: return load("res://textures/screens/%s.png" % called))
	var lit: StandardMaterial3D = main.power.picture(frames[0])
	lit.albedo_color = Color(1.4, 1.4, 1.4)
	films.append([lit, frames])
	return lit


static func pane(to: Node3D, at: Vector3, size: Vector2, material: Material) -> MeshInstance3D:
	var glass := QuadMesh.new()
	glass.size = size
	return Toys.shape(to, at, glass, material)


func laptop(form: Body, names: Array, badge: String, high: float, far: float) -> Node3D:
	var node := Node3D.new()
	node.position = Vector3(0, high, far)
	form.add_child(node)
	form.lap = node
	var shell := Relics.plastic(Color("3a3c40"))
	var dark: Material = main.toys.paint(Color("141517"))
	Toys.box(node, Vector3(0, 0, 0), Vector3(0.33, 0.018, 0.225), shell)
	Toys.box(node, Vector3(0, 0.010, 0.030), Vector3(0.285, 0.004, 0.110), dark)
	Toys.box(node, Vector3(0, 0.010, -0.066), Vector3(0.095, 0.003, 0.060), dark)
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.008, 0.112)
	lid.rotation.x = 0.32
	node.add_child(lid)
	Toys.box(lid, Vector3(0, 0.110, 0.006), Vector3(0.33, 0.220, 0.010), shell)
	pane(lid, Vector3(0, 0.112, -0.0005), Vector2(0.310, 0.194), film(names)).rotation.y = PI
	pane(lid, Vector3(0.0, 0.115, 0.0118), Vector2.ONE * 0.105, main.power.picture(load("res://textures/screens/%s.png" % badge), true))
	var shine := Toys.lamp(node, Vector3(0, 0.17, -0.02), Color(0.75, 0.85, 1.0), 0.28, 1.1)
	shine.shadow_enabled = false
	return node


func quiff(form: Body) -> void:
	var hair := Relics.plastic(Color("2a1c16"))
	var rings := [[0.165, 0.000, 0.096, 0.112], [0.212, 0.020, 0.103, 0.104], [0.268, 0.044, 0.114, 0.097], [0.322, 0.066, 0.121, 0.092], [0.362, 0.080, 0.112, 0.083], [0.382, 0.086, 0.074, 0.056], [0.386, 0.086, 0.020, 0.016]]
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var place := func(r: int, k: int) -> Vector3:
		var a := TAU * k / 16.0
		var fat := 1.0 + 0.06 * float(k % 2) * clampf(r / 3.0, 0.0, 1.0)
		return Vector3(sin(a) * rings[r][2] * fat, rings[r][0] + (0.012 + 0.013 * r) * cos(a), rings[r][1] + cos(a) * rings[r][3] * fat)
	for r in rings.size() - 1:
		for k in 16:
			var four := [place.call(r, k), place.call(r, k + 1), place.call(r + 1, k + 1), place.call(r + 1, k)]
			var out: Vector3 = (four[2] - four[0]).cross(four[1] - four[0]).normalized()
			if out.dot(four[0] + four[2] - Vector3(0, 0.5, 0.05)) < 0.0:
				out = -out
				four = [four[0], four[3], four[2], four[1]]
			for n: int in [0, 1, 2, 0, 2, 3]:
				made.set_normal(out)
				made.set_uv(Vector2(four[n].x, four[n].y))
				made.add_vertex(four[n])
	Toys.shape(form.parts.Head, Vector3.ZERO, made.commit(), hair)


func whiskers(form: Body) -> void:
	var hair := Relics.plastic(Color("2a1a11"))
	for side: float in [-1.0, 1.0]:
		var line := [Vector3(0.004, 0.046, 0.124), Vector3(0.026, 0.042, 0.121), Vector3(0.048, 0.034, 0.108), Vector3(0.064, 0.040, 0.096), Vector3(0.070, 0.056, 0.092)]
		for i in line.size() - 1:
			var a: Vector3 = line[i] * Vector3(side, 1, 1)
			var b: Vector3 = line[i + 1] * Vector3(side, 1, 1)
			var thick: float = [0.0125, 0.0115, 0.0085, 0.0050][i]
			var piece := Toys.tube(form.parts.Head, (a + b) / 2.0, thick, a.distance_to(b) + 0.004, hair, [0.0115, 0.0085, 0.0050, 0.0015][i])
			var up := (b - a).normalized()
			var flank := up.cross(Vector3.FORWARD).normalized()
			piece.basis = Basis(flank, up, flank.cross(up))


func node_on_the_floor(form: Body) -> void:
	var node := Node3D.new()
	node.position = form.position
	node.rotation = form.rotation
	add_child(node)
	var wood := Relics.wood(Color("9a7a52"))
	var green := Relics.plastic(Color("1e5a34"))
	var black: Material = main.toys.paint(Color("17181a"))
	var steel := Relics.metal(Color("8b9096"), 0.35)
	var copper := Relics.metal(Color("b5793a"), 0.15)
	var at := BENCH
	Toys.box(node, at + Vector3(0, 0.10, 0), Vector3(0.80, 0.03, 0.46), wood)
	for x: float in [-0.33, 0.33]:
		Toys.box(node, at + Vector3(x, 0.043, 0), Vector3(0.07, 0.085, 0.44), wood)
	Toys.box(node, at + Vector3(-0.08, 0.122, 0.02), Vector3(0.36, 0.008, 0.32), green)
	Toys.box(node, at + Vector3(-0.10, 0.150, 0.05), Vector3(0.10, 0.050, 0.10), steel)
	for k in 5:
		Toys.box(node, at + Vector3(-0.14 + k * 0.02, 0.182, 0.05), Vector3(0.004, 0.030, 0.10), steel)
	for k in 3:
		Toys.box(node, at + Vector3(0.02 + k * 0.022, 0.146, 0.06), Vector3(0.007, 0.040, 0.16), black)
	for k in 6:
		Toys.tube(node, at + Vector3(-0.23 + k * 0.035, 0.137, -0.10), 0.008, 0.024, [copper, black][k % 2])
	Toys.box(node, at + Vector3(0.25, 0.135, 0.08), Vector3(0.11, 0.028, 0.16), steel)
	Toys.box(node, at + Vector3(0.25, 0.135, -0.13), Vector3(0.15, 0.035, 0.09), Relics.plastic(Color("8a7a56")))
	fan = Node3D.new()
	fan.position = at + Vector3(-0.32, 0.20, 0.08)
	node.add_child(fan)
	for k in 5:
		var blade := Toys.box(fan, Vector3(sin(TAU * k / 5.0), cos(TAU * k / 5.0), 0) * 0.036, Vector3(0.026, 0.052, 0.003), Relics.plastic(Color("c23b32")))
		blade.rotation = Vector3(0, 0.5, -TAU * k / 5.0)
	for side: Array in [[Vector3(0, 0.07, 0), Vector3(0.155, 0.012, 0.03)], [Vector3(0, -0.07, 0), Vector3(0.155, 0.012, 0.03)], [Vector3(0.072, 0, 0), Vector3(0.012, 0.14, 0.03)], [Vector3(-0.072, 0, 0), Vector3(0.012, 0.14, 0.03)]]:
		Toys.box(node, fan.position + side[0], side[1], black)
	bead = Toys.ball(node, at + Vector3(0.06, 0.134, -0.11), Vector3.ONE * 0.014, black)
	string(node, [at + Vector3(0.18, 0.14, 0.05), at + Vector3(0.12, 0.20, 0.0), at + Vector3(0.04, 0.15, -0.03)], 0.004, Relics.plastic(Color("b5281c")))
	string(node, [at + Vector3(0.18, 0.14, 0.08), at + Vector3(0.13, 0.21, 0.04), at + Vector3(0.05, 0.16, 0.0)], 0.004, Relics.plastic(Color("c9a21c")))
	string(node, [at + Vector3(-0.30, 0.16, 0.05), at + Vector3(-0.24, 0.17, 0.0), at + Vector3(-0.20, 0.13, -0.04)], 0.004, black)
	var set_one := Node3D.new()
	set_one.position = at + Vector3(0.82, 0, 0.02)
	set_one.rotation.y = -0.30
	node.add_child(set_one)
	var crate := Relics.wood(Color("7a5a3c"))
	Toys.box(set_one, Vector3(0, 0.17, 0), Vector3(0.52, 0.34, 0.42), crate)
	Toys.solid(set_one, Vector3(0, 0.38, 0), Vector3(0.54, 0.76, 0.44))
	var beige := Relics.plastic(Color("b8b09a"))
	for side: Array in [[Vector3(0, 0.75, 0.10), Vector3(0.54, 0.05, 0.14)], [Vector3(0, 0.385, 0.10), Vector3(0.54, 0.07, 0.14)], [Vector3(-0.245, 0.57, 0.10), Vector3(0.05, 0.32, 0.14)], [Vector3(0.245, 0.57, 0.10), Vector3(0.05, 0.32, 0.14)], [Vector3(0, 0.56, -0.06), Vector3(0.50, 0.38, 0.22)], [Vector3(0, 0.55, -0.19), Vector3(0.34, 0.26, 0.10)]]:
		Toys.box(set_one, side[0], side[1], beige)
	panel = pane(set_one, Vector3(0, 0.575, 0.172), Vector2(0.45, 0.281), film(["wait0", "wait1"]))
	panel.set_meta("wait", panel.material_override)
	panel.set_meta("sync", film(["sync0", "sync1"]))
	string(node, [at + Vector3(0.36, 0.13, -0.05), at + Vector3(0.44, 0.02, -0.08), at + Vector3(0.58, 0.02, -0.06), at + Vector3(0.72, 0.30, -0.14)], 0.007, black)
	string(node, [at + Vector3(-0.38, 0.12, -0.10), at + Vector3(-0.50, 0.015, -0.14), at + Vector3(-0.85, 0.015, -0.45), at + Vector3(-1.10, 0.015, -1.00), at + Vector3(-0.95, 0.015, -1.70)], 0.009, black)
	Toys.tube(node, at + Vector3(-0.95, 0.008, -1.70), 0.05, 0.012, black)
	Relics.put(node, "metal_toolbox", at + Vector3(-0.72, 0.0, -0.22), Vector3(0, 0.5, 0), 1.0)
	var stand := at + Vector3(-0.66, 0.0, 0.12)
	string(node, [stand, stand + Vector3(0, 0.62, 0), stand + Vector3(0.10, 0.74, -0.12)], 0.010, steel)
	var shade := Toys.tube(node, stand + Vector3(0.13, 0.72, -0.16), 0.075, 0.09, Relics.metal(Color("b5521c"), 0.3), 0.025)
	shade.rotation = Vector3(0.45, 0, -0.35)
	Toys.ball(node, stand + Vector3(0.145, 0.68, -0.18), Vector3.ONE * 0.05, main.toys.glow(Color(1.0, 0.82, 0.55), 2.5))
	Toys.lamp(node, stand + Vector3(0.17, 0.62, -0.20), Color(1.0, 0.80, 0.55), 1.1, 3.6)


func string(node: Node3D, points: Array, thick: float, material: Material) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var piece := Toys.tube(node, (a + b) / 2.0, thick, a.distance_to(b) + thick, material)
		var up := (b - a).normalized()
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
		piece.basis = Basis(side, up, side.cross(up))


func _process(delta: float) -> void:
	clock += delta
	var on: bool = main.power.value("on_2") == 1
	if on != running:
		running = on
		panel.material_override = panel.get_meta("sync" if on else "wait")
	if on:
		fan.rotation.z += delta * 14.0
	bead.material_override = main.toys.glow(Color(0.4, 1.0, 0.45), 2.5) if on and fmod(clock, 0.5) < 0.3 else main.toys.paint(Color("3a1412"))
	if int(clock / 1.6) % 2 != shown:
		shown = int(clock / 1.6) % 2
		for one: Array in films:
			one[0].albedo_texture = one[1][shown]
