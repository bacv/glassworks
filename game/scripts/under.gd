class_name Under
extends Node3D

const AT := Vector3(-600, 0, 0)
const SIDE := -400.0
const HATCH := Vector3(-65, 0, -72)
const TRAP := Vector3(70.0, 0, 50.0)
const WEST := AT + Vector3(5.2, 0.05, 20.2)
const EAST := AT + Vector3(60.2, 0.05, 14.3)
const PAD := AT + Vector3(54.947, 0.14, 32.505)
const NEAR := 1.9
const LINES := [
	"> _",
	"hello, friend.\nnobody pushes the wall.\nyou pushed the wall.",
	"> whoami\nnobody in particular\n> ls\nglass.txt  keys.txt\nNOTHING_TO_SEE.txt",
	"> cat glass.txt\nthey own the meter,\nthe mast and the ledger.\nwe own a broom\nand a pair of keys.",
	"> cat keys.txt\nyours stay yours.\nthat was the whole idea.",
	"> ./broom.sh --everyone\nsweeping debts ... 100%\ndone.\nnothing was owed.",
	"> logout\ncontrol was a pane of glass.\nmind the shards.",
]
const TARGETS := [["the roof garden", Vector3(-18.6, 11.8, -28.4)], ["the beach", Vector3(706, 3.0, -60)], ["the belfry", Vector3(-30.4, 28.0, -45.4)], ["the camp fire", Vector3(-36.0, 1.0, -78.5)]]
const FURS := 26
const OPEN := 45.0

var main: Node3D
var map: Node3D
var hatches: Node3D
var air: Environment
var burrow: Burrow
var works: Worklights
var rooms := {}
var here: Node3D
var mesh: NavigationMesh
var power := 1.0
var signs: Array = []
var fire: OmniLight3D
var fog: ShaderMaterial
var drops: Array = []
var shirt_skin := {}
var switch_at := Vector3.ZERO
var slab: StaticBody3D
var screen: Label3D
var mask: Node3D
var furs: Array[Node3D] = []
var dial: Label3D
var beaming := false
var time := 0.0
var brown := 0.0
var trod := Vector3.ZERO
var typed := 1000.0
var arcade: Arcade
var cycles: Cycles
var cave: Cave


static func below(p: Vector3) -> bool:
	return p.x < SIDE


var open_for: Array[float] = []
var lids: Array[Vector3] = []


func _ready() -> void:
	map = Node3D.new()
	map.position = AT
	map.visible = false
	add_child(map)
	hatches = Node3D.new()
	add_child(hatches)
	air = Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0.004, 0.004, 0.005)
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.48, 0.40, 0.32)
	air.ambient_light_energy = 0.12
	air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	air.tonemap_mode = Environment.TONE_MAPPER_AGX
	air.tonemap_exposure = 1.5
	air.glow_intensity = 0.6
	air.glow_strength = 1.0
	air.glow_bloom = 0.04
	air.glow_hdr_threshold = 0.9
	air.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	dig()
	furnish()
	hatch.call_deferred()


func dig() -> void:
	burrow = Burrow.new()
	map.add_child(burrow)
	for called: String in Burrow.plan.rooms:
		var one: Dictionary = Burrow.plan.rooms[called]
		var node := Node3D.new()
		var turned := Basis(Vector3.UP, deg_to_rad(one.yaw))
		node.transform = Transform3D(turned, Vector3(one.at[0], 0, one.at[1]) - turned * Vector3(one.was[0], 0, one.was[1]))
		map.add_child(node)
		rooms[called] = node
	works = Worklights.new()
	map.add_child(works)
	works.start(main.toys)
	here = map


func enter(called: String) -> Node3D:
	here = rooms[called] if called else map
	return here


func inside(called: String, p: Vector3) -> Vector3:
	return rooms[called].transform * p


func skin(kind: String) -> Material:
	if not shirt_skin.has(kind):
		var of: Array = {"plank": ["wood", Color(0.80, 0.64, 0.46)], "brick": ["brick", Color(0.62, 0.50, 0.44)], "rock": ["concrete", Color(0.50, 0.46, 0.42)]}[kind]
		var one: ShaderMaterial = main.hunt.paint(of[1])
		one.set_shader_parameter("albedo_map", load("res://textures/%s.png" % of[0]))
		one.set_shader_parameter("textured", 1.0)
		shirt_skin[kind] = one
	return shirt_skin[kind]


func light_up() -> void:
	works.lantern(burrow.on_floor(0, 2.9, 0.85), 3.4)
	works.stand(burrow.on_floor(0, 7.6, -0.75), burrow.on_floor(0, 12.0, 0.6) + Vector3(0, 1.0, 0), 18.0)
	works.flood(burrow.on_floor(0, 14.0, 0.8), burrow.on_floor(0, 16.6, -0.9) + Vector3(0, 1.5, 0), 9.0)
	works.stand(Vector3(24.3, burrow.ground(24.3, 21.6), 21.6), Vector3(28.8, 1.0, 25.0), 22.0)
	works.flood(Vector3(32.2, burrow.ground(32.2, 22.4), 22.4), Vector3(29.4, 1.4, 24.2), 11.0)
	works.lantern(Vector3(21.7, burrow.ground(21.7, 27.1), 27.1), 4.0)
	fire = Toys.lamp(works.brazier(burrow.on_floor(1, 7.2)), Vector3(0, 0.95, 0), Color(1.0, 0.22, 0.06), 0.5, 4.5)
	works.flood(burrow.on_floor(2, 5.4, 0.75), burrow.on_floor(2, 8.6, -0.8) + Vector3(0, 1.4, 0), 10.0)
	works.lantern(burrow.on_floor(2, 11.6, -0.8), 3.2)
	works.flood(burrow.on_floor(3, 4.6, -0.8), burrow.on_floor(3, 7.8, 0.8) + Vector3(0, 1.4, 0), 9.0)
	works.lantern(burrow.on_floor(4, 4.4, 0.7), 3.6)
	works.flood(burrow.on_floor(4, 11.0, -0.7), burrow.on_floor(4, 7.6, 0.6) + Vector3(0, 1.3, 0), 10.0)
	works.flood(burrow.on_floor(5, 5.2, -0.9), burrow.on_floor(5, 8.6, 1.1) + Vector3(0, 1.2, 0), 9.0)
	works.stand(Vector3(44.6, burrow.ground(44.6, 23.0), 23.0), Vector3(47.4, 1.1, 21.4), 18.0)
	works.lantern(burrow.on_floor(5, 20.4, 0.9), 3.4)
	works.lantern(burrow.on_floor(6, 6.2, 0.8), 3.4)
	works.flood(burrow.on_floor(7, 6.0, -0.75), burrow.on_floor(7, 9.2, 0.8) + Vector3(0, 1.4, 0), 10.0)
	works.flood(burrow.on_floor(8, 3.6, 0.7), burrow.on_floor(8, 6.4, -0.6) + Vector3(0, 1.3, 0), 8.0)
	for one: Array in [[9, 5.2, 0.7], [9, 11.4, -0.6], [10, 5.0, -0.7], [10, 11.6, 0.6]]:
		var spot := burrow.on_floor(one[0], one[1], one[2])
		works.bulb(spot + Vector3(0, 1.98, 0), 6.0, 0.4)
	works.stand(Vector3(20.4, burrow.ground(20.4, 46.2), 46.2), Vector3(28.0, 0.6, 47.4), 26.0)
	works.stand(Vector3(37.6, burrow.ground(37.6, 42.6), 42.6), Vector3(33.0, 1.6, 48.6), 22.0)
	works.lantern(Vector3(27.6, burrow.ground(27.6, 42.2), 42.2), 4.0)
	works.bulb(inside("arcade", Vector3(9.5, 2.55, 6.4)), 5.0, 0.5)
	works.shed(inside("arcade", Vector3(6.6, 1.45, 2.1)), Color(1.0, 0.45, 0.55), 1.4, 0.4, true)
	works.shed(inside("arcade", Vector3(8.9, 1.45, 2.1)), Color(0.35, 0.75, 1.0), 1.4, 0.4, true)
	works.shed(inside("arcade", Vector3(12.9, 1.35, 2.15)), Color(1.0, 0.75, 0.4), 1.6, 0.3, true)
	works.stand(inside("shop", Vector3(12.3, 0, 15.2)), inside("shop", Vector3(8.6, 0.9, 19.6)), 15.0)
	works.flood(inside("beam", Vector3(19.0, 0, 15.0)), inside("beam", Vector3(23.0, 2.0, 21.0)), 9.0)
	works.shed(PAD - AT + Vector3(0, 0.5, 0), Color(0.6, 0.82, 1.0), 4.5, 1.4, true)
	works.shed(PAD - AT + Vector3(0, 3.5, 0), Color(0.6, 0.82, 1.0), 3.5, 1.2, true)
	works.bulb(inside("store", Vector3(21.2, 2.05, 6.0)), 6.0, 0.45)
	works.bulb(inside("museum", Vector3(34.0, 2.6, 6.2)), 5.0, 0.6, Worklights.PALE)
	works.shed(inside("museum", Vector3(32.6, 2.3, 3.5)), Worklights.PALE, 3.0, 0.2)
	works.shed(inside("museum", Vector3(35.4, 2.3, 3.5)), Worklights.PALE, 3.0, 0.2)
	works.shed(inside("secret", Vector3(31.4, 1.1, 20.75)), Color(0.3, 1.0, 0.45), 1.6, 0.4, true)
	works.lantern(inside("secret", Vector3(33.8, 0, 17.6)), 2.6)
	works.shed(inside("west", Vector3(1.5, 5.5, 11.5)), Color(0.62, 0.80, 0.78), 26.0, 0.8, true, Vector3.DOWN, 34.0)
	works.shed(inside("south", Vector3(44.5, 4.9, 11.5)), Color(0.80, 0.84, 0.70), 20.0, 0.8, true, Vector3.DOWN, 34.0)
	for i in Cave.CRYSTALS.size():
		works.shed(Cave.CRYSTALS[i] + Vector3(0, 0.9, -0.5), Cave.TONES[i], 2.2, 0.7, true)
	for one: Array in Burrow.head.spikes:
		works.shed(Vector3(one[0] + one[3] * 0.5, one[1] + one[4] * 0.5, one[2] + one[5] * 0.5), Cave.TONES[int(one[8])], 0.55, 0.4, true)


func trim() -> void:
	var toys: Toys = main.toys
	var steel := toys.paint(Color(0.24, 0.24, 0.23))
	var rust := toys.paint(Color(0.36, 0.20, 0.12))
	var prop := skin("plank")
	enter("")
	for one: Array in [[9, 3.4], [9, 6.6], [9, 9.8], [9, 13.0], [10, 3.2], [10, 6.4], [10, 9.8], [10, 13.0]]:
		var spot := burrow.follow(one[0], one[1])
		var base := burrow.on_floor(one[0], one[1])
		timbers(base, 1.12, 2.16, prop, atan2(spot[1].x, spot[1].y))
	for i in 5:
		Toys.box(rooms.shop, Vector3(9.0, 2.70, 14.6 + i * 1.2), Vector3(8.0, 0.18, 0.16), prop)
	enter("museum")
	Toys.box(here, Vector3(34.0, 0.012, 6.4), Vector3(3.6, 0.02, 2.4), toys.paint(Color(0.32, 0.09, 0.08)))
	Toys.box(here, Vector3(34.0, 0.016, 6.4), Vector3(3.2, 0.02, 2.0), toys.paint(Color(0.42, 0.13, 0.11)))
	enter("")
	var random := RandomNumberGenerator.new()
	random.seed = 1888
	for way in burrow.lines.size():
		for i in 11:
			var side := 1.0 if random.randf() < 0.5 else -1.0
			var spot := burrow.on_floor(way, random.randf_range(0.8, 13.0 if way in [0, 2, 4, 5, 7, 9, 10] else 6.0), side * (float(Burrow.plan.ways[way].wide) - random.randf_range(0.08, 0.32)))
			var size := random.randf_range(0.07, 0.24)
			var stone := Toys.ball(map, spot + Vector3(0, size * 0.2, 0), Vector3(size, size * 0.62, size * random.randf_range(0.7, 1.3)), skin("rock") if i % 3 else skin("brick"))
			stone.rotation = Vector3(random.randf(), random.randf() * TAU, random.randf())
	for one: Array in [[0, 10.4, -0.9], [2, 7.2, 0.8], [5, 12.6, -0.9], [7, 4.0, 0.75]]:
		var foot := burrow.on_floor(one[0], one[1], one[2])
		Toys.tube(map, foot + Vector3(0, 0.40, 0), 0.24, 0.84, rust)
		for y: float in [0.03, 0.3, 0.56, 0.81]:
			Toys.tube(map, foot + Vector3(0, y, 0), 0.252, 0.03, steel)
		Toys.solid(map, foot + Vector3(0, 0.4, 0), Vector3(0.42, 0.84, 0.42))
	for one: Array in [[Vector3(20.0, 0, 20.9), 0.62], [Vector3(20.1, 0, 21.7), 0.5], [Vector3(33.4, 0, 20.6), 0.6]]:
		var foot: Vector3 = one[0]
		foot.y = burrow.ground(foot.x, foot.z) + one[1] / 2.0
		var crate := Toys.box(map, foot, Vector3.ONE * one[1], prop)
		crate.rotation.y = 0.35
		Toys.solid(map, foot, Vector3.ONE * one[1]).rotation.y = 0.35
	post(burrow.on_floor(0, 7.0, 0.95), [["OLD CELLAR", burrow.on_floor(0, 14.0)], ["WEST WOODS", burrow.on_floor(0, 2.0)]])
	post(Vector3(23.4, 0, 20.9), [["ARCADE", burrow.on_floor(2, 5.0)], ["CELLAR", Vector3(27, 0, 24)]])
	post(Vector3(30.7, 0, 21.0), [["GRAIN", burrow.on_floor(3, 5.0)], ["MUSEUM", burrow.on_floor(3, 5.0)]])
	post(Vector3(20.7, 0, 25.4), [["WORKSHOP", burrow.on_floor(8, 5.0)], ["WEST WOODS", burrow.on_floor(0, 12.0)]])
	post(Vector3(33.5, 0, 25.0), [["SOUTH WOODS", burrow.on_floor(5, 6.0)], ["MINE", burrow.on_floor(10, 5.0)]])
	post(Vector3(46.9, 0, 23.7), [["BEAM ROOM", burrow.on_floor(6, 6.0)], ["SOUTH WOODS", burrow.on_floor(6, 5.0)], ["MUSEUM", burrow.on_floor(5, 19.0)]])
	cables()


func post(at: Vector3, boards: Array) -> void:
	at.y = burrow.ground(at.x, at.z)
	var wood := skin("plank")
	Toys.box(map, at + Vector3(0, 0.85, 0), Vector3(0.08, 1.7, 0.08), wood)
	for i in boards.size():
		var goal: Vector3 = boards[i][1]
		var node := Node3D.new()
		node.position = at + Vector3(0, 1.58 - i * 0.2, 0)
		node.rotation.y = atan2(-(goal.z - at.z), goal.x - at.x)
		node.rotation.z = 0.04 * (1 if i % 2 else -1)
		map.add_child(node)
		Toys.box(node, Vector3(0.24, 0, 0), Vector3(0.66, 0.15, 0.025), wood)
		var tip := Toys.box(node, Vector3(0.57, 0, 0), Vector3(0.106, 0.106, 0.024), wood)
		tip.rotation.z = PI / 4.0
		for side: float in [1.0, -1.0]:
			var word := Toys.words(node, boards[i][0], Vector3(0.24, 0, 0.0145 * side), 0.0021, Color(0.05, 0.04, 0.03))
			word.rotation.y = 0.0 if side > 0.0 else PI


func cables() -> void:
	var spots: Array[Transform3D] = []
	for way: Array in [[0, 0.6, 17.5, -1.0, 1.62], [2, 0.6, 13.5, 1.0, 1.55], [5, 0.6, 24.0, 1.0, 1.75], [7, 0.8, 13.5, -1.0, 1.5]]:
		var last := Vector3.INF
		var s: float = way[1]
		while s < way[2]:
			var at := burrow.on_wall(way[0], s, way[3], way[4] - 0.10 * absf(sin(s * PI / 1.6)), 0.06).origin
			if last != Vector3.INF:
				var run := at - last
				var side := run.cross(Vector3.UP).normalized()
				spots.append(Transform3D(Basis(side, run, side.cross(run.normalized())), (at + last) / 2.0))
			last = at
			s += 0.2
	var tube := CylinderMesh.new()
	tube.top_radius = 0.013
	tube.bottom_radius = 0.013
	tube.height = 1.04
	tube.radial_segments = 5
	tube.rings = 1
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = tube
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = main.toys.paint(Color(0.05, 0.05, 0.05))
	map.add_child(node)


func timbers(at: Vector3, half: float, high: float, material: Material, turn: float) -> void:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = turn
	map.add_child(node)
	for side: float in [-1.0, 1.0]:
		var post := Toys.box(node, Vector3(side * (half - 0.1), high / 2.0, 0), Vector3(0.17, high, 0.17), material)
		post.rotation.z = side * 0.03
		var brace := Toys.box(node, Vector3(side * (half - 0.38), high - 0.26, 0), Vector3(0.09, 0.72, 0.10), material)
		brace.rotation.z = side * 0.85
	Toys.box(node, Vector3(0, high, 0), Vector3(half * 2.0 + 0.3, 0.2, 0.2), material)


func paths(again := false) -> NavigationMesh:
	if mesh and not again:
		return mesh
	if not again and ResourceLoader.exists("res://tunnel/nav.res"):
		mesh = load("res://tunnel/nav.res")
		return mesh
	mesh = NavigationMesh.new()
	mesh.cell_size = 0.15
	mesh.cell_height = 0.05
	mesh.agent_radius = 0.3
	mesh.agent_height = 1.75
	mesh.agent_max_climb = 0.3
	var source := NavigationMeshSourceGeometryData3D.new()
	source.add_faces(burrow.faces, Transform3D())
	for body: StaticBody3D in map.find_children("*", "StaticBody3D", true, false):
		var form: Shape3D = body.get_child(0).shape
		if form is BoxShape3D and body != slab:
			var block := BoxMesh.new()
			block.size = form.size
			source.add_mesh(block, map.global_transform.affine_inverse() * body.global_transform)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	return mesh


func paper(at: Vector3, turn: float, text: String, wide := 0.42, tone := Color(0.86, 0.82, 0.68)) -> void:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = turn
	here.add_child(node)
	var size: Vector2 = main.hunt.write(node, text, Vector3(0, 0, 0.012), wide, 0.0012, Color(0.12, 0.10, 0.10))
	main.hunt.board(node, Vector3(0, 0, 0), Vector3(wide + 0.08, size.y + 0.09, 0.01), tone)


func scrawl(at: Vector3, turn: float, text: String, tone: Color, pixel := 0.006, tilt := 0.0) -> MeshInstance3D:
	var node: MeshInstance3D = Hand.put(here, text, at, 0.0, pixel * 29.0, Hand.CHALK, tone, hash(text))[0]
	node.material_override.set_shader_parameter("own", true)
	node.rotation = Vector3(0, turn, tilt)
	signs.append([node, tone, here.transform * (at + Vector3(sin(turn), 0, cos(turn)) * 0.3)])
	return node


func pinned(way: int, s: float, side: float, y: float, out := 0.07) -> Node3D:
	here = Node3D.new()
	here.transform = burrow.on_wall(way, s, side, y, out)
	map.add_child(here)
	return here


func furnish() -> void:
	var toys: Toys = main.toys
	var steel := toys.paint(Color(0.30, 0.31, 0.33))
	var wood := skin("plank")
	var dark := toys.paint(Color(0.13, 0.13, 0.14))
	for shaft: Array in [["west", Vector3(0.10, 0, 11.5), 5.6], ["south", Vector3(45.90, 0, 11.5), 5.0]]:
		enter(shaft[0])
		for side: float in [-0.24, 0.24]:
			Toys.box(here, shaft[1] + Vector3(0, shaft[2] / 2.0, side), Vector3(0.05, shaft[2], 0.05), steel)
		for i in int(shaft[2] / 0.3):
			Toys.box(here, shaft[1] + Vector3(0, 0.25 + i * 0.3, 0), Vector3(0.04, 0.04, 0.48), steel)
	toys.spot(rooms.west.to_global(Vector3(0.2, 1.3, 11.5)), "Climb up to the west woods", travel.bind("woods"))
	toys.spot(rooms.south.to_global(Vector3(45.8, 1.3, 11.5)), "Climb up to the south woods", travel.bind("south"))
	pinned(0, 9.6, -1.0, 1.0)
	scrawl(Vector3.ZERO, 0.0, "hello, friend", Color(0.9, 0.9, 0.85, 0.85), 0.007, 0.05)
	pinned(5, 5.6, 1.0, 1.25)
	scrawl(Vector3.ZERO, 0.0, "the cake is in the wall", Color(0.95, 0.35, 0.25, 0.8), 0.0045, -0.06)
	pinned(3, 5.2, 1.0, 1.2)
	scrawl(Vector3.ZERO, 0.0, "42", Color(0.45, 0.8, 1.0, 0.85), 0.016, 0.1)
	pinned(2, 8.6, 1.0, 1.35, 0.10)
	Toys.box(here, Vector3(-0.5, 0.05, 0), Vector3(0.45, 0.72, 0.06), toys.paint(Color(0.26, 0.45, 0.56)))
	paper(Vector3(0.12, 0, 0), 0.0, "Left behind: one towel. Its owner is out there without it. Do not panic, but do hurry.")
	switches(toys, steel, dark)
	arcade_room(toys, wood, dark)
	workshop(toys, wood, steel)
	beam_room(toys, steel, dark)
	grain_store(toys, wood)
	museum(toys, wood)
	secret(toys, wood, dark, steel)
	frozen()
	trim()
	light_up()
	enter("")
	cave = Cave.new()
	cave.map = self
	map.add_child(cave)
	weather()


func weather() -> void:
	fog = ShaderMaterial.new()
	fog.shader = load("res://shaders/haze.gdshader")
	fog.set_shader_parameter("blue_noise", load("res://textures/bluenoise.png"))
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2, 2)
	var veil := Toys.shape(map, Vector3(33, 0, 27), sheet, fog)
	veil.custom_aabb = AABB(Vector3(-100, -100, -100), Vector3(200, 200, 200))
	veil.sorting_offset = 200.0
	veil.add_to_group("unbaked")
	var speck := ShaderMaterial.new()
	speck.shader = load("res://shaders/mote.gdshader")
	speck.set_shader_parameter("span", Vector3(11, 5, 11))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var dust := MultiMesh.new()
	dust.transform_format = MultiMesh.TRANSFORM_3D
	dust.use_custom_data = true
	dust.mesh = quad
	dust.instance_count = 420
	var random := RandomNumberGenerator.new()
	random.seed = 3
	for i in dust.instance_count:
		dust.set_instance_transform(i, Transform3D())
		dust.set_instance_custom_data(i, Color(random.randf(), random.randf(), random.randf(), random.randf()))
	var cloud := MultiMeshInstance3D.new()
	cloud.multimesh = dust
	cloud.material_override = speck
	cloud.custom_aabb = AABB(Vector3(-100, -100, -100), Vector3(300, 300, 300))
	map.add_child(cloud)
	var bead: Material = main.toys.glow(Color(0.75, 0.8, 0.85, 0.35), 0.5)
	for one: Array in Burrow.head.drips:
		var node := Toys.box(map, Vector3(one[0], one[1], one[2]), Vector3(0.008, 0.10, 0.008), bead)
		node.add_to_group("unbaked")
		node.visible = false
		drops.append({"node": node, "top": one[1], "level": one[3], "wait": random.randf_range(0.5, 7.0), "speed": 0.0})


func fall(delta: float) -> void:
	for one: Dictionary in drops:
		var node: MeshInstance3D = one.node
		if one.wait > 0.0:
			one.wait -= delta
			if one.wait <= 0.0:
				node.position.y = one.top
				one.speed = 0.0
				node.visible = true
			continue
		one.speed += 9.8 * delta
		node.position.y -= one.speed * delta
		if node.position.y < one.level:
			node.visible = false
			one.wait = randf_range(2.0, 9.0)
			var away := node.global_position.distance_to(main.player.global_position)
			if away < 12.0:
				burrow.ring(node.global_position)
				main.ears.at("drip%d" % randi_range(0, 3), node.global_position, -13.0)


func wade() -> void:
	var player: Player = main.player
	var p := player.global_position
	if player.grounded and Vector2(p.x - trod.x, p.z - trod.z).length() > 0.75:
		trod = p
		if burrow.water(p - AT) > 0.03:
			burrow.ring(p, 1.6)


func colour_signs() -> void:
	for one: Array in signs:
		var light: Color = burrow.light_at(one[2], power)
		var level := clampf((light.r * 0.3 + light.g * 0.6 + light.b * 0.1) * 2.2, 0.02, 1.0)
		one[0].material_override.set_shader_parameter("shine", level)


func switches(toys: Toys, steel: Material, dark: Material) -> void:
	var box := pinned(0, 4.6, 1.0, 1.2, 0.08)
	switch_at = box.global_position
	var arm := Node3D.new()
	box.add_child(arm)
	Toys.box(box, Vector3(0, 0, -0.01), Vector3(0.22, 0.34, 0.06), dark)
	Toys.box(arm, Vector3(0, 0.1, 0.08), Vector3(0.035, 0.22, 0.035), steel)
	Toys.ball(arm, Vector3(0, 0.22, 0.08), Vector3.ONE * 0.07, toys.paint(Color(0.75, 0.12, 0.1)))
	arm.add_to_group("unbaked")
	toys.add("lamps", 1, 1, func(on: int, loud: bool) -> void:
		arm.rotation.x = 0.0 if on else 0.9
		power = float(on)
		works.power(on == 1)
		RenderingServer.global_shader_parameter_set("deep_power", power)
		colour_signs()
		if loud:
			main.ears.crash("lever", arm.global_position, -4.0))
	toys.shared(switch_at, func() -> String: return "Switch the lamps off" if toys.value("lamps") else "Switch the lamps on", toys.turn.bind("lamps"), 1.8)


func arcade_room(toys: Toys, wood: Material, dark: Material) -> void:
	var room := enter("arcade")
	arcade = Arcade.new()
	arcade.main = main
	arcade.position = Vector3(6.6, 0, 1.45)
	room.add_child(arcade)
	Toys.words(room, "FUN SOCIETY", Vector3(9.5, 2.55, 1.05), 0.010, Color(1.5, 0.42, 0.30))
	scrawl(Vector3(9.5, 2.22, 1.03), 0.0, "closed. come in.", Color(0.9, 0.9, 0.85, 0.7), 0.004)
	cycles = Cycles.new()
	cycles.main = main
	cycles.position = Vector3(8.4, 0, 1.45)
	room.add_child(cycles)
	Toys.box(room, Vector3(11.4, 0.9, 1.45), Vector3(0.72, 1.8, 0.7), toys.paint(Color(0.3, 0.22, 0.4)))
	Toys.box(room, Vector3(11.4, 1.35, 1.81), Vector3(0.52, 0.5, 0.02), dark)
	Toys.solid(room, Vector3(11.4, 0.9, 1.45), Vector3(0.72, 1.8, 0.7))
	scrawl(Vector3(11.4, 1.35, 1.83), 0.0, "A STRANGE GAME.\nTHE ONLY WINNING MOVE\nIS TO SWEEP UP.", Color(0.4, 1.0, 0.5), 0.0017)
	var stand := Vector3(12.9, 0, 1.6)
	Toys.box(room, stand + Vector3(0, 0.45, 0), Vector3(0.8, 0.9, 0.6), toys.paint(Color(0.7, 0.12, 0.1)))
	Toys.box(room, stand + Vector3(0, 1.72, 0), Vector3(0.84, 0.1, 0.64), toys.paint(Color(0.7, 0.12, 0.1)))
	Toys.box(room, stand + Vector3(0, 1.3, 0), Vector3(0.76, 0.74, 0.56), toys.glow(Color(1.0, 0.85, 0.5, 0.12), 1.0))
	Toys.solid(room, stand + Vector3(0, 0.9, 0), Vector3(0.84, 1.8, 0.64))
	for i in 40:
		Toys.ball(room, stand + Vector3(sin(i * 2.4) * 0.3, 0.96 + 0.03 * (i % 5), cos(i * 3.7) * 0.2), Vector3.ONE * 0.06, toys.paint(Color(0.98, 0.92, 0.72)))
	Toys.words(room, "POPCORN", stand + Vector3(0, 0.62, 0.31), 0.004, Color(1.0, 0.9, 0.6))
	toys.spot(room.to_global(stand + Vector3(0, 1.2, 0.2)), "Take some popcorn", popcorn, 1.9)
	for i in 3:
		face(Vector3(13.94, 1.75, 3.2 + i * 0.75), -PI / 2.0)
	sofa(Vector3(7.0, 0, 7.0), PI)
	paper(Vector3(5.02, 1.5, 5.0), PI / 2.0, "House rules. 1: be kind to the machine. 2: whoever loses sweeps. 3: we do not talk about rule 4.")


func face(at: Vector3, turn: float) -> Node3D:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = turn
	here.add_child(node)
	var white: Material = main.toys.paint(Color(0.92, 0.88, 0.80))
	var black: Material = main.toys.paint(Color(0.04, 0.04, 0.04))
	var pink: Material = main.toys.paint(Color(0.85, 0.45, 0.40))
	Toys.ball(node, Vector3.ZERO, Vector3(0.22, 0.31, 0.12), white)
	for side: float in [-1.0, 1.0]:
		Toys.ball(node, Vector3(side * 0.045, 0.045, 0.052), Vector3(0.045, 0.018, 0.012), black)
		var brow := Toys.ball(node, Vector3(side * 0.05, 0.08, 0.05), Vector3(0.06, 0.012, 0.012), black)
		brow.rotation.z = side * 0.25
		Toys.ball(node, Vector3(side * 0.065, -0.02, 0.045), Vector3(0.05, 0.04, 0.02), pink)
		var whisker := Toys.ball(node, Vector3(side * 0.032, -0.052, 0.056), Vector3(0.07, 0.016, 0.014), black)
		whisker.rotation.z = side * 0.35
	Toys.ball(node, Vector3(0, -0.115, 0.05), Vector3(0.014, 0.05, 0.014), black)
	return node


func sofa(at: Vector3, turn: float) -> void:
	var cloth: Material = main.toys.paint(Color(0.34, 0.16, 0.14))
	var node := Node3D.new()
	node.position = at
	node.rotation.y = turn
	here.add_child(node)
	Toys.box(node, Vector3(0, 0.22, 0), Vector3(1.9, 0.44, 0.75), cloth)
	Toys.box(node, Vector3(0, 0.6, -0.34), Vector3(1.9, 0.65, 0.18), cloth)
	for x: float in [-0.98, 0.98]:
		Toys.box(node, Vector3(x, 0.34, 0), Vector3(0.16, 0.66, 0.78), cloth)
	Toys.solid(node, Vector3(0, 0.22, 0), Vector3(1.9, 0.44, 0.75))
	Toys.solid(node, Vector3(0, 0.6, -0.34), Vector3(1.9, 0.65, 0.18))
	for x: float in [-0.5, 0.5]:
		main.dunes.seats.append({"at": node.to_global(Vector3(x, 0.0, 0.08)), "yaw": node.global_rotation.y})


func workshop(toys: Toys, wood: Material, steel: Material) -> void:
	var room := enter("shop")
	Toys.box(room, Vector3(9.0, 1.25, 19.9), Vector3(2.6, 1.7, 0.08), wood)
	for i in 4:
		var at := Vector3(7.95 + i * 0.7, 0.72, 19.72)
		var rod: Node3D = main.rods.make(i, false)
		rod.position = at
		room.add_child(rod)
		for y: float in [0.05, 0.9]:
			Toys.box(room, at + Vector3(0, y, 0.08), Vector3(0.09, 0.03, 0.16), steel)
		toys.spot(room.to_global(at + Vector3(0, 0.5, 0)), "Take the %s rod" % Rods.NAMES[i], main.rods.take.bind(i), 2.0)
	paper(Vector3(6.9, 1.5, 19.98), PI, "Rods, blown by hand. An elegant tool for a more fragile age.")
	paper(Vector3(11.2, 1.5, 19.98), PI, "Click to swing. Two rods that meet sing a note. No duels near the shelves!")
	Toys.box(room, Vector3(5.6, 0.86, 17.0), Vector3(0.7, 0.07, 3.4), wood)
	for z: float in [15.5, 18.5]:
		Toys.box(room, Vector3(5.6, 0.42, z), Vector3(0.6, 0.84, 0.1), wood)
	Toys.solid(room, Vector3(5.6, 0.44, 17.0), Vector3(0.7, 0.89, 3.4))
	for i in 8:
		main.bottles.add_loose(30 + i, room.to_global(Vector3(5.6 + 0.12 * sin(i * 2.1), 0.90, 15.6 + i * 0.4)))
	paper(Vector3(12.98, 1.5, 17.0), -PI / 2.0, "Practice bottles are on the bench. There is no try. There is only glass, or no glass.")


func beam_room(toys: Toys, steel: Material, dark: Material) -> void:
	var room := enter("beam")
	var middle := Vector3(22.5, 0.14, 19.6)
	Toys.tube(room, middle - Vector3(0, 0.08, 0), 1.7, 0.12, steel)
	var step := CylinderShape3D.new()
	step.radius = 1.7
	step.height = 0.12
	var body := Toys.solid(room, middle - Vector3(0, 0.08, 0), Vector3.ONE)
	body.get_child(0).shape = step
	var pale := Color(0.65, 0.85, 1.0)
	for i in 6:
		var way := Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0)) * 1.05
		Toys.tube(room, middle + way, 0.34, 0.03, toys.glow(pale, 1.3))
		Toys.tube(room, middle + way + Vector3(0, 3.98, 0), 0.3, 0.06, toys.glow(pale, 1.0))
	Toys.box(room, Vector3(22.5, 2.1, 22.96), Vector3(5.0, 3.4, 0.06), dark)
	for i in 5:
		Toys.box(room, Vector3(20.5 + i, 2.1, 22.90), Vector3(0.05, 3.4, 0.04), toys.glow(Color(0.35, 0.75, 1.0), 0.45))
	Toys.box(room, Vector3(25.4, 0.5, 16.2), Vector3(1.3, 1.0, 0.5), steel)
	Toys.solid(room, Vector3(25.4, 0.5, 16.2), Vector3(1.3, 1.0, 0.5))
	var bars := [Color(1.0, 0.6, 0.25), Color(0.75, 0.55, 0.95), Color(0.45, 0.65, 1.0), Color(1.0, 0.8, 0.45), Color(0.95, 0.4, 0.35)]
	for i in 12:
		Toys.box(room, Vector3(24.88 + (i % 6) * 0.21, 1.02, 16.1 + 0.16 * (i / 6)), Vector3(0.17, 0.03, 0.11), toys.glow(bars[(i * 3 + i / 6) % 5], 1.1))
	dial = Toys.words(room, "", Vector3(25.4, 1.45, 16.3), 0.0028, Color(1.0, 0.75, 0.4))
	dial.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	toys.add("beam", 0, TARGETS.size() - 1, func(to: int, loud: bool) -> void:
		dial.text = "beam to\n%s" % TARGETS[to][0]
		if loud:
			main.ears.crash("coin", dial.global_position, -8.0))
	dial.text = "beam to\n%s" % TARGETS[0][0]
	toys.shared(room.to_global(Vector3(25.4, 1.05, 16.2)), func() -> String: return "Aim the beam at %s" % TARGETS[(toys.value("beam") + 1) % TARGETS.size()][0], toys.turn.bind("beam"), 2.2)
	main.use.extra.append(func() -> Dictionary:
		if on_pad(main.player.global_position) and not beaming and main.player.state == "ground":
			return {"text": "Energise: everyone on the plate goes to %s" % TARGETS[toys.value("beam")][0], "do": energise}
		return {})
	var shirt := Vector3(18.1, 1.55, 18.0)
	Toys.box(room, shirt, Vector3(0.05, 0.62, 0.5), toys.paint(Color(0.72, 0.08, 0.08)))
	for z: float in [-0.32, 0.32]:
		var sleeve := Toys.box(room, shirt + Vector3(0, 0.12, z), Vector3(0.05, 0.16, 0.3), toys.paint(Color(0.72, 0.08, 0.08)))
		sleeve.rotation.x = signf(z) * 0.5
	paper(Vector3(18.02, 0.95, 18.0), PI / 2.0, "Spare shirt, red. The last man said it was lucky.")
	paper(Vector3(26.98, 1.6, 18.5), -PI / 2.0, "It scatters you and puts you together again. All of you. We counted. Mostly we counted.")


func on_pad(p: Vector3) -> bool:
	return Vector2(p.x - PAD.x, p.z - PAD.z).length() < 1.7 and p.y > -0.5 and p.y < 3.0


func energise() -> void:
	var to: int = main.toys.value("beam")
	main.stones.news.append({"k": "beam", "to": to})
	beam(to)


func beam(to: int) -> void:
	var pale := Color(0.7, 0.88, 1.0)
	main.ears.crash("beam", PAD + Vector3(0, 1, 0), 0.0)
	for one: Dictionary in main.crew.people.values():
		if on_pad(one.body.global_position):
			main.toys.sparkle(one.body.global_position, pale, 90, 1.9, 1.6)
	if on_pad(main.player.global_position) and not beaming and not main.dunes.moving:
		beaming = true
		main.toys.sparkle(main.player.global_position, pale, 90, 1.9, 1.6)
		main.player.held = true
		await get_tree().create_timer(1.5).timeout
		land(to)
		main.feats.mark("beamed", TARGETS[to][0])
		beaming = false
	else:
		await get_tree().create_timer(1.6).timeout
	var goal := ground(to)
	main.toys.sparkle(goal, pale, 90, 1.9, 1.6)
	main.ears.crash("beam", goal + Vector3(0, 1, 0), -4.0)


func ground(to: int) -> Vector3:
	var at: Vector3 = TARGETS[to][1]
	var hit: Dictionary = main.player.cast(at, at - Vector3(0, 6, 0))
	return hit.position if not hit.is_empty() else at


func land(to: int) -> void:
	var there := Dunes.over_there(TARGETS[to][1])
	if there:
		main.dunes.open()
		await get_tree().physics_frame
		await get_tree().physics_frame
	var turn := randf() * TAU
	main.dunes.arrive(there, ground(to) + Vector3(cos(turn), 0, sin(turn)) * 0.45)


func grain_store(toys: Toys, wood: Material) -> void:
	var room := enter("store")
	for one: Array in [[Vector3(18.6, 0.4, 3.6), 0.8], [Vector3(19.6, 0.35, 3.5), 0.7], [Vector3(18.55, 0.3, 4.6), 0.6], [Vector3(23.4, 0.45, 3.6), 0.9], [Vector3(23.5, 0.3, 4.7), 0.6]]:
		Toys.box(room, one[0], Vector3.ONE * one[1], wood)
		Toys.solid(room, one[0], Vector3.ONE * one[1])
	var random := RandomNumberGenerator.new()
	random.seed = 1967
	for i in FURS:
		var node := Node3D.new()
		node.add_to_group("unbaked")
		var x := random.randf_range(19.2, 23.0)
		var z := random.randf_range(4.4, 7.9)
		if i < 6:
			node.position = [Vector3(20.9, 0, 5.6), Vector3(18.6, 0.8, 3.6), Vector3(19.6, 0.7, 3.5), Vector3(23.4, 0.9, 3.6), Vector3(18.55, 0.6, 4.6), Vector3(23.5, 0.6, 4.7)][i]
		else:
			node.position = Vector3(x, 0, z) if i < 20 else Vector3(20.2 + (i - 20) * 0.32, 0, 9.3 + (i - 20) * 0.35)
		var size := random.randf_range(0.26, 0.40)
		var tone: Color = [Color(0.40, 0.26, 0.14), Color(0.62, 0.52, 0.40), Color(0.20, 0.14, 0.11), Color(0.50, 0.34, 0.20)][i % 4]
		var fur := toys.paint(tone)
		Toys.ball(node, Vector3(0, size * 0.42, 0), Vector3(size, size * 0.85, size), fur)
		for k in 14:
			var a := k * 2.4
			var tuft := Toys.ball(node, Vector3(cos(a) * size * 0.42, size * (0.25 + 0.4 * (k % 3) / 2.0), sin(a) * size * 0.42), Vector3(size * 0.34, size * 0.26, size * 0.34), fur)
			tuft.rotation.y = a
		node.visible = i < 2
		room.add_child(node)
		furs.append(node)
		toys.shared(node, func() -> String: return "Stroke the furball" if node.visible else "", stroke.bind(i), 2.0)
	toys.add("furs", 2, FURS, func(many: int, loud: bool) -> void:
		for i in furs.size():
			if furs[i].visible != (i < many):
				furs[i].visible = i < many
				if loud:
					main.ears.at("squeak", furs[i].global_position, -8.0))
	var lever := Vector3(18.05, 1.3, 7.6)
	Toys.box(room, lever, Vector3(0.06, 0.3, 0.2), toys.paint(Color(0.2, 0.2, 0.2)))
	Toys.box(room, lever + Vector3(0.08, 0.04, 0), Vector3(0.14, 0.05, 0.05), toys.paint(Color(0.8, 0.65, 0.1)))
	toys.spot(room.to_global(lever), func() -> String: return "Give them all away, but two" if toys.value("furs") > 2 else "", func() -> void:
		toys.put("furs", 2)
		main.ears.crash("lever", room.to_global(lever), -2.0)
		main.hud.announce("They went to good homes. Two stayed."), 1.9)
	paper(Vector3(18.02, 1.75, 6.4), PI / 2.0, "They are no trouble. Do NOT stroke them. Do NOT feed them. There were two on Monday.")


func stroke(i: int) -> void:
	main.ears.at("purr", furs[i].global_position, -2.0)
	furs[i].scale = Vector3(1.25, 0.8, 1.25)
	main.feats.count("strokes")
	var many: int = main.toys.value("furs")
	if many < FURS:
		main.toys.put("furs", many + 1)
	else:
		main.hud.announce("The grain is all gone, and they are all very happy.")
		main.feats.mark("eggs", "furs")


func museum(toys: Toys, wood: Material) -> void:
	var room := enter("museum")
	var places: Array[Vector3] = []
	for row in 2:
		var y := 0.95 + row * 0.62
		Toys.box(room, Vector3(34.0, y - 0.03, 2.24), Vector3(5.6, 0.05, 0.44), wood)
		for i in 6:
			places.append(Vector3(31.6 + i * 0.96, y, 2.24))
	for x: float in [31.15, 34.0, 36.85]:
		Toys.box(room, Vector3(x, 0.95, 2.1), Vector3(0.06, 1.9, 0.16), wood)
	Toys.solid(room, Vector3(34.0, 0.9, 2.2), Vector3(5.7, 1.8, 0.4))
	Toys.words(room, "The Little Museum of Glass Animals", Vector3(34.0, 2.55, 2.03), 0.0042, Color(1.0, 0.88, 0.6))
	var sign := Toys.words(room, "", Vector3(34.0, 2.27, 2.03), 0.0034, Color(1.0, 0.95, 0.8))
	main.animals.set_out(places, room, sign)
	paper(Vector3(37.98, 1.5, 5.0), -PI / 2.0, "Twelve animals got out. Woods, roofs, dunes, and two never left the tunnel. Look at an empty place and press E for a hint.")
	Toys.box(room, Vector3(34.0, 0.22, 6.4), Vector3(1.8, 0.44, 0.45), wood)
	Toys.solid(room, Vector3(34.0, 0.22, 6.4), Vector3(1.8, 0.44, 0.45))
	for x: float in [33.6, 34.4]:
		main.dunes.seats.append({"at": room.to_global(Vector3(x, 0, 6.4)), "yaw": PI + room.rotation.y})


func secret(toys: Toys, wood: Material, dark: Material, steel: Material) -> void:
	var room := enter("secret")
	slab = Toys.solid(room, Vector3(32.0, 1.05, 13.1), Vector3(2.0, 2.1, 0.2))
	var wall := Toys.box(slab, Vector3.ZERO, Vector3(2.0, 2.1, 0.2), skin("brick"))
	var brick := Toys.box(slab, Vector3(0.52, 0.18, -0.13), Vector3(0.23, 0.075, 0.09), toys.paint(Color(0.60, 0.33, 0.24)))
	toys.add("wall", 0, 1, func(open: int, loud: bool) -> void:
		var goal := -1.08 if open else 1.05
		if loud:
			main.ears.crash("grind", room.to_global(Vector3(32.0, 1.0, 13.0)), 0.0)
			brick.position.z = -0.08
			var slide := create_tween()
			slide.tween_property(slab, "position:y", goal, 2.3).set_trans(Tween.TRANS_SINE)
		else:
			slab.position.y = goal)
	toys.spot(room.to_global(Vector3(32.52, 1.23, 12.95)), func() -> String: return "" if toys.value("wall") else "Push the loose brick", push, 1.9)
	var desk := Vector3(31.4, 0, 21.4)
	Toys.box(room, desk + Vector3(0, 0.74, 0), Vector3(1.6, 0.05, 0.7), wood)
	for x: float in [-0.74, 0.74]:
		Toys.box(room, desk + Vector3(x, 0.37, 0), Vector3(0.05, 0.74, 0.66), wood)
	Toys.solid(room, desk + Vector3(0, 0.38, 0), Vector3(1.6, 0.77, 0.7))
	Toys.box(room, desk + Vector3(0, 1.05, 0.08), Vector3(0.62, 0.52, 0.5), toys.paint(Color(0.62, 0.58, 0.48)))
	Toys.box(room, desk + Vector3(0, 1.06, -0.175), Vector3(0.52, 0.41, 0.01), toys.glow(Color(0.02, 0.07, 0.035), 1.0))
	Toys.box(room, desk + Vector3(0, 0.785, -0.24), Vector3(0.5, 0.03, 0.17), toys.paint(Color(0.5, 0.47, 0.4)))
	screen = Toys.words(room, LINES[0], desk + Vector3(0, 1.06, -0.183), 0.00068, Color(0.45, 1.7, 0.65), 0.0)
	screen.rotation.y = PI
	mask = face(Vector3(31.4, 1.85, 21.93), PI)
	toys.add("root", 0, LINES.size() - 1, func(line: int, loud: bool) -> void:
		typed = 0.0 if loud else 1000.0
		if loud:
			main.ears.crash("keys", screen.global_position, -4.0)
			if line == LINES.size() - 2:
				brown = 6.0)
	toys.spot(room.to_global(desk + Vector3(0, 1.05, -0.2)), "Type", type, 1.9)
	Toys.box(room, Vector3(29.0, 0.4, 18.3), Vector3(0.8, 0.8, 0.8), wood)
	Toys.solid(room, Vector3(29.0, 0.4, 18.3), Vector3(0.8, 0.8, 0.8))
	Toys.tube(room, Vector3(29.0, 0.82, 18.3), 0.24, 0.02, toys.paint(Color(0.85, 0.85, 0.82)))
	Toys.tube(room, Vector3(29.0, 0.9, 18.3), 0.18, 0.14, toys.paint(Color(0.24, 0.12, 0.07)))
	Toys.tube(room, Vector3(29.0, 0.975, 18.3), 0.18, 0.015, toys.paint(Color(0.95, 0.90, 0.85)))
	Toys.ball(room, Vector3(29.0, 1.0, 18.3), Vector3.ONE * 0.05, toys.paint(Color(0.8, 0.08, 0.08)))
	toys.spot(room.to_global(Vector3(29.0, 0.95, 18.3)), "Taste the cake", func() -> void:
		main.hud.announce("It is real. Somebody owes somebody an apology.")
		main.ears.at("squeak", room.to_global(Vector3(29.0, 0.95, 18.3)), -14.0)
		main.feats.mark("eggs", "cake"), 1.9)
	for i in 6:
		Toys.box(room, Vector3(28.35, 0.35 + i * 0.33, 20.6), Vector3(0.6, 0.27, 0.8), steel)
		for k in 5:
			Toys.box(room, Vector3(28.66, 0.35 + i * 0.33, 20.35 + k * 0.1), Vector3(0.01, 0.03, 0.03), toys.glow([Color(0.3, 1.0, 0.4), Color(1.0, 0.6, 0.2)][(i * k) % 2], 1.6))
	Toys.solid(room, Vector3(28.35, 1.1, 20.6), Vector3(0.6, 2.2, 0.8))
	var back := Vector3(28.38, 0.98, 21.0)
	var plate := Toys.box(room, back, Vector3(0.09, 0.09, 0.012), dark)
	var knob := Toys.tube(room, back + Vector3(0, 0, 0.012), 0.019, 0.02, toys.glow(Color(0.85, 0.12, 0.10), 0.9))
	knob.rotation.x = PI / 2.0
	for node: Node3D in [plate, knob]:
		node.add_to_group("unbaked")
	toys.spot(room.to_global(back), func() -> String: return "Press the hidden button" if room.to_local(main.player.global_position).z > back.z else "", swap.bind(knob), 1.5)


func frozen() -> void:
	var room := pinned(5, 17.0, 1.0, 0.0, 0.10)
	var metal: Material = main.toys.paint(Color(0.21, 0.21, 0.22))
	var at := Vector3.ZERO
	Toys.box(room, at + Vector3(0, 1.0, 0.02), Vector3(0.95, 1.95, 0.12), metal)
	Toys.box(room, at + Vector3(0, 1.0, 0.0), Vector3(1.12, 2.08, 0.1), main.toys.paint(Color(0.10, 0.10, 0.11)))
	for i in 4:
		Toys.box(room, at + Vector3(0.52, 0.7 + i * 0.16, 0.055), Vector3(0.05, 0.08, 0.02), main.toys.glow([Color(1.0, 0.3, 0.2), Color(0.4, 1.0, 0.5)][i % 2], 1.3))
	var body := Body.new({"wears": ["Hair"]})
	body.position = at + Vector3(0, 0.12, 0.13)
	room.add_child(body)
	body.figure.coat(metal)
	body.parts["UpperArmL"].rotation = Vector3(-1.0, 0, 0.35)
	body.parts["UpperArmR"].rotation = Vector3(-0.8, 0, -0.35)
	body.parts["ForeArmL"].rotation = Vector3(-0.7, 0, 0)
	body.parts["ForeArmR"].rotation = Vector3(-0.9, 0, 0)
	body.parts["Head"].rotation = Vector3(0.05, 0.15, 0)
	body.hold()
	paper(Vector3(0.95, 1.3, 0.04), 0.0, "Glazed smuggler, 1983. Collector's item. Property of a very large customer. Do not thaw.")
	main.toys.spot(room.to_global(Vector3(0, 1.4, 0.1)), "Knock on it", func() -> void:
		main.ears.knock("metal", room.to_global(Vector3(0, 1.4, 0.2)), 5.0)
		main.hud.announce("Hollow. Did something say \"I know\"?")
		main.feats.mark("eggs", "frozen"), 1.9)


func swap(knob: Node3D) -> void:
	main.settings.put("woman", not main.settings.values.woman)
	main.ears.at("squeak", knob.global_position, -10.0)
	main.toys.sparkle(main.player.global_position + Vector3(0, 1.0, 0), Color(1.0, 0.75, 0.45), 40, 0.7, 1.0)
	main.hud.announce("Something clicks, and you feel like a new person.")
	main.feats.mark("eggs", "button")


func push() -> void:
	main.toys.put("wall", 1)
	main.hud.announce("Something heavy moves.")
	main.feats.mark("eggs", "wall")
	main.feats.mark("walls", "wall")


func type() -> void:
	main.toys.turn("root")
	if main.toys.value("root") == LINES.size() - 1:
		main.feats.mark("eggs", "root")


func popcorn() -> void:
	main.ears.at("ball", rooms.arcade.to_global(Vector3(12.9, 1.2, 1.7)), -16.0)
	main.toys.sparkle(rooms.arcade.to_global(Vector3(12.9, 1.0, 2.0)), Color(0.6, 0.5, 0.3), 16, 0.5, 0.7)
	main.hud.announce(["Salty.", "Still warm. Who made it?", "Sweet. That one was sweet.", "You could do this all day."].pick_random())
	main.feats.mark("eggs", "popcorn")


func hatch() -> void:
	for i in 3:
		await get_tree().physics_frame
	var toys: Toys = main.toys
	var steel := Relics.metal(Color(0.20, 0.17, 0.13), 0.8)
	var stone := toys.paint(Color(0.10, 0.11, 0.08))
	var black := toys.paint(Color(0.01, 0.01, 0.01))
	for n in 2:
		var one: Array = [[HATCH, "Climb down", "west", 0.4], [TRAP, "Climb down", "east", 0.0]][n]
		var hit: Dictionary = main.player.cast(one[0] + Vector3(0, 2.4, 0), one[0] - Vector3(0, 4, 0))
		var node := Node3D.new()
		node.position = hit.position if not hit.is_empty() else one[0]
		node.rotation.y = one[3]
		hatches.add_child(node)
		lids.append(node.position)
		var pit := Node3D.new()
		node.add_child(pit)
		for side: Array in [[Vector3(0, 0.0, -0.52), Vector3(1.2, 0.14, 0.14)], [Vector3(0, 0.0, 0.52), Vector3(1.2, 0.14, 0.14)], [Vector3(-0.52, 0.0, 0), Vector3(0.14, 0.14, 0.9)], [Vector3(0.52, 0.0, 0), Vector3(0.14, 0.14, 0.9)]]:
			Toys.box(pit, side[0], side[1], stone)
		Toys.box(pit, Vector3(0, 0.03, 0), Vector3(0.95, 0.02, 0.95), black)
		for i in 3:
			Toys.box(pit, Vector3(-0.42, 0.06, -0.18 + i * 0.18), Vector3(0.06, 0.03, 0.03), steel)
		var lid := Toys.box(pit, Vector3(0.93, 0.36, 0), Vector3(0.96, 0.05, 0.96), steel)
		lid.rotation.z = 1.15
		var wheel := Toys.tube(lid, Vector3(0, 0.05, 0), 0.17, 0.03, steel)
		wheel.rotation.y = 0.3
		var cover := litter(node.position, n)
		var key := "hatch_%d" % n
		open_for.append(0.0)
		toys.add(key, 0, 1, func(value: int, loud: bool) -> void:
			pit.visible = value == 1
			cover.visible = value == 0
			open_for[n] = OPEN if value else 0.0
			if loud:
				main.ears.crash("hatch", node.position, -8.0))
		toys.all[key].change.call(0, false)
		toys.spot(node.position + Vector3(0, 0.15, 0), func() -> String: return one[1] if toys.value(key) else "", travel.bind(one[2]), 2.0)
		toys.spot(node.position + Vector3(0, 0.15, 0), func() -> String: return "" if toys.value(key) else "Push the leaves aside", func() -> void: toys.put(key, 1), 1.45)


func litter(at: Vector3, n: int) -> Node3D:
	var woods: Woods = main.look.woods
	var random := RandomNumberGenerator.new()
	random.seed = 60 + n
	var out := Node3D.new()
	hatches.add_child(out)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var point := func(ring: int, k: int) -> Vector3:
		var far := ring * 0.32 * (1.0 + 0.16 * sin(k * 1.9 + n))
		var x := at.x + cos(TAU * k / 14.0) * far
		var z := at.z + sin(TAU * k / 14.0) * far
		return Vector3(x, woods.height(x, -z) + 0.13 * (1.0 - smoothstep(0.7, 1.9, far)) - (0.05 if ring == 6 else 0.0), z)
	for ring in 6:
		for k in 14:
			var p: Array = [point.call(ring, k), point.call(ring + 1, k), point.call(ring + 1, k + 1), point.call(ring, k + 1)]
			for c: int in [0, 1, 2, 0, 2, 3]:
				tool.set_uv(Vector2(p[c].x, p[c].z) / 3.0)
				tool.set_color(Color(0.30, 0.24, 0.17))
				tool.add_vertex(p[c])
	tool.generate_normals()
	put(tool, out, woods.floor_material)
	tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var a := i * 2.4
		var far := 0.25 + 0.14 * i
		var foot := at + Vector3(cos(a) * far, 0.10, sin(a) * far)
		for k in 3:
			woods.card(tool, foot + Vector3(0, 0.26, 0), Basis(Vector3.UP, a + k * PI / 3.0) * Basis(Vector3.RIGHT, 0.25), 0.95, 0.62, Color(0.62, 0.66, 0.5) * random.randf_range(0.75, 1.0))
	put(tool, out, woods.fern)
	tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var way := Vector3(cos(0.7 + n), 0, sin(0.7 + n))
	var side := Vector3(-way.z, 0, way.x)
	var spine: Array = [-2.3, 0.1, 2.6].map(func(t: float) -> Vector3:
		var p: Vector3 = at + side * 1.35 + way * t
		return Vector3(p.x, woods.height(p.x, -p.z) + 0.18, p.z))
	woods.limb(tool, spine, 0.34, 0.22, 8, false)
	tool.generate_normals()
	put(tool, hatches, woods.bark)
	return out


func put(tool: SurfaceTool, to: Node3D, material: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(node)


func on_lid(p: Vector3) -> bool:
	return lids.any(func(one: Vector3) -> bool: return one.distance_to(p) < 0.85)


func travel(to: String) -> void:
	var dunes: Dunes = main.dunes
	if dunes.moving:
		return
	dunes.moving = true
	main.player.held = true
	main.ears.crash("hatch", main.player.global_position + Vector3(0, 1, 0), -4.0)
	dunes.curtain.visible = true
	var fade := create_tween()
	fade.tween_property(dunes.curtain, "modulate:a", 1.0, 0.45)
	await fade.finished
	match to:
		"west":
			arrive(WEST, -2.3)
		"east":
			arrive(EAST, 2.4)
		"woods":
			main.toys.put("hatch_0", 1)
			dunes.arrive(false, lids[0] + Vector3(-1.3, 0, 0.3), PI / 2.0)
		"south":
			main.toys.put("hatch_1", 1)
			dunes.arrive(false, lids[1] + Vector3(-1.2, 0, 0), PI / 2.0)
	for i in 3:
		await get_tree().physics_frame
	fade = create_tween()
	fade.tween_property(dunes.curtain, "modulate:a", 0.0, 0.8)
	dunes.moving = false
	await fade.finished
	if not dunes.moving:
		dunes.curtain.visible = false


func step_through(at: Vector3, yaw: float) -> void:
	var dunes: Dunes = main.dunes
	if dunes.moving:
		return
	dunes.moving = true
	main.player.held = true
	dunes.curtain.visible = true
	var fade := create_tween()
	fade.tween_property(dunes.curtain, "modulate:a", 1.0, 0.4)
	await fade.finished
	arrive(at, yaw)
	for i in 3:
		await get_tree().physics_frame
	fade = create_tween()
	fade.tween_property(dunes.curtain, "modulate:a", 0.0, 0.8)
	dunes.moving = false
	await fade.finished
	if not dunes.moving:
		dunes.curtain.visible = false


func arrive(at: Vector3, yaw: float) -> void:
	var player: Player = main.player
	player.trail.clear()
	player.velocity = Vector3.ZERO
	player.edge = Rect2(AT.x + 0.3, 0.3, 65.4, 53.4)
	player.home = WEST
	main.dunes.dress(false)
	dress(true)
	player.place(at, yaw)
	if main.mate and main.mate.follows and main.mate.whom.is_empty():
		main.mate.jump(at + Vector3(0, 0, 0.9))
	main.hud.announce("The old tunnel. F is the lamp.")
	main.lessons.did("tunnel")
	main.feats.mark("tunnels", "tunnel")


func dress(on: bool) -> void:
	map.visible = on
	if on:
		main.look.visible = false
		main.look.sun.visible = false
		main.hunt.visible = false
		main.glass.visible = false
		main.player.camera.environment = air
		main.player.camera.far = 80.0


func place_of(p: Vector3) -> String:
	return burrow.name_of(p - AT)


func _process(delta: float) -> void:
	time += delta
	for n in open_for.size():
		if open_for[n] > 0.0 and lids[n].distance_to(main.player.global_position) > 6.0:
			open_for[n] -= delta
			if open_for[n] <= 0.0:
				main.toys.all["hatch_%d" % n].value = 0
				main.toys.all["hatch_%d" % n].change.call(0, false)
	if not map.visible:
		return
	air.glow_enabled = main.quality.now.shine > 0
	fog.set_shader_parameter("steps", [3, 6, 10, 16][main.quality.now.air])
	if signs and signs[0][0].has_meta("dim") == false:
		signs[0][0].set_meta("dim", true)
		colour_signs()
	fall(delta)
	wade()
	typed += delta * 60.0
	screen.text = LINES[main.toys.value("root")].left(int(typed))
	brown = maxf(0.0, brown - delta)
	var dip := 1.0 - 0.10 * smoothstep(0.93, 1.0, sin(time * 0.7) * sin(time * 1.9 + 1.0)) * absf(sin(time * 31.0))
	if brown > 0.0:
		dip = 0.12 + 0.88 * absf(sin(time * 9.0)) if brown > 1.0 else 1.0 - brown
	RenderingServer.global_shader_parameter_set("deep_power", power * dip)
	fire.light_energy = 0.45 + 0.20 * sin(time * 7.3) * sin(time * 3.1 + 1.0) + 0.10 * sin(time * 17.0)
	mask.position.x = 31.4 + (0.05 * sin(time * 30.0) if brown > 1.0 else 0.0)
	for i in furs.size():
		if furs[i].visible:
			var breath := 1.0 + 0.05 * sin(time * 3.0 + i * 1.7)
			furs[i].scale = furs[i].scale.lerp(Vector3(breath, 2.0 - breath, breath), 1.0 - exp(-delta * 5.0))
