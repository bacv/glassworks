class_name Guests
extends Node3D

const PERCHES := [
	[Vector3(26.5, 1.97, -9.5), PI / 2.0],
	[Vector3(64.4, 2.2, -21.2), -PI / 2.0],
	[Vector3(71.55, 1.9, -20.78), PI],
	[Vector3(27.5, 1.2, -70.25), -PI / 2.0],
	[Vector3(30.8, 1.6, -56.0), PI / 2.0],
	[Vector3(43.0, 0.9, -39.3), 0.0],
	[Vector3(46.25, 1.0, -19.5), PI / 2.0],
	[Vector3(12.0, 0.9, -65.5), PI],
]
const OUT_AGAIN := 300.0
const PRINT := 100.0
const REST := 8.0
const LAYERS := 26
const FUR := Color("0d0c10")

var main: Node3D
var clock := 0.0
var home := false
var cat: Node3D
var tail: Array[Node3D] = []
var skull: Node3D
var bed := Vector3.ZERO
var orb: MeshInstance3D
var orb_light: OmniLight3D
var live: MeshInstance3D
var perch := 0
var rounds := 0
var gone_in := 0.0
var rows: Array[Node3D] = []
var channels: Array[Curve3D] = []
var beads := []
var lights := []
var layers: Array[Node3D] = []
var nozzle: Node3D
var gantry: Node3D
var plate: Node3D
var thread: MeshInstance3D
var printing := 40.0


func _ready() -> void:
	specs(stage("specs"), form("specs"))
	types(stage("types"), form("types"))
	zones(stage("zones"))
	cucumber(stage("cucumber"), form("cucumber"))
	review(stage("review"), form("review"))
	sorcerer(stage("sorcerer"), form("sorcerer"))
	redhat(stage("redhat"), form("redhat"))
	reader(stage("reader"), form("reader"))
	chair(stage("chair"), form("chair"))
	bagira()


func form(id: String) -> Body:
	return main.folk.cast[id].form


func stage(id: String) -> Node3D:
	var node := Node3D.new()
	node.name = id
	add_child(node)
	node.position = form(id).position
	node.rotation = form(id).rotation
	return node


func table(to: Node3D, at: Vector3, size: Vector3, colour := Color("7a5a3c")) -> void:
	var wood := Relics.wood(colour)
	Toys.box(to, at + Vector3(0, size.y - 0.02, 0), Vector3(size.x, 0.04, size.z), wood)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			Toys.box(to, at + Vector3(x * (size.x / 2.0 - 0.04), (size.y - 0.04) / 2.0, z * (size.z / 2.0 - 0.04)), Vector3(0.05, size.y - 0.04, 0.05), wood)
	Toys.solid(to, at + Vector3(0, size.y / 2.0, 0), size)


func pile(to: Node3D, at: Vector3, sheets: int, seed_of: int) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = seed_of
	var tones := [Color("cfc6ae"), Color("bdb49c"), Color("d8d2c0")]
	for k in sheets:
		var one := Toys.box(to, at + Vector3(luck.randf_range(-0.018, 0.018), 0.015 + k * 0.030, luck.randf_range(-0.018, 0.018)), Vector3(0.21, 0.028, 0.297), main.toys.paint(tones[k % 3]))
		one.rotation.y = luck.randf_range(-0.14, 0.14)


func sheet(to: Node3D, at: Vector3, size: Vector2, text: String, ink := Color("2a2622"), pixel := 0.0011) -> Node3D:
	var node := Node3D.new()
	node.position = at
	to.add_child(node)
	Toys.box(node, Vector3.ZERO, Vector3(size.x, size.y, 0.006), main.toys.paint(Color("d2cab2")))
	Toys.words(node, text, Vector3(0, 0, 0.0045), pixel, ink, size.x * 0.88)
	return node


func board(text: String, size: Vector2, ink: Color) -> Node3D:
	var node := Node3D.new()
	Toys.box(node, Vector3.ZERO, Vector3(size.x + 0.03, size.y + 0.04, 0.010), Relics.wood(Color("7a5a3c")))
	Toys.box(node, Vector3(0, 0, 0.007), Vector3(size.x, size.y, 0.003), main.toys.paint(Color("d8d2c0")))
	Toys.box(node, Vector3(0, size.y / 2.0, 0.012), Vector3(0.07, 0.025, 0.012), Relics.metal(Color("8b9096"), 0.2))
	Toys.words(node, text, Vector3(0, -0.01, 0.010), 0.0007, ink, size.x * 0.9)
	return node


func glasses(who: Body, ink := Color("141416"), wide := 1.0) -> void:
	var black: Material = main.toys.paint(ink)
	var head: Node3D = who.parts.Head
	for side: float in [-1.0, 1.0]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.022
		ring.outer_radius = 0.028
		var round := Toys.shape(head, Vector3(side * 0.033 * wide, 0.094, 0.128), ring, black)
		round.rotation.x = PI / 2.0
		round.scale.x = wide
		Toys.box(head, Vector3(side * 0.071, 0.098, 0.065), Vector3(0.004, 0.006, 0.125), black)
	Toys.box(head, Vector3(0, 0.098, 0.130), Vector3(0.014, 0.004, 0.004), black)


func grip_at(to: Node3D, at: Vector3, fingers: Vector3) -> Node3D:
	var node := Node3D.new()
	to.add_child(node)
	node.position = at
	node.basis = Basis.looking_at(-fingers.normalized(), Vector3.UP if absf(fingers.normalized().y) < 0.95 else Vector3.RIGHT)
	return node


func specs(to: Node3D, who: Body) -> void:
	glasses(who)
	pile(to, Vector3(-0.66, 0, -0.16), 40, 3)
	pile(to, Vector3(-0.66, 0, 0.26), 7, 5)
	Toys.solid(to, Vector3(-0.66, 0.6, -0.16), Vector3(0.26, 1.2, 0.34))
	sheet(to, Vector3(-0.66, 0.62, 0.015), Vector2(0.17, 0.10), "SPEC", Color("7a1f16"), 0.0016).rotation.z = 0.06
	sheet(to, Vector3(-0.66, 0.12, 0.425), Vector2(0.17, 0.10), "CODE", Color("1f3a5c"), 0.0016).rotation.z = -0.05
	var open := Node3D.new()
	open.position = Vector3(0, 1.17, 0.36)
	open.rotation.x = -0.75
	who.add_child(open)
	book(open, Color("7a1f16"))
	for k in 5:
		for side: float in [-1.0, 1.0]:
			Toys.box(open, Vector3(side * 0.074, 0.030, -0.066 + k * 0.032), Vector3(0.10 - 0.02 * (k % 2), 0.001, 0.006), main.toys.paint(Color("5a5448"))).rotation.z = side * 0.20
	who.tools = [grip_at(open, Vector3(0.135, -0.055, 0.115), Vector3(-0.35, 0.10, -1.0)), grip_at(open, Vector3(-0.135, -0.055, 0.115), Vector3(0.35, 0.10, -1.0))]
	who.glued = true
	var wall := Node3D.new()
	wall.position = Vector3(1.02, 1.48, -0.55)
	to.add_child(wall)
	var frame := Relics.wood(Color("7a5a3c"))
	Toys.box(wall, Vector3.ZERO, Vector3(1.50, 1.02, 0.03), frame)
	Toys.box(wall, Vector3(0, 0, 0.012), Vector3(1.42, 0.94, 0.02), main.toys.paint(Color("1d2a24")))
	Toys.box(wall, Vector3(0, -0.52, 0.05), Vector3(1.50, 0.02, 0.08), frame)
	for k in 3:
		Toys.tube(wall, Vector3(-0.3 + k * 0.13, -0.50, 0.06), 0.006, 0.07, main.toys.paint(Color("d8d2c0"))).rotation = Vector3(0, 0.4 * k, PI / 2.0)
	var chalk := Color(0.86, 0.85, 0.78)
	Hand.put(wall, "FINALITY, SHORTER", Vector3(-0.02, 0.37, 0.026), 1.2, 0.085, Hand.CHALK, chalk, 71)
	Hand.put(wall, "slot = time, never late", Vector3(-0.10, 0.20, 0.026), 1.1, 0.062, Hand.CHALK, chalk, 72)
	Hand.put(wall, "1 epoch = 60 h", Vector3(-0.30, 0.06, 0.026), 0.7, 0.062, Hand.CHALK, Color(0.95, 0.80, 0.45), 73)
	Hand.put(wall, "uncles count!", Vector3(0.36, -0.02, 0.026), 0.6, 0.058, Hand.CHALK, Color(0.62, 0.82, 0.92), 74)
	Hand.put(wall, "MUST. SHOULD. MAY.", Vector3(-0.12, -0.16, 0.026), 0.9, 0.066, Hand.CHALK, chalk, 75)
	Hand.put(wall, "who disagrees?  me, last year", Vector3(0.0, -0.34, 0.026), 1.25, 0.058, Hand.CHALK, chalk, 76)
	Toys.lamp(to, Vector3(0.9, 1.95, 0.35), Color(1.0, 0.88, 0.70), 0.45, 2.8)


func types(to: Node3D, who: Body) -> void:
	glasses(who, Color("2a2a30"), 1.12)
	main.makers.laptop(who, ["types0", "types1"], "sticker", 0.61, 0.50)
	var at := Vector3(0.66, 0.455, -0.02)
	var steel := Relics.metal(Color("5c6168"), 0.25)
	var dark: Material = main.toys.paint(Color("0d0e10"))
	var panel := Node3D.new()
	panel.position = at + Vector3(0, 0.15, 0)
	panel.rotation.y = -0.25
	to.add_child(panel)
	Toys.box(panel, Vector3.ZERO, Vector3(0.46, 0.27, 0.09), steel)
	Toys.box(panel, Vector3(0, 0, 0.046), Vector3(0.42, 0.23, 0.004), dark)
	for x: float in [-0.215, 0.215]:
		for y: float in [-0.115, 0.115]:
			Toys.tube(panel, Vector3(x, y, 0.047), 0.006, 0.006, Relics.metal(Color("b9bcc0"), 0.1)).rotation.x = PI / 2.0
	Toys.words(panel, "TYPE CHECK", Vector3(0, 0.099, 0.050), 0.00065, Color("9fb4c4"))
	var tones := [Color("c9a21c"), Color("2f6fd0"), Color("2f9e4f"), Color("b5281c")]
	var named := ["u64", "Hash", "Slot", "f32"]
	for k in 4:
		var x := -0.150 + k * 0.100
		var fits := k < 3
		var skin := Relics.plastic(tones[k])
		key(panel, Vector3(x, 0.020, 0.049), k % 3, 0.052, 0.004, Relics.metal(Color("8b9096"), 0.2))
		key(panel, Vector3(x, 0.020, 0.052), k % 3, 0.038, 0.004, dark)
		Toys.words(panel, named[k], Vector3(x, 0.066, 0.050), 0.00078, Color("d8d2c0"))
		lights.append([Toys.ball(panel, Vector3(x + 0.040, 0.036, 0.050), Vector3.ONE * 0.012, main.toys.glow(Color(0.3, 1.0, 0.45) if fits else Color(1.0, 0.22, 0.15), 2.2)), fits])
		var plug := Vector3(x, 0.020, 0.075) if fits else Vector3(x + 0.012, -0.004, 0.150)
		key(panel, plug, k % 3 if fits else 1, 0.034, 0.050, skin)
		wire(panel, plug + Vector3(0, 0, 0.025), Vector3(-0.10 + k * 0.07, -0.150, 0.10 + 0.02 * k), 0.07, skin, 0.0045)
	Toys.lamp(panel, Vector3(0, 0.05, 0.22), Color(0.75, 1.0, 0.85), 0.18, 0.9).shadow_enabled = false
	Toys.tube(to, Vector3(-0.42, 0.510, 0.0), 0.042, 0.11, Relics.plastic(Color("d8d2c0")))


func key(to: Node3D, at: Vector3, form_of: int, wide: float, deep: float, skin: Material) -> void:
	if form_of == 1:
		Toys.tube(to, at, wide / 2.0, deep, skin).rotation.x = PI / 2.0
	elif form_of == 2:
		var three := PrismMesh.new()
		three.size = Vector3(wide * 1.1, wide, deep)
		Toys.shape(to, at, three, skin)
	else:
		Toys.box(to, at, Vector3(wide, wide, deep), skin)


func wire(to: Node3D, a: Vector3, b: Vector3, lift: float, skin: Material, thick := 0.006) -> Curve3D:
	var way := Curve3D.new()
	way.bake_interval = 0.02
	way.add_point(a, Vector3.ZERO, Vector3(0, lift, 0) + (b - a) * 0.15)
	way.add_point(b, Vector3(0, lift, 0) - (b - a) * 0.15, Vector3.ZERO)
	var last := a
	for k in range(1, 13):
		var next := way.sample_baked(way.get_baked_length() * k / 12.0)
		var part := Toys.tube(to, (last + next) / 2.0, thick, last.distance_to(next) * 1.06, skin)
		var up := (next - last).normalized()
		var side := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		part.basis = Basis(side, up, side.cross(up)) * Basis.from_scale(part.scale)
		last = next
	return way


func chip(to: Node3D, at: Vector3, size: Vector2, called := "") -> void:
	var black := Relics.plastic(Color("15171a"))
	var pin := Relics.metal(Color("c8b27a"), 0.05)
	Toys.box(to, at + Vector3(0, 0.010, 0), Vector3(size.x, 0.014, size.y), black)
	var count := int(size.x / 0.022)
	for k in count:
		for side: float in [-1.0, 1.0]:
			Toys.box(to, at + Vector3((k - (count - 1) / 2.0) * 0.022, 0.005, side * (size.y / 2.0 + 0.006)), Vector3(0.007, 0.004, 0.014), pin)
	if called:
		Toys.words(to, called, at + Vector3(0, 0.0185, 0), 0.0006, Color("b9c4c8"), size.x).rotation = Vector3(-PI / 2.0, 0, 0)


func zones(to: Node3D) -> void:
	var base := Vector3(0, 0, 0.78)
	Toys.box(to, base + Vector3(0, 0.05, 0), Vector3(1.24, 0.10, 0.66), Relics.wood(Color("7a5a3c")))
	Toys.solid(to, base + Vector3(0, 0.12, 0), Vector3(1.24, 0.24, 0.66))
	var green := Relics.plastic(Color("14402c"))
	var copper := Relics.metal(Color("b5793a"), 0.1)
	var top := base + Vector3(0, 0.112, 0)
	Toys.box(to, base + Vector3(0, 0.106, 0), Vector3(1.10, 0.012, 0.56), green)
	for k in 9:
		Toys.box(to, top + Vector3(0, 0.0008, -0.20 + k * 0.05), Vector3(0.98 - 0.05 * (k % 3), 0.0012, 0.006), copper)
	for k in 12:
		Toys.box(to, top + Vector3(-0.44 + k * 0.08, 0.0010, 0.02 * (k % 3)), Vector3(0.005, 0.0012, 0.34), copper)
	chip(to, top, Vector2(0.24, 0.15))
	sheet(to, base + Vector3(0, 0.05, 0.332), Vector2(0.62, 0.080), "THE MAIN CHAIN", Color("14241c"), 0.0012)
	for k in 4:
		chip(to, top + Vector3(-0.42 + k * 0.28, 0, 0.17), Vector2(0.10, 0.05))
		Toys.tube(to, top + Vector3(-0.34 + k * 0.24, 0.016, -0.20), 0.011, 0.030, Relics.metal(Color("3a5a8a"), 0.2))
	var tones := [Color("e0a51f"), Color("2f8fd0"), Color("d8482c"), Color("46b06a")]
	var named := ["GUEST BOOK", "CHESS", "LEZ", "YOURS?"]
	var spots := [Vector3(-0.92, 0.0, 0.06), Vector3(-0.42, 0.0, 0.58), Vector3(0.42, 0.0, 0.58), Vector3(0.92, 0.0, 0.06)]
	for k in 4:
		var stand := Node3D.new()
		stand.position = base + spots[k]
		to.add_child(stand)
		stand.rotation.y = spots[k].x * 0.55
		stand.scale = Vector3.ONE * 1.35
		Toys.box(stand, Vector3(0, 0.02, 0), Vector3(0.26, 0.04, 0.12), Relics.metal(Color("4a4d52"), 0.5))
		var card := Node3D.new()
		card.position = Vector3(0, 0.155, 0)
		card.rotation.x = PI / 2.0 - 0.22
		stand.add_child(card)
		Toys.box(card, Vector3.ZERO, Vector3(0.25, 0.008, 0.22), Relics.plastic(tones[k].darkened(0.62)))
		for n in 5:
			Toys.box(card, Vector3(0, 0.0046, -0.085 + n * 0.042), Vector3(0.21, 0.001, 0.004), copper)
		var one := Vector3(0, 0.004, 0.02)
		Toys.box(card, one + Vector3(0, 0.008, 0), Vector3(0.10, 0.012, 0.08), Relics.plastic(Color("15171a")))
		Toys.words(card, named[k], Vector3(0, 0.0055, -0.068), 0.00085, Color("f0e8d0"), 0.24).rotation = Vector3(-PI / 2.0, 0, 0)
		var lit := Toys.ball(card, Vector3(0.095, 0.010, 0.085), Vector3.ONE * 0.014, main.toys.glow(tones[k].lightened(0.2), 2.0))
		lights.append([lit, true])
		var from := stand.transform * Vector3(0, 0.05, -0.05)
		var goal := top + Vector3(-0.42 + k * 0.28, 0.022, 0.17 if k in [1, 2] else 0.10)
		channels.append(wire(to, from, goal, 0.24, Relics.plastic(tones[k].darkened(0.15)), 0.009))
		for n in 2:
			var bead := Toys.ball(to, from, Vector3.ONE * 0.034, main.toys.glow(tones[k].lightened(0.35), 3.0))
			beads.append([bead, k, n * 0.5 + k * 0.13])
	Toys.lamp(to, base + Vector3(0.1, 1.0, 0.2), Color(1.0, 0.87, 0.66), 0.55, 2.6)


func pulse() -> void:
	for one: Array in beads:
		var way: Curve3D = channels[one[1]]
		var t := fposmod(clock * 0.33 + float(one[2]), 1.0)
		one[0].position = way.sample_baked(t * way.get_baked_length()) + Vector3(0, 0.004, 0)
	for k in lights.size():
		lights[k][0].visible = lights[k][1] or fposmod(clock, 0.8) < 0.45


func cucumber(to: Node3D, who: Body) -> void:
	seat(to, Color("8a7a5c"))
	var top := 0.80
	main.makers.laptop(who, ["sql0", "sql1"], "lambda", top + 0.012, 0.47)
	var node := Node3D.new()
	node.position = Vector3(0.38, top, 0.80)
	to.add_child(node)
	var steel := Relics.metal(Color("6a6f76"), 0.2)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.45, 0.80, 0.86, 0.10)
	glass.roughness = 0.05
	glass.metallic_specular = 0.9
	Toys.tube(node, Vector3(0, 0.012, 0), 0.108, 0.024, steel)
	for tier in 3:
		var y := 0.075 + tier * 0.108
		Toys.tube(node, Vector3(0, y, 0), 0.098, 0.092, glass)
		Toys.tube(node, Vector3(0, y + 0.050, 0), 0.102, 0.010, steel)
		for k in 7:
			var a := TAU * k / 7.0 + tier * 0.4
			var row := Toys.box(node, Vector3(sin(a) * 0.066, y, cos(a) * 0.066), Vector3(0.040, 0.064, 0.006), main.toys.glow([Color(0.03, 0.42, 0.60), Color(0.80, 0.30, 0.03), Color(0.06, 0.50, 0.14)][(k + tier) % 3], 1.0))
			row.rotation.y = a
			rows.append(row)
	sheet(node, Vector3(-0.04, 0.032, 0.150), Vector2(0.24, 0.050), "LOGOS SQL", Color("101c22"), 0.00080).rotation = Vector3(-0.35, -0.3, 0)
	wire(to, Vector3(0.20, top + 0.03, 0.52), Vector3(0.38, top + 0.02, 0.69), 0.05, Relics.plastic(Color("c9601c")), 0.004)
	Toys.lamp(node, Vector3(0, 0.2, 0.22), Color(0.55, 0.9, 1.0), 0.30, 1.2).shadow_enabled = false
	Toys.lamp(to, Vector3(0.1, 1.85, 0.85), Color(1.0, 0.88, 0.68), 0.5, 2.6)
	menu(to, Vector3(1.12, 0.16, 0.35), -0.15)


func query() -> void:
	var step := int(clock * 5.0)
	for k in rows.size():
		rows[k].visible = (k * 7 + step) % 11 > 2


func menu(to: Node3D, at: Vector3, turn: float) -> void:
	var node := Node3D.new()
	node.position = at
	node.rotation = Vector3(-0.16, turn, 0)
	to.add_child(node)
	var wood := Relics.wood(Color("7a5a3c"))
	Toys.box(node, Vector3(0, 0.56, 0), Vector3(0.62, 0.92, 0.025), wood)
	Toys.box(node, Vector3(0, 0.58, 0.014), Vector3(0.55, 0.80, 0.006), main.toys.paint(Color("1b2420")))
	for x: float in [-0.27, 0.27]:
		Toys.box(node, Vector3(x, -0.02, 0), Vector3(0.05, 0.30, 0.03), wood)
	Toys.words(node, "TODAY", Vector3(0, 0.88, 0.019), 0.0016, Color("d8b04a"))
	Toys.words(node, "CREATE TABLE visitors\nINSERT your name\nSELECT everybody", Vector3(0, 0.62, 0.019), 0.00095, Color("e4e6dc"), 0.52)
	Toys.words(node, "Tested with Cucumber:\n6 nodes, 1 asleep, still agree", Vector3(0, 0.33, 0.019), 0.00075, Color("9fb09a"), 0.52)
	Toys.solid(node, Vector3(0, 0.5, 0), Vector3(0.62, 1.0, 0.10))


func fringe(who: Body, tint: Color) -> void:
	var hair := Relics.plastic(tint)
	for row in 3:
		for k in 19:
			var a := lerpf(-2.05, 2.05, k / 18.0)
			var tuft := Toys.ball(who.parts.Head, Vector3(sin(a) * 0.090, 0.052 + row * 0.030, 0.000 - cos(a) * 0.120), Vector3(0.040, 0.050, 0.034), hair)
			tuft.rotation = Vector3(0.25 * sin(k * 2.3 + row), -a, 0.3 * sin(k * 1.7 + row * 2.0))


func review(to: Node3D, who: Body) -> void:
	seat(to, Color("4a3626"))
	fringe(who, Color("7a6a58"))
	table(to, Vector3(-0.18, 0, 0.66), Vector3(1.62, 0.74, 0.56), Color("8a6a48"))
	var first: Node3D = main.makers.laptop(who, ["diff0", "diff1"], "lambda", 0.752, 0.56)
	var second: Node3D = main.makers.laptop(who, ["nits0", "nits1"], "sticker", 0.752, 0.60)
	second.position.x = 0.42
	second.rotation.y = 0.38
	who.lap = first
	var beige := Relics.plastic(Color("c2b99f"))
	var dark: Material = main.toys.paint(Color("17181a"))
	var old := Node3D.new()
	old.position = Vector3(-0.66, 0.74, 0.66)
	old.rotation.y = 0.55
	to.add_child(old)
	Toys.box(old, Vector3(0, 0.055, 0), Vector3(0.44, 0.11, 0.40), beige)
	Toys.box(old, Vector3(-0.10, 0.070, 0.202), Vector3(0.15, 0.020, 0.006), dark)
	Toys.box(old, Vector3(-0.10, 0.040, 0.202), Vector3(0.15, 0.006, 0.006), dark)
	Toys.ball(old, Vector3(0.16, 0.055, 0.202), Vector3.ONE * 0.014, main.toys.glow(Color(0.4, 1.0, 0.45), 2.0))
	for side: Array in [[Vector3(0, 0.435, 0.12), Vector3(0.44, 0.04, 0.12)], [Vector3(0, 0.150, 0.12), Vector3(0.44, 0.05, 0.12)], [Vector3(-0.20, 0.29, 0.12), Vector3(0.04, 0.26, 0.12)], [Vector3(0.20, 0.29, 0.12), Vector3(0.04, 0.26, 0.12)], [Vector3(0, 0.29, -0.02), Vector3(0.42, 0.31, 0.20)], [Vector3(0, 0.28, -0.14), Vector3(0.28, 0.22, 0.10)]]:
		Toys.box(old, side[0], side[1], beige)
	var hill: StandardMaterial3D = main.power.picture(load("res://textures/screens/hill.png"))
	hill.albedo_color = Color(1.25, 1.25, 1.25)
	Makers.pane(old, Vector3(0, 0.295, 0.176), Vector2(0.37, 0.25), hill)
	Toys.lamp(old, Vector3(0, 0.32, 0.42), Color(0.70, 0.85, 1.0), 0.30, 1.3).shadow_enabled = false
	pile(to, Vector3(-0.98, 0.0, 0.62), 22, 11)
	sheet(to, Vector3(-0.98, 0.40, 0.785), Vector2(0.17, 0.07), "OPEN", Color("a3241a"), 0.0011)
	Toys.lamp(to, Vector3(-0.2, 1.9, 0.9), Color(1.0, 0.88, 0.70), 0.45, 2.8)


func hat(to: Node3D, at: Vector3, colour: Color, rings: Array, band: Color) -> void:
	var node := Node3D.new()
	node.position = at
	to.add_child(node)
	var cloth := Relics.plastic(colour)
	for ring: Array in rings:
		Toys.tube(node, Vector3(0, ring[0], ring[4] if ring.size() > 4 else 0.0), ring[1], ring[3], cloth, ring[2]).scale.z = 1.16
	Toys.tube(node, Vector3(0, 0.022, 0), rings[1][1] * 1.02, 0.026, Relics.plastic(band)).scale.z = 1.16


func sorcerer(to: Node3D, who: Body) -> void:
	var violet := Color("3a2a6c")
	hat(who.parts.Head, Vector3(0, 0.165, -0.004), violet, [[0.0, 0.190, 0.185, 0.010], [0.075, 0.108, 0.074, 0.150], [0.215, 0.074, 0.036, 0.130, -0.014], [0.325, 0.036, 0.004, 0.100, -0.040]], Color("c9a21c"))
	for k in 5:
		Toys.ball(who.parts.Head, Vector3(sin(k * 1.35 - 2.7) * 0.092, 0.225 + 0.028 * (k % 3), cos(k * 1.35 - 2.7) * 0.104), Vector3.ONE * 0.012, main.toys.glow(Color(1.0, 0.85, 0.4), 1.6))
	var cloth := Relics.plastic(violet)
	var chest: Node3D = who.parts.Torso
	Toys.box(chest, Vector3(0, 0.12, -0.165), Vector3(0.40, 0.68, 0.018), cloth).rotation.x = 0.08
	Toys.box(chest, Vector3(0, 0.44, -0.110), Vector3(0.34, 0.05, 0.12), cloth)
	Toys.tube(to, Vector3(0.62, 0.42, 0.62), 0.14, 0.84, Relics.metal(Color("5a4a3a"), 0.7), 0.09)
	Toys.solid(to, Vector3(0.62, 0.5, 0.62), Vector3(0.30, 1.0, 0.30))
	Toys.tube(to, Vector3(0.62, 0.855, 0.62), 0.11, 0.03, Relics.metal(Color("b5793a"), 0.2))
	orb = Toys.ball(to, Vector3(0.62, 0.985, 0.62), Vector3.ONE * 0.24, main.toys.glow(Color(0.22, 0.12, 0.75), 0.55))
	orb_light = Toys.lamp(to, Vector3(0.62, 1.15, 0.75), Color(0.60, 0.50, 1.0), 0.6, 3.6)
	sheet(to, Vector3(0.62, 0.50, 0.768), Vector2(0.20, 0.12), "WITNESS\nnot for you", Color("3a2a6c"), 0.0009)
	Toys.lamp(to, Vector3(-0.4, 1.9, 0.9), Color(1.0, 0.75, 0.5), 0.5, 3.2)


func small_hat(to: Node3D, at: Vector3, parts: Array[Node3D] = []) -> void:
	var red := Relics.plastic(Color("b01818"))
	for k in LAYERS:
		var h := k / float(LAYERS - 1)
		var wide := 0.052 if k < 2 else (0.030 - 0.006 * h if k < LAYERS - 3 else 0.024 - 0.003 * (k - LAYERS + 4))
		var layer := Toys.tube(to, at + Vector3(0, 0.0014 + k * 0.0026, 0), wide, 0.0027, red)
		layer.scale.z = 1.16
		parts.append(layer)


func redhat(to: Node3D, who: Body) -> void:
	var red := Color("b01818")
	hat(who.parts.Head, Vector3(0, 0.136, -0.004), red, [[0.0, 0.205, 0.200, 0.010], [0.060, 0.112, 0.090, 0.115], [0.124, 0.090, 0.060, 0.014]], Color("17181a"))
	table(to, Vector3(-0.80, 0, 0.20), Vector3(0.84, 0.80, 0.50))
	var black: Material = main.toys.paint(Color("1b1c1f"))
	var steel := Relics.metal(Color("b9bcc0"), 0.1)
	var orange := Relics.plastic(Color("c9601c"))
	var box := Node3D.new()
	box.position = Vector3(-0.70, 0.80, 0.18)
	to.add_child(box)
	Toys.box(box, Vector3(0, 0.022, 0), Vector3(0.34, 0.044, 0.34), black)
	Toys.box(box, Vector3(0.10, 0.026, 0.172), Vector3(0.10, 0.030, 0.006), main.toys.glow(Color(0.35, 0.75, 1.0), 1.2))
	for x: float in [-0.16, 0.16]:
		Toys.box(box, Vector3(x, 0.22, -0.02), Vector3(0.020, 0.37, 0.030), black)
		Toys.box(box, Vector3(x, 0.050, 0.0), Vector3(0.030, 0.012, 0.050), orange)
	Toys.box(box, Vector3(0, 0.41, -0.02), Vector3(0.34, 0.022, 0.030), black)
	plate = Node3D.new()
	plate.position = Vector3(0, 0.060, 0)
	box.add_child(plate)
	Toys.box(plate, Vector3.ZERO, Vector3(0.21, 0.006, 0.21), steel)
	gantry = Node3D.new()
	box.add_child(gantry)
	Toys.box(gantry, Vector3(0, 0, -0.02), Vector3(0.31, 0.014, 0.014), steel)
	nozzle = Node3D.new()
	gantry.add_child(nozzle)
	Toys.box(nozzle, Vector3(0, 0.002, 0.0), Vector3(0.048, 0.056, 0.044), orange)
	Toys.tube(nozzle, Vector3(0, -0.034, 0.0), 0.002, 0.018, Relics.metal(Color("b5793a"), 0.1), 0.007)
	Toys.ball(nozzle, Vector3(0, -0.043, 0.0), Vector3.ONE * 0.006, main.toys.glow(Color(1.0, 0.45, 0.2), 2.5))
	small_hat(plate, Vector3(0, 0.003, 0), layers)
	var reel := Toys.tube(box, Vector3(0.0, 0.50, -0.05), 0.075, 0.045, Relics.plastic(red))
	reel.rotation.z = PI / 2.0
	for x: float in [-0.027, 0.027]:
		Toys.tube(box, Vector3(x, 0.50, -0.05), 0.088, 0.005, black).rotation.z = PI / 2.0
	Toys.box(box, Vector3(0, 0.455, -0.05), Vector3(0.018, 0.09, 0.018), black)
	thread = Toys.tube(box, Vector3.ZERO, 0.0018, 1.0, Relics.plastic(red))
	Toys.lamp(box, Vector3(0, 0.34, 0.16), Color(1.0, 0.94, 0.86), 0.35, 1.2).shadow_enabled = false
	small_hat(to, Vector3(-1.10, 0.80, 0.33))
	small_hat(to, Vector3(-1.08, 0.80, 0.16))
	small_hat(to, Vector3(-0.98, 0.80, 0.36))
	sheet(to, Vector3(-0.80, 0.66, 0.462), Vector2(0.50, 0.12), "FREE HATS, TAKE ONE", Color("a3241a"), 0.0011)
	Toys.lamp(to, Vector3(-0.4, 1.9, 0.8), Color(1.0, 0.88, 0.70), 0.45, 2.8)
	fabricate(0.0)


func fabricate(delta: float) -> void:
	printing = fmod(printing + delta, PRINT + REST)
	var t := clampf(printing / PRINT, 0.0, 1.0)
	var done := int(t * LAYERS)
	for k in LAYERS:
		layers[k].visible = k <= done
	var busy := printing < PRINT
	var wide := 0.045 if done < 2 else 0.024
	gantry.position.y = 0.113 + done * 0.0026 + (0.0 if busy else 0.10)
	nozzle.position.x = wide * sin(clock * 4.1) if busy else lerpf(nozzle.position.x, 0.10, 1.0 - exp(-delta * 3.0))
	plate.position.z = wide * cos(clock * 4.1) if busy else lerpf(plate.position.z, 0.05, 1.0 - exp(-delta * 3.0))
	var a := Vector3(0.0, 0.58, -0.05)
	var b := gantry.position + nozzle.position + Vector3(0, 0.03, 0)
	thread.position = (a + b) / 2.0
	thread.scale = Vector3(1, a.distance_to(b), 1)
	var way := (b - a).normalized()
	var flank := way.cross(Vector3.BACK).normalized()
	thread.basis = Basis(flank, way * a.distance_to(b), flank.cross(way))


func seat(to: Node3D, colour: Color) -> void:
	var wood := Relics.wood(colour)
	Toys.box(to, Vector3(0, 0.455, 0.0), Vector3(0.46, 0.05, 0.46), wood)
	for x: float in [-0.2, 0.2]:
		for z: float in [-0.2, 0.2]:
			Toys.box(to, Vector3(x, 0.215, z), Vector3(0.045, 0.43, 0.045), wood)
		Toys.box(to, Vector3(x, 0.72, -0.24), Vector3(0.045, 0.52, 0.035), wood)
	for y: float in [0.68, 0.88]:
		Toys.box(to, Vector3(0, y, -0.24), Vector3(0.42, 0.10, 0.025), wood)
	Toys.solid(to, Vector3(0, 0.24, 0), Vector3(0.46, 0.48, 0.46))


func book(node: Node3D, cover: Color) -> void:
	var skin := Relics.plastic(cover)
	var leaf: Material = main.toys.paint(Color("d8d2c0"))
	for side: float in [-1.0, 1.0]:
		var half := Node3D.new()
		half.rotation.z = side * 0.20
		node.add_child(half)
		Toys.box(half, Vector3(side * 0.078, -0.004, 0), Vector3(0.156, 0.006, 0.225), skin)
		Toys.box(half, Vector3(side * 0.074, 0.006, 0), Vector3(0.146, 0.014, 0.210), leaf)


func reader(to: Node3D, who: Body) -> void:
	glasses(who, Color("5a2a1c"))
	seat(to, Color("6a4a30"))
	var held := Node3D.new()
	held.position = Vector3(0, 0.72, 0.40)
	held.rotation.x = -0.45
	who.add_child(held)
	who.lap = held
	book(held, Color("5c2f3f"))
	var tones := [Color("5c2f3f"), Color("3d4f78"), Color("47593f"), Color("94733a"), Color("3c6468")]
	for k in 6:
		Toys.box(to, Vector3(0.58, 0.022 + k * 0.042, 0.05), Vector3(0.17, 0.038, 0.24), Relics.plastic(tones[k % 5])).rotation.y = 0.3 * sin(k * 1.9)
	Toys.tube(to, Vector3(-0.62, 0.03, 0.34), 0.075, 0.06, Relics.plastic(Color("2a5a94")), 0.105)
	for k in 9:
		Toys.ball(to, Vector3(-0.62 + sin(k * 2.4) * 0.05, 0.066, 0.34 + cos(k * 2.4) * 0.05), Vector3.ONE * 0.026, Relics.plastic(Color("8a5a3c")))
	sheet(to, Vector3(-0.62, 0.032, 0.452), Vector2(0.15, 0.045), "BAGIRA", Color("5c2f3f"), 0.0008).rotation.x = -0.2
	bed = to.to_global(Vector3(-0.95, 0, 0.30))
	Toys.box(to, Vector3(-0.95, 0.02, 0.10), Vector3(0.42, 0.04, 0.42), Relics.plastic(Color("7a3b36")))
	Toys.lamp(to, Vector3(0.3, 1.6, 0.5), Color(1.0, 0.82, 0.58), 0.2, 2.4)


func chair(to: Node3D, who: Body) -> void:
	seat(to, Color("4a3626"))
	Toys.box(to, Vector3(0, 0.82, -0.262), Vector3(0.40, 0.40, 0.014), Relics.plastic(Color("1b1b1d")))
	var sign := Toys.words(to, "λ", Vector3(0, 0.83, -0.271), 0.0075, Color("f0e8d0"))
	sign.rotation.y = PI
	var black: Material = main.toys.paint(Color("141416"))
	var steel := Relics.metal(Color("8b9096"), 0.2)
	var spot := Vector3(-0.52, 0, 1.45)
	for k in 3:
		var a := TAU * k / 3.0
		main.makers.string(to, [spot + Vector3(sin(a) * 0.28, 0, cos(a) * 0.28), spot + Vector3(0, 0.95, 0)], 0.010, black)
	Toys.tube(to, spot + Vector3(0, 1.10, 0), 0.012, 0.34, black)
	var lens := Node3D.new()
	lens.position = spot + Vector3(0, 1.32, 0)
	to.add_child(lens)
	lens.look_at(to.to_global(Vector3(0, 1.2, 0.1)), Vector3.UP)
	Toys.box(lens, Vector3.ZERO, Vector3(0.11, 0.10, 0.17), black)
	Toys.tube(lens, Vector3(0, 0, -0.11), 0.036, 0.07, steel).rotation.x = PI / 2.0
	live = Toys.ball(lens, Vector3(0.035, 0.065, -0.05), Vector3.ONE * 0.020, black)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.165
	ring.outer_radius = 0.200
	Toys.shape(lens, Vector3(0, 0, 0.02), ring, main.toys.glow(Color(1.0, 0.95, 0.88), 2.0)).rotation.x = PI / 2.0
	Toys.lamp(to, spot + Vector3(0.12, 1.35, -0.25), Color(1.0, 0.94, 0.86), 1.1, 3.4)
	Toys.solid(to, spot + Vector3(0, 0.7, 0), Vector3(0.36, 1.4, 0.36))
	var stand := Vector3(0.40, 0, 0.62)
	Toys.tube(to, stand + Vector3(0, 0.01, 0), 0.11, 0.02, black)
	main.makers.string(to, [stand, stand + Vector3(0, 0.86, 0), Vector3(0.13, 1.02, 0.42)], 0.008, steel)
	Toys.ball(to, Vector3(0.13, 1.02, 0.42), Vector3(0.056, 0.056, 0.080), black)
	var card := sheet(to, Vector3(-1.05, 0.30, 0.45), Vector2(0.46, 0.30), "LIVE IN\n5 MINUTES", Color("a3241a"), 0.0019)
	card.rotation = Vector3(-0.18, 0.25, 0)


func bagira() -> void:
	cat = Node3D.new()
	add_child(cat)
	var fur := Relics.plastic(FUR)
	Toys.ball(cat, Vector3(0, 0.125, -0.02), Vector3(0.150, 0.235, 0.200), fur)
	Toys.ball(cat, Vector3(0, 0.200, 0.045), Vector3(0.115, 0.190, 0.115), fur)
	for side: float in [-1.0, 1.0]:
		Toys.tube(cat, Vector3(side * 0.032, 0.075, 0.085), 0.016, 0.150, fur)
		Toys.ball(cat, Vector3(side * 0.032, 0.012, 0.098), Vector3(0.038, 0.024, 0.052), fur)
		Toys.ball(cat, Vector3(side * 0.062, 0.045, 0.010), Vector3(0.060, 0.090, 0.130), fur)
	skull = Node3D.new()
	skull.position = Vector3(0, 0.315, 0.065)
	cat.add_child(skull)
	Toys.ball(skull, Vector3.ZERO, Vector3(0.112, 0.100, 0.104), fur)
	Toys.ball(skull, Vector3(0, -0.018, 0.044), Vector3(0.050, 0.036, 0.040), fur)
	Toys.ball(skull, Vector3(0, -0.009, 0.064), Vector3(0.012, 0.009, 0.008), Relics.plastic(Color("5a3a3c")))
	for side: float in [-1.0, 1.0]:
		var ear := Toys.tube(skull, Vector3(side * 0.034, 0.056, -0.004), 0.021, 0.050, fur, 0.002)
		ear.rotation.z = -side * 0.22
		Toys.ball(skull, Vector3(side * 0.025, 0.008, 0.044), Vector3(0.022, 0.018, 0.014), main.toys.glow(Color(0.55, 0.95, 0.30), 1.3))
		Toys.ball(skull, Vector3(side * 0.025, 0.008, 0.0505), Vector3(0.005, 0.016, 0.004), Relics.plastic(Color("050505")))
	var collar := TorusMesh.new()
	collar.inner_radius = 0.043
	collar.outer_radius = 0.056
	Toys.shape(cat, Vector3(0, 0.262, 0.055), collar, Relics.plastic(Color("b01818")))
	Toys.ball(cat, Vector3(0, 0.250, 0.112), Vector3.ONE * 0.018, Relics.metal(Color("c9a21c"), 0.0))
	var last: Node3D = cat
	for k in 7:
		var joint := Node3D.new()
		joint.position = Vector3(0, 0.045, -0.105) if k == 0 else Vector3(0, 0, -0.048)
		last.add_child(joint)
		Toys.ball(joint, Vector3(0, 0, -0.024), Vector3(0.030 - k * 0.0018, 0.030 - k * 0.0018, 0.066), fur)
		tail.append(joint)
		last = joint
	settle()
	main.toys.spot(cat, words_for_her, tell_her, 2.4)


func settle() -> void:
	cat.rotation.y = form("reader").rotation.y - 0.5 if home else float(PERCHES[perch][1])
	if home:
		cat.position = bed + Vector3(0, 0.04, 0)
		return
	cat.position = PERCHES[perch][0]
	if is_inside_tree():
		var under: Dictionary = main.player.cast(cat.position + Vector3(0, 0.5, 0), cat.position - Vector3(0, 0.6, 0))
		if under:
			cat.position.y = under.position.y


func slip_out() -> void:
	home = false
	rounds += 1
	perch = (perch + randi_range(1, PERCHES.size() - 1)) % PERCHES.size()
	settle()
	main.hud.add_line("", "Bagira has slipped out again. The one with the book may know where she went.")
	main.remember("Bagira the cat left the Foreman's Office again. The reader there knows where she is now.")


func words_for_her() -> String:
	return "Stroke Bagira" if home else "Tell Bagira the treats are waiting"


func tell_her() -> void:
	main.ears.at("purr", cat.global_position, -4.0)
	if home:
		main.hud.announce("Bagira allows it. Once.")
		return
	home = true
	gone_in = OUT_AGAIN
	main.toys.sparkle(cat.global_position + Vector3(0, 0.2, 0), Color(0.6, 1.0, 0.4), 24, 0.6, 1.0)
	main.hud.announce("Bagira looks at you, yawns, and goes home. In her own time.")
	main.hud.add_line("", "Bagira went back to the shelf in the Foreman's Office. Somebody there will be happy.")
	main.remember("Your teammate found Bagira, the black cat of the Parallel Shelf, and sent her home to the reader in the Foreman's Office.")
	main.feats.mark("bagira", "home")
	settle()


func _process(delta: float) -> void:
	clock += delta
	if home:
		gone_in -= delta
		if gone_in <= 0.0:
			slip_out()
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for node: Node in get_children():
		if node is Node3D:
			node.visible = camera.global_position.distance_to(node.global_position) < 60.0
	if get_node("cucumber").visible:
		query()
	if get_node("zones").visible or get_node("types").visible:
		pulse()
	if get_node("redhat").visible:
		fabricate(delta)
	if cat.visible:
		for k in tail.size():
			tail[k].rotation = Vector3(0.26 if k in [3, 4, 5] else (0.02 if k else -0.12), 0.20 * sin(clock * 1.3 - k * 0.55), 0)
		var to := cat.to_local(main.player.global_position + Vector3(0, 1.4, 0)) - skull.position
		var near := to.length() < 6.0
		skull.rotation.y = lerpf(skull.rotation.y, clampf(atan2(to.x, to.z), -1.2, 1.2) if near else 0.5 * sin(clock * 0.3), 1.0 - exp(-delta * 4.0))
		skull.rotation.x = lerpf(skull.rotation.x, clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.4) if near else 0.0, 1.0 - exp(-delta * 4.0))
	orb_light.light_energy = 0.55 + 0.15 * sin(clock * 1.7) + 0.10 * sin(clock * 5.3)
	orb.scale = Vector3.ONE * 0.24 * (1.0 + 0.03 * sin(clock * 1.7))
	live.material_override = main.toys.glow(Color(1.0, 0.15, 0.1), 2.5) if fmod(clock, 1.2) < 0.7 else main.toys.paint(Color("3a1412"))
