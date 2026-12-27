class_name Worklights
extends Node3D

const WARM := Color(1.0, 0.70, 0.40)
const PALE := Color(1.0, 0.84, 0.62)

var toys: Toys
var baked: Array = []
var glowing: Array[MeshInstance3D] = []
var yellow: Material
var black: Material
var steel: Material
var rust: Material


func start(own: Toys) -> void:
	toys = own
	yellow = toys.paint(Color(0.72, 0.46, 0.07))
	black = toys.paint(Color(0.07, 0.07, 0.07))
	steel = toys.paint(Color(0.30, 0.30, 0.30))
	rust = toys.paint(Color(0.34, 0.18, 0.10))


func shed(at: Vector3, colour: Color, power: float, size: float, always := false, aim := Vector3.ZERO, wide := 60.0) -> void:
	var line: Array = [at.x, at.y, at.z, colour.r * power, colour.g * power, colour.b * power, 0, 0, 0, -2.0, -1.0, size, 1 if always else 0]
	if aim != Vector3.ZERO:
		var way := aim.normalized()
		line[6] = way.x
		line[7] = way.y
		line[8] = way.z
		line[9] = cos(deg_to_rad(wide))
		line[10] = cos(deg_to_rad(wide * 0.45))
	baked.append(line)


func bright(to: Node3D, mesh: MeshInstance3D, always := false) -> void:
	mesh.add_to_group("unbaked")
	if not always:
		glowing.append(mesh)


func lampshade(to: Node3D, tilt: float) -> Node3D:
	var hood := Node3D.new()
	hood.rotation.x = tilt
	to.add_child(hood)
	Toys.box(hood, Vector3(0, 0, -0.05), Vector3(0.34, 0.25, 0.07), black)
	for side: float in [-1.0, 1.0]:
		Toys.box(hood, Vector3(side * 0.185, 0, 0.0), Vector3(0.02, 0.29, 0.13), yellow)
		Toys.box(hood, Vector3(0, side * 0.14, 0.0), Vector3(0.39, 0.02, 0.13), yellow)
	bright(hood, Toys.box(hood, Vector3(0, 0, -0.008), Vector3(0.30, 0.21, 0.01), toys.glow(PALE, 3.2)))
	for x: float in [-0.09, 0.0, 0.09]:
		Toys.box(hood, Vector3(x, 0, 0.045), Vector3(0.008, 0.26, 0.008), black)
	return hood


func facing(at: Vector3, goal: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = atan2(goal.x - at.x, goal.z - at.z)
	add_child(node)
	return node


func stand(at: Vector3, goal: Vector3, power := 20.0, tall := 1.65) -> void:
	var node := facing(at, goal)
	for i in 3:
		var a := i * TAU / 3.0 + 0.5
		var foot := Vector3(sin(a) * 0.42, 0.02, cos(a) * 0.42)
		var top := Vector3(0, 0.72, 0)
		var leg := Toys.tube(node, (foot + top) / 2.0, 0.014, foot.distance_to(top), yellow)
		leg.quaternion = Quaternion(Vector3.UP, (top - foot).normalized())
	Toys.tube(node, Vector3(0, 0.6 + (tall - 0.6) / 2.0, 0), 0.016, tall - 0.6, yellow)
	Toys.tube(node, Vector3(0, 0.74, 0), 0.03, 0.06, black)
	Toys.box(node, Vector3(0, tall, 0), Vector3(0.72, 0.03, 0.03), yellow)
	for x: float in [-0.23, 0.23]:
		var holder := Node3D.new()
		holder.position = Vector3(x, tall + 0.18, 0.02)
		holder.rotation.y = signf(x) * 0.22
		node.add_child(holder)
		var head := holder.position + at
		var tilt := atan2(at.y + tall - goal.y, Vector2(goal.x - at.x, goal.z - at.z).length())
		lampshade(holder, tilt)
		var out := (node.transform.basis * holder.transform.basis * Basis(Vector3.RIGHT, tilt)).z
		shed(node.transform * holder.position + out * 0.13, WARM.lerp(PALE, 0.4), power * 0.5, 0.16, false, out, 78.0)
	var plug := Toys.solid(node, Vector3(0, 0.9, 0), Vector3(0.3, 1.8, 0.3))
	plug.name = "stand"


func flood(at: Vector3, goal: Vector3, power := 14.0) -> void:
	var node := facing(at + Vector3(0, 0.22, 0), goal)
	for x: float in [-0.2, 0.2]:
		Toys.box(node, Vector3(x, -0.10, 0.0), Vector3(0.025, 0.24, 0.03), yellow)
		Toys.box(node, Vector3(x, -0.205, 0.0), Vector3(0.03, 0.025, 0.36), yellow)
	Toys.box(node, Vector3(0, 0.20, -0.02), Vector3(0.43, 0.025, 0.03), yellow)
	var tilt := -atan2(goal.y - node.position.y, Vector2(goal.x - at.x, goal.z - at.z).length())
	lampshade(node, tilt)
	var out := (node.transform.basis * Basis(Vector3.RIGHT, tilt)).z
	shed(node.position + out * 0.13, WARM, power, 0.16, false, out, 80.0)


func bulb(at: Vector3, power := 7.0, drop := 0.35, colour := WARM) -> void:
	Toys.tube(self, at + Vector3(0, 0.08 + drop / 2.0, 0), 0.008, drop, black)
	Toys.tube(self, at + Vector3(0, 0.09, 0), 0.03, 0.08, black)
	bright(self, Toys.ball(self, at, Vector3(0.075, 0.10, 0.075), toys.glow(colour, 3.0)))
	for i in 4:
		var a := i * PI / 4.0
		var wire := TorusMesh.new()
		wire.inner_radius = 0.073
		wire.outer_radius = 0.079
		wire.rings = 14
		wire.ring_segments = 4
		var loop := Toys.shape(self, at, wire, steel)
		loop.rotation = Vector3(PI / 2.0, a, 0)
		loop.add_to_group("unbaked")
	shed(at, colour, power, 0.08)


func lantern(at: Vector3, power := 4.5, always := true) -> void:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = at.x * 3.0
	add_child(node)
	Toys.tube(node, Vector3(0, 0.03, 0), 0.085, 0.06, rust)
	Toys.tube(node, Vector3(0, 0.25, 0), 0.035, 0.05, rust, 0.06)
	Toys.tube(node, Vector3(0, 0.22, 0), 0.075, 0.02, rust)
	for i in 4:
		var a := i * TAU / 4.0
		var post := Toys.tube(node, Vector3(sin(a) * 0.07, 0.13, cos(a) * 0.07), 0.005, 0.18, rust)
		post.add_to_group("unbaked")
	bright(node, Toys.ball(node, Vector3(0, 0.12, 0), Vector3(0.04, 0.09, 0.04), toys.glow(Color(1.0, 0.55, 0.20), 3.4)), always)
	shed(at + Vector3(0, 0.13, 0), Color(1.0, 0.52, 0.20), power, 0.05, always)


func brazier(at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	add_child(node)
	Toys.tube(node, Vector3(0, 0.30, 0), 0.25, 0.60, rust, 0.28)
	for i in 14:
		var a := i * 2.4
		var coal := Toys.ball(node, Vector3(sin(a) * 0.17 * (i % 3) / 2.0, 0.60 + 0.02 * (i % 4), cos(a) * 0.17 * (i % 3) / 2.0), Vector3(0.13, 0.09, 0.11), toys.glow(Color(1.0, 0.20, 0.05), 1.0 + 0.9 * (i % 3)) if i % 4 else black)
		coal.add_to_group("unbaked")
	for i in 7:
		var a := i * TAU / 7.0
		bright(node, Toys.box(node, Vector3(sin(a) * 0.268, 0.34, cos(a) * 0.268), Vector3(0.045, 0.07, 0.045), toys.glow(Color(1.0, 0.24, 0.05), 1.8)), true)
	Toys.solid(node, Vector3(0, 0.35, 0), Vector3(0.5, 0.7, 0.5))
	shed(at + Vector3(0, 0.84, 0), Color(1.0, 0.17, 0.05), 11.0, 0.3, true)
	return node


func power(on: bool) -> void:
	for one in glowing:
		one.visible = on
