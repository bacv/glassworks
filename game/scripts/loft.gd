class_name Loft
extends Node3D

const AT := Vector3(-12.5, 21.35, -49.6)
const GRAIN := Vector3(0, 0, 2.0)
const MANY := 14
const TIME := 40.0

var main: Node3D
var foot := AT
var seeds: CPUParticles3D
var grain: MultiMeshInstance3D
var left := 0.0


func _ready() -> void:
	for i in 4:
		await get_tree().physics_frame
	foot = main.play.floor_at(AT, 0.8)
	position = foot
	build()
	main.toys.add("grain", 0, 9999, func(_to: int, loud: bool) -> void:
		if loud:
			scatter())
	main.toys.shared(foot + Vector3(0.95, 0.75, 0.95), func() -> String: return "Feed the pigeons" if left <= TIME - 6.0 else "", func() -> void:
		main.toys.put("grain", main.toys.value("grain") % 9999 + 1)
		main.feats.mark("eggs", "loft"), 2.0)
	main.toys.spot(foot + Vector3(-1.0, 0.55, 0.95), "Open the small book", func() -> void:
		main.hud.announce("A worn book about the way of the samurai. On the last page, in pencil: \"The birds always know the way home.\""), 1.8)


func build() -> void:
	var toys: Toys = main.toys
	var wood: Material = toys.paint(Color(0.42, 0.33, 0.24))
	var pale: Material = toys.paint(Color(0.58, 0.52, 0.42))
	var dark: Material = toys.paint(Color(0.05, 0.045, 0.04))
	var tin: Material = toys.paint(Color(0.36, 0.38, 0.38))
	for x: float in [-1.15, -0.4, 0.4, 1.15]:
		for z: float in [-0.45, 0.45]:
			Toys.box(self, Vector3(x, 0.25, z), Vector3(0.09, 0.5, 0.09), wood)
	Toys.box(self, Vector3(0, 0.53, 0), Vector3(2.5, 0.07, 1.1), wood)
	Toys.box(self, Vector3(0, 1.15, -0.50), Vector3(2.4, 1.2, 0.05), pale)
	for x: float in [-1.2, 1.2]:
		Toys.box(self, Vector3(x, 1.15, 0), Vector3(0.05, 1.2, 1.0), pale)
	Toys.box(self, Vector3(0, 1.15, 0.05), Vector3(2.32, 1.14, 0.7), dark)
	for row in 3:
		Toys.box(self, Vector3(0, 0.57 + row * 0.4, 0.46), Vector3(2.4, 0.035, 0.2), wood)
		for column in 7:
			Toys.box(self, Vector3(-1.2 + column * 0.4, 0.77 + row * 0.4, 0.43), Vector3(0.035, 0.4, 0.1), wood)
	var roof := Toys.box(self, Vector3(0, 1.93, 0.02), Vector3(2.75, 0.05, 1.5), tin)
	roof.rotation.x = 0.2
	for i in 9:
		var rib := Toys.box(self, Vector3(-1.28 + i * 0.32, 1.965, 0.02), Vector3(0.05, 0.03, 1.5), tin)
		rib.rotation.x = 0.2
	Toys.solid(self, Vector3(0, 1.0, 0), Vector3(2.5, 2.0, 1.05))
	Toys.tube(self, Vector3(0.95, 0.27, 0.95), 0.2, 0.5, toys.paint(Color(0.50, 0.42, 0.28)), 0.17)
	Toys.tube(self, Vector3(0.95, 0.515, 0.95), 0.16, 0.02, toys.paint(Color(0.80, 0.64, 0.32)))
	Toys.solid(self, Vector3(0.95, 0.26, 0.95), Vector3(0.36, 0.5, 0.36))
	Toys.box(self, Vector3(-1.0, 0.2, 0.95), Vector3(0.42, 0.4, 0.34), wood)
	Toys.solid(self, Vector3(-1.0, 0.2, 0.95), Vector3(0.42, 0.4, 0.34))
	var book := Toys.box(self, Vector3(-0.98, 0.415, 0.96), Vector3(0.13, 0.03, 0.19), toys.paint(Color(0.45, 0.10, 0.08)))
	book.rotation.y = 0.4
	for i in 3:
		var bird := MeshInstance3D.new()
		bird.mesh = main.birds.body
		bird.material_override = main.hunt.paint(Color.WHITE)
		bird.position = Vector3([-0.8, 0.0, 0.8][i], [0.985, 0.585, 1.385][i], 0.42)
		bird.rotation.y = [0.3, -0.4, 0.1][i]
		add_child(bird)
	var coo: AudioStreamPlayer3D = toys.sound(self, "coo", Vector3(0, 1.2, 0.4), 3.5, 26.0, true)
	coo.autoplay = true
	coo.play()
	var kernel := SphereMesh.new()
	kernel.radius = 0.014
	kernel.height = 0.02
	kernel.radial_segments = 5
	kernel.rings = 2
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = kernel
	many.instance_count = 170
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	for i in many.instance_count:
		var p := Vector2.from_angle(dice.randf() * TAU) * sqrt(dice.randf()) * 1.25
		many.set_instance_transform(i, Transform3D(Basis(), GRAIN + Vector3(p.x, 0.012, p.y * 0.75)))
	grain = MultiMeshInstance3D.new()
	grain.multimesh = many
	grain.material_override = toys.paint(Color(0.86, 0.68, 0.32))
	grain.visible = false
	add_child(grain)


func scatter() -> void:
	left = TIME
	grain.visible = true
	grain.multimesh.visible_instance_count = -1
	main.ears.at("seeds", foot + GRAIN, 0.0)
	main.birds.feed(foot + GRAIN, MANY, TIME)


func _process(delta: float) -> void:
	if left <= 0.0 or not grain:
		return
	left -= delta
	grain.multimesh.visible_instance_count = clampi(int(170.0 * left / TIME * 1.2), 0, 170)
	if left <= 0.0:
		grain.visible = false
