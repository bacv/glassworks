class_name Quests
extends Node3D

const FILE := "user://lamps.json"
const CLOSE := 3.2
const BOARD := [Vector3(17.65, 1.6, -9.99), 0]
const TOWER := Vector3(-31.5, 36.2, -46.0)
const ALL := {
	"fuses": {"name": "The fuse board", "place": "Boiler Room", "at": Vector3(44.9, 1.5, -27.91), "turn": 2, "note": [Vector3(41.4, 1.5, -27.91), 2], "text": "Touch one fuse and its neighbours wake or sleep with it. All nine must burn.", "hint": "Work row by row from the top: use a fuse to light the one above it."},
	"steam": {"name": "The kettle", "place": "Boiler Room", "at": Vector3(49.65, 1.5, -39.89), "turn": 0, "note": [Vector3(46.15, 1.5, -39.89), 0], "text": "The kettle sings at twelve. Two valves feed it, two valves bleed it, and none may stay shut.", "hint": "Open the big feed twice and everything else once."},
	"mirrors": {"name": "The errand of the light", "place": "Batch House", "at": Vector3(34.0, 1.5, -50.03), "turn": 0, "note": [Vector3(40.03, 1.5, -39.15), 3], "text": "Send the light over the wall, down the well and up to the glass.", "hint": "First up, then right, then down, right again and up."},
	"scale": {"name": "The scale", "place": "Annealing Gallery", "at": Vector3(33.5, 0.0, -53.8), "turn": 0, "note": [Vector3(34.35, 1.5, -50.17), 2], "text": "A stone for each day we work, and none for Sunday. Then ring for the weigher.", "hint": "Six stones. You find more on the floors."},
	"organ": {"name": "The pipe organ", "place": "Workshop", "at": Vector3(22.33, 1.5, -58.2), "turn": 3, "note": [Vector3(24.11, 1.5, -48.5), 1], "text": "Turn the crank and listen. Then play it back to the pipes.", "hint": "Third, first, fourth, second, fifth pipe."},
	"roofs": {"name": "Where only birds read", "place": "Packing Annex", "at": Vector3(17.59, 1.5, -36.55), "turn": 3, "note": [Vector3(17.59, 1.5, -40.05), 3], "text": "Three great chimneys, three numbers on their lids. The lowest first. Only birds read them.", "hint": "Take a drone and look down on the three tall chimneys in the west."},
	"magpie": {"name": "The magpie", "place": "Roof terrace", "at": Vector3(5.5, 4.5, -40.0), "turn": 0, "note": [Vector3(10.6, 1.5, -43.59), 0], "text": "The magpie took the key to the brick chimney above the furnace. The chest waits on the terrace.", "hint": "Fly a drone to the chimney on the furnace roof, press E to take the key, and drop it by the chest."},
	"nest": {"name": "The cold egg", "place": "Showroom", "at": Vector3(90.5, 0.0, -28.5), "turn": 0, "note": [Vector3(75.79, 1.5, -31.7), 3], "text": "The egg in the Showroom is cold. Its nest sits on the chimney of the Sheet Hall. Leave through the glass if you must.", "hint": "Carry the egg with a drone and drop it from right above the nest. If it falls, it is back in the Showroom."},
	"switch": {"name": "The top of the tower", "place": "Great Hall", "at": Vector3(-31.5, 35.5, -46.0), "turn": 0, "note": [Vector3(-17.65, 1.5, -44.01), 2], "text": "The last man up the tower left the light switch on its tip. Nobody climbs there twice.", "hint": "Fly a drone to the tip of the clock tower and press E."},
	"hall": {"name": "Through the Great Hall", "place": "Great Hall", "at": Vector3(-8.0, 2.6, -59.7), "turn": 0, "note": [Vector3(-6.41, 1.5, -45.4), 3], "text": "Eight rings hang in the Great Hall for whoever flies. Fifty seconds from the first to the last.", "hint": "The rings show while you fly a drone. Go through them in order. There is a pad in the Great Hall."},
	"sky": {"name": "Over the roofs", "place": "Yard", "at": Vector3(20.4, 12.5, 8.7), "turn": 0, "note": [Vector3(35.6, 1.5, 3.09), 2], "text": "Ten rings over the roofs, from the yard to the high chimneys and back. Seventy seconds.", "hint": "Start with a drone from the yard and stay near the middle of the roofs, or the signal gets weak."},
	"gongs": {"name": "The three gongs", "place": "Warehouse", "at": Vector3(36.4, 5.2, -8.8), "turn": 0, "note": [Vector3(40.3, 1.5, -15.89), 0], "text": "The smallest speaks first and the largest answers. The middle one has the last word.", "hint": "Hit the gongs under the roof of the Warehouse with stones."},
	"tins": {"name": "Five tins", "place": "Packing Annex", "at": Vector3(1.6, 0.09, -41.2), "turn": 0, "note": [Vector3(16.9, 1.5, -43.59), 0], "text": "Five tins on a bench, one stone for each, and thirty seconds from the first.", "hint": "Fill your pockets before you begin. A backpack helps."},
	"tiles": {"name": "The way of glass", "place": "Sheet Hall", "at": Vector3(-27.05, 0.09, -23.43), "turn": 0, "note": [Vector3(-16.4, 1.5, -14.41), 2], "text": "Walk the way of glass: sand, fire, breath, cold. Any other step and you start again.", "hint": "Begin at the south edge of the painted floor and take one plate in each row."},
	"rainbow": {"name": "The missing colour", "place": "Sheet Hall", "at": Vector3(-3.45, 1.5, -34.89), "turn": 0, "note": [Vector3(13.15, 1.5, -34.89), 0], "text": "Six colours stayed and one ran away. Paint it back where it belongs.", "hint": "Take a spray can. Green belongs between yellow and blue."},
	"window": {"name": "The night door", "place": "Canteen", "at": Vector3(45.80, 1.0, -18.52), "turn": 1, "note": [Vector3(61.9, 1.5, -16.1), 2], "text": "The foreman locks the doors. The night shift leaves by the window with the red rag. Four panes and it gives.", "hint": "Break four panes that touch each other, stand close and press E."},
	"sprint": {"name": "Three levers", "place": "Great Hall", "at": Vector3(-30.6, 1.5, -44.01), "turn": 2, "note": [Vector3(-27.1, 1.5, -44.01), 2], "text": "Three levers on three walls of the Great Hall. The first falls back after twenty-five seconds.", "hint": "North wall, west wall, east wall. Run with Shift, or take a friend along."},
	"eyes": {"name": "The glass eyes", "place": "Kiln Shed", "at": Vector3(66.15, 1.9, 14.59), "turn": 2, "note": [Vector3(58.65, 1.5, -6.59), 0], "text": "Four glass eyes sleep in the Kiln Shed. Light wakes them, but not for long.", "hint": "Press F for the lamp and look at each eye from close by. All four must be awake at once."},
	"photo": {"name": "The old photograph", "place": "Packing Room", "at": Vector3(15.0, 1.5, -64.91), "turn": 2, "note": [Vector3(27.6, 1.5, -64.91), 2], "text": "He took the picture in the meadow, the year the fire went out. Stand where he stood and look where he looked.", "hint": "It is the meadow south of the Warehouse, east of the yard."},
	"blink": {"name": "The lamp on the roof", "place": "Furnace Hall", "at": Vector3(21.59, 1.5, 8.65), "turn": 3, "note": [Vector3(21.59, 1.5, 3.75), 3], "text": "The lamp on the furnace chimney still counts. Three numbers, then it rests.", "hint": "Go out to the yard, look up at the chimney and count the flashes."},
}
const DARK := {"fuses": 0.72, "steam": 0.72, "mirrors": 0.72, "organ": 1.15, "roofs": 0.55, "rainbow": 0.85, "photo": 0.60, "scale": 1.9, "tins": 1.9}
const FUSES := [1, 5, 6]
const MIRRORS := {Vector2i(1, 1): 0, Vector2i(1, 0): 0, Vector2i(3, 0): 1, Vector2i(3, 2): 1, Vector2i(4, 2): 0}
const TUNE := [2, 0, 3, 1, 4]
const LIDS := [[Vector3(-26.8, 24.33, -4.0), 4], [Vector3(-21.2, 32.95, -61.2), 1], [Vector3(-34.0, 34.46, -36.0), 7]]
const FLASHES := [3, 5, 2]

var main: Node3D
var nodes := {}
var known := {}
var solved := {}
var bulbs := {}
var asked := {}
var saved := false
var clock := 0.0
var played: Array[int] = []
var beacon: Node3D
var trials: Trials
var flasher: MeshInstance3D
var beam: Node3D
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
	for id: String in ALL:
		var one: Dictionary = ALL[id]
		var node := stand(one.at, one.turn)
		nodes[id] = node
		main.toys.add("q_" + id, 0, 1, light.bind(id))
		note(id, one.note[0], one.note[1], one.text)
		if DARK.has(id):
			work_light(node, DARK[id])
		if has_method("make_" + id):
			call("make_" + id, node)
		else:
			trials.call("make_" + id, node)
	restore()


func stand(at: Vector3, turn: int) -> Node3D:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = turn * PI / 2.0
	add_child(node)
	return node


func done(id: String) -> bool:
	return solved.has(id)


func ink(code: String) -> ShaderMaterial:
	return main.toys.paint(Color(code))


func note(id: String, at: Vector3, turn: int, text: String) -> void:
	var node := stand(at, turn)
	Toys.box(node, Vector3(0, 0, 0.004), Vector3(0.62, 0.44, 0.006), ink("d6c79e"))
	for x: float in [-0.27, 0.27]:
		Toys.ball(node, Vector3(x, 0.18, 0.012), Vector3.ONE * 0.022, ink("8a3b22"))
	Hand.put(node, text, Vector3(0, 0, 0.010), 0.52, 0.030, Hand.PEN, Color(0.10, 0.08, 0.10), hash(id))
	main.toys.shared(node.to_global(Vector3(0, 0, 0.08)), "Read the note", learn.bind(id, true), 1.9)


func work_light(node: Node3D, up: float) -> void:
	var free := up > 1.5
	var at := Vector3(0, up, -0.35 if free else 0.30)
	if free:
		Toys.tube(node, Vector3(0, up / 2.0, -0.40), 0.02, up, ink("2b2d2f"))
	else:
		Toys.box(node, Vector3(0, up + 0.05, 0.15), Vector3(0.025, 0.025, 0.30), ink("2b2d2f"))
	Toys.tube(node, at + Vector3(0, 0.05, 0), 0.09, 0.07, ink("2b2d2f"), 0.05)
	Toys.ball(node, at, Vector3.ONE * 0.07, main.toys.glow(Color(1.0, 0.82, 0.55), 2.6))
	Toys.lamp(node, at + Vector3(0, -0.02, 0.35), Color(1.0, 0.80, 0.55), 1.6, 3.6)


func learn(id: String, loud := false) -> void:
	if not known.has(id):
		known[id] = true
		keep()
	if loud:
		main.hud.announce("%s: \"%s\"" % [ALL[id].name, ALL[id].text])
		main.remember("A note about %s in the %s: \"%s\"" % [ALL[id].name, ALL[id].place, ALL[id].text])


func press(node: Node3D, at: Vector3, text: Variant, do: Callable, id: String, reach := 2.0) -> void:
	main.toys.shared(node.to_global(at), func() -> String: return "" if done(id) else (text if text is String else text.call()), func() -> void:
		learn(id)
		do.call(), reach)


func hang_board() -> void:
	var node := stand(BOARD[0], BOARD[1])
	Toys.box(node, Vector3(0, 0, 0.03), Vector3(1.9, 1.15, 0.06), ink("2a2520"))
	Hand.put(node, "TWENTY LAMPS FOR THE NIGHT SHIFT", Vector3(0, 0.47, 0.065), 1.8, 0.055, Hand.CHALK, Color(0.88, 0.85, 0.76), 20)
	for i in 20:
		var at := Vector3(-0.72 + (i % 5) * 0.36, 0.27 - (i / 5) * 0.25, 0.08)
		Toys.tube(node, at - Vector3(0, 0, 0.015), 0.055, 0.03, ink("5a4a2c")).rotation.x = PI / 2.0
		var bulb := Toys.ball(node, at + Vector3(0, 0, 0.025), Vector3.ONE * 0.085, ink("3b3a36"))
		bulbs[i] = bulb
	main.toys.shared(node.to_global(Vector3(0, 0, 0.1)), "Look at the lamps", func() -> void:
		main.hud.announce("%d of 20 lamps burn. Each puzzle in the factory lights one. Notes about them are on Tab, under Lamps." % solved.size()), 2.4)
	beacon = Node3D.new()
	beacon.position = TOWER
	beacon.visible = false
	add_child(beacon)
	Toys.ball(beacon, Vector3.ZERO, Vector3.ONE * 0.9, main.toys.glow(Color(1.0, 0.82, 0.5), 3.0))
	for side: float in [-1.0, 1.0]:
		var ray := Toys.tube(beacon, Vector3(side * 35.0, 0, 0), 0.4, 70.0, main.toys.glow(Color(1.0, 0.85, 0.55, 0.16), 1.0), 4.0)
		ray.rotation.z = -side * PI / 2.0


func light(value: int, loud: bool, id: String) -> void:
	if value == 0 or solved.has(id):
		return
	solved[id] = true
	known[id] = true
	bulbs[solved.size() - 1].material_override = main.toys.glow(Color(1.0, 0.78, 0.42), 2.4)
	beacon.visible = solved.size() == 20
	if loud:
		var at: Vector3 = nodes[id].global_position
		main.ears.crash("found" if solved.size() % 5 == 0 else "hatch", at, 2.0)
		main.toys.sparkle(at + nodes[id].global_basis.z * 0.3, Color(1.0, 0.8, 0.45), 60, 0.8, 1.6)
		main.hud.announce("All twenty lamps burn. Go out and look at the tower." if beacon.visible else "%s: solved. %d of 20 lamps burn." % [ALL[id].name, solved.size()])
		main.remember("%s is solved. %d of 20 lamps burn." % [ALL[id].name, solved.size()])
	keep()


func solve(id: String) -> void:
	if done(id):
		return
	main.feats.count("puzzles")
	main.toys.put("q_" + id, 1)


func wrong(id: String, text: String) -> void:
	main.ears.crash("empty", nodes[id].global_position, -4.0)
	main.hud.announce(text)


func plate(node: Node3D, size: Vector2, code := "33393a") -> void:
	Toys.box(node, Vector3(0, 0, 0.025), Vector3(size.x, size.y, 0.05), ink(code))
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			Toys.ball(node, Vector3(x * (size.x / 2.0 - 0.05), y * (size.y / 2.0 - 0.05), 0.05), Vector3.ONE * 0.03, ink("8b9096"))


func code_box(node: Node3D, id: String, answer: Array) -> void:
	plate(node, Vector2(0.80, 0.52))
	for i in answer.size():
		var x := -0.24 + i * 0.24
		Toys.box(node, Vector3(x, 0.02, 0.056), Vector3(0.18, 0.24, 0.012), ink("a7b395"))
		var shown := Toys.words(node, "0", Vector3(x, 0.02, 0.064), 0.0046, Color("1a2118"))
		var key := "q_%s_%d" % [id, i]
		main.toys.add(key, 0, 9, func(value: int, loud: bool) -> void:
			shown.text = str(value)
			if loud:
				main.ears.crash("keys", node.global_position, -10.0))
		press(node, Vector3(x, 0.02, 0.1), func() -> String: return "Turn the %s number (%d)" % [["first", "second", "third"][i], main.toys.value(key)], func() -> void:
			main.toys.turn(key)
			if range(answer.size()).all(func(k: int) -> bool: return main.toys.value("q_%s_%d" % [id, k]) == answer[k]):
				solve(id), id)


func make_roofs(node: Node3D) -> void:
	code_box(node, "roofs", LIDS.map(func(one: Array) -> int: return one[1]))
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
	code_box(node, "blink", FLASHES)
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
	flasher.material_override = main.toys.glow(Color(1.0, 0.25, 0.16), 3.0) if on or done("blink") else ink("4a2320")


func make_fuses(node: Node3D) -> void:
	plate(node, Vector2(1.0, 1.0), "26302b")
	var start: Array = range(9).map(func(_i: int) -> int: return 1)
	for one: int in FUSES:
		for k in round_about(one):
			start[k] = 1 - start[k]
	for i in 9:
		var at := Vector3(-0.29 + (i % 3) * 0.29, 0.29 - (i / 3) * 0.29, 0.07)
		Toys.box(node, at - Vector3(0, 0, 0.012), Vector3(0.21, 0.21, 0.02), ink("15161a"))
		var bulb := Toys.box(node, at, Vector3(0.14, 0.14, 0.03), ink("3b3a36"))
		main.toys.add("q_fuses_%d" % i, start[i], 1, func(value: int, _loud: bool) -> void:
			bulb.material_override = main.toys.glow(Color(1.0, 0.72, 0.30), 1.8) if value else ink("3b3a36"))
		main.toys.all["q_fuses_%d" % i].change.call(start[i], false)
		press(node, at + Vector3(0, 0, 0.04), "Touch the fuse", func() -> void:
			for k in round_about(i):
				main.toys.turn("q_fuses_%d" % k)
			main.ears.crash("lever", node.global_position, -8.0)
			if range(9).all(func(k: int) -> bool: return main.toys.value("q_fuses_%d" % k) == 1):
				solve("fuses"), "fuses")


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
	plate(node, Vector2(1.5, 1.0))
	var face := Toys.tube(node, Vector3(0, 0.22, 0.06), 0.21, 0.03, ink("f1ece0"))
	face.rotation.x = PI / 2.0
	for i in 9:
		var a := -2.2 + i * 0.55
		var tick := Toys.box(node, Vector3(sin(a) * 0.17, 0.22 + cos(a) * 0.17, 0.079), Vector3(0.010, 0.035, 0.004), ink("d8342c" if i == 6 else "15161a"))
		tick.rotation.z = -a
	needle = Node3D.new()
	needle.position = Vector3(0, 0.22, 0.084)
	node.add_child(needle)
	Toys.box(needle, Vector3(0, 0.07, 0), Vector3(0.012, 0.16, 0.004), ink("d8342c"))
	Toys.words(node, "12", Vector3(sin(1.1) * 0.27, 0.22 + cos(1.1) * 0.27, 0.06), 0.0020, Color("f1ece0"))
	for i in 4:
		var wheel := Node3D.new()
		wheel.position = Vector3(-0.54 + i * 0.36, -0.24, 0.11)
		node.add_child(wheel)
		var rim := TorusMesh.new()
		rim.inner_radius = [0.095, 0.075, 0.065, 0.080][i]
		rim.outer_radius = rim.inner_radius + 0.022
		Toys.shape(wheel, Vector3.ZERO, rim, ink("d8342c" if i < 2 else "2f6fd0")).rotation.x = PI / 2.0
		for k in 2:
			Toys.box(wheel, Vector3.ZERO, Vector3(rim.inner_radius * 2.0, 0.016, 0.016), ink("8b9096")).rotation.z = k * PI / 2.0
		var key := "q_steam_%d" % i
		main.toys.add(key, 0, 3, func(value: int, loud: bool) -> void:
			wheel.rotation.z = -value * PI / 2.0
			turn_needle()
			if loud:
				main.ears.crash("lever", node.global_position, -8.0))
		press(node, wheel.position, func() -> String: return "%s valve, open %d of 3. Turn it" % ["Feed" if i < 2 else "Bleed", main.toys.value(key)], func() -> void:
			main.toys.turn(key)
			if heat() == 12 and range(4).all(func(k: int) -> bool: return main.toys.value("q_steam_%d" % k) > 0):
				solve("steam"), "steam")
	turn_needle()


func turn_needle() -> void:
	if main.toys.all.has("q_steam_3"):
		create_tween().tween_property(needle, "rotation:z", -clampf(-2.2 + (heat() + 12) * 0.1375, -2.4, 2.4), 0.5)


func make_mirrors(node: Node3D) -> void:
	plate(node, Vector2(1.5, 1.0), "1f2426")
	Toys.ball(node, spot_of(Vector2i(-1, 1)), Vector3.ONE * 0.09, main.toys.glow(Color(1.0, 0.9, 0.6), 2.6))
	var goal := Toys.ball(node, spot_of(Vector2i(4, -1)), Vector3.ONE * 0.11, ink("2f6fd0"))
	goal.name = "goal"
	beam = Node3D.new()
	node.add_child(beam)
	for cell: Vector2i in MIRRORS:
		var pane := Toys.box(node, spot_of(cell), Vector3(0.24, 0.018, 0.05), ink("cfd8dc"))
		var key := "q_mirrors_%d%d" % [cell.x, cell.y]
		main.toys.add(key, 1 - MIRRORS[cell], 1, func(value: int, loud: bool) -> void:
			pane.rotation.z = PI / 4.0 if value == 0 else -PI / 4.0
			trace_light()
			if loud:
				main.ears.crash("keys", node.global_position, -8.0))
		pane.rotation.z = PI / 4.0 if MIRRORS[cell] == 1 else -PI / 4.0
		press(node, spot_of(cell) + Vector3(0, 0, 0.05), "Turn the mirror", func() -> void:
			main.toys.turn(key)
			if trace_light():
				solve("mirrors"), "mirrors")
	trace_light()


static func spot_of(cell: Vector2i) -> Vector3:
	return Vector3(-0.44 + cell.x * 0.24, 0.20 - cell.y * 0.24, 0.085)


func trace_light() -> bool:
	if not main.toys.all.has("q_mirrors_42"):
		return false
	for old in beam.get_children():
		old.queue_free()
	var cell := Vector2i(-1, 1)
	var way := Vector2i(1, 0)
	for step in 24:
		var next := cell + way
		var a := spot_of(cell)
		var b := spot_of(next)
		Toys.box(beam, (a + b) / 2.0, Vector3(maxf(0.014, absf(b.x - a.x)), maxf(0.014, absf(b.y - a.y)), 0.008), main.toys.glow(Color(1.0, 0.86, 0.45), 2.0))
		cell = next
		if cell == Vector2i(4, -1):
			return true
		if cell.x < 0 or cell.x > 4 or cell.y < 0 or cell.y > 2:
			return false
		if MIRRORS.has(cell):
			way = Vector2i(-way.y, -way.x) if main.toys.value("q_mirrors_%d%d" % [cell.x, cell.y]) == 0 else Vector2i(way.y, way.x)
	return false


func make_scale(node: Node3D) -> void:
	Toys.box(node, Vector3(0, 0.05, 0), Vector3(0.9, 0.10, 0.6), ink("33393a"))
	Toys.tube(node, Vector3(0, 0.55, -0.12), 0.045, 0.95, ink("33393a"))
	Toys.box(node, Vector3(0, 1.04, -0.12), Vector3(0.44, 0.30, 0.09), ink("d9a514"))
	var shown := Toys.words(node, "0", Vector3(0, 1.05, -0.07), 0.0050, Color("15161a"))
	pan = Node3D.new()
	pan.position = Vector3(0, 0.62, 0.14)
	node.add_child(pan)
	Toys.tube(pan, Vector3.ZERO, 0.22, 0.03, ink("8b9096"), 0.27)
	Toys.solid(node, Vector3(0, 0.6, 0), Vector3(0.8, 1.2, 0.5))
	Toys.ball(node, Vector3(0.36, 0.72, 0.16), Vector3(0.12, 0.09, 0.12), ink("d9a514"))
	Toys.tube(node, Vector3(0.36, 0.39, 0.16), 0.015, 0.58, ink("33393a"))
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
	press(node, Vector3(0.36, 0.74, 0.18), "Ring for the weigher", func() -> void:
		main.ears.crash("crystal", node.global_position, -2.0)
		if main.toys.value("q_scale_n") == 6:
			solve("scale")
		else:
			wrong("scale", "Nobody nods. That is not the weight of a week's work."), "scale")


func make_organ(node: Node3D) -> void:
	plate(node, Vector2(1.4, 0.36), "5b3a22")
	for i in 5:
		var tall := 0.95 - i * 0.12
		var x := -0.50 + i * 0.20
		Toys.tube(node, Vector3(x, 0.18 + tall / 2.0, 0.10), 0.055, tall, ink("b08d3c"))
		Toys.box(node, Vector3(x, 0.30, 0.152), Vector3(0.05, 0.03, 0.01), ink("15161a"))
		var sound: AudioStreamPlayer3D = main.toys.sound(node, "crystal", Vector3(x, 0.4, 0.1), 5.0, 34.0)
		sound.pitch_scale = 0.5 * pow(2.0, [0, 3, 5, 7, 10][i] / 12.0)
		pipes.append(sound)
		main.toys.add("q_organ_%d" % i, 0, 1, func(_value: int, loud: bool) -> void:
			if loud:
				sound.play())
		press(node, Vector3(x, 0.05, 0.14), "Play the %s pipe" % ["first", "second", "third", "fourth", "fifth"][i], func() -> void:
			main.toys.turn("q_organ_%d" % i)
			played.append(i)
			if played.size() > 5:
				played.pop_front()
			if played.size() == 5 and range(5).all(func(k: int) -> bool: return played[k] == TUNE[k]):
				solve("organ"), "organ")
	Toys.tube(node, Vector3(0.62, -0.08, 0.10), 0.02, 0.14, ink("8b9096")).rotation.x = PI / 2.0
	Toys.ball(node, Vector3(0.62, -0.02, 0.18), Vector3.ONE * 0.06, ink("d8342c"))
	press(node, Vector3(0.66, -0.06, 0.18), "Turn the crank", func() -> void:
		for k in TUNE.size():
			get_tree().create_timer(0.55 * k).timeout.connect(pipes[TUNE[k]].play), "organ")


func _process(delta: float) -> void:
	clock += delta
	blink()
	if beacon.visible:
		beacon.rotation.y += delta * 0.5
	var here: Vector3 = main.player.global_position + Vector3(0, 1.3, 0)
	for id: String in nodes:
		if not known.has(id) and nodes[id].global_position.distance_to(here) < CLOSE:
			learn(id)
			main.hud.announce("%s. It is in the notebook, under Lamps." % ALL[id].name)


func keep() -> void:
	if not saved:
		return
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"solved": solved.keys(), "known": known.keys(), "asked": asked}))


func restore() -> void:
	if not saved or not FileAccess.file_exists(FILE):
		return
	var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not old is Dictionary:
		return
	saved = false
	for id: Variant in old.get("solved", []):
		if id is String and ALL.has(id):
			main.toys.all["q_" + id].value = 1
			light(1, false, id)
	for id: Variant in old.get("known", []):
		if id is String and ALL.has(id):
			known[id] = true
	var steps: Variant = old.get("asked", {})
	if steps is Dictionary:
		for id: Variant in steps:
			if ALL.has(id):
				asked[id] = 1
	saved = true
