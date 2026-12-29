class_name Quests
extends Node3D

const FILE := "user://lamps.json"
const BOARD := [Vector3(17.65, 1.6, -9.99), 0]
const TOWER := Vector3(-31.5, 36.2, -46.0)
const ALL := {
	"fuses": {"name": "The fuse board", "place": "Boiler Room", "at": Vector3(44.9, 1.5, -27.91), "turn": 2, "hint": "Work row by row from the top: use a fuse to finish the one above it. The bottom row then tells you what the top row should have been."},
	"steam": {"name": "The kettle", "place": "Boiler Room", "at": Vector3(49.65, 1.5, -39.89), "turn": 0, "hint": "Count the quarter turns as well as the needle. Red valves push it up, blue ones pull it down, and no two are equally strong."},
	"mirrors": {"name": "The errand of the light", "place": "Batch House", "at": Vector3(34.0, 1.5, -50.03), "turn": 0, "hint": "Work backwards from the hood over the blue glass: see which mirror can shine into its open side. Two of the eight mirrors lead nowhere."},
	"scale": {"name": "The scale", "place": "Annealing Gallery", "at": Vector3(33.5, 0.0, -53.8), "turn": 0, "hint": "Three weighings, and you ring after each one. Go and count the pipes and the gongs yourself."},
	"organ": {"name": "The pipe organ", "place": "Workshop", "at": Vector3(22.33, 1.5, -58.2), "turn": 3, "hint": "Eight notes on five pipes. The longer the pipe, the lower it sounds."},
	"roofs": {"name": "Where only birds read", "place": "Packing Annex", "at": Vector3(13.6, 1.164, -40.9), "turn": 0, "hint": "Take a drone and look down on the three tall chimneys in the west."},
	"magpie": {"name": "The magpie", "place": "Roof terrace", "at": Vector3(5.5, 4.5, -40.0), "turn": 0, "hint": "Fly a drone to the chimney on the furnace roof, press E to take the key, and drop it by the chest."},
	"nest": {"name": "The cold egg", "place": "Showroom", "at": Vector3(90.5, 0.0, -28.5), "turn": 0, "hint": "Carry the egg with a drone and drop it from right above the nest. If it falls, it is back in the Showroom."},
	"switch": {"name": "The top of the tower", "place": "Great Hall", "at": Vector3(-31.5, 35.5, -46.0), "turn": 0, "hint": "Fly a drone to the tip of the clock tower and press E."},
	"hall": {"name": "Through the Great Hall", "place": "Great Hall", "at": Vector3(-8.0, 2.6, -59.7), "turn": 0, "hint": "The rings show while you fly a drone. Go through them in order. There is a pad in the Great Hall."},
	"sky": {"name": "Over the roofs", "place": "Yard", "at": Vector3(20.4, 12.5, 8.7), "turn": 0, "hint": "Start with a drone from the yard and stay near the middle of the roofs, or the signal gets weak."},
	"gongs": {"name": "The three gongs", "place": "Warehouse", "at": Vector3(36.4, 5.2, -8.8), "turn": 0, "hint": "Five strikes in all. The first and the last are the same gong."},
	"tins": {"name": "Five tins", "place": "Packing Annex", "at": Vector3(1.6, 0.09, -41.2), "turn": 0, "hint": "Fill your pockets before you begin. A backpack helps."},
	"tiles": {"name": "The way of glass", "place": "Sheet Hall", "at": Vector3(-27.05, 0.09, -23.43), "turn": 0, "hint": "Seven plates, there and back. Nothing tells you about a mistake, but you may simply begin again."},
	"rainbow": {"name": "The missing colours", "place": "Sheet Hall", "at": Vector3(-3.60, 1.5, -34.89), "turn": 0, "hint": "Think of the order of a real rainbow. A wrong colour can be painted over."},
	"window": {"name": "The night door", "place": "Canteen", "at": Vector3(45.80, 1.0, -18.52), "turn": 1, "hint": "Break four panes that touch each other, stand close and press E."},
	"sprint": {"name": "Three levers", "place": "Great Hall", "at": Vector3(-30.6, 1.5, -44.01), "turn": 2, "hint": "North wall, west wall, east wall. Run with Shift, or take a friend along."},
	"eyes": {"name": "The glass eyes", "place": "Kiln Shed", "at": Vector3(66.15, 1.9, 14.59), "turn": 2, "hint": "Press F for the lamp and look at each eye from close by. All four must be awake at once."},
	"photo": {"name": "The old photograph", "place": "Packing Room", "at": Vector3(15.0, 1.5, -64.91), "turn": 2, "hint": "It is the meadow south of the Warehouse, east of the yard."},
	"blink": {"name": "The lamp on the roof", "place": "Furnace Hall", "at": Vector3(21.59, 1.5, 8.65), "turn": 3, "hint": "Count the flashes from the yard and mind what the paper says about the wiring."},
	"drill": {"name": "The drill press", "place": "Cutting Shop", "at": Vector3(41.0, 0.0, -63.75), "turn": 2, "hint": "Oil first. Then set the eight breakers before you pull the handle."},
	"television": {"name": "The late programme", "place": "Packing Room", "at": Vector3(24.0, 0.843, -74.4), "turn": 0, "hint": "Think of a clock on the wall behind each aerial. The letters tell you which is which."},
	"alarm": {"name": "Six alarms", "place": "Warehouse", "at": Vector3(30.0, 1.45, -15.9), "turn": 0, "hint": "Every alarm has a paper tag with a date. They hang in six different rooms. Write the dates down."},
	"tapes": {"name": "The night shift tapes", "place": "Engraving Studio", "at": Vector3(60.0, 0.9, -78.8), "turn": 0, "hint": "Look at the places where glass is melted, where moulds are fired, and where the finished pieces stand."},
	"vanes": {"name": "Four weather vanes", "place": "Furnace Hall", "at": Vector3(3.0, 9.3, 6.0), "turn": 0, "hint": "The roofs these vanes stand on lie on different sides of the clock tower. Stand beside each one and look for it."},
	"barrels": {"name": "Three barrels", "place": "Boiler Room", "at": Vector3(45.5, 7.22, -35.5), "turn": 0, "hint": "Fill the small barrel from the middle one again and again. What stays behind is what you are after."},
	"semaphore": {"name": "The signal mast", "place": "Sheet Hall", "at": Vector3(-28.5, 11.3, -33.0), "turn": 0, "hint": "Which building bakes the moulds? Give each letter with both arms, then the signal."},
	"morse": {"name": "The telegraph key", "place": "Locker Room", "at": Vector3(74.5, 4.22, -29.0), "turn": 0, "hint": "Four letters, ten taps. It lies on every beach."},
	"cables": {"name": "Six cables", "place": "Sheet Hall", "at": Vector3(-12.5, 11.3, -29.0), "turn": 0, "hint": "Walk along each cable to its far end and write down the number."},
	"rounds": {"name": "The watchman's round", "place": "Engraving Studio", "at": Vector3(51.5, 4.72, -77.0), "turn": 0, "hint": "Look at the five roofs from the furnace roof and sort them by height."},
	"roosters": {"name": "Three tin roosters", "place": "Furnace Hall", "at": Vector3(1.5, 9.3, 3.5), "turn": 0, "hint": "Find a place from which you can hit two of them, and keep stones for the third."},
	"meters": {"name": "The meter reader", "place": "Foreman's Office", "at": Vector3(80.5, 4.22, -38.0), "turn": 0, "hint": "Subtract the number on the paper from the number in the glass, for A, B, C and D."},
	"balance": {"name": "The level beam", "place": "Batch House", "at": Vector3(32.0, 8.22, -46.5), "turn": 0, "hint": "Add up all six weights. Each side carries half."},
	"names": {"name": "Five vents", "place": "Kiln Shed", "at": Vector3(75.5, 7.8, -5.0), "turn": 0, "hint": "Two scraps together leave only one order. Write the five names in a row."},
	"sundial": {"name": "The stopped sundial", "place": "Roof terrace", "at": Vector3(1.0, 4.5, -42.0), "turn": 0, "hint": "The shadow does not move, so turn the rings under it."},
	"lantern": {"name": "The storm lamp", "place": "Furnace Hall", "at": Vector3(-15.0, 9.3, -3.0), "turn": 0, "hint": "Fly a drone to the crate, hook the lamp, and set it down in the middle of the lid."},
}
const GROUPS := [["fuses", "steam", "alarm"], ["mirrors", "scale", "organ"], ["roofs", "magpie", "tapes"], ["switch", "hall", "tiles"], ["nest", "sky", "rainbow"], ["gongs", "tins", "sprint"], ["window", "eyes", "television"], ["photo", "blink", "drill"], ["vanes", "rounds", "barrels"], ["semaphore", "roosters", "cables"], ["morse", "meters", "lantern"], ["names", "balance", "sundial"]]
const WEIGHER := [Vector3(22.46, 1.55, -54.6), 1]
const PIPES := [[Vector3(14.4, 1.3, -62.6), 0, 3.4], [Vector3(7.58, 1.3, -61.1), 1, 3.0], [Vector3(12.4, 1.3, -49.6), 2, 2.6], [Vector3(22.34, 1.3, -51.1), 3, 2.2], [Vector3(18.4, 1.3, -62.6), 0, 1.8]]
const TAPE := Vector3(16.9, 0.90, -62.05)
const LOOSE := {2: Vector3(42.0, 0.93, -31.0), 4: Vector3(49.5, 0.51, -37.3), 6: Vector3(52.0, 0.06, -34.0)}
const VALVES := [[Vector3(54.1, 1.35, -36.25), 3], [Vector3(40.1, 1.35, -31.5), 1], [Vector3(52.5, 1.35, -27.96), 2], [Vector3(45.5, 1.35, -39.9), 0]]
const FUSES := [0, 2, 2, 3, 4, 5, 7, 7, 8]
const LANTERN := Vector2(36.6, -38.1)
const GLASS := Vector2(36.6, -40.1)
const ENTRY := -2.9442
const ANGLES := 16
const BEAM := 80.0
const REST := 20.0
const LONELY := 600.0
const HELPED := 180.0
const CARGO := {"magpie": "key", "nest": "egg", "lantern": "lantern"}
const MIRRORS := [[Vector2(33.6, -36.1), 0.00105, 3], [Vector2(34.1, -38.6), 0.00105, 7], [Vector2(31.1, -43.1), 0.15590, 9], [Vector2(34.6, -44.1), 0.07416, 2], [Vector2(37.6, -36.1), 0.02306, 0], [Vector2(39.1, -39.6), 0.10479, 5], [Vector2(28.1, -43.6), 0.07917, -1], [Vector2(25.6, -38.6), 0.06358, -1]]
const TUNE := [2, 0, 3, 1, 4, 3, 0, 2]
const WEIGHTS := [6, 5, 3]
const TURNS := 16
const LIDS := [[Vector3(-26.8, 24.33, -4.0), 4], [Vector3(-21.2, 32.95, -61.2), 1], [Vector3(-34.0, 34.46, -36.0), 7]]
const FLASHES := [3, 5, 2]

var main: Node3D
var nodes := {}
var known := {}
var solved := {}
var bulbs := {}
var asked := {}
var saved := false
var prizes: Array = []
var clock := 0.0
var played: Array[int] = []
var beacon: Node3D
var trials: Trials
var tops: Roofs
var owns := {}
var owner_of := {}
var resting := {}
var touched := {}
var helped := {}
var mine := ""
var flasher: MeshInstance3D
var beam: Node3D
var weighed: Array[int] = []
var lit := false
var needle: Node3D
var pan: Node3D
var pipes: Array[AudioStreamPlayer3D] = []


func _ready() -> void:
	saved = not main.argument("run") and not main.argument("shots")
	hang_board()
	trials = Trials.new()
	trials.main = main
	trials.quests = self
	add_child(trials)
	tops = Roofs.new()
	tops.main = main
	tops.quests = self
	tops.plan = JSON.parse_string(FileAccess.get_file_as_string("res://world/roofs.json"))
	add_child(tops)
	for id: String in ALL:
		var one: Dictionary = ALL[id]
		var node := stand(one.at, one.turn)
		nodes[id] = node
		main.toys.add("q_" + id, 0, 1, light.bind(id))
		var before: Array = main.toys.all.keys()
		for i in Scraps.ALL[id].size():
			scrap(id, i)
		if has_method("make_" + id):
			call("make_" + id, node)
		elif tops.has_method("make_" + id):
			tops.call("make_" + id, node)
		else:
			trials.call("make_" + id, node)
		owns[id] = main.toys.all.keys().filter(func(key: String) -> bool: return key not in before)
		for key: String in owns[id]:
			owner_of[key] = id
	main.toys.moved.connect(func(key: String) -> void:
		if owner_of.has(key):
			touched[owner_of[key]] = clock)
	restore()
	for at: Vector3 in Trials.TAPES + LOOSE.values() + [Trials.TIN_OF_OIL, TAPE]:
		main.bottles.make_room(at, 0.25)
	for id: String in ["television", "tapes"]:
		main.bottles.make_room(ALL[id].at, 0.75)
	for id: String in Scraps.ALL:
		for one: Array in Scraps.ALL[id]:
			if one[2] == "tops":
				main.bottles.make_room(one[0], 0.28)


func stand(at: Vector3, turn: int) -> Node3D:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = turn * PI / 2.0
	add_child(node)
	return node


func done(id: String) -> bool:
	return solved.has(id)


func ink(code: String) -> ShaderMaterial:
	return Relics.metal(Color(code), 0.45)


func scrap(id: String, i: int) -> void:
	var one: Array = Scraps.ALL[id][i]
	var wall: bool = one[2] in ["walls", "chalk"]
	var node := stand(one[0], one[1])
	var seed_of := hash(id) + i * 31
	if wall:
		node.rotate_object_local(Vector3.BACK, (seed_of % 100 - 50) * 0.0022)
	else:
		node.rotation = Vector3(-PI / 2.0, one[1] * PI / 2.0 + (seed_of % 100 - 50) * 0.012, 0)
	if one[2] == "chalk":
		Hand.put(node, one[3], Vector3(0, 0, 0.008), 0.9, 0.050, Hand.CHALK, Color(0.80, 0.78, 0.70), seed_of)
	else:
		var size := Vector2(0.34, 0.25)
		Toys.box(node, Vector3(0, 0, 0.004), Vector3(size.x, size.y, 0.004), main.toys.paint(Color(["b9a77c", "a99a78", "c2b48e"][seed_of % 3])))
		Hand.put(node, one[3], Vector3(0, 0, 0.0075), size.x - 0.05, 0.0165, Hand.PEN, Color(0.10, 0.08, 0.10), seed_of)
	main.toys.shared(node.to_global(Vector3(0, 0, 0.06)), "Read the writing" if one[2] == "chalk" else "Read the scrap of paper", read.bind(id, i), 1.9)


func read(id: String, i: int) -> void:
	var fresh := not known.has(id) or int(known[id]) & (1 << i) == 0
	known[id] = int(known.get(id, 0)) | (1 << i)
	main.hud.announce("\"%s\"" % Scraps.ALL[id][i][3])
	if fresh:
		main.remember("A scrap of paper says: \"%s\"" % Scraps.ALL[id][i][3])
		keep()


func told(id: String) -> String:
	var out: PackedStringArray = []
	for i in Scraps.ALL[id].size():
		if int(known.get(id, 0)) & (1 << i):
			out.append(Scraps.ALL[id][i][3])
	return " ".join(out)


func learn(id: String) -> void:
	if not known.has(id):
		known[id] = 0
		keep()


func press(node: Node3D, at: Vector3, text: Variant, do: Callable, id: String, reach := 2.0) -> void:
	main.toys.shared(node.to_global(at), func() -> String: return text if text is String else text.call(), func() -> void:
		learn(id)
		helped[id] = clock
		do.call(), reach)


func hang_board() -> void:
	var node := stand(BOARD[0], BOARD[1])
	Toys.box(node, Vector3(0, 0, 0.03), Vector3(1.9, 1.15, 0.06), ink("2a2520"))
	Hand.put(node, "THIRTY-SIX LAMPS FOR THE NIGHT SHIFT", Vector3(0, 0.47, 0.065), 1.8, 0.055, Hand.CHALK, Color(0.88, 0.85, 0.76), 20)
	for i in ALL.size():
		var at := Vector3(-0.80 + (i % 9) * 0.20, 0.27 - (i / 9) * 0.25, 0.08)
		Toys.tube(node, at - Vector3(0, 0, 0.015), 0.055, 0.03, ink("5a4a2c")).rotation.x = PI / 2.0
		var bulb := Toys.ball(node, at + Vector3(0, 0, 0.025), Vector3.ONE * 0.085, ink("3b3a36"))
		bulbs[i] = bulb
	main.toys.shared(node.to_global(Vector3(0, 0, 0.1)), "Look at the lamps", func() -> void:
		main.hud.announce("%d of 36 lamps burn. Each puzzle in the factory lights one. Notes about them are on Tab, under Lamps." % solved.size()), 2.4)
	beacon = Node3D.new()
	beacon.position = TOWER
	beacon.visible = false
	add_child(beacon)
	Toys.ball(beacon, Vector3.ZERO, Vector3.ONE * 0.9, main.toys.glow(Color(1.0, 0.82, 0.5), 3.0))
	for side: float in [-1.0, 1.0]:
		var ray := Toys.tube(beacon, Vector3(side * 35.0, 0, 0), 0.4, 70.0, main.toys.glow(Color(1.0, 0.85, 0.55, 0.16), 1.0), 4.0)
		ray.rotation.z = -side * PI / 2.0


func light(value: int, loud: bool, id: String) -> void:
	if value == 0:
		return
	resting[id] = REST
	if not loud:
		return
	var at: Vector3 = nodes[id].global_position
	main.toys.sparkle(at + nodes[id].global_basis.z * 0.3, Color(1.0, 0.8, 0.45), 60, 0.8, 1.6)
	if mine == id or clock - helped.get(id, -INF) < HELPED:
		if solved.has(id):
			main.ears.crash("hatch", at, 2.0)
			main.hud.announce("%s: solved once more. It sets itself back for the next one." % ALL[id].name)
		else:
			main.feats.count("puzzles")
			credit(id, true)
	elif at.distance_to(main.player.global_position) < 25.0:
		main.ears.crash("hatch", at, -2.0)
		main.hud.add_line("", "Somebody solved: %s. It sets itself back soon, then you can try." % ALL[id].name)


func credit(id: String, loud: bool) -> void:
	solved[id] = true
	known[id] = known.get(id, 0)
	bulbs[solved.size() - 1].material_override = main.toys.glow(Color(1.0, 0.78, 0.42), 2.4)
	beacon.visible = solved.size() == ALL.size()
	if loud:
		var at: Vector3 = nodes[id].global_position
		main.ears.crash("found" if solved.size() % 5 == 0 else "hatch", at, 2.0)
		main.hud.announce("All thirty-six lamps burn. Go out and look at the tower." if beacon.visible else "%s: solved. %d of 36 lamps burn.%s" % [ALL[id].name, solved.size(), " " + clue(id) if clue(id) else ""])
		main.remember("%s is solved. %d of 36 lamps burn. %s" % [ALL[id].name, solved.size(), clue(id)])
	keep()


static func group_of(id: String) -> int:
	for i in GROUPS.size():
		if id in GROUPS[i]:
			return i
	return -1


func clue(id: String) -> String:
	if prizes.is_empty():
		prizes = JSON.parse_string(FileAccess.get_file_as_string("res://world/prizes.json"))
	var n := group_of(id)
	return "Treasure no. %d: %s" % [n + 1, prizes[n][GROUPS[n].find(id)]]


func solve(id: String) -> void:
	if resting.has(id):
		return
	mine = id
	main.toys.put("q_" + id, 1)
	mine = ""


func put_back(id: String) -> void:
	resting.erase(id)
	touched.erase(id)
	for key: String in owns[id]:
		main.toys.back(key)
	main.toys.back("q_" + id)
	if CARGO.has(id) and not main.drones.all.any(func(one: Dictionary) -> bool: return one.load == CARGO[id]):
		main.drones.cargo[CARGO[id]].node.visible = true
		main.drones.send_back(CARGO[id])
	match id:
		"organ":
			played.clear()
		"scale":
			weighed.clear()
		"mirrors":
			trace_light()
	trials.forget(id)
	tops.forget(id)


func settle(delta: float) -> void:
	for id: String in resting.keys():
		resting[id] -= delta
		if resting[id] <= 0.0:
			put_back(id)
	for id: String in touched.keys():
		if clock - touched[id] > LONELY:
			put_back(id)


func wrong(id: String, text: String) -> void:
	main.ears.crash("empty", nodes[id].global_position, -4.0)
	main.hud.announce(text)


func plate(node: Node3D, size: Vector2, code := "33393a") -> void:
	Toys.box(node, Vector3(0, 0, 0.025), Vector3(size.x, size.y, 0.05), ink(code))
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			Toys.ball(node, Vector3(x * (size.x / 2.0 - 0.05), y * (size.y / 2.0 - 0.05), 0.05), Vector3.ONE * 0.03, ink("8b9096"))


func code_box(node: Node3D, id: String, answer: Array, at := Vector3(0, 0, 0.05), wide := 0.17) -> void:
	for i in answer.size():
		var x := (i - 1) * wide
		Toys.box(node, at + Vector3(x, 0, -0.01), Vector3(wide * 0.78, 0.17, 0.02), Relics.plastic(Color("2c2b28")))
		var drum := Toys.tube(node, at + Vector3(x, 0, -0.035), 0.075, wide * 0.52, Relics.plastic(Color("d8cfb4")))
		drum.rotation.z = PI / 2.0
		var shown := Toys.words(node, "0", at + Vector3(x, 0, 0.044), 0.0026, Color("1d1a16"))
		var key := "q_%s_%d" % [id, i]
		main.toys.add(key, 0, 9, func(value: int, loud: bool) -> void:
			shown.text = str(value)
			if loud:
				main.ears.crash("keys", node.global_position, -10.0))
		press(node, at + Vector3(x, 0, 0.05), func() -> String: return "Turn the %s number (%d)" % [["first", "second", "third"][i], main.toys.value(key)], func() -> void:
			main.toys.turn(key), id)
	Toys.box(node, at + Vector3(wide * 1.75, 0, 0.0), Vector3(0.05, 0.09, 0.05), Relics.metal(Color("8a6a2e"), 0.4))
	press(node, at + Vector3(wide * 1.75, 0, 0.05), "Try the lock", func() -> void:
		if range(answer.size()).all(func(k: int) -> bool: return main.toys.value("q_%s_%d" % [id, k]) == answer[k]):
			solve(id)
			return
		for k in answer.size():
			main.toys.put("q_%s_%d" % [id, k], 0)
		wrong(id, "The lock clacks, and all the numbers fall back to zero."), id)


func make_roofs(node: Node3D) -> void:
	Relics.put(node, "metal_toolbox", Vector3.ZERO, Vector3.ZERO, 1.45)
	code_box(node, "roofs", LIDS.map(func(one: Array) -> int: return one[1]), Vector3(0, 0.17, 0.235), 0.13)
	for one: Array in LIDS:
		var lid := Node3D.new()
		lid.position = one[0]
		add_child(lid)
		Toys.tube(lid, Vector3.ZERO, 1.15, 0.08, ink("2b2d2f"))
		Toys.tube(lid, Vector3(0, 0.045, 0), 0.95, 0.02, ink("d9a514"))
		var digit := Toys.words(lid, str(one[1]), Vector3(0, 0.07, 0), 0.030, Color("15161a"))
		digit.rotation.x = -PI / 2.0
		digit.double_sided = true


func make_blink(node: Node3D) -> void:
	Relics.put(node, "utility_box_01", Vector3(0, -0.45, 0.02), Vector3.ZERO, 0.75)
	code_box(node, "blink", [FLASHES[2], FLASHES[1], FLASHES[0]], Vector3(0, 0.02, 0.36), 0.13)
	var mast := Node3D.new()
	mast.position = Vector3(1.5, 16.5, 8.5)
	add_child(mast)
	Toys.tube(mast, Vector3(0, 0.4, 0), 0.04, 0.9, ink("2b2d2f"))
	flasher = Toys.ball(mast, Vector3(0, 1.0, 0), Vector3.ONE * 0.62, ink("4a2320"))


func blink() -> void:
	var t := fmod(Time.get_unix_time_from_system(), 14.0)
	var on := false
	var start := 1.0
	for count: int in FLASHES:
		var here := t - start
		if here >= 0.0 and here < count * 0.6:
			on = fmod(here, 0.6) < 0.28
		start += count * 0.6 + 1.6
	flasher.material_override = main.toys.glow(Color(1.0, 0.25, 0.16), 3.0) if on or resting.has("blink") else ink("4a2320")


func make_fuses(node: Node3D) -> void:
	Relics.put(node, "power_box_01", Vector3(0, 0, 0.02), Vector3.ZERO, 2.1, [], Color("6f7d68"))
	Toys.box(node, Vector3(0.0, 0.0, 0.115), Vector3(0.66, 0.86, 0.02), Relics.metal(Color("3b2a20"), 0.25))
	for y: float in [-0.14, 0.12, 0.38]:
		Toys.box(node, Vector3(0, y - 0.0, 0.128), Vector3(0.60, 0.012, 0.012), Relics.metal(Color("9c6a36"), 0.3))
	var start: Array = range(9).map(func(_i: int) -> int: return 2)
	for one: int in FUSES:
		for k in round_about(one):
			start[k] = (start[k] + 2) % 3
	for i in 9:
		var at := Vector3(-0.20 + (i % 3) * 0.20, 0.25 - (i / 3) * 0.26, 0.16)
		Toys.tube(node, at - Vector3(0, 0, 0.03), 0.070, 0.03, ink("2b2d2f")).rotation.x = PI / 2.0
		var plug := fuse(node, at)
		var bulb: MeshInstance3D = plug.get_child(2)
		main.toys.add("q_fuses_%d" % i, start[i], 2, func(value: int, _loud: bool) -> void:
			bulb.material_override = [ink("3b3a36"), main.toys.glow(Color(0.75, 0.14, 0.05), 0.8), main.toys.glow(Color(1.0, 0.78, 0.40), 2.2)][value])
		main.toys.all["q_fuses_%d" % i].change.call(start[i], false)
		var which := LOOSE.keys().find(i)
		if which >= 0:
			var lying := fuse(self, LOOSE[i])
			lying.rotation = Vector3(0, which * 1.7, PI / 2.0)
			var key := "q_fuse_%d" % which
			main.toys.add(key, 0, 2, func(value: int, loud: bool) -> void:
				lying.visible = value == 0
				plug.visible = value == 2
				if loud:
					main.ears.crash("keys", node.global_position if value == 2 else LOOSE[i], -4.0))
			main.toys.all[key].change.call(0, false)
			main.toys.shared(LOOSE[i], func() -> String: return "Take the fuse" if main.toys.value(key) == 0 else "", func() -> void:
				learn("fuses")
				main.toys.put(key, 1)
				main.hud.announce("A fuse, still good. It belongs in the fuse box on the north wall."), 2.2)
		press(node, at + Vector3(0, 0, 0.06), func() -> String: return touch(which), func() -> void:
			if which >= 0 and main.toys.value("q_fuse_%d" % which) == 1:
				main.toys.put("q_fuse_%d" % which, 2)
				return
			if range(3).any(func(k: int) -> bool: return main.toys.value("q_fuse_%d" % k) < 2):
				wrong("fuses", "Nothing happens. Three fuses are missing from this box. They cannot be far.")
				return
			for k in round_about(i):
				main.toys.turn("q_fuses_%d" % k)
			main.ears.crash("lever", node.global_position, -8.0)
			if range(9).all(func(k: int) -> bool: return main.toys.value("q_fuses_%d" % k) == 2):
				solve("fuses"), "fuses")


func touch(which: int) -> String:
	if which < 0 or main.toys.value("q_fuse_%d" % which) == 2:
		return "Turn the fuse"
	return "Screw in the fuse" if main.toys.value("q_fuse_%d" % which) == 1 else "Look at the empty socket"


func fuse(to: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	to.add_child(node)
	Toys.tube(node, Vector3(0, 0, 0.012), 0.052, 0.05, Relics.metal(Color("cfc6b2"), 0.25)).rotation.x = PI / 2.0
	Toys.tube(node, Vector3(0, 0, 0.040), 0.040, 0.02, Relics.metal(Color("9c7c36"), 0.4)).rotation.x = PI / 2.0
	Toys.ball(node, Vector3(0, 0, 0.048), Vector3(0.05, 0.05, 0.018), ink("3b3a36"))
	return node


static func round_about(i: int) -> Array[int]:
	var out: Array[int] = [i]
	if i % 3 > 0:
		out.append(i - 1)
	if i % 3 < 2:
		out.append(i + 1)
	if i > 2:
		out.append(i - 3)
	if i < 6:
		out.append(i + 3)
	return out


func heat() -> int:
	var v: Array = range(4).map(func(i: int) -> int: return main.toys.value("q_steam_%d" % i))
	return 7 * v[0] + 5 * v[1] - 3 * v[2] - 4 * v[3]


func make_steam(node: Node3D) -> void:
	pipe(node, Vector3(0, 0, 0.12), 0.075, 7.0, 2.0)
	var face := Toys.tube(node, Vector3(0, 0.45, 0.26), 0.44, 0.06, Relics.metal(Color("c4bba4"), 0.16))
	face.rotation.x = PI / 2.0
	var rim := TorusMesh.new()
	rim.inner_radius = 0.42
	rim.outer_radius = 0.49
	Toys.shape(node, Vector3(0, 0.45, 0.28), rim, Relics.metal(Color("8a6a2e"), 0.55)).rotation.x = PI / 2.0
	for i in 25:
		var a := -2.2 + i * 0.18333
		var great := i % 6 == 0
		var tick := Toys.box(node, Vector3(sin(a) * 0.36, 0.45 + cos(a) * 0.36, 0.292), Vector3(0.016 if great else 0.008, 0.07 if great else 0.035, 0.004), ink("15161a"))
		tick.rotation.z = -a
	var aim := Toys.box(node, Vector3(sin(1.1) * 0.36, 0.45 + cos(1.1) * 0.36, 0.294), Vector3(0.03, 0.09, 0.004), Relics.metal(Color("a02a1c"), 0.2))
	aim.rotation.z = -1.1
	Hand.put(node, "12", Vector3(sin(1.1) * 0.25, 0.45 + cos(1.1) * 0.25, 0.294), 0.2, 0.06, Hand.PEN, Color(0.45, 0.08, 0.05), 12)
	needle = Node3D.new()
	needle.position = Vector3(0, 0.45, 0.302)
	node.add_child(needle)
	Toys.box(needle, Vector3(0, 0.13, 0), Vector3(0.018, 0.34, 0.006), ink("15161a"))
	Toys.tube(needle, Vector3.ZERO, 0.03, 0.016, Relics.metal(Color("8a6a2e"), 0.4)).rotation.x = PI / 2.0
	for i in 4:
		var stand_at: Node3D = stand(VALVES[i][0], VALVES[i][1])
		pipe(stand_at, Vector3(0, 0, 0.12), 0.055, 7.0, VALVES[i][0].y)
		Toys.tube(stand_at, Vector3(0, 0, 0.12), 0.105, 0.20, Relics.metal(Color("4c5a50"), 0.6))
		Toys.tube(stand_at, Vector3(0, 0, 0.22), 0.028, 0.16, Relics.metal(Color("8b9096"), 0.5)).rotation.x = PI / 2.0
		var wheel := Node3D.new()
		wheel.position = Vector3(0, 0, 0.31)
		stand_at.add_child(wheel)
		var skin := Relics.metal(Color("9a2c1e") if i < 2 else Color("2f5574"), 0.5)
		var hoop := TorusMesh.new()
		hoop.inner_radius = 0.135
		hoop.outer_radius = 0.170
		Toys.shape(wheel, Vector3.ZERO, hoop, skin).rotation.x = PI / 2.0
		for k in 3:
			Toys.box(wheel, Vector3.ZERO, Vector3(0.28, 0.022, 0.018), skin).rotation.z = k * PI / 3.0
		Toys.box(stand_at, Vector3(0, 0.36, 0.19), Vector3(0.26, 0.13, 0.008), Relics.metal(Color("c9bf9f"), 0.35))
		Hand.put(stand_at, "FEED" if i < 2 else "BLEED", Vector3(0, 0.36, 0.196), 0.24, 0.045, Hand.PEN, Color(0.10, 0.08, 0.10), i)
		var key := "q_steam_%d" % i
		main.toys.add(key, 0, 5, func(value: int, loud: bool) -> void:
			create_tween().tween_property(wheel, "rotation:z", -value * PI / 2.0, 0.4)
			turn_needle()
			if loud:
				main.ears.crash("lever", stand_at.global_position, -4.0))
		press(stand_at, Vector3(0, 0, 0.36), func() -> String: return "%s valve, open %d of 5. Turn it" % ["Feed" if i < 2 else "Bleed", main.toys.value(key)], func() -> void:
			main.toys.turn(key)
			main.hud.announce("Something hisses in the pipes. The needle on the south wall moves."), "steam")
	Toys.tube(node, Vector3(0.62, 0.35, 0.16), 0.010, 0.70, Relics.metal(Color("8b9096"), 0.5))
	Toys.ball(node, Vector3(0.62, -0.02, 0.16), Vector3(0.08, 0.10, 0.08), Relics.wood(Color("8a4a32")))
	press(node, Vector3(0.62, 0.0, 0.2), "Pull the whistle", func() -> void:
		var open: Array = range(4).map(func(k: int) -> int: return main.toys.value("q_steam_%d" % k))
		if heat() == 12 and not 0 in open and open.reduce(func(a: int, b: int) -> int: return a + b, 0) == TURNS:
			solve("steam")
			return
		for k in 4:
			if open[k]:
				main.toys.put("q_steam_%d" % k, 0)
		wrong("steam", "The kettle coughs, and all four valves slam shut."), "steam")
	turn_needle()


func pipe(to: Node3D, at: Vector3, wide: float, tall: float, up: float) -> void:
	var skin := Relics.metal(Color("5d5a50"), 0.68)
	Toys.tube(to, at + Vector3(0, tall / 2.0 - up, 0), wide, tall, skin)
	for y in range(0, int(tall), 2):
		Toys.tube(to, at + Vector3(0, y + 0.25 - up, 0), wide * 1.55, 0.05, skin)
		Toys.box(to, at + Vector3(0, y + 0.95 - up, -at.z / 2.0), Vector3(wide * 2.6, 0.05, at.z), skin)


func turn_needle() -> void:
	if main.toys.all.has("q_steam_3"):
		create_tween().tween_property(needle, "rotation:z", -clampf(-2.2 + (heat() + 12) * 0.1375, -2.4, 2.4), 0.5)


func make_mirrors(_node: Node3D) -> void:
	var lamp_at := post(Vector3(LANTERN.x, 1.35, LANTERN.y))
	var way := (MIRRORS[0][0] as Vector2 - LANTERN).angle()
	lamp_at.rotation.y = -way
	Relics.put(lamp_at, "can_rusted", Vector3(0, -0.04, 0), Vector3(0, 0, PI / 2.0), 1.3)
	Toys.ball(lamp_at, Vector3(0.06, 0.0, 0), Vector3.ONE * 0.07, main.toys.glow(Color(1.0, 0.9, 0.6), 2.2))
	var goal := post(Vector3(GLASS.x, 1.35, GLASS.y))
	goal.rotation.y = -ENTRY
	Toys.ball(goal, Vector3.ZERO, Vector3(0.17, 0.20, 0.17), main.toys.paint(Color("2a4f86")))
	var hood := Relics.metal(Color("4b4a44"), 0.65)
	Toys.box(goal, Vector3(0.14, 0, 0), Vector3(0.012, 0.32, 0.32), hood)
	for side: float in [-1.0, 1.0]:
		Toys.box(goal, Vector3(0.0, 0, side * 0.16), Vector3(0.28, 0.32, 0.012), hood)
	Toys.box(goal, Vector3(0.0, 0.16, 0), Vector3(0.28, 0.012, 0.32), hood)
	beam = Node3D.new()
	add_child(beam)
	for i in MIRRORS.size():
		var one: Array = MIRRORS[i]
		var stick := post(Vector3(one[0].x, 1.35, one[0].y))
		var pane := Node3D.new()
		stick.add_child(pane)
		Toys.box(pane, Vector3.ZERO, Vector3(0.40, 0.30, 0.022), Relics.wood(Color("8a6b48")))
		Toys.box(pane, Vector3.ZERO, Vector3(0.34, 0.24, 0.028), main.toys.paint(Color("a9b6b4")))
		var key := "q_mirror_%d" % i
		var start: int = (maxi(one[2], 0) + 5 + i * 3) % ANGLES
		main.toys.add(key, start, ANGLES - 1, func(value: int, loud: bool) -> void:
			pane.rotation.y = -line_of(i, value)
			trace_light()
			if loud:
				main.ears.crash("keys", stick.global_position, -4.0))
		pane.rotation.y = -line_of(i, start)
		press(stick, Vector3.ZERO, "Turn the mirror a little", func() -> void:
			main.toys.turn(key)
			if trace_light():
				solve("mirrors"), "mirrors", 1.8)


func post(at: Vector3) -> Node3D:
	var node := stand(at, 0)
	var skin := Relics.metal(Color("4b4a44"), 0.65)
	Toys.tube(node, Vector3(0, -at.y / 2.0 - 0.06, 0), 0.020, at.y - 0.12, skin)
	Toys.tube(node, Vector3(0, -at.y + 0.02, 0), 0.17, 0.04, skin, 0.15)
	return node


static func line_of(i: int, value: int) -> float:
	return MIRRORS[i][1] + value * PI / ANGLES


func trace_light() -> bool:
	if not main.toys.all.has("q_mirror_%d" % (MIRRORS.size() - 1)):
		return false
	for old in beam.get_children():
		old.queue_free()
	var ray: Material = main.toys.glow(Color(1.0, 0.86, 0.45, 0.22), 1.2)
	var at := LANTERN
	var way := (MIRRORS[0][0] as Vector2 - LANTERN).angle()
	var from := -1
	for step in 24:
		var ahead := Vector2.from_angle(way)
		var least := BEAM
		var next := -1
		for i in MIRRORS.size() + 1:
			if i == from:
				continue
			var gap: Vector2 = (GLASS if i == MIRRORS.size() else MIRRORS[i][0]) - at
			var along := gap.dot(ahead)
			if along > 0.3 and along < least and absf(gap.cross(ahead)) < 0.20:
				least = along
				next = i
		var start := Vector3(at.x, 1.35, at.y)
		var stop: Dictionary = main.player.cast(start, start + Vector3(ahead.x, 0, ahead.y) * least)
		if not stop.is_empty():
			least = start.distance_to(stop.position)
			next = -1
		var bar := Toys.box(beam, start + Vector3(ahead.x, 0, ahead.y) * least / 2.0, Vector3(least, 0.03, 0.03), ray)
		bar.rotation.y = -way
		if next < 0:
			return false
		if next == MIRRORS.size():
			return absf(wrapf(way - ENTRY, -PI, PI)) < 0.35
		var line := line_of(next, main.toys.value("q_mirror_%d" % next))
		if absf(sin(way - line)) < 0.2:
			return false
		at = MIRRORS[next][0]
		way = 2.0 * line - way
		from = next
	return false


func make_scale(node: Node3D) -> void:
	Toys.box(node, Vector3(0, 0.05, 0), Vector3(0.9, 0.10, 0.6), ink("33393a"))
	Toys.tube(node, Vector3(0, 0.55, -0.12), 0.045, 0.95, ink("33393a"))
	Toys.box(node, Vector3(0, 1.04, -0.12), Vector3(0.44, 0.30, 0.09), Relics.metal(Color("b9ae92"), 0.35))
	var shown := Toys.words(node, "0", Vector3(0, 1.05, -0.07), 0.0050, Color("15161a"))
	pan = Node3D.new()
	pan.position = Vector3(0, 0.62, 0.14)
	node.add_child(pan)
	Toys.tube(pan, Vector3.ZERO, 0.22, 0.03, ink("8b9096"), 0.27)
	Toys.solid(node, Vector3(0, 0.6, 0), Vector3(0.8, 1.2, 0.5))
	var bell := stand(WEIGHER[0], WEIGHER[1])
	Toys.box(bell, Vector3(0, 0.16, 0.12), Vector3(0.05, 0.03, 0.24), Relics.metal(Color("4b4a44"), 0.6))
	Toys.tube(bell, Vector3(0, 0.02, 0.20), 0.11, 0.17, Relics.metal(Color("8a6a2e"), 0.4), 0.045)
	Toys.tube(bell, Vector3(0, -0.20, 0.20), 0.006, 0.30, Relics.wood())
	main.toys.add("q_scale_n", 0, 12, func(value: int, loud: bool) -> void:
		shown.text = str(value)
		for old in pan.get_children().slice(1):
			old.queue_free()
		for i in value:
			var a := i * 2.4
			Toys.ball(pan, Vector3(cos(a) * 0.045 * sqrt(i), 0.05 + 0.05 * int(i / 6), sin(a) * 0.045 * sqrt(i)), Vector3(0.13, 0.09, 0.12), ink("8a857d"))
		if loud:
			main.ears.crash("rock_metal%d" % (randi() % 4), pan.global_position, -4.0))
	press(node, Vector3(0, 0.75, 0.16), func() -> String: return "Put a stone on the scale" if main.stones.pocket > 0 else "", func() -> void:
		main.stones.pocket -= 1
		main.toys.put("q_scale_n", main.toys.value("q_scale_n") + 1), "scale")
	press(node, Vector3(-0.36, 0.60, 0.20), func() -> String: return "Take a stone off" if main.toys.value("q_scale_n") > 0 else "", func() -> void:
		main.stones.pocket += 1
		main.toys.put("q_scale_n", main.toys.value("q_scale_n") - 1), "scale")
	press(bell, Vector3(0, -0.05, 0.22), "Ring for the weigher", func() -> void:
		main.ears.crash("crystal", node.global_position, -2.0)
		weighed.append(main.toys.value("q_scale_n"))
		if weighed.size() < WEIGHTS.size():
			main.hud.announce("The weigher writes it down. That was weighing %d of 3." % weighed.size())
			return
		if range(3).all(func(k: int) -> bool: return weighed[k] == WEIGHTS[k]):
			solve("scale")
		else:
			wrong("scale", "The weigher tears up the page. He wants all three again.")
		weighed.clear(), "scale")


func make_organ(_node: Node3D) -> void:
	for i in 5:
		var at := stand(PIPES[i][0], PIPES[i][1])
		var tall: float = PIPES[i][2]
		var skin := Relics.metal(Color("7a6236"), 0.55)
		Toys.tube(at, Vector3(0, tall / 2.0 - 1.3, 0.13), 0.065, tall, skin)
		Toys.tube(at, Vector3(0, tall - 1.3, 0.13), 0.085, 0.06, skin)
		for y: float in [0.3, tall - 0.4]:
			Toys.box(at, Vector3(0, y - 1.3, 0.05), Vector3(0.17, 0.05, 0.10), Relics.metal(Color("4b4a44"), 0.6))
		var sound: AudioStreamPlayer3D = main.toys.sound(at, "crystal", Vector3(0, 0, 0.1), 5.0, 34.0)
		sound.pitch_scale = 0.5 * pow(2.0, [0, 3, 5, 7, 10][i] / 12.0)
		pipes.append(sound)
		main.toys.add("q_organ_%d" % i, 0, 1, func(_value: int, loud: bool) -> void:
			if loud:
				sound.play())
		press(at, Vector3(0, 0, 0.2), "Strike the pipe", func() -> void:
			main.toys.turn("q_organ_%d" % i)
			played.append(i)
			if played.size() > TUNE.size():
				played.pop_front()
			if played.size() == TUNE.size() and range(TUNE.size()).all(func(k: int) -> bool: return played[k] == TUNE[k]):
				solve("organ"), "organ")
	var box := Relics.put(self, "boombox", TAPE, Vector3(0, 0.25, 0))
	var tape: AudioStreamPlayer3D = main.toys.sound(box, "crystal", Vector3(0, 0.2, 0), 5.0, 26.0)
	main.toys.shared(TAPE + Vector3(0, 0.25, 0), "Play the tape", func() -> void:
		learn("organ")
		for k in TUNE.size():
			get_tree().create_timer(0.7 * k).timeout.connect(func() -> void:
				tape.pitch_scale = pipes[TUNE[k]].pitch_scale
				tape.play()))


func _process(delta: float) -> void:
	clock += delta
	settle(delta)
	if not lit and clock > 0.5:
		lit = true
		trace_light()
	blink()
	if beacon.visible:
		beacon.rotation.y += delta * 0.5


func keep() -> void:
	if not saved:
		return
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"solved": solved.keys(), "known": known, "asked": asked}))


func restore() -> void:
	if not saved or not FileAccess.file_exists(FILE):
		return
	var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not old is Dictionary:
		return
	saved = false
	for id: Variant in old.get("solved", []):
		if id is String and ALL.has(id):
			credit(id, false)
	var read_before: Variant = old.get("known", {})
	for id: Variant in read_before:
		if id is String and (ALL.has(id) or id == "power"):
			known[id] = int(read_before[id]) if read_before is Dictionary else 0
	var steps: Variant = old.get("asked", {})
	if steps is Dictionary:
		for id: Variant in steps:
			if ALL.has(id):
				asked[id] = 1
	saved = true
