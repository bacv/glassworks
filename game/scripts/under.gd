class_name Under
extends Node3D

const AT := Vector3(-600, 0, 0)
const SIDE := -400.0
const HATCH := Vector3(-65, 0, -72)
const TRAP := Vector3(70.0, 0, 50.0)
const WEST := AT + Vector3(1.6, 0.05, 11.5)
const EAST := AT + Vector3(44.4, 0.05, 11.5)
const PAD := AT + Vector3(22.5, 0.14, 19.6)
const NEAR := 1.9
const ROOMS := [
	[Rect2i(2, 10, 42, 3), 2.6, "corridor", "tunnel"],
	[Rect2i(0, 10, 3, 3), 5.5, "shaft under the west woods", "shaft"],
	[Rect2i(43, 10, 3, 3), 4.6, "shaft under the south woods", "shaft"],
	[Rect2i(5, 1, 9, 8), 3.2, "arcade", "arcade"],
	[Rect2i(5, 14, 8, 6), 2.8, "rod workshop", "shop"],
	[Rect2i(18, 14, 9, 9), 4.2, "beam room", "grid"],
	[Rect2i(18, 3, 6, 6), 2.6, "grain store", "store"],
	[Rect2i(30, 2, 8, 7), 3.4, "little museum", "museum"],
	[Rect2i(28, 17, 7, 5), 2.5, "room behind the wall", "secret"],
	[Rect2i(31, 14, 2, 3), 2.2, "room behind the wall", "secret"],
	[Rect2i(14, 13, 3, 11), 2.8, "mine line", "rock"],
	[Rect2i(37, 13, 3, 11), 2.8, "mine line", "rock"],
	[Rect2i(14, 24, 26, 8), 5.5, "crystal cave", "rock"],
	[Rect2i(9, 9, 2, 1), 2.1, "", "door"],
	[Rect2i(8, 13, 2, 1), 2.1, "", "door"],
	[Rect2i(21, 13, 2, 1), 2.1, "", "door"],
	[Rect2i(20, 9, 2, 1), 2.1, "", "door"],
	[Rect2i(33, 9, 2, 1), 2.1, "", "door"],
	[Rect2i(31, 13, 2, 1), 2.1, "", "door"],
]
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

var main: Node3D
var map: Node3D
var hatches: Node3D
var air: Environment
var work: Masonry
var faces := PackedVector3Array()
var mesh: NavigationMesh
var lamps: Array[OmniLight3D] = []
var bulbs: Array[MeshInstance3D] = []
var slab: StaticBody3D
var screen: Label3D
var mask: Node3D
var furs: Array[Node3D] = []
var dial: Label3D
var beaming := false
var time := 0.0
var brown := 0.0
var shadow_in := 0.0
var typed := 1000.0
var arcade: Arcade
var cycles: Cycles
var cave: Cave


static func below(p: Vector3) -> bool:
	return p.x < SIDE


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
	air.ambient_light_color = Color(0.36, 0.40, 0.48)
	air.ambient_light_energy = 0.10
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
	work = Masonry.new(ROOMS)
	work.put_up(map)
	faces = work.faces
	trim()


func trim() -> void:
	var toys: Toys = main.toys
	var steel := toys.paint(Color(0.24, 0.27, 0.27))
	var rust := toys.paint(Color(0.42, 0.25, 0.16))
	var prop := toys.paint(Color(0.34, 0.25, 0.16))
	var dark := toys.paint(Color(0.10, 0.10, 0.11))
	var cream := toys.paint(Color(0.62, 0.58, 0.46))
	var brick := work.skin("brick")
	for x: float in [4.6, 7.3, 12.6, 17.6, 19.4, 24.2, 27.2, 30.2, 35.8, 40.6]:
		work.arch(map, x, 11.5, 1.5, brick)
	for z: float in [10.012, 12.988]:
		for run: Array in ([[3.0, 9.0], [11.0, 20.0], [22.0, 33.0], [35.0, 43.0]] if z < 11.0 else [[3.0, 8.0], [10.0, 14.0], [17.0, 21.0], [23.0, 31.0], [33.0, 37.0], [40.0, 43.0]]):
			Toys.box(map, Vector3((run[0] + run[1]) / 2.0, Masonry.LOW + 0.02, z), Vector3(run[1] - run[0], 0.05, 0.02), cream)
			Toys.box(map, Vector3((run[0] + run[1]) / 2.0, 0.08, z), Vector3(run[1] - run[0], 0.16, 0.05), dark)
	for room: Array in ROOMS:
		if room[3] == "door" and room[0].position.x != 31:
			work.frame(map, room[0], room[1], steel, true)
	for z: float in [12.72, 12.80, 12.88]:
		var cable := Toys.tube(map, Vector3(23.0, 2.16 - (z - 12.72) * 0.9, z), 0.018, 40.0, dark)
		cable.rotation.z = PI / 2.0
	for z: float in range(15, 24, 3).map(func(v: int) -> float: return float(v)):
		for x: float in [14.0, 37.0]:
			timbers(Vector3(x + 1.5, 0, z), 1.42, 2.62, prop, 0.0)
	for x: float in [19.0, 26.5, 34.0]:
		timbers(Vector3(x, 0, 27.8), 1.75, 3.4, prop, PI / 2.0)
	for beam in 5:
		Toys.box(map, Vector3(9.0, 2.70, 14.6 + beam * 1.2), Vector3(8.0, 0.18, 0.16), prop)
	for beam in 4:
		Toys.box(map, Vector3(21.0, 2.5, 3.6 + beam * 1.6), Vector3(6.0, 0.18, 0.16), prop)
	Toys.box(map, Vector3(34.0, 2.92, 2.03), Vector3(8.0, 0.07, 0.06), toys.paint(Color(0.45, 0.32, 0.20)))
	Toys.box(map, Vector3(34.0, 0.012, 6.4), Vector3(3.6, 0.02, 2.4), toys.paint(Color(0.42, 0.12, 0.12)))
	Toys.box(map, Vector3(34.0, 0.016, 6.4), Vector3(3.2, 0.02, 2.0), toys.paint(Color(0.50, 0.17, 0.15)))
	var cyan := toys.glow(Color(0.25, 0.85, 1.0), 1.7)
	var pink := toys.glow(Color(1.0, 0.25, 0.65), 1.7)
	for one: Array in [[Vector3(9.5, 3.06, 1.05), Vector3(8.8, 0.04, 0.04), pink], [Vector3(5.05, 3.06, 5.0), Vector3(0.04, 0.04, 7.8), cyan], [Vector3(13.95, 3.06, 5.0), Vector3(0.04, 0.04, 7.8), cyan], [Vector3(9.5, 3.06, 8.95), Vector3(8.8, 0.04, 0.04), pink]]:
		Toys.box(map, one[0], one[1], one[2])
	for one: Array in [[Vector3(22.5, 4.12, 14.06), Vector3(8.8, 0.05, 0.05)], [Vector3(22.5, 4.12, 22.94), Vector3(8.8, 0.05, 0.05)], [Vector3(18.06, 4.12, 18.5), Vector3(0.05, 0.05, 8.8)], [Vector3(26.94, 4.12, 18.5), Vector3(0.05, 0.05, 8.8)]]:
		Toys.box(map, one[0], one[1], cyan)
	var random := RandomNumberGenerator.new()
	random.seed = 1888
	for i in 60:
		var place: Array = [[3.2, 13.8, 10.12, 10.45], [17.4, 30.5, 12.55, 12.86], [14.3, 14.6, 14.0, 23.5], [39.3, 39.7, 14.0, 23.5], [15.0, 39.0, 31.0, 31.8], [17.5, 36.5, 24.3, 25.0]][i % 6]
		var size := random.randf_range(0.05, 0.2) * (1.8 if i % 6 > 3 else 1.0)
		var stone := Toys.ball(map, Vector3(random.randf_range(place[0], place[1]), size * 0.25, random.randf_range(place[2], place[3])), Vector3(size, size * 0.7, size * random.randf_range(0.7, 1.3)), work.skin("rock") if i % 6 > 1 else work.skin("brick"))
		stone.rotation = Vector3(random.randf(), random.randf() * TAU, random.randf())
	for one: Array in [[Vector3(12.4, 0, 12.55), 0.27, 0.86, Color(0.16, 0.28, 0.30)], [Vector3(26.3, 0, 10.5), 0.27, 0.86, Color(0.36, 0.20, 0.12)], [Vector3(26.9, 0, 10.42), 0.27, 0.86, Color(0.30, 0.30, 0.22)], [Vector3(12.5, 0, 19.4), 0.27, 0.86, Color(0.16, 0.28, 0.30)]]:
		Toys.tube(map, one[0] + Vector3(0, one[2] / 2.0, 0), one[1], one[2], toys.paint(one[3]))
		for y: float in [0.03, 0.3, 0.58, 0.84]:
			Toys.tube(map, one[0] + Vector3(0, y, 0), one[1] + 0.012, 0.03, rust)
		Toys.solid(map, one[0] + Vector3(0, one[2] / 2.0, 0), Vector3(one[1] * 1.7, one[2], one[1] * 1.7))
	for one: Array in [[Vector3(6.4, 1.72, 10.02), 0.0, "ARCADE  >"], [Vector3(6.0, 1.72, 12.98), PI, "<  WORKSHOP"], [Vector3(18.6, 1.72, 10.02), 0.0, "GRAIN  >"], [Vector3(19.6, 1.72, 12.98), PI, "<  THE GRID"], [Vector3(31.4, 1.72, 10.02), 0.0, "MUSEUM  >"], [Vector3(41.0, 1.92, 10.02), 0.0, "SOUTH WOODS  >"], [Vector3(4.2, 1.92, 10.02), 0.0, "<  WEST WOODS"]]:
		var sign := scrawl(one[0], one[1], one[2], Color(0.92, 0.88, 0.74, 0.85), 0.0036)
		sign.outline_size = 0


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


func paths() -> NavigationMesh:
	if mesh:
		return mesh
	mesh = NavigationMesh.new()
	mesh.cell_size = 0.15
	mesh.cell_height = 0.05
	mesh.agent_radius = 0.3
	mesh.agent_height = 1.8
	mesh.agent_max_climb = 0.3
	var source := NavigationMeshSourceGeometryData3D.new()
	source.add_faces(faces, Transform3D())
	for body: StaticBody3D in map.find_children("*", "StaticBody3D", true, false):
		var form: Shape3D = body.get_child(0).shape
		if form is BoxShape3D and body != slab:
			var block := BoxMesh.new()
			block.size = form.size
			source.add_mesh(block, map.global_transform.affine_inverse() * body.global_transform)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	return mesh


func light(at: Vector3, colour: Color, energy: float, far: float, bulb := true) -> void:
	var one := Toys.lamp(map, at, colour, energy, far)
	one.shadow_enabled = true
	one.shadow_bias = 0.06
	one.set_meta("energy", energy)
	lamps.append(one)
	if bulb:
		var cage := Toys.box(map, at + Vector3(0, 0.12, 0), Vector3(0.12, 0.05, 0.34), main.toys.glow(colour, 1.7))
		bulbs.append(cage)
		Toys.box(map, at + Vector3(0, 0.165, 0), Vector3(0.18, 0.04, 0.4), main.toys.paint(Color(0.2, 0.2, 0.2)))


func paper(at: Vector3, turn: float, text: String, wide := 0.42, tone := Color(0.86, 0.82, 0.68)) -> void:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = turn
	map.add_child(node)
	var size: Vector2 = main.hunt.write(node, text, Vector3(0, 0, 0.012), wide, 0.0012, Color(0.12, 0.10, 0.10))
	main.hunt.board(node, Vector3(0, 0, 0), Vector3(wide + 0.08, size.y + 0.09, 0.01), tone)


func scrawl(at: Vector3, turn: float, text: String, tone: Color, pixel := 0.006, tilt := 0.0) -> Label3D:
	var node := Toys.words(map, text, at, pixel, tone)
	node.shaded = true
	node.rotation = Vector3(0, turn, tilt)
	return node


func furnish() -> void:
	var toys: Toys = main.toys
	var steel := toys.paint(Color(0.30, 0.31, 0.33))
	var rust := toys.paint(Color(0.42, 0.25, 0.16))
	var wood := work.skin("plank")
	var dark := toys.paint(Color(0.13, 0.13, 0.14))
	var warm := Color(1.0, 0.82, 0.60)
	for x: float in [7.0, 15.5, 24.5, 32.0, 39.5]:
		light(Vector3(x, 2.72, 11.5), warm, 2.6, 8.5)
	for z: float in [16.0, 21.0]:
		light(Vector3(15.5, 2.4, z), warm, 1.5, 6.5)
		light(Vector3(38.5, 2.4, z), warm, 1.5, 6.5)
	light(Vector3(7.6, 3.0, 4.6), Color(1.0, 0.35, 0.70), 2.2, 7.5)
	light(Vector3(11.8, 3.0, 5.4), Color(0.35, 0.80, 1.0), 2.0, 7.5)
	light(Vector3(9.0, 2.45, 17.0), warm, 2.4, 7.5)
	light(Vector3(22.5, 3.9, 17.0), Color(0.45, 0.82, 1.0), 2.6, 9.5)
	light(Vector3(21.0, 2.3, 6.2), warm, 2.2, 7.0)
	light(Vector3(34.0, 3.2, 5.8), Color(1.0, 0.88, 0.70), 2.6, 8.0)
	light(Vector3(31.4, 2.26, 19.6), Color(0.45, 1.0, 0.62), 0.9, 6.0)
	light(Vector3(1.4, 5.0, 11.5), Color(0.62, 0.82, 0.70), 2.8, 7.5, false)
	light(Vector3(44.6, 4.2, 11.5), Color(1.0, 0.86, 0.62), 2.0, 7.0, false)
	for z: float in [10.22, 10.42]:
		var pipe := Toys.tube(map, Vector3(23.0, 2.38, z), 0.06, 40.0, rust if z < 10.3 else steel)
		pipe.rotation.z = PI / 2.0
	for shaft: Array in [[Vector3(0.14, 0, 11.5), 5.5, 1.0], [Vector3(45.86, 0, 11.5), 4.6, -1.0]]:
		for side: float in [-0.24, 0.24]:
			Toys.box(map, shaft[0] + Vector3(0, shaft[1] / 2.0, side), Vector3(0.05, shaft[1], 0.05), steel)
		for i in int(shaft[1] / 0.3):
			Toys.box(map, shaft[0] + Vector3(0, 0.25 + i * 0.3, 0), Vector3(0.04, 0.04, 0.48), steel)
	toys.spot(AT + Vector3(0.2, 1.3, 11.5), "Climb up to the west woods", travel.bind("woods"))
	toys.spot(AT + Vector3(45.8, 1.3, 11.5), "Climb up to the south woods", travel.bind("south"))
	scrawl(Vector3(15.0, 0.85, 10.02), 0.0, "hello, friend", Color(0.9, 0.9, 0.85, 0.85), 0.007, 0.05)
	scrawl(Vector3(29.6, 1.35, 12.98), PI, "the cake is in the wall", Color(0.95, 0.35, 0.25, 0.8), 0.0045, -0.06)
	scrawl(Vector3(25.6, 1.5, 12.98), PI, "42", Color(0.45, 0.8, 1.0, 0.85), 0.016, 0.1)
	Toys.box(map, Vector3(16.6, 1.97, 10.42), Vector3(0.5, 0.75, 0.10), toys.paint(Color(0.30, 0.55, 0.72)))
	paper(Vector3(17.3, 1.5, 10.02), 0.0, "Left behind: one towel. Its owner is out there without it. Do not panic, but do hurry.")
	switches(toys, steel, dark)
	arcade_room(toys, wood, dark)
	workshop(toys, wood, steel)
	beam_room(toys, steel, dark)
	grain_store(toys, wood)
	museum(toys, wood)
	secret(toys, wood, dark, steel)
	frozen()
	cave = Cave.new()
	cave.map = self
	map.add_child(cave)


func switches(toys: Toys, steel: Material, dark: Material) -> void:
	var arm := Node3D.new()
	arm.position = Vector3(3.4, 1.25, 12.94)
	map.add_child(arm)
	Toys.box(map, Vector3(3.4, 1.25, 12.97), Vector3(0.22, 0.34, 0.06), dark)
	Toys.box(arm, Vector3(0, 0.1, -0.08), Vector3(0.035, 0.22, 0.035), steel)
	Toys.ball(arm, Vector3(0, 0.22, -0.08), Vector3.ONE * 0.07, toys.paint(Color(0.75, 0.12, 0.1)))
	toys.add("lamps", 1, 1, func(on: int, loud: bool) -> void:
		arm.rotation.x = 0.0 if on else 0.9
		for one in lamps:
			one.visible = on == 1 or one.position.y > 4.15
		for one in bulbs:
			one.visible = on == 1
		if loud:
			main.ears.crash("lever", arm.global_position, -4.0))
	toys.shared(AT + arm.position, func() -> String: return "Switch the lamps off" if toys.value("lamps") else "Switch the lamps on", toys.turn.bind("lamps"), 1.8)


func arcade_room(toys: Toys, wood: Material, dark: Material) -> void:
	arcade = Arcade.new()
	arcade.main = main
	arcade.position = Vector3(6.6, 0, 1.45)
	map.add_child(arcade)
	Toys.words(map, "FUN SOCIETY", Vector3(9.5, 2.62, 1.03), 0.012, Color(2.6, 0.5, 0.4))
	scrawl(Vector3(9.5, 2.22, 1.03), 0.0, "closed. come in.", Color(0.9, 0.9, 0.85, 0.7), 0.004)
	cycles = Cycles.new()
	cycles.main = main
	cycles.position = Vector3(8.4, 0, 1.45)
	map.add_child(cycles)
	Toys.box(map, Vector3(11.4, 0.9, 1.45), Vector3(0.72, 1.8, 0.7), toys.paint(Color(0.3, 0.22, 0.4)))
	Toys.box(map, Vector3(11.4, 1.35, 1.81), Vector3(0.52, 0.5, 0.02), dark)
	Toys.solid(map, Vector3(11.4, 0.9, 1.45), Vector3(0.72, 1.8, 0.7))
	scrawl(Vector3(11.4, 1.35, 1.83), 0.0, "A STRANGE GAME.\nTHE ONLY WINNING MOVE\nIS TO SWEEP UP.", Color(0.4, 1.0, 0.5), 0.0017)
	var stand := Vector3(12.9, 0, 1.6)
	Toys.box(map, stand + Vector3(0, 0.45, 0), Vector3(0.8, 0.9, 0.6), toys.paint(Color(0.7, 0.12, 0.1)))
	Toys.box(map, stand + Vector3(0, 1.72, 0), Vector3(0.84, 0.1, 0.64), toys.paint(Color(0.7, 0.12, 0.1)))
	Toys.box(map, stand + Vector3(0, 1.3, 0), Vector3(0.76, 0.74, 0.56), toys.glow(Color(1.0, 0.85, 0.5, 0.12), 1.0))
	Toys.solid(map, stand + Vector3(0, 0.9, 0), Vector3(0.84, 1.8, 0.64))
	for i in 40:
		Toys.ball(map, stand + Vector3(sin(i * 2.4) * 0.3, 0.96 + 0.03 * (i % 5), cos(i * 3.7) * 0.2), Vector3.ONE * 0.06, toys.paint(Color(0.98, 0.92, 0.72)))
	Toys.words(map, "POPCORN", stand + Vector3(0, 0.62, 0.31), 0.004, Color(1.0, 0.9, 0.6))
	Toys.lamp(map, stand + Vector3(0, 1.3, 0.5), Color(1.0, 0.8, 0.45), 0.9, 3.0)
	toys.spot(AT + stand + Vector3(0, 1.2, 0.2), "Take some popcorn", popcorn, 1.9)
	for i in 3:
		face(Vector3(13.94, 1.75, 3.2 + i * 0.75), -PI / 2.0)
	sofa(Vector3(7.0, 0, 7.0), PI)
	paper(Vector3(5.02, 1.5, 5.0), PI / 2.0, "House rules. 1: be kind to the machine. 2: whoever loses sweeps. 3: we do not talk about rule 4.")


func face(at: Vector3, turn: float) -> Node3D:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = turn
	map.add_child(node)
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
	map.add_child(node)
	Toys.box(node, Vector3(0, 0.22, 0), Vector3(1.9, 0.44, 0.75), cloth)
	Toys.box(node, Vector3(0, 0.6, -0.34), Vector3(1.9, 0.65, 0.18), cloth)
	for x: float in [-0.98, 0.98]:
		Toys.box(node, Vector3(x, 0.34, 0), Vector3(0.16, 0.66, 0.78), cloth)
	Toys.solid(node, Vector3(0, 0.22, 0), Vector3(1.9, 0.44, 0.75))
	Toys.solid(node, Vector3(0, 0.6, -0.34), Vector3(1.9, 0.65, 0.18))
	for x: float in [-0.5, 0.5]:
		main.dunes.seats.append({"at": node.to_global(Vector3(x, 0.0, 0.08)), "yaw": turn})


func workshop(toys: Toys, wood: Material, steel: Material) -> void:
	Toys.box(map, Vector3(9.0, 1.25, 19.9), Vector3(2.6, 1.7, 0.08), wood)
	for i in 4:
		var at := Vector3(7.95 + i * 0.7, 0.72, 19.72)
		var rod: Node3D = main.rods.make(i, false)
		rod.position = at
		map.add_child(rod)
		for y: float in [0.05, 0.9]:
			Toys.box(map, at + Vector3(0, y, 0.08), Vector3(0.09, 0.03, 0.16), steel)
		toys.spot(AT + at + Vector3(0, 0.5, 0), "Take the %s rod" % Rods.NAMES[i], main.rods.take.bind(i), 2.0)
	Toys.lamp(map, Vector3(9.0, 1.5, 19.0), Color(0.7, 0.75, 1.0), 0.8, 3.2)
	paper(Vector3(6.9, 1.5, 19.98), PI, "Rods, blown by hand. An elegant tool for a more fragile age.")
	paper(Vector3(11.2, 1.5, 19.98), PI, "Click to swing. Two rods that meet sing a note. No duels near the shelves!")
	Toys.box(map, Vector3(5.6, 0.86, 17.0), Vector3(0.7, 0.07, 3.4), wood)
	for z: float in [15.5, 18.5]:
		Toys.box(map, Vector3(5.6, 0.42, z), Vector3(0.6, 0.84, 0.1), wood)
	Toys.solid(map, Vector3(5.6, 0.44, 17.0), Vector3(0.7, 0.89, 3.4))
	for i in 8:
		main.bottles.add_loose(30 + i, AT + Vector3(5.6 + 0.12 * sin(i * 2.1), 0.90, 15.6 + i * 0.4))
	paper(Vector3(12.98, 1.5, 17.0), -PI / 2.0, "Practice bottles are on the bench. There is no try. There is only glass, or no glass.")


func beam_room(toys: Toys, steel: Material, dark: Material) -> void:
	var middle := PAD - AT
	Toys.tube(map, middle - Vector3(0, 0.08, 0), 1.7, 0.12, steel)
	var step := CylinderShape3D.new()
	step.radius = 1.7
	step.height = 0.12
	var body := Toys.solid(map, middle - Vector3(0, 0.08, 0), Vector3.ONE)
	body.get_child(0).shape = step
	var pale := Color(0.65, 0.85, 1.0)
	for i in 6:
		var way := Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0)) * 1.05
		Toys.tube(map, middle + way, 0.34, 0.03, toys.glow(pale, 1.3))
		Toys.tube(map, middle + way + Vector3(0, 3.98, 0), 0.3, 0.06, toys.glow(pale, 1.0))
	Toys.box(map, Vector3(22.5, 2.1, 22.96), Vector3(5.0, 3.4, 0.06), dark)
	for i in 5:
		Toys.box(map, Vector3(20.5 + i, 2.1, 22.90), Vector3(0.05, 3.4, 0.04), toys.glow(Color(0.25, 0.85, 1.0), 1.2))
	Toys.box(map, Vector3(25.4, 0.5, 16.2), Vector3(1.3, 1.0, 0.5), steel)
	Toys.solid(map, Vector3(25.4, 0.5, 16.2), Vector3(1.3, 1.0, 0.5))
	var bars := [Color(1.0, 0.6, 0.25), Color(0.75, 0.55, 0.95), Color(0.45, 0.65, 1.0), Color(1.0, 0.8, 0.45), Color(0.95, 0.4, 0.35)]
	for i in 12:
		Toys.box(map, Vector3(24.88 + (i % 6) * 0.21, 1.02, 16.1 + 0.16 * (i / 6)), Vector3(0.17, 0.03, 0.11), toys.glow(bars[(i * 3 + i / 6) % 5], 1.1))
	dial = Toys.words(map, "", Vector3(25.4, 1.45, 16.3), 0.0028, Color(1.0, 0.75, 0.4))
	dial.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	toys.add("beam", 0, TARGETS.size() - 1, func(to: int, loud: bool) -> void:
		dial.text = "beam to\n%s" % TARGETS[to][0]
		if loud:
			main.ears.crash("coin", dial.global_position, -8.0))
	dial.text = "beam to\n%s" % TARGETS[0][0]
	toys.shared(AT + Vector3(25.4, 1.05, 16.2), func() -> String: return "Aim the beam at %s" % TARGETS[(toys.value("beam") + 1) % TARGETS.size()][0], toys.turn.bind("beam"), 2.2)
	main.use.extra.append(func() -> Dictionary:
		if on_pad(main.player.global_position) and not beaming and main.player.state == "ground":
			return {"text": "Energise: everyone on the plate goes to %s" % TARGETS[toys.value("beam")][0], "do": energise}
		return {})
	var shirt := Vector3(18.1, 1.55, 18.0)
	Toys.box(map, shirt, Vector3(0.05, 0.62, 0.5), toys.paint(Color(0.72, 0.08, 0.08)))
	for z: float in [-0.32, 0.32]:
		var sleeve := Toys.box(map, shirt + Vector3(0, 0.12, z), Vector3(0.05, 0.16, 0.3), toys.paint(Color(0.72, 0.08, 0.08)))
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
	for one: Array in [[Vector3(18.6, 0.4, 3.6), 0.8], [Vector3(19.6, 0.35, 3.5), 0.7], [Vector3(18.55, 0.3, 4.6), 0.6], [Vector3(23.4, 0.45, 3.6), 0.9], [Vector3(23.5, 0.3, 4.7), 0.6]]:
		Toys.box(map, one[0], Vector3.ONE * one[1], wood)
		Toys.solid(map, one[0], Vector3.ONE * one[1])
	var random := RandomNumberGenerator.new()
	random.seed = 1967
	for i in FURS:
		var node := Node3D.new()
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
		map.add_child(node)
		furs.append(node)
		toys.shared(node, func() -> String: return "Stroke the furball" if node.visible else "", stroke.bind(i), 2.0)
	toys.add("furs", 2, FURS, func(many: int, loud: bool) -> void:
		for i in furs.size():
			if furs[i].visible != (i < many):
				furs[i].visible = i < many
				if loud:
					main.ears.at("squeak", furs[i].global_position, -8.0))
	var lever := Vector3(18.05, 1.3, 7.6)
	Toys.box(map, lever, Vector3(0.06, 0.3, 0.2), toys.paint(Color(0.2, 0.2, 0.2)))
	Toys.box(map, lever + Vector3(0.08, 0.04, 0), Vector3(0.14, 0.05, 0.05), toys.paint(Color(0.8, 0.65, 0.1)))
	toys.spot(AT + lever, func() -> String: return "Give them all away, but two" if toys.value("furs") > 2 else "", func() -> void:
		toys.put("furs", 2)
		main.ears.crash("lever", AT + lever, -2.0)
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
	var places: Array[Vector3] = []
	for row in 2:
		var y := 0.95 + row * 0.62
		Toys.box(map, Vector3(34.0, y - 0.03, 2.24), Vector3(5.6, 0.05, 0.44), wood)
		for i in 6:
			places.append(Vector3(31.6 + i * 0.96, y, 2.24))
	for x: float in [31.15, 34.0, 36.85]:
		Toys.box(map, Vector3(x, 0.95, 2.1), Vector3(0.06, 1.9, 0.16), wood)
	Toys.solid(map, Vector3(34.0, 0.9, 2.2), Vector3(5.7, 1.8, 0.4))
	Toys.words(map, "The Little Museum of Glass Animals", Vector3(34.0, 2.55, 2.03), 0.0042, Color(1.0, 0.88, 0.6))
	var sign := Toys.words(map, "", Vector3(34.0, 2.27, 2.03), 0.0034, Color(1.0, 0.95, 0.8))
	Toys.lamp(map, Vector3(32.6, 2.2, 3.4), Color(1.0, 0.9, 0.72), 1.1, 3.4)
	Toys.lamp(map, Vector3(35.4, 2.2, 3.4), Color(1.0, 0.9, 0.72), 1.1, 3.4)
	main.animals.set_out(places, map, sign)
	paper(Vector3(37.98, 1.5, 5.0), -PI / 2.0, "Twelve animals got out. Woods, roofs, dunes, and two never left the tunnel. Look at an empty place and press E for a hint.")
	Toys.box(map, Vector3(34.0, 0.22, 6.4), Vector3(1.8, 0.44, 0.45), wood)
	Toys.solid(map, Vector3(34.0, 0.22, 6.4), Vector3(1.8, 0.44, 0.45))
	for x: float in [33.6, 34.4]:
		main.dunes.seats.append({"at": AT + Vector3(x, 0, 6.4), "yaw": PI})


func secret(toys: Toys, wood: Material, dark: Material, steel: Material) -> void:
	slab = Toys.solid(map, Vector3(32.0, 1.05, 13.1), Vector3(2.0, 2.1, 0.2))
	var wall := Toys.box(slab, Vector3.ZERO, Vector3(2.0, 2.1, 0.2), work.skin("brick"))
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var brick := Toys.box(slab, Vector3(0.52, 0.18, -0.13), Vector3(0.23, 0.075, 0.09), toys.paint(Color(0.60, 0.33, 0.24)))
	toys.add("wall", 0, 1, func(open: int, loud: bool) -> void:
		var goal := -1.08 if open else 1.05
		if loud:
			main.ears.crash("grind", AT + Vector3(32.0, 1.0, 13.0), 0.0)
			brick.position.z = -0.08
			var slide := create_tween()
			slide.tween_property(slab, "position:y", goal, 2.3).set_trans(Tween.TRANS_SINE)
		else:
			slab.position.y = goal)
	toys.spot(AT + Vector3(32.52, 1.23, 12.95), func() -> String: return "" if toys.value("wall") else "Push the loose brick", push, 1.9)
	var desk := Vector3(31.4, 0, 21.4)
	Toys.box(map, desk + Vector3(0, 0.74, 0), Vector3(1.6, 0.05, 0.7), wood)
	for x: float in [-0.74, 0.74]:
		Toys.box(map, desk + Vector3(x, 0.37, 0), Vector3(0.05, 0.74, 0.66), wood)
	Toys.solid(map, desk + Vector3(0, 0.38, 0), Vector3(1.6, 0.77, 0.7))
	Toys.box(map, desk + Vector3(0, 1.05, 0.08), Vector3(0.62, 0.52, 0.5), toys.paint(Color(0.62, 0.58, 0.48)))
	Toys.box(map, desk + Vector3(0, 1.06, -0.175), Vector3(0.52, 0.41, 0.01), toys.glow(Color(0.02, 0.07, 0.035), 1.0))
	Toys.box(map, desk + Vector3(0, 0.785, -0.24), Vector3(0.5, 0.03, 0.17), toys.paint(Color(0.5, 0.47, 0.4)))
	screen = Toys.words(map, LINES[0], desk + Vector3(0, 1.06, -0.183), 0.00068, Color(0.45, 1.7, 0.65), 0.0)
	screen.rotation.y = PI
	Toys.lamp(map, desk + Vector3(0, 1.1, -0.6), Color(0.35, 1.0, 0.5), 0.8, 2.6)
	mask = face(Vector3(31.4, 1.85, 21.93), PI)
	toys.add("root", 0, LINES.size() - 1, func(line: int, loud: bool) -> void:
		typed = 0.0 if loud else 1000.0
		if loud:
			main.ears.crash("keys", screen.global_position, -4.0)
			if line == LINES.size() - 2:
				brown = 6.0)
	toys.spot(AT + desk + Vector3(0, 1.05, -0.2), "Type", type, 1.9)
	Toys.box(map, Vector3(29.0, 0.4, 18.3), Vector3(0.8, 0.8, 0.8), wood)
	Toys.solid(map, Vector3(29.0, 0.4, 18.3), Vector3(0.8, 0.8, 0.8))
	Toys.tube(map, Vector3(29.0, 0.82, 18.3), 0.24, 0.02, toys.paint(Color(0.85, 0.85, 0.82)))
	Toys.tube(map, Vector3(29.0, 0.9, 18.3), 0.18, 0.14, toys.paint(Color(0.24, 0.12, 0.07)))
	Toys.tube(map, Vector3(29.0, 0.975, 18.3), 0.18, 0.015, toys.paint(Color(0.95, 0.90, 0.85)))
	Toys.ball(map, Vector3(29.0, 1.0, 18.3), Vector3.ONE * 0.05, toys.paint(Color(0.8, 0.08, 0.08)))
	toys.spot(AT + Vector3(29.0, 0.95, 18.3), "Taste the cake", func() -> void:
		main.hud.announce("It is real. Somebody owes somebody an apology.")
		main.ears.at("squeak", AT + Vector3(29.0, 0.95, 18.3), -14.0)
		main.feats.mark("eggs", "cake"), 1.9)
	for i in 6:
		Toys.box(map, Vector3(28.35, 0.35 + i * 0.33, 20.6), Vector3(0.6, 0.27, 0.8), steel)
		for k in 5:
			Toys.box(map, Vector3(28.66, 0.35 + i * 0.33, 20.35 + k * 0.1), Vector3(0.01, 0.03, 0.03), toys.glow([Color(0.3, 1.0, 0.4), Color(1.0, 0.6, 0.2)][(i * k) % 2], 1.6))
	Toys.solid(map, Vector3(28.35, 1.1, 20.6), Vector3(0.6, 2.2, 0.8))


func frozen() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.20, 0.21, 0.23)
	metal.metallic = 0.55
	metal.roughness = 0.42
	var at := Vector3(41.4, 0, 12.97)
	Toys.box(map, at + Vector3(0, 1.2, -0.02), Vector3(1.05, 2.25, 0.12), metal)
	Toys.box(map, at + Vector3(0, 1.2, 0.0), Vector3(1.25, 2.4, 0.1), main.toys.paint(Color(0.10, 0.10, 0.11)))
	for i in 4:
		Toys.box(map, at + Vector3(0.58, 0.7 + i * 0.16, -0.055), Vector3(0.05, 0.08, 0.02), main.toys.glow([Color(1.0, 0.3, 0.2), Color(0.4, 1.0, 0.5)][i % 2], 1.3))
	var body := Body.new(Color.WHITE)
	body.position = at + Vector3(0, 0.33, -0.13)
	body.rotation.y = PI
	map.add_child(body)
	for called: String in body.parts:
		body.parts[called].material_override = metal
	body.parts["UpperArmL"].rotation = Vector3(-1.0, 0, 0.35)
	body.parts["UpperArmR"].rotation = Vector3(-0.8, 0, -0.35)
	body.parts["ForeArmL"].rotation = Vector3(-0.7, 0, 0)
	body.parts["ForeArmR"].rotation = Vector3(-0.9, 0, 0)
	body.parts["Head"].rotation = Vector3(0.05, 0.15, 0)
	paper(Vector3(42.5, 1.5, 12.98), PI, "Glazed smuggler, 1983. Collector's item. Property of a very large customer. Do not thaw.")
	main.toys.spot(AT + at + Vector3(0, 1.4, 0), "Knock on it", func() -> void:
		main.ears.knock("metal", AT + at + Vector3(0, 1.4, -0.1), 5.0)
		main.hud.announce("Hollow. Did something say \"I know\"?")
		main.feats.mark("eggs", "frozen"), 1.9)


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
	main.ears.at("ball", AT + Vector3(12.9, 1.2, 1.7), -16.0)
	main.toys.sparkle(AT + Vector3(12.9, 1.0, 2.0), Color(0.6, 0.5, 0.3), 16, 0.5, 0.7)
	main.hud.announce(["Salty.", "Still warm. Who made it?", "Sweet. That one was sweet.", "You could do this all day."].pick_random())
	main.feats.mark("eggs", "popcorn")


func hatch() -> void:
	for i in 3:
		await get_tree().physics_frame
	var toys: Toys = main.toys
	var steel := toys.paint(Color(0.32, 0.27, 0.23))
	var stone := toys.paint(Color(0.42, 0.42, 0.40))
	var black := toys.paint(Color(0.01, 0.01, 0.01))
	for one: Array in [[HATCH, "Climb down the hatch", "west", 0.4], [TRAP, "Climb down the mossy hatch", "east", 0.0]]:
		var hit: Dictionary = main.player.cast(one[0] + Vector3(0, 2.4, 0), one[0] - Vector3(0, 4, 0))
		var node := Node3D.new()
		node.position = hit.position if not hit.is_empty() else one[0]
		node.rotation.y = one[3]
		hatches.add_child(node)
		for side: Array in [[Vector3(0, 0.06, -0.55), Vector3(1.3, 0.2, 0.2)], [Vector3(0, 0.06, 0.55), Vector3(1.3, 0.2, 0.2)], [Vector3(-0.55, 0.06, 0), Vector3(0.2, 0.2, 0.9)], [Vector3(0.55, 0.06, 0), Vector3(0.2, 0.2, 0.9)]]:
			Toys.box(node, side[0], side[1], stone)
		Toys.box(node, Vector3(0, 0.05, 0), Vector3(0.95, 0.02, 0.95), black)
		for i in 3:
			Toys.box(node, Vector3(-0.42, 0.1, -0.18 + i * 0.18), Vector3(0.06, 0.03, 0.03), steel)
		var lid := Toys.box(node, Vector3(0.93, 0.42, 0), Vector3(0.96, 0.05, 0.96), steel)
		lid.rotation.z = 1.15
		var wheel := Toys.tube(lid, Vector3(0, 0.05, 0), 0.17, 0.03, stone)
		wheel.rotation.y = 0.3
		toys.spot(node.position + Vector3(0, 0.15, 0), one[1], travel.bind(one[2]), 2.0)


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
			arrive(WEST, -PI / 2.0)
		"east":
			arrive(EAST, PI / 2.0)
		"woods":
			dunes.arrive(false, hatches.get_child(0).position + Vector3(-1.3, 0, 0.3), PI / 2.0)
		"south":
			dunes.arrive(false, hatches.get_child(1).position + Vector3(-1.2, 0, 0), PI / 2.0)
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
	player.edge = Rect2(AT.x + 0.3, 0.3, 45.4, 31.4)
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
	var here := p - AT
	for i in range(ROOMS.size() - 1, -1, -1):
		var r: Rect2i = ROOMS[i][0]
		if ROOMS[i][2] and here.x >= r.position.x and here.x < r.end.x and here.z >= r.position.y and here.z < r.end.y:
			return "tunnel" if ROOMS[i][2] == "corridor" else ROOMS[i][2]
	return "tunnel"


func _process(delta: float) -> void:
	time += delta
	if not map.visible:
		return
	air.glow_enabled = main.quality.level > 0
	shadow_in -= delta
	if shadow_in < 0.0:
		shadow_in = 0.4
		for one in lamps:
			one.shadow_enabled = main.quality.level > 0 and one.global_position.distance_to(main.player.global_position) < (11.0 if main.quality.level == 2 else 6.0)
	typed += delta * 60.0
	screen.text = LINES[main.toys.value("root")].left(int(typed))
	brown = maxf(0.0, brown - delta)
	for i in lamps.size():
		var one := lamps[i]
		var flicker := 1.0
		if i == 1 or i == 6:
			flicker = 0.25 if fmod(time * 1.7 + sin(time * 0.9) * 2.0, 5.0) < 0.35 and sin(time * 60.0) > -0.3 else 1.0
		if brown > 0.0:
			flicker = 0.15 + 0.85 * absf(sin(time * 9.0 + i)) if brown > 1.0 else 1.0 - brown
		one.light_energy = float(one.get_meta("energy")) * flicker
	mask.position.x = 31.4 + (0.05 * sin(time * 30.0) if brown > 1.0 else 0.0)
	for i in furs.size():
		if furs[i].visible:
			var breath := 1.0 + 0.05 * sin(time * 3.0 + i * 1.7)
			furs[i].scale = furs[i].scale.lerp(Vector3(breath, 2.0 - breath, breath), 1.0 - exp(-delta * 5.0))
