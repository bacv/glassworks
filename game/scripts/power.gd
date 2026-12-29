class_name Power
extends Node3D

const WIRES := ["brown", "blue", "black", "grey", "green-yellow"]
const DYES := ["6b3f22", "2a5cb4", "17181a", "8d9192", "b9c42c"]
const STATIONS := ["Storage", "Delivery", "Blockchain"]
const RIGHT := [[1, 4, 5], [3, 2, 1], [2, 3, 4]]
const BOXES := [[Vector3(59.0, 0.0, -66.39), 2], [Vector3(-18.8, 9.3, 9.25), 2], [Vector3(-27.3, 0.09, -35.7), 0]]
const ROUTES := ["storage", "delivery", "chain"]
const CUTS := [[24.0, 71.0, 118.0, 160.0], [13.0, 34.0, 52.0], [27.0, 63.0, 85.0, 97.5]]
const TAPED := [[9.0, 47.0, 95.0, 140.0], [30.0, 45.0], [20.0, 48.0, 71.0, 90.0]]
const GAP := 0.30
const PAPER := Vector3(0.58, 1.70, 0.115)
const SOURCES := {"r02.i12": 1, "r05.i02": 1, "r07.i00": 1, "r02.i11": 2, "r05.i00": 2, "r11.i06": 2, "r07.i01": 3, "r06.i00": 3, "r11.i10": 3, "r06.i01": 4, "r12.i00": 4, "r05.i01": 4, "r03.i01": 5, "r07.i03": 5}
const FIRST := [Vector3(112, -0.05, 22), Vector3(96, -0.08, 22), Vector3(78, -0.06, 22), Vector3(62, -0.04, 22), Vector3(47, -0.06, 22)]
const SECOND := [Vector3(-60, -0.11, 27), Vector3(-42, -0.94, 27), Vector3(-24, -1.0, 27), Vector3(-6, -1.0, 27), Vector3(12, -0.8, 27), Vector3(30, -0.79, 27), Vector3(48, -0.77, 27), Vector3(66, -1.0, 27), Vector3(84, -0.91, 27), Vector3(102, -1.0, 27), Vector3(120, -0.59, 27)]
const TAP := Vector3(30, -0.79, 27)
const INTAKE := Vector3(30, 0.0, 20)
const DRUM := Vector3(55.0, -0.05, 23.5)
const TALL := 7.4
const REST := 240.0
const LONELY := 900.0
const HOLDS := 3
const NOTES := [
	[Vector3(62.0, 1.45, 22.17), 0, "Line 1 came down in the storm. Line 2 behind the ditch still runs. Cable is on the drum here."],
	[Vector3(30.0, 0.95, 27.17), 0, "Open the knife switch BEFORE you hook on the cable. Close it when both ends sit. Signed, the man with one glove."],
	[Vector3(30.0, 2.05, 20.17), 0, "Main to OFF before you touch the terminals. One wrong wire in any box, and this main trips."],
	[0, 0, "STORAGE. Three wires. Green-yellow at the bottom, grey in the middle. Never black."],
	[1, 0, "DELIVERY. Three wires. Blue between two dark ones. Grey and green-yellow stay out."],
	[2, 0, "BLOCKCHAIN. Every wire follows from the one before. It begins with the middle wire of Delivery."],
	[Vector3(36.0, 1.45, 3.05), 2, "To the new electrician: black never sits at the bottom. Not in any box."],
	[Vector3(-6.5, 1.45, -9.93), 0, "What Delivery has at the bottom, Storage has at the top."],
	[Vector3(10.07, 1.02, -75.0), 3, "Blockchain goes on with the top of Delivery and ends with the middle of Storage."],
	[Vector3(22.12, 1.45, -3.45), 1, "Out of wire? Stoves, mixers, ovens, cutting wheels, boilers, glass cases with a light: work on them and pull it out."],
	[Vector3(30.0, 0.70, 20.17), 0, "Three cables leave this box. One runs out east, round the whole Showroom, and back to the room in the north-east corner. One climbs the front wall and goes west along the roof. One goes round the west side into the Sheet Hall, to the room without a window."],
	[Vector3(47.0, 1.45, 22.17), 0, "Mice got at all three cables, in more than one place. Any wire will do for a repair. With the main on, a broken spot spits now and then. Listen."],
]

var main: Node3D
var pocket := [0, 0, 0, 0, 0, 0]
var cable := false
var helped := false
var resting := 0.0
var touched := -1.0
var clock := 0.0
var pictures: Array = []
var frame := Transform3D.IDENTITY
var cuts: Array = [[], [], []]
var shown := -1
var live_parts: Array = [[], [], []]
var bulk := {}
var hum: AudioStreamPlayer3D
var spitting := 0.0


func _ready() -> void:
	poles()
	intake()
	tap()
	drum()
	for i in 3:
		station(i)
		frame = Transform3D.IDENTITY
		lay(i)
	for i in NOTES.size():
		note(i)
	finish_bulk()
	main.toys.moved.connect(func(key: String) -> void:
		if key.begins_with("power_"):
			touched = clock)
	main.hunt.worked.connect(strip)


func value(key: String) -> int:
	return main.toys.value("power_" + key)


func put(key: String, to: int) -> void:
	main.toys.put("power_" + key, to)


func live() -> bool:
	return value("lead") == 2 and value("tap") == 0 and value("main") == 2


func stand(at: Vector3, turn := 0) -> Node3D:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = turn * PI / 2.0
	add_child(node)
	return node


func add(material: Material, mesh: Mesh, at: Transform3D) -> void:
	if not bulk.has(material):
		bulk[material] = SurfaceTool.new()
		bulk[material].begin(Mesh.PRIMITIVE_TRIANGLES)
	bulk[material].append_from(mesh, 0, frame * at)


func rod(material: Material, a: Vector3, b: Vector3, thick: float, thin := -1.0, sides := 8) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = thick
	mesh.top_radius = thick if thin < 0.0 else thin
	mesh.height = a.distance_to(b)
	mesh.radial_segments = sides
	mesh.rings = 0
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	add(material, mesh, Transform3D(Basis(side, up, side.cross(up)), (a + b) / 2.0))


func block(material: Material, at: Vector3, size: Vector3, turn := Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	add(material, mesh, Transform3D(Basis.from_euler(turn), at))


func rope(material: Material, a: Vector3, b: Vector3, sag: float, thick := 0.018) -> void:
	var before := a
	for i in range(1, 9):
		var t := i / 8.0
		var here := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		rod(material, before, here, thick, -1.0, 4)
		before = here


func finish_bulk() -> void:
	for material: Material in bulk:
		var node := MeshInstance3D.new()
		node.mesh = bulk[material].commit()
		node.material_override = material
		add_child(node)
	bulk.clear()


func arms(at: Vector3) -> Array:
	return [-0.95, 0.0, 0.95].map(func(z: float) -> Vector3: return at + Vector3(0, TALL + (0.30 if z else 0.52), z))


func pole(at: Vector3, cans := 0) -> void:
	var wood := Relics.wood(Color("7d5a40"))
	var pale := Relics.metal(Color("d9dad6"), 0.12)
	var dark: Material = main.toys.paint(Color("26282a"))
	rod(wood, at - Vector3(0, 0.6, 0), at + Vector3(0, TALL + 0.4, 0), 0.16, 0.11)
	block(wood, at + Vector3(0.12, TALL, 0), Vector3(0.10, 0.13, 2.3))
	for side: float in [-1.0, 1.0]:
		rod(wood, at + Vector3(0.12, TALL - 0.7, 0), at + Vector3(0.12, TALL - 0.05, side * 0.7), 0.025, -1.0, 4)
	for top: Vector3 in arms(at):
		rod(pale, top - Vector3(0, 0.2, 0), top, 0.055, 0.035)
	for i in cans:
		var z := 0.36 * (1.0 if i else -1.0)
		var middle := at + Vector3(-0.12, TALL - 1.5 - i * 0.12, z)
		rod(pale, middle - Vector3(0, 0.36, 0), middle + Vector3(0, 0.36, 0), 0.23, -1.0, 14)
		rod(pale, middle + Vector3(0, 0.36, 0), middle + Vector3(0, 0.42, 0), 0.20, 0.08, 14)
		rod(dark, middle + Vector3(0, 0.40, 0), middle + Vector3(0.05, 0.62, 0), 0.03)
		rope(dark, middle + Vector3(0.05, 0.62, 0), at + Vector3(0, TALL + 0.3, z * 2.6), 0.15, 0.010)
	Toys.solid(self, at + Vector3(0, 1.6, 0), Vector3(0.26, 3.4, 0.26))


func line(all: Array, from: int, to: int) -> void:
	var dark: Material = main.toys.paint(Color("26282a"))
	for i in range(from, to):
		var a := arms(all[i])
		var b := arms(all[i + 1])
		for k in 3:
			rope(dark, a[k], b[k], 0.75)


func poles() -> void:
	var dark: Material = main.toys.paint(Color("26282a"))
	for i in FIRST.size():
		pole(FIRST[i], 2 if i == 3 else 0)
	line(FIRST, 0, 3)
	for i in SECOND.size():
		pole(SECOND[i], 1 if SECOND[i] == TAP else 0)
	line(SECOND, 0, SECOND.size() - 1)
	pole(INTAKE, 2)
	var a := arms(FIRST[4])
	var b := arms(INTAKE)
	for k in 3:
		rope(dark, a[k], b[k], 0.6)
		var top: Vector3 = arms(FIRST[3])[k]
		var way := Vector3(-1.6 - k * 0.9, 0, (k - 1) * 0.5)
		var foot := Vector3(top.x, 0.0, top.z) + way
		rope(dark, top, foot, 0.5)
		rope(dark, foot, foot + Vector3(-1.7, 0.02, 0.6 * (k - 1)), 0.0)
		if k == 1:
			var end: Vector3 = arms(FIRST[4])[k]
			rope(dark, end, Vector3(end.x + 1.4, 0.02, end.z + 0.4), 0.4)


func press(node: Node3D, at: Vector3, text: Callable, do: Callable, reach := 2.0) -> void:
	main.toys.shared(node.to_global(at), text, do, reach)


static func paper(i: int) -> Array:
	var one: Array = NOTES[i]
	if one[0] is Vector3:
		return [one[0], one[1]]
	var box: Array = BOXES[one[0]]
	return [box[0] + Basis(Vector3.UP, box[1] * PI / 2.0) * PAPER, box[1]]


func note(i: int) -> void:
	var one: Array = NOTES[i]
	var spot := paper(i)
	var node := stand(spot[0], spot[1])
	node.rotate_object_local(Vector3.BACK, (hash(i) % 100 - 50) * 0.002)
	Toys.box(node, Vector3(0, 0, 0.004), Vector3(0.34, 0.25, 0.004), main.toys.paint(Color(["b9a77c", "a99a78", "c2b48e"][i % 3])))
	Hand.put(node, one[2], Vector3(0, 0, 0.0075), 0.29, 0.0165, Hand.PEN, Color(0.10, 0.08, 0.10), i + 70)
	main.toys.shared(node.to_global(Vector3(0, 0, 0.06)), "Read the scrap of paper", func() -> void: read(i), 1.9)


func read(i: int) -> void:
	main.hud.announce("\"%s\"" % NOTES[i][2])
	var known: int = main.quests.known.get("power", 0)
	if known & (1 << i) == 0:
		main.quests.known["power"] = known | (1 << i)
		main.quests.keep()
		main.remember("A scrap of paper about the power says: \"%s\"" % NOTES[i][2])


func told() -> PackedStringArray:
	var out: PackedStringArray = []
	for i in NOTES.size():
		if int(main.quests.known.get("power", 0)) & (1 << i):
			out.append(NOTES[i][2])
	return out


func bang(at: Vector3, text: String) -> void:
	main.ears.crash("pane_small1", at, 0.0)
	main.ears.crash("rod_clash", at, 4.0)
	main.toys.sparkle(at, Color(0.75, 0.88, 1.0), 70, 0.7, 0.8)
	main.hud.announce(text)


func intake() -> void:
	var node := stand(INTAKE + Vector3(0, 0, 0.20))
	var dark: Material = main.toys.paint(Color("26282a"))
	Toys.box(node, Vector3(0, 1.35, 0.0), Vector3(0.62, 0.92, 0.16), Relics.metal(Color("6f7d68"), 0.5))
	Toys.box(node, Vector3(0, 1.35, 0.085), Vector3(0.52, 0.82, 0.01), dark)
	Hand.put(node, "OFF    1    2", Vector3(0, 1.66, 0.095), 0.5, 0.06, Hand.CHALK, Color(0.86, 0.84, 0.74), 41)
	for x: float in [-0.12, 0.0, 0.12]:
		Toys.tube(node, Vector3(x, 1.03, 0.10), 0.022, 0.05, Relics.metal(Color("b08040"), 0.2)).rotation.x = PI / 2.0
	var arm := Node3D.new()
	arm.position = Vector3(0, 1.40, 0.10)
	node.add_child(arm)
	Toys.box(arm, Vector3(0, 0.10, 0.02), Vector3(0.035, 0.22, 0.03), Relics.metal(Color("9a2c1e"), 0.3))
	var bulb := Toys.ball(node, Vector3(0.19, 1.05, 0.10), Vector3.ONE * 0.05, Relics.metal(Color("3b3a36"), 0.4))
	hum = main.toys.sound(node, "rod_hum", Vector3(0, 1.4, 0), 1.6, 12.0, true)
	hum.volume_db = -14.0
	hum.pitch_scale = 0.5
	var lead := Node3D.new()
	add_child(lead)
	var points := [TAP + Vector3(0, 2.0, -0.2), INTAKE + Vector3(0, 1.0, 0.32)]
	var before: Vector3 = points[0]
	for i in range(1, 13):
		var t := i / 12.0
		var here: Vector3 = points[0].lerp(points[1], t) - Vector3(0, 1.0 * 4.0 * t * (1.0 - t), 0)
		var piece := Toys.box(lead, (before + here) / 2.0, Vector3(0.045, 0.045, before.distance_to(here) + 0.02), dark)
		piece.look_at_from_position((before + here) / 2.0, here)
		before = here
	var loose := Toys.tube(self, TAP + Vector3(0.0, 1.05, 0.24), 0.17, 0.10, dark)
	var change := func(_value: int, _loud: bool) -> void:
		lead.visible = value("lead") == 2
		loose.visible = value("lead") == 1
		arm.rotation.z = [0.7, 0.0, -0.7][value("main")]
		var on := live()
		bulb.material_override = main.toys.glow(Color(0.4, 1.0, 0.45), 2.0) if on else Relics.metal(Color("3b3a36"), 0.4)
		if on != hum.playing:
			if on:
				hum.play()
			else:
				hum.stop()
	main.toys.add("power_lead", 0, 2, change)
	main.toys.add("power_tap", 0, 1, change)
	main.toys.add("power_main", 1, 2, change)
	change.call(0, false)
	press(node, Vector3(0, 1.45, 0.14), func() -> String: return "Turn the main switch to %s" % ["line 1", "line 2", "off"][value("main")], func() -> void:
		var to := (value("main") + 1) % 3
		put("main", to)
		main.ears.crash("lever", INTAKE + Vector3(0, 1.4, 0), -2.0)
		if to == 1:
			main.hud.announce("Line 1. Nothing. That is the one with the wires in the grass.")
		elif to == 2 and live():
			helped = true
			main.ears.crash("boom", INTAKE + Vector3(0, 1.4, 0), -12.0)
			main.hud.announce("Line 2. The box hums. The factory has power. Now the three boxes: Storage, Delivery, Blockchain.")
		elif to == 2:
			main.hud.announce("Line 2. Nothing yet. %s" % ("The knife switch on the pole is still open." if value("lead") == 2 else "No cable leads from line 2 to this box."))
		else:
			main.hud.announce("The main switch is off."))
	press(node, Vector3(0, 1.0, 0.14), func() -> String: return "Screw the cable to the terminals" if value("lead") == 1 else "", func() -> void:
		if value("main") != 0:
			bang(INTAKE + Vector3(0, 1.0, 0.4), "A bang and a blue flash. The main switch was not off. The cable jumps out of your hands.")
			return
		if value("tap") == 0:
			put("lead", 0)
			bang(INTAKE + Vector3(0, 1.0, 0.4), "The cable was live! It is burnt now. Take a new piece, and open the knife switch first.")
			return
		helped = true
		put("lead", 2)
		main.ears.crash("keys", INTAKE + Vector3(0, 1.0, 0.3), 0.0)
		main.hud.announce("The cable sits. Now close the knife switch on the pole, and turn the main to line 2."))


func tap() -> void:
	var node := stand(TAP + Vector3(0, 0, 0.19))
	Toys.box(node, Vector3(0, 2.05, 0), Vector3(0.40, 0.46, 0.10), Relics.metal(Color("5d5a50"), 0.6))
	var copper := Relics.metal(Color("b5793a"), 0.15)
	var blade := Node3D.new()
	blade.position = Vector3(0, 1.94, 0.07)
	node.add_child(blade)
	for x: float in [-0.08, 0.0, 0.08]:
		Toys.box(blade, Vector3(x, 0.11, 0), Vector3(0.018, 0.22, 0.008), copper)
		Toys.box(node, Vector3(x, 1.92, 0.06), Vector3(0.03, 0.05, 0.03), copper)
		Toys.box(node, Vector3(x, 2.17, 0.06), Vector3(0.03, 0.05, 0.03), copper)
	Toys.box(blade, Vector3(0, 0.24, 0.01), Vector3(0.24, 0.04, 0.03), Relics.wood(Color("5a3a26")))
	main.toys.all["power_tap"].change = func(_value: int, _loud: bool) -> void:
		blade.rotation.x = 1.25 if value("tap") else 0.0
		main.toys.all["power_lead"].change.call(0, false)
	press(node, Vector3(0, 2.05, 0.10), func() -> String: return "Close the knife switch" if value("tap") else "Open the knife switch", func() -> void:
		put("tap", 1 - value("tap"))
		main.ears.crash("lever", TAP + Vector3(0, 2, 0), -2.0)
		if value("tap") == 0 and value("lead") == 1:
			put("lead", 0)
			bang(TAP + Vector3(0, 1.2, 0.3), "The loose end of the cable whips and burns. Screw it down at the box before you close the switch.")
		elif live():
			helped = true
			main.hud.announce("The box by the yard begins to hum. The factory has power."), 2.6)
	press(node, Vector3(0, 1.50, 0.10), func() -> String: return "Hook the cable to line 2" if cable and value("lead") == 0 else "", func() -> void:
		cable = false
		if value("tap") == 0:
			bang(TAP + Vector3(0, 2.0, 0.3), "The knife switch was closed! A blue flash, and the cable is burnt. Take a new piece from the drum.")
			return
		helped = true
		put("lead", 1)
		main.ears.crash("keys", TAP + Vector3(0, 1.8, 0.2), 0.0)
		main.hud.announce("One end hangs on line 2. The other end belongs into the box by the yard."), 2.6)


func drum() -> void:
	var wood := Relics.wood(Color("9a7a52"))
	for x: float in [-0.28, 0.28]:
		rod(wood, DRUM + Vector3(x - 0.03, 0.5, 0), DRUM + Vector3(x + 0.03, 0.5, 0), 0.5, -1.0, 18)
	rod(main.toys.paint(Color("1d1f21")), DRUM + Vector3(-0.25, 0.5, 0), DRUM + Vector3(0.25, 0.5, 0), 0.34, -1.0, 16)
	Toys.solid(self, DRUM + Vector3(0, 0.5, 0), Vector3(0.62, 0.95, 0.8))
	press(self, DRUM + Vector3(0, 0.7, 0), func() -> String: return "" if cable else "Cut a long piece of cable from the drum", func() -> void:
		cable = true
		main.ears.crash("wood1", DRUM, 0.0)
		main.hud.announce("A long, heavy cable over your shoulder. It would reach from pole to pole."))


func strip(thing: Dictionary) -> void:
	if not SOURCES.has(thing.id):
		return
	var kind: int = SOURCES[thing.id]
	if pocket[kind] >= HOLDS:
		return
	pocket[kind] += 1
	main.ears.once("keys", -8.0)
	main.hud.announce("%s: you pull a good %s wire out of it. You carry: %s." % [thing.name, WIRES[kind - 1], carried()])
	main.remember("Your teammate pulled a %s wire out of the %s." % [WIRES[kind - 1], thing.name])


func looked_at(thing: Dictionary) -> void:
	if thing.type == "item" and (main.hunt.results.has(thing.id) or main.link == null):
		strip(thing)


func carried() -> String:
	var out: PackedStringArray = []
	for i in range(1, 6):
		if pocket[i]:
			out.append(WIRES[i - 1] if pocket[i] == 1 else "%d %s" % [pocket[i], WIRES[i - 1]])
	return ", ".join(out) if out else "no wires"


func next_wire(now: int) -> int:
	for i in range(now + 1, 6):
		if pocket[i]:
			return i
	return 0


func station(i: int) -> void:
	var node := stand(BOXES[i][0], BOXES[i][1])
	frame = node.transform
	var dark: Material = main.toys.paint(Color("202325"))
	var case := Relics.metal([Color("8a7a56"), Color("55707a"), Color("7a4a3a")][i], 0.5)
	if i < 2:
		for x: float in [-0.27, 0.27]:
			Toys.box(node, Vector3(x, 0.5, -0.05), Vector3(0.06, 1.1, 0.06), Relics.metal(Color("5d5a50"), 0.6))
	Toys.box(node, Vector3(0, 1.38, 0), Vector3(0.74, 0.92, 0.16), case)
	Toys.box(node, Vector3(0, 1.34, 0.083), Vector3(0.64, 0.74, 0.008), dark)
	var door := Toys.box(node, Vector3(-0.50, 1.38, 0.24), Vector3(0.03, 0.90, 0.36), case)
	door.rotation.y = -0.6
	Toys.box(node, Vector3(0.56, 1.70, 0.10), Vector3(0.44, 0.34, 0.02), Relics.wood(Color("8a6a48")))
	Toys.box(node, Vector3(0.40, 1.70, 0.06), Vector3(0.20, 0.05, 0.06), dark)
	Hand.put(node, STATIONS[i].to_upper(), Vector3(0, 1.775, 0.095), 0.66, 0.062, Hand.CHALK, Color(0.88, 0.86, 0.78), 50 + i)
	var copper := Relics.metal(Color("b5793a"), 0.15)
	for k in 3:
		var y := 1.60 - k * 0.17
		for x: float in [-0.25, 0.09]:
			Toys.tube(node, Vector3(x, y, 0.10), 0.026, 0.035, copper).rotation.x = PI / 2.0
		var strand := Toys.box(node, Vector3(-0.08, y - 0.012, 0.118), Vector3(0.34, 0.026, 0.022), dark)
		strand.visible = false
		var key := "w_%d_%d" % [i, k]
		main.toys.add("power_" + key, 0, 5, func(now: int, loud: bool) -> void:
			strand.visible = now > 0
			if now:
				strand.material_override = main.toys.paint(Color(DYES[now - 1]))
			if loud:
				main.ears.crash("tick", node.global_position + Vector3(0, 1.4, 0), -4.0))
		press(node, Vector3(-0.08, y, 0.13), func() -> String: return offer(i, key, k), func() -> void: change_wire(key))
	var arm := Node3D.new()
	arm.position = Vector3(0.23, 1.30, 0.10)
	node.add_child(arm)
	Toys.box(arm, Vector3(0, 0.09, 0.03), Vector3(0.04, 0.20, 0.03), Relics.metal(Color("9a2c1e"), 0.3))
	call(["storage", "delivery", "chain"][i], node)
	var light := Toys.lamp(node, Vector3(0, 2.1, 0.9), [Color(1.0, 0.86, 0.72), Color(1.0, 0.75, 0.45), Color(1.0, 0.72, 0.55)][i], 1.4, 5.0)
	light.visible = false
	main.toys.add("power_on_%d" % i, 0, 1, func(now: int, loud: bool) -> void:
		arm.rotation.x = 1.5 if now else 0.0
		light.visible = now == 1
		for part: Array in live_parts[i]:
			part[0].material_override = part[1] if now else part[2]
			if part.size() > 3:
				part[3].visible = now == 1
		if now == 0:
			return
		if loud:
			main.ears.crash("hatch", node.global_position, 2.0)
			main.toys.sparkle(node.global_position + Vector3(0, 1.5, 0.4), Color(1.0, 0.85, 0.5), 60, 0.8, 1.6)
		if range(3).all(func(n: int) -> bool: return value("on_%d" % n) == 1):
			complete(loud))
	press(node, Vector3(0.23, 1.32, 0.16), func() -> String: return "Switch on %s" % STATIONS[i] if value("on_%d" % i) == 0 else "", func() -> void: pull(i))


func offer(i: int, key: String, k: int) -> String:
	if value("on_%d" % i):
		return ""
	var now := value(key)
	var next := next_wire(now)
	var where: String = ["top", "middle", "bottom"][k]
	if next:
		return "Put the %s wire in the %s" % [WIRES[next - 1], where]
	return "Take the %s wire out" % WIRES[now - 1] if now else "Look at the empty %s clamps" % where


func change_wire(key: String) -> void:
	var now := value(key)
	var next := next_wire(now)
	if now == 0 and next == 0:
		main.hud.announce("Two clamps and no wire. You carry none. Things that once had a plug still have good wire in them: work on one.")
		return
	helped = true
	if now:
		pocket[now] += 1
	if next:
		pocket[next] -= 1
	put(key, next)
	main.hud.announce("You carry: %s." % carried())


func pull(i: int) -> void:
	var at: Vector3 = BOXES[i][0] + Basis(Vector3.UP, BOXES[i][1] * PI / 2.0) * Vector3(0, 1.4, 0.3)
	main.ears.crash("lever", at, -2.0)
	if not live():
		main.hud.announce("Dead. No power comes in from outside.")
		return
	if not whole(i):
		main.hud.announce("Dead. The yard has power, but the cable is broken somewhere on its way here.")
		return
	var now := range(3).map(func(k: int) -> int: return value("w_%d_%d" % [i, k]))
	if 0 in now:
		main.hud.announce("Nothing. There are still empty clamps.")
		return
	helped = true
	if now == RIGHT[i]:
		put("on_%d" % i, 1)
		if range(3).any(func(n: int) -> bool: return value("on_%d" % n) == 0):
			main.hud.announce("%s runs." % STATIONS[i])
		return
	for k in 3:
		pocket[now[k]] += 1
		put("w_%d_%d" % [i, k], 0)
	put("main", 0)
	bang(at, "A bang, and it is dark. The wires were wrong. They hang loose again, and the main switch by the yard has tripped.")


func complete(loud: bool) -> void:
	resting = REST
	if not loud:
		return
	main.ears.once("found", -2.0)
	if helped:
		main.feats.count("power")
		main.hud.crown("Power to the stack", "Storage, Delivery and Blockchain run again.")
		main.remember("The power is back. Storage, Delivery and Blockchain run again.")
	else:
		main.hud.add_line("", "Storage, Delivery and Blockchain have power again. In a few minutes the wires come loose, then you can try.")
	helped = false


func put_back() -> void:
	resting = 0.0
	touched = -1.0
	helped = false
	cable = false
	pocket = [0, 0, 0, 0, 0, 0]
	for key: String in main.toys.all:
		if key.begins_with("power_"):
			main.toys.back(key)


func _process(delta: float) -> void:
	clock += delta
	if resting > 0.0:
		resting -= delta
		if resting <= 0.0:
			put_back()
	elif touched >= 0.0 and clock - touched > LONELY:
		put_back()
	if int(clock / 1.6) % 2 != shown:
		shown = int(clock / 1.6) % 2
		for one: Array in pictures:
			one[0].albedo_texture = one[1][shown]
	spitting -= delta
	if spitting <= 0.0:
		spitting = randf_range(2.0, 7.0)
		var at: Vector3 = FIRST[3] + Vector3(-4.0, 0.15, 0.0)
		if main.player.global_position.distance_to(at) < 45.0:
			main.toys.sparkle(at, Color(0.7, 0.85, 1.0), 16, 0.3, 0.5)
			main.ears.crash("tick", at, 2.0)
		if live():
			spit()


func screen(to: Node3D, i: int, at: Vector3, size: Vector2, tilt: float) -> void:
	var off: Material = main.toys.paint(Color("12181a"))
	var glass := QuadMesh.new()
	glass.size = size
	var face := Toys.shape(to, at + Vector3(0, 0, 0.004), glass, off)
	face.rotation.x = tilt
	if pictures.size() <= i:
		var called: String = ["storage", "delivery", "blockchain"][i]
		var frames := range(2).map(func(n: int) -> Texture2D: return load("res://textures/screens/%s%d.png" % [called, n]))
		var lit := picture(frames[0])
		lit.albedo_color = Color(1.5, 1.5, 1.5)
		pictures.append([lit, frames])
	live_parts[i].append([face, pictures[i][0], off])


func picture(from: Texture2D, clear := false) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.albedo_texture = from
	made.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if clear:
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.roughness = 1.0
		made.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		made.albedo_color = Color(0.4, 0.4, 0.4)
	else:
		made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return made


func whole(i: int) -> bool:
	return range(CUTS[i].size()).all(func(j: int) -> bool: return value("b_%d_%d" % [i, j]) == 1)


func spit() -> void:
	for i in 3:
		for j in cuts[i].size():
			var at: Vector3 = cuts[i][j]
			if value("b_%d_%d" % [i, j]) == 0 and at.distance_to(main.player.global_position) < 22.0:
				main.toys.sparkle(at, Color(0.7, 0.85, 1.0), 12, 0.22, 0.4)
				main.ears.crash("tick", at, 0.0)
				return


func mend(i: int, j: int) -> void:
	var most := 0
	for k in range(1, 6):
		if pocket[k] > pocket[most]:
			most = k
	if most == 0:
		main.hud.announce("The cable is bitten through. A piece of wire would mend it, but you carry none.")
		return
	helped = true
	pocket[most] -= 1
	put("b_%d_%d" % [i, j], 1)
	main.ears.crash("keys", cuts[i][j], -4.0)
	main.hud.announce("You twist a %s wire into the break. %s" % [WIRES[most - 1], "This cable is whole again." if whole(i) else "But this was not the only one."])


func lay(i: int) -> void:
	var raw: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/cables.json"))[ROUTES[i]]
	var line: Array[Vector3] = [INTAKE + Vector3([0.14, -0.05, -0.16][i], 0.92, 0.24)]
	for p: Array in raw:
		line.append(Vector3(p[0], p[1], p[2]))
	line.append(BOXES[i][0] + Basis(Vector3.UP, BOXES[i][1] * PI / 2.0) * Vector3(0, 0.95, 0.0))
	var dark: Material = main.toys.paint(Color("26282a"))
	var tape: Material = main.toys.paint(Color("111213"))
	var copper := Relics.metal(Color("b5793a"), 0.15)
	var wood := Relics.wood(Color("7d5a40"))
	var gone := 0.0
	var stake := 6.0
	for n in line.size() - 1:
		var a := line[n]
		var b := line[n + 1]
		var long := a.distance_to(b)
		var way := (b - a) / long
		var done := 0.0
		for j in CUTS[i].size():
			var from: float = CUTS[i][j] - gone
			if from < 0.0 or from >= long:
				continue
			from = clampf(from, 0.05, maxf(long - GAP - 0.05, 0.05))
			var one := a + way * from
			var two := a + way * minf(from + GAP, long)
			rod(dark, a + way * done, one, 0.018, -1.0, 5)
			done = minf(from + GAP, long)
			var side := way.cross(Vector3.UP).normalized() if absf(way.y) < 0.9 else Vector3.RIGHT
			for k in 3:
				rod(copper, one, one + way * 0.05 + side * (k - 1) * 0.018 + Vector3(0, 0.012 * (k % 2), 0), 0.003, 0.002, 4)
				rod(copper, two, two - way * 0.045 + side * (k - 1) * 0.02 + Vector3(0, 0.010, 0), 0.003, 0.002, 4)
			cuts[i].append((one + two) / 2.0)
			var joint := Node3D.new()
			add_child(joint)
			joint.look_at_from_position((one + two) / 2.0, two, Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT)
			Toys.box(joint, Vector3.ZERO, Vector3(0.026, 0.026, one.distance_to(two) + 0.04), main.toys.paint(Color("2a5cb4")))
			Toys.box(joint, Vector3.ZERO, Vector3(0.036, 0.036, 0.09), tape)
			joint.visible = false
			main.toys.add("power_b_%d_%d" % [i, j], 0, 1, func(now: int, _loud: bool) -> void: joint.visible = now == 1)
			main.toys.shared((one + two) / 2.0 + Vector3(0, 0.12, 0), func() -> String: return "Mend the cable" if value("b_%d_%d" % [i, j]) == 0 else "", mend.bind(i, j), 1.7)
		rod(dark, a + way * done, b, 0.018, -1.0, 5)
		for d: float in TAPED[i]:
			if d >= gone and d < gone + long:
				var p := a + way * (d - gone)
				rod(tape, p, p + way * 0.10, 0.026, -1.0, 6)
		if i == 0:
			while stake < gone + long:
				var p := a + way * (stake - gone) + Vector3(0, 0, 0.12)
				rod(wood, p - Vector3(0, 0.2, 0), p + Vector3(0, 0.62, 0), 0.028, 0.022, 5)
				stake += 9.0
		gone += long


func computer(to: Node3D, at: Vector3, turn: float) -> void:
	var node := Node3D.new()
	node.position = at
	node.rotation = Vector3(0.05, turn, 0.04)
	to.add_child(node)
	var beige := Relics.plastic(Color("b8b09a"))
	var dark: Material = main.toys.paint(Color("2a2c2c"))
	Toys.box(node, Vector3(0, 0.09, 0), Vector3(0.62, 0.18, 0.52), beige)
	Toys.box(node, Vector3(0.14, 0.10, 0.262), Vector3(0.22, 0.03, 0.006), dark)
	Toys.box(node, Vector3(-0.24, 0.10, 0.262), Vector3(0.05, 0.05, 0.010), dark)
	Toys.tube(node, Vector3(0, 0.205, 0), 0.15, 0.05, beige)
	for side: Array in [[Vector3(0, 0.63, 0.16), Vector3(0.62, 0.07, 0.16)], [Vector3(0, 0.27, 0.16), Vector3(0.62, 0.09, 0.16)], [Vector3(-0.28, 0.45, 0.16), Vector3(0.06, 0.30, 0.16)], [Vector3(0.28, 0.45, 0.16), Vector3(0.06, 0.30, 0.16)], [Vector3(0, 0.45, -0.02), Vector3(0.58, 0.40, 0.24)], [Vector3(0, 0.44, -0.20), Vector3(0.40, 0.28, 0.18)]]:
		Toys.box(node, side[0], side[1], beige)
	screen(node, 0, Vector3(0, 0.455, 0.175), Vector2(0.43, 0.269), 0.0)


func storage(node: Node3D) -> void:
	computer(node, Vector3(1.25, 0.0, 0.42), -0.30)
	computer(node, Vector3(2.08, 0.0, 0.50), -0.55)
	computer(node, Vector3(-1.35, 0.0, 0.42), 0.4)
	var greens := [main.toys.paint(Color("3f5a25")), main.toys.paint(Color("55702f"))]
	var pinks := [main.toys.paint(Color("c983a5")), main.toys.paint(Color("a84f86"))]
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	for i in 46:
		var at := Vector3(dice.randf_range(-2.4, 3.1), 0.0, dice.randf_range(0.0, 1.0))
		if absf(at.x) < 0.75 and at.z > -0.2:
			continue
		var tall := dice.randf_range(0.18, 0.42)
		for k in 3:
			var way := Vector3(dice.randf_range(-0.16, 0.16), tall, dice.randf_range(-0.16, 0.16))
			rod(greens[(i + k) % 2], at, at + way, 0.012, 0.002, 4)
		if i % 3 == 0 and at.z < 0.45:
			rod(pinks[i % 2], at + Vector3(0.02, tall * 0.8, 0), at + Vector3(0.05, tall * 0.8 + 0.18, 0.02), 0.035, 0.006, 6)
	for top: Vector3 in [Vector3(1.35, 0.72, 0.42), Vector3(-1.45, 0.72, 0.42)]:
		for k in 16:
			var a: Vector3 = top + Vector3(dice.randf_range(-0.28, 0.28), dice.randf_range(-0.5, 0.02), dice.randf_range(-0.25, 0.05))
			block(greens[k % 2], a, Vector3(0.10, 0.012, 0.08), Vector3(dice.randf_range(-0.8, 0.8), dice.randf_range(0, TAU), dice.randf_range(-0.8, 0.8)))


func delivery(node: Node3D) -> void:
	var steel := Relics.metal(Color("8b9096"), 0.3)
	var white := Relics.metal(Color("d6d6d0"), 0.12)
	var dark: Material = main.toys.paint(Color("1d1f21"))
	var foot := Vector3(1.75, 0, 0.1)
	var hub := foot + Vector3(0, 1.9, 0)
	for i in 3:
		var way := Vector3(sin(i * TAU / 3.0), 0, cos(i * TAU / 3.0)) * 0.72
		rod(steel, foot + way, hub, 0.022)
		rod(steel, foot + way * 0.45 + Vector3(0, 1.0, 0), foot + Vector3(0, 0.95, 0), 0.010, -1.0, 4)
	rod(steel, foot + Vector3(0, 0.8, 0), foot + Vector3(0, 4.6, 0), 0.030)
	rod(dark, foot + Vector3(0, 4.5, 0), foot + Vector3(-0.15, 7.4, 0), 0.012, 0.004, 5)
	rod(dark, foot + Vector3(0.05, 4.5, 0), foot + Vector3(0.12, 6.3, 0), 0.012, 0.004, 5)
	rod(white, foot + Vector3(0, 3.6, 0.10), foot + Vector3(0.0, 3.68, 0.38), 0.10, 0.42, 18)
	rod(white, foot + Vector3(0.0, 2.8, -0.10), foot + Vector3(-0.22, 2.84, -0.28), 0.07, 0.28, 16)
	block(white, foot + Vector3(0.14, 4.1, 0.02), Vector3(0.09, 0.5, 0.06))
	rope(dark, foot + Vector3(0.04, 3.4, 0.05), foot + Vector3(-0.75, 0.62, 0.35), 0.35, 0.010)
	Relics.put(node, "metal_toolbox", Vector3(1.05, 0.0, 0.45), Vector3(0, 0.4, 0), 1.0)
	block(Relics.wood(Color("9a7a52")), Vector3(0.95, 0.28, 0.0), Vector3(0.62, 0.56, 0.5))
	var laptop := Node3D.new()
	laptop.position = Vector3(0.95, 0.575, 0.0)
	laptop.rotation.y = 0.15
	node.add_child(laptop)
	laptop.scale = Vector3.ONE * 1.35
	Toys.box(laptop, Vector3(0, 0, 0.05), Vector3(0.34, 0.02, 0.24), dark)
	Toys.box(laptop, Vector3(0, 0.12, -0.10), Vector3(0.34, 0.23, 0.012), dark).rotation.x = -0.3
	screen(laptop, 1, Vector3(0, 0.12, -0.090), Vector2(0.32, 0.20), -0.3)
	var off := Relics.metal(Color("4a2420"), 0.3)
	var beacon := Toys.ball(node, foot + Vector3(0, 4.68, 0), Vector3.ONE * 0.13, off)
	live_parts[1].append([beacon, main.toys.glow(Color(1.0, 0.25, 0.15), 3.0), off])


func cap() -> ArrayMesh:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5)]
	var high := low.map(func(p: Vector3) -> Vector3: return Vector3(p.x * 0.80, 1.0, p.z * 0.80))
	var sides := [high]
	for k in 4:
		sides.append([low[k], low[(k + 1) % 4], high[(k + 1) % 4], high[k]])
	for side: Array in sides:
		var out: Vector3 = (side[2] - side[0]).cross(side[1] - side[0]).normalized()
		if out.dot(side[0] + side[2] - Vector3(0, 1.0, 0)) < 0.0:
			out = -out
			side = [side[0], side[3], side[2], side[1]]
		for n: int in [0, 1, 2, 0, 2, 3]:
			made.set_normal(out)
			made.set_uv(Vector2(side[n].x, side[n].z))
			made.add_vertex(side[n])
	return made.commit()


func chain(node: Node3D) -> void:
	var wood := Relics.wood(Color("7a5a3c"))
	var dark: Material = main.toys.paint(Color("26272a"))
	var black: Material = main.toys.paint(Color("121315"))
	var cream: Material = main.toys.paint(Color("cfc8b2"))
	var grey: Material = main.toys.paint(Color("474a52"))
	var orange: Material = main.toys.paint(Color("d8631c"))
	block(wood, Vector3(1.30, 0.76, 0.12), Vector3(1.25, 0.045, 0.62))
	for x: float in [0.74, 1.86]:
		for z: float in [-0.13, 0.37]:
			block(wood, Vector3(x, 0.37, z), Vector3(0.06, 0.74, 0.06))
	Toys.solid(node, Vector3(1.30, 0.40, 0.12), Vector3(1.25, 0.8, 0.62))
	block(main.toys.paint(Color("1f6a58")), Vector3(1.28, 0.786, 0.14), Vector3(0.98, 0.006, 0.54))
	var deck := Node3D.new()
	deck.position = Vector3(1.26, 0.79, 0.20)
	deck.rotation.y = -0.10
	node.add_child(deck)
	var kept := frame
	frame = node.transform * deck.transform
	block(dark, Vector3(0, 0.028, 0), Vector3(0.70, 0.056, 0.30))
	for one: Array in [[Vector3(0, 0.062, 0.143), Vector3(0.70, 0.016, 0.014)], [Vector3(-0.343, 0.062, 0), Vector3(0.014, 0.016, 0.30)], [Vector3(0.343, 0.062, 0), Vector3(0.014, 0.016, 0.30)], [Vector3(0, 0.066, -0.118), Vector3(0.70, 0.030, 0.064)]]:
		block(dark, one[0], one[1])
	var key := cap()
	var u := 0.0435
	for r in 5:
		var x := -7.5 * u
		var wide: Array = [[1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 2.0], [1.5, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.5], [1.75, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 2.25], [2.25, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 2.75], [1.25, 1.25, 1.25, 6.25, 1.25, 1.25, 1.25, 1.25]][r]
		for n in wide.size():
			var skin := cream if wide[n] == 1.0 and not (r == 0 and n == 0) or wide[n] == 6.25 else (orange if r == 0 and n == 0 or r == 2 and n == wide.size() - 1 else grey)
			add(skin, key, Transform3D(Basis.from_scale(Vector3(wide[n] * u - 0.003, 0.022, u - 0.003)), Vector3(x + wide[n] * u / 2.0, 0.056, 0.030 + (r - 2) * u)))
			x += wide[n] * u
	var print_on := QuadMesh.new()
	print_on.size = Vector2(15.0 * u, 5.0 * u)
	Toys.shape(deck, Vector3(0, 0.0795, 0.030), print_on, picture(load("res://textures/screens/keys.png"), true)).rotation.x = -PI / 2.0
	Toys.tube(deck, Vector3(0.02, 0.088, -0.112), 0.011, 0.014, main.toys.paint(Color("b3201a")))
	Toys.box(deck, Vector3(-0.07, 0.083, -0.112), Vector3(0.05, 0.010, 0.020), black)
	var lid := Node3D.new()
	lid.position = Vector3(-0.125, 0.085, -0.150)
	lid.rotation.x = -0.30
	deck.add_child(lid)
	frame = node.transform * deck.transform * lid.transform
	block(dark, Vector3(0, 0.150, -0.012), Vector3(0.45, 0.300, 0.034))
	block(black, Vector3(-0.034, 0.152, 0.006), Vector3(0.362, 0.234, 0.004))
	screen(lid, 2, Vector3(-0.034, 0.152, 0.0055), Vector2(0.344, 0.215), 0.0)
	block(main.toys.paint(Color("1e5a34")), Vector3(0.186, 0.122, 0.006), Vector3(0.036, 0.160, 0.003))
	for k in 4:
		block(black, Vector3(0.190, 0.072 + k * 0.034, 0.010), Vector3(0.014, 0.014, 0.008))
	for k in 3:
		rod([orange, main.toys.paint(Color("a01c18")), black][k], Vector3(0.174 + k * 0.004, 0.060, 0.011), Vector3(0.176 + k * 0.003, 0.185, 0.013), 0.0018, -1.0, 4)
	var knob := Toys.tube(lid, Vector3(0.186, 0.252, 0.010), 0.021, 0.016, black)
	knob.rotation.x = PI / 2.0
	var off: Material = main.toys.paint(Color("3a1412"))
	var led := Toys.ball(lid, Vector3(0.172, 0.046, 0.012), Vector3.ONE * 0.010, off)
	live_parts[2].append([led, main.toys.glow(Color(1.0, 0.12, 0.08), 4.0), off])
	var wing := Node3D.new()
	wing.position = Vector3(0.235, 0.085, -0.140)
	wing.rotation = Vector3(-0.42, -0.10, 0)
	deck.add_child(wing)
	frame = node.transform * deck.transform * wing.transform
	block(dark, Vector3(0, 0.105, -0.010), Vector3(0.225, 0.210, 0.024))
	block(dark, Vector3(0, 0.222, 0.000), Vector3(0.225, 0.024, 0.050))
	for k in 3:
		block(black, Vector3(0.072 + k * 0.012, 0.140, 0.003), Vector3(0.004, 0.060, 0.002))
	var round_one := QuadMesh.new()
	round_one.size = Vector2.ONE * 0.135
	Toys.shape(wing, Vector3(-0.030, 0.125, 0.004), round_one, picture(load("res://textures/screens/sticker.png"), true))
	block(main.toys.paint(Color("c23b32")), Vector3(-0.004, 0.030, 0.003), Vector3(0.190, 0.034, 0.002))
	frame = kept
	var strap := [Vector3(0.90, 0.85, 0.12), Vector3(0.80, 0.80, 0.24), Vector3(0.76, 0.795, 0.38), Vector3(0.80, 0.78, 0.44), Vector3(0.90, 0.60, 0.455), Vector3(1.10, 0.48, 0.46), Vector3(1.35, 0.47, 0.46), Vector3(1.60, 0.58, 0.455), Vector3(1.70, 0.78, 0.44), Vector3(1.72, 0.80, 0.32), Vector3(1.63, 0.84, 0.16)]
	for k in strap.size() - 1:
		var a: Vector3 = strap[k]
		var b: Vector3 = strap[k + 1]
		var way := (b - a).normalized()
		var flat := way.cross(Vector3(0, 0, 1) if a.y < 0.79 or b.y < 0.79 else Vector3.UP).normalized()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.034, 0.004, a.distance_to(b) + 0.012)
		add(orange, mesh, Transform3D(Basis(flat, way.cross(flat), way) if flat.length() > 0.5 else Basis(), (a + b) / 2.0))
	rope(black, Vector3(0.30, 1.05, 0.02), Vector3(0.95, 0.84, 0.02), 0.12, 0.008)
