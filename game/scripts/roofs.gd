class_name Roofs
extends Node3D

const TOWER := Vector2(-31.5, -46.0)
const HOLDS := [12, 7, 5]
const EVEN := [6, 6, 0]
const WORD := [[1, 4], [1, 3], [1, 5], [1, 7]]
const CHART := {"A": [0, 1], "E": [0, 5], "I": [1, 3], "K": [1, 4], "L": [1, 5], "N": [1, 7], "O": [2, 3], "S": [2, 7]}
const TAPS := [0, 0, 0, 0, 1, 1, 0, 1, 0, 0]
const CODE := {"A": ".-", "D": "-..", "E": ".", "G": "--.", "L": ".-..", "N": "-.", "O": "---", "S": "..."}
const DYES := ["b3261c", "d9a514", "2f6fd0", "2f7a42", "d8d2c0", "15161a"]
const DYE_NAMES := ["red", "yellow", "blue", "green", "white", "black"]
const NUMBERS := [4, 9, 2, 7, 1, 6]
const WEIGHTS := [1, 2, 4, 7, 11, 13]
const READINGS := [[3817, 3824], [1096, 1099], [5548, 5556], [2771, 2775]]
const NAMES := ["Emil", "Ida", "Karl", "Otto", "Ruth"]
const TURN := [4, 1, 3, 0, 2]
const MONTHS := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
const HOUR := 10
const MONTH := 2
const DAY := 11
const RINGS := [12, 12, 15]
const SLIPPED := [3, 7, 9]
const ROOSTER_TIME := 40.0
const STACK := Vector3(-26.8, 24.33, -4.0)

var main: Node3D
var quests: Quests
var plan: Dictionary
var hose := -1
var sent: Array = []
var taps: Array[int] = []
var turned: Array[int] = []
var knocked: Array[int] = []
var birds: Array[Node3D] = []
var down := {}
var left := 0.0
var before := {}
var lantern: Node3D


func ink(code: String) -> ShaderMaterial:
	return Relics.metal(Color(code), 0.5)


func paint(code: String) -> Material:
	return main.toys.paint(Color(code))


func spot(id: String, i: int) -> Vector3:
	var p: Array = plan[id][i]
	return Vector3(p[0], p[1], p[2])


func part(id: String, i: int, yaw := 0.0) -> Node3D:
	var node := Node3D.new()
	node.position = spot(id, i)
	node.rotation.y = yaw
	add_child(node)
	return node


func post(to: Node3D, tall: float, wide := 0.03) -> void:
	Toys.tube(to, Vector3(0, tall / 2.0, 0), wide, tall, ink("4b4a44"))
	Toys.tube(to, Vector3(0, 0.03, 0), 0.20, 0.06, ink("4b4a44"), 0.16)


func forget(id: String) -> void:
	match id:
		"barrels":
			hose = -1
		"semaphore":
			sent.clear()
		"morse":
			taps.clear()
		"rounds":
			turned.clear()
		"names":
			knocked.clear()
		"roosters":
			down.clear()
			left = 0.0


func is_all(key: String, want: Array) -> bool:
	return range(want.size()).all(func(i: int) -> bool: return main.toys.value("%s_%d" % [key, i]) == want[i])


func clear(key: String, many: int) -> void:
	for i in many:
		if main.toys.value("%s_%d" % [key, i]):
			main.toys.put("%s_%d" % [key, i], 0)


func note(list: Array[int], one: int, most: int) -> void:
	list.append(one)
	if list.size() > most:
		list.pop_front()


static func to_tower(p: Vector3) -> int:
	var way := TOWER - Vector2(p.x, p.z)
	return posmod(roundi(atan2(way.x, -way.y) / (TAU / 16.0)), 16)


func make_vanes(node: Node3D) -> void:
	Toys.box(node, Vector3(0, 0.55, 0), Vector3(0.34, 1.1, 0.26), ink("6f7d68"))
	var arm := Toys.box(node, Vector3(0, 0.95, 0.18), Vector3(0.05, 0.34, 0.05), Relics.plastic(Color("3a2420")))
	arm.rotation.x = 0.5
	for i in 4:
		var at := part("vanes", i + 1)
		post(at, 1.75)
		Toys.box(at, Vector3(0, 0.96, 0), Vector3(0.62, 0.012, 0.012), ink("8b9096"))
		Toys.box(at, Vector3(0, 0.96, 0), Vector3(0.012, 0.012, 0.62), ink("8b9096"))
		var vane := Node3D.new()
		vane.position = Vector3(0, 1.72, 0)
		at.add_child(vane)
		Toys.box(vane, Vector3(0, 0, -0.05), Vector3(0.025, 0.025, 0.9), ink("8a6a2e"))
		var tip := Toys.box(vane, Vector3(0, 0, -0.52), Vector3(0.13, 0.02, 0.13), ink("8a6a2e"))
		tip.rotation.y = PI / 4.0
		Toys.box(vane, Vector3(0, 0.05, 0.34), Vector3(0.015, 0.24, 0.22), ink("8a6a2e"))
		var key := "q_vane_%d" % i
		var start := posmod(to_tower(at.position) + 5 + i * 3, 16)
		main.toys.add(key, start, 15, func(value: int, loud: bool) -> void:
			vane.rotation.y = -value * TAU / 16.0
			if loud:
				main.ears.crash("keys", at.global_position + Vector3(0, 1.5, 0), -6.0))
		vane.rotation.y = -start * TAU / 16.0
		quests.press(at, Vector3(0, 1.35, 0), "Turn the weather vane", func() -> void: main.toys.turn(key), "vanes", 2.2)
	quests.press(node, Vector3(0, 1.0, 0.2), "Let the wind brake go", func() -> void:
		if range(4).all(func(i: int) -> bool: return main.toys.value("q_vane_%d" % i) == to_tower(spot("vanes", i + 1))):
			quests.solve("vanes")
			return
		for i in 4:
			main.toys.put("q_vane_%d" % i, posmod(to_tower(spot("vanes", i + 1)) + 5 + i * 3, 16))
		quests.wrong("vanes", "The wind takes the vanes and spins them back. They did not all look the same way."), "vanes")


func make_barrels(node: Node3D) -> void:
	Toys.box(node, Vector3(0, 0.45, 0), Vector3(0.12, 0.9, 0.12), ink("5d5a50"))
	Toys.tube(node, Vector3(0, 0.85, 0.14), 0.03, 0.22, ink("8a6a2e")).rotation.x = PI / 2.0
	Toys.box(node, Vector3(0, 0.93, 0.18), Vector3(0.16, 0.02, 0.03), ink("9a2c1e"))
	for i in 3:
		var at := part("barrels", i + 1)
		var wide: float = [0.38, 0.31, 0.27][i]
		var tall: float = [0.95, 0.80, 0.68][i]
		Toys.tube(at, Vector3(0, tall / 2.0, 0), wide, tall, Relics.wood(Color("8a6b48")))
		for y: float in [0.12, 0.5, 0.88]:
			Toys.tube(at, Vector3(0, y * tall, 0), wide + 0.012, 0.04, ink("4b4a44"))
		var water := Toys.tube(at, Vector3(0, tall + 0.004, 0), wide - 0.03, 0.01, paint("1d2f33"))
		Hand.put(at, str(HOLDS[i]), Vector3(0, tall * 0.62, wide + 0.02), 0.3, 0.16, Hand.CHALK, Color(0.80, 0.78, 0.70), i)
		Toys.solid(at, Vector3(0, tall / 2.0, 0), Vector3(wide * 1.7, tall, wide * 1.7))
		var key := "q_barrel_%d" % i
		var start: int = HOLDS[0] if i == 0 else 0
		main.toys.add(key, start, HOLDS[i], func(value: int, loud: bool) -> void:
			water.visible = value > 0
			if loud:
				main.ears.crash("drip%d" % (value % 4), at.global_position + Vector3(0, 0.8, 0), -8.0))
		water.visible = start > 0
		quests.press(at, Vector3(0, tall + 0.1, 0), func() -> String:
			var holds := "%d of %d buckets" % [main.toys.value(key), HOLDS[i]]
			if hose < 0:
				return "Put the hose into this barrel, %s" % holds
			return "Take the hose out again" if hose == i else "Let the water run in here, %s" % holds, func() -> void:
			if hose < 0 or hose == i:
				hose = i if hose < 0 else -1
				main.ears.crash("keys", at.global_position, -10.0)
				return
			var from := "q_barrel_%d" % hose
			var much := mini(main.toys.value(from), HOLDS[i] - main.toys.value(key))
			hose = -1
			if much:
				main.toys.put(from, main.toys.value(from) - much)
				main.toys.put(key, main.toys.value(key) + much), "barrels")
	quests.press(node, Vector3(0, 0.95, 0.2), "Open the tap", func() -> void:
		if is_all("q_barrel", EVEN):
			quests.solve("barrels")
			return
		for i in 3:
			main.toys.put("q_barrel_%d" % i, HOLDS[0] if i == 0 else 0)
		quests.wrong("barrels", "The pump gurgles and pulls everything back into the big barrel."), "barrels")


static func aim(way: int) -> Vector3:
	var a := way * PI / 4.0
	return Vector3(-sin(a), -cos(a), 0)


func arm(to: Node3D, at: Vector3, way: int, long: float, thick: float, skin: Material) -> void:
	var bar := Toys.box(to, at + aim(way) * long / 2.0, Vector3(thick, long, thick * 0.4), skin)
	bar.rotation.z = -way * PI / 4.0


func board(id: String, i: int, wide: float, tall: float) -> Node3D:
	var at := part(id, i)
	for x: float in [-1.0, 1.0]:
		Toys.box(at, Vector3(x * wide * 0.42, 0.75, -0.03), Vector3(0.05, 1.5, 0.05), Relics.wood())
	Toys.box(at, Vector3(0, 1.15, 0), Vector3(wide, tall, 0.03), Relics.wood(Color("6b5238")))
	return at


func make_semaphore(node: Node3D) -> void:
	post(node, 3.1, 0.045)
	for i in 2:
		var pole := Node3D.new()
		pole.position = Vector3(0, 2.5, 0.08 + i * 0.05)
		node.add_child(pole)
		Toys.box(pole, Vector3(0, -0.36, 0), Vector3(0.11, 0.72, 0.025), ink("b3261c" if i == 0 else "d9a514"))
		var key := "q_arm_%d" % i
		main.toys.add(key, 0, 7, func(value: int, loud: bool) -> void:
			pole.rotation.z = -value * PI / 4.0
			if loud:
				main.ears.crash("lever", node.global_position + Vector3(0, 2, 0), -8.0))
		var side := -0.26 if i == 0 else 0.26
		Toys.tube(node, Vector3(side, 1.05, 0.12), 0.07, 0.03, ink("b3261c" if i == 0 else "d9a514")).rotation.x = PI / 2.0
		quests.press(node, Vector3(side, 1.05, 0.16), "Turn the %s arm" % ["red", "yellow"][i], func() -> void: main.toys.turn(key), "semaphore")
	Toys.box(node, Vector3(0, 1.05, 0.08), Vector3(0.70, 0.12, 0.06), ink("4b4a44"))
	Toys.ball(node, Vector3(0, 1.25, 0.12), Vector3.ONE * 0.09, ink("8a6a2e"))
	quests.press(node, Vector3(0, 1.27, 0.14), "Give the signal", func() -> void:
		var now := [main.toys.value("q_arm_0"), main.toys.value("q_arm_1")]
		now.sort()
		sent.append(now)
		if sent.size() < WORD.size():
			main.hud.announce("The mast creaks. That was sign %d of %d." % [sent.size(), WORD.size()])
			return
		if range(WORD.size()).all(func(i: int) -> bool: return sent[i] == WORD[i]):
			quests.solve("semaphore")
		else:
			quests.wrong("semaphore", "Nobody answers from the tower. Give the whole word again.")
		sent.clear(), "semaphore")
	var chart := board("semaphore", 1, 1.5, 0.85)
	var n := 0
	for letter: String in CHART:
		var at := Vector3(-0.55 + (n % 4) * 0.37, 1.36 - (n / 4) * 0.42, 0.022)
		for way: int in CHART[letter]:
			arm(chart, at, way, 0.13, 0.022, paint("d8d2c0"))
		Hand.put(chart, letter, at + Vector3(0.13, -0.10, 0), 0.2, 0.08, Hand.CHALK, Color(0.85, 0.82, 0.70), n)
		n += 1


func make_morse(node: Node3D) -> void:
	Toys.box(node, Vector3(0, 0.45, 0), Vector3(0.7, 0.9, 0.4), Relics.wood(Color("7a5a3c")))
	Toys.solid(node, Vector3(0, 0.45, 0), Vector3(0.7, 0.9, 0.4))
	Toys.box(node, Vector3(0, 0.93, 0.02), Vector3(0.5, 0.05, 0.26), Relics.plastic(Color("2c2b28")))
	Toys.box(node, Vector3(0, 0.985, 0.05), Vector3(0.05, 0.02, 0.22), ink("8a6a2e"))
	for i in 3:
		var x := (i - 1) * 0.19
		Toys.ball(node, Vector3(x, 1.0, 0.12), Vector3(0.05, 0.03, 0.05), Relics.plastic(Color(["c9bf9f", "9a2c1e", "2b4a5c"][i])))
	main.toys.add("q_tap", 0, 3, func(value: int, loud: bool) -> void:
		if loud and value:
			main.ears.crash("blip_lost" if value == 2 else "answer", node.global_position + Vector3(0, 1, 0), -6.0))
	for i in 2:
		quests.press(node, Vector3((i - 1) * 0.19, 1.03, 0.14), ["Tap a short one", "Tap a long one"][i], func() -> void:
			main.toys.put("q_tap", i + 1)
			note(taps, i, 24), "morse")
	quests.press(node, Vector3(0.19, 1.03, 0.14), "End of the message", func() -> void:
		var right := taps == Array(TAPS, TYPE_INT, "", null)
		taps.clear()
		if right:
			quests.solve("morse")
		else:
			quests.wrong("morse", "The line stays silent. Begin the word again."), "morse")
	var chart := board("morse", 1, 1.3, 0.85)
	var n := 0
	for letter: String in CODE:
		Hand.put(chart, letter + " :  " + CODE[letter].replace(".", "o ").replace("-", "== "), Vector3(-0.30 + (n % 2) * 0.62, 1.42 - (n / 2) * 0.18, 0.022), 0.56, 0.075, Hand.CHALK, Color(0.85, 0.82, 0.70), n)
		n += 1


func dials(node: Node3D, id: String, at: Vector3, wide: float, answer: Array, marks: Array, wrong: String) -> void:
	for i in answer.size():
		var x := (i - (answer.size() - 1) / 2.0) * wide
		Toys.box(node, at + Vector3(x, 0, -0.01), Vector3(wide * 0.78, 0.17, 0.02), Relics.plastic(Color("2c2b28")))
		var shown := Toys.words(node, "0", at + Vector3(x, 0, 0.012), 0.0024, Color("d8cfb4"))
		var key := "q_%s_%d" % [id, i]
		main.toys.add(key, 0, 9, func(value: int, loud: bool) -> void:
			shown.text = str(value)
			if loud:
				main.ears.crash("keys", node.global_position, -10.0))
		quests.press(node, at + Vector3(x, 0, 0.05), "Turn the %s number" % marks[i], func() -> void: main.toys.turn(key), id)
	var end := at + Vector3((answer.size() / 2.0 + 0.35) * wide, 0, 0)
	Toys.box(node, end, Vector3(0.05, 0.09, 0.05), ink("8a6a2e"))
	quests.press(node, end + Vector3(0, 0, 0.05), "Try the handle", func() -> void:
		if is_all("q_" + id, answer):
			quests.solve(id)
			return
		clear("q_" + id, answer.size())
		quests.wrong(id, wrong), id)


func make_cables(node: Node3D) -> void:
	Relics.put(node, "utility_box_02", Vector3.ZERO, Vector3.ZERO, 0.75)
	Toys.box(node, Vector3(0, 1.05, 0.34), Vector3(1.05, 0.44, 0.04), ink("6f7d68"))
	for i in 6:
		Toys.box(node, Vector3((i - 2.5) * 0.14, 1.19, 0.365), Vector3(0.09, 0.04, 0.012), paint(DYES[i]))
		var run: Array = plan.cable_runs[i]
		for k in run.size() - 1:
			var a := Vector3(run[k][0], run[k][1] + 0.035 + i * 0.006, run[k][2])
			var b := Vector3(run[k + 1][0], run[k + 1][1] + 0.035 + i * 0.006, run[k + 1][2])
			var bar := Toys.box(self, (a + b) / 2.0, Vector3(0.035, 0.035, a.distance_to(b) + 0.03), paint(DYES[i]))
			bar.rotation.y = atan2(b.x - a.x, b.z - a.z)
		var end := part("cables", i + 1)
		Toys.box(end, Vector3(0, 0.22, 0), Vector3(0.30, 0.44, 0.22), ink("5d5a50"))
		var top := Node3D.new()
		top.position = Vector3(0, 0.445, 0)
		top.rotation.x = -PI / 2.0
		end.add_child(top)
		Hand.put(top, str(NUMBERS[i]), Vector3.ZERO, 0.3, 0.17, Hand.CHALK, Color(0.85, 0.82, 0.70), i)
	dials(node, "cables", Vector3(0, 1.02, 0.375), 0.14, NUMBERS, DYE_NAMES, "A spark, and all six numbers fall back to zero.")


func make_rounds(_node: Node3D) -> void:
	for i in 5:
		var at := part("rounds", i)
		post(at, 1.2)
		Toys.box(at, Vector3(0, 1.2, 0), Vector3(0.24, 0.32, 0.14), ink("33424a"))
		Toys.tube(at, Vector3(0, 1.18, 0.08), 0.035, 0.02, ink("8a6a2e")).rotation.x = PI / 2.0
		main.toys.add("q_round_%d" % i, 0, 1, func(_value: int, loud: bool) -> void:
			if loud:
				main.ears.crash("lever", at.global_position + Vector3(0, 1, 0), -4.0))
		quests.press(at, Vector3(0, 1.2, 0.1), "Turn the watchman's key", func() -> void:
			main.toys.turn("q_round_%d" % i)
			note(turned, i, 5)
			if turned == Array([0, 1, 2, 3, 4], TYPE_INT, "", null):
				quests.solve("rounds")
			else:
				main.hud.announce("The key clicks, and the box stamps the time."), "rounds")


func make_roosters(_node: Node3D) -> void:
	for i in 3:
		var at := part("roosters", i)
		post(at, 2.6)
		var bird := Node3D.new()
		bird.position = Vector3(0, 2.78, 0)
		at.add_child(bird)
		var tin := ink(["9a2c1e", "b9ae92", "33424a"][i])
		Toys.box(bird, Vector3(0, 0, 0), Vector3(0.36, 0.20, 0.03), tin)
		Toys.box(bird, Vector3(0.20, 0.14, 0), Vector3(0.10, 0.22, 0.03), tin)
		Toys.box(bird, Vector3(0.21, 0.28, 0), Vector3(0.08, 0.05, 0.03), ink("b3261c"))
		Toys.box(bird, Vector3(-0.23, 0.12, 0), Vector3(0.12, 0.28, 0.03), tin).rotation.z = 0.5
		birds.append(bird)
		main.toys.add("q_bird_%d" % i, 0, 1, func(value: int, loud: bool) -> void:
			create_tween().tween_property(bird, "rotation:x", PI * 0.9 if value else 0.0, 0.4)
			if loud and value:
				main.ears.crash("rock_metal%d" % (randi() % 4), bird.global_position, 3.0))


func watch() -> void:
	var now := {}
	for one: Dictionary in main.stones.flying:
		if not one.mine:
			continue
		var id: int = one.node.get_instance_id()
		var a: Vector3 = before.get(id, one.at)
		now[id] = one.at
		if a.distance_to(one.at) > 4.0:
			continue
		for i in birds.size():
			var at: Vector3 = birds[i].global_position
			if main.toys.value("q_bird_%d" % i) == 0 and Geometry3D.get_closest_point_to_segment(at, a, one.at).distance_to(at) < 0.34:
				hit(i)
	before = now


func hit(i: int) -> void:
	main.toys.put("q_bird_%d" % i, 1)
	quests.learn("roosters")
	if down.is_empty():
		left = ROOSTER_TIME
	down[i] = true
	if down.size() == 3:
		down.clear()
		left = 0.0
		quests.solve("roosters")
	else:
		main.hud.announce("%d of 3 roosters, %d seconds left" % [down.size(), ceili(left)])


func make_meters(node: Node3D) -> void:
	Toys.box(node, Vector3(0, 0.55, 0), Vector3(0.75, 1.1, 0.32), ink("6f7d68"))
	Toys.solid(node, Vector3(0, 0.55, 0), Vector3(0.75, 1.1, 0.32))
	dials(node, "meters", Vector3(-0.05, 0.92, 0.18), 0.14, READINGS.map(func(one: Array) -> int: return one[1] - one[0]), ["A", "B", "C", "D"], "The clerk shakes his head and sets everything to zero.")
	for i in 4:
		Hand.put(node, "ABCD"[i], Vector3(-0.05 + (i - 1.5) * 0.14, 1.05, 0.172), 0.2, 0.06, Hand.CHALK, Color(0.85, 0.82, 0.70), i)
		var at := part("meters", i + 1)
		post(at, 1.0, 0.045)
		Toys.box(at, Vector3(0, 1.12, 0), Vector3(0.36, 0.40, 0.18), ink("4a5a62"))
		Toys.box(at, Vector3(0, 1.20, 0.092), Vector3(0.27, 0.10, 0.006), paint("d8cfb4"))
		Toys.words(at, str(READINGS[i][1]), Vector3(0, 1.20, 0.098), 0.0022, Color("15161a"))
		Hand.put(at, "ABCD"[i], Vector3(-0.11, 1.02, 0.094), 0.2, 0.09, Hand.CHALK, Color(0.85, 0.82, 0.70), i)
		Toys.box(at, Vector3(0.05, 0.80, 0.055), Vector3(0.24, 0.11, 0.004), paint("b9a77c"))
		Hand.put(at, "LAST WEEK %d" % READINGS[i][0], Vector3(0.05, 0.80, 0.059), 0.22, 0.024, Hand.PEN, Color(0.10, 0.08, 0.10), i)


func make_balance(node: Node3D) -> void:
	post(node, 1.35, 0.05)
	var beam := Node3D.new()
	beam.position = Vector3(0, 1.36, 0)
	node.add_child(beam)
	Toys.box(beam, Vector3.ZERO, Vector3(1.7, 0.06, 0.06), ink("7a6236"))
	Toys.box(node, Vector3(0, 1.18, 0.10), Vector3(0.05, 0.16, 0.05), ink("9a2c1e"))
	Toys.box(node, Vector3(0, 0.40, 0.42), Vector3(1.5, 0.05, 0.26), Relics.wood())
	for x: float in [-0.68, 0.68]:
		Toys.box(node, Vector3(x, 0.20, 0.42), Vector3(0.05, 0.40, 0.22), Relics.wood())
	for i in WEIGHTS.size():
		var lump := Node3D.new()
		node.add_child(lump)
		var size: float = 0.055 + 0.0035 * WEIGHTS[i]
		Toys.tube(lump, Vector3.ZERO, size, size * 1.7, ink("3a3d3c"), size * 0.8)
		Hand.put(lump, str(WEIGHTS[i]), Vector3(0, 0, size + 0.004), 0.2, 0.07, Hand.CHALK, Color(0.85, 0.82, 0.70), i)
		var home := Vector3((i - 2.5) * 0.24, 0.43 + size * 0.85, 0.42)
		var key := "q_weight_%d" % i
		main.toys.add(key, 0, 2, func(value: int, loud: bool) -> void:
			lump.position = home if value == 0 else Vector3((-1.0 if value == 1 else 1.0) * (0.24 + (i % 6) * 0.11), 1.20, 0)
			if loud:
				main.ears.crash("rock_metal%d" % (i % 4), node.global_position + Vector3(0, 1, 0), -10.0))
		lump.position = home
		quests.press(node, home + Vector3(0, 0.05, 0.08), func() -> String: return "%s the weight of %d" % [["Hang on the left", "Move to the right", "Take down"][main.toys.value(key)], WEIGHTS[i]], func() -> void: main.toys.turn(key), "balance")
	quests.press(node, Vector3(0, 1.30, 0.14), "Pull the pin out of the beam", func() -> void:
		var sum := [0, 0, 0]
		for i in WEIGHTS.size():
			sum[main.toys.value("q_weight_%d" % i)] += WEIGHTS[i]
		if sum[0] == 0 and sum[1] == sum[2]:
			quests.solve("balance")
			return
		var tip := create_tween()
		tip.tween_property(beam, "rotation:z", 0.3 if sum[1] >= sum[2] else -0.3, 0.25)
		tip.tween_property(beam, "rotation:z", 0.0, 0.6)
		clear("q_weight", WEIGHTS.size())
		quests.wrong("balance", "The beam swings, and all the weights crash down."), "balance")


func make_names(_node: Node3D) -> void:
	for i in 5:
		var at := part("names", i)
		Toys.tube(at, Vector3(0, 0.40, 0), 0.17, 0.80, ink("5d5a50"))
		Toys.tube(at, Vector3(0, 0.90, 0), 0.30, 0.16, ink("4b4a44"), 0.08)
		Toys.solid(at, Vector3(0, 0.45, 0), Vector3(0.32, 0.9, 0.32))
		Toys.box(at, Vector3(0, 0.55, 0.172), Vector3(0.24, 0.10, 0.008), paint("b9a77c"))
		Hand.put(at, NAMES[i].to_upper(), Vector3(0, 0.55, 0.178), 0.24, 0.05, Hand.PEN, Color(0.10, 0.08, 0.10), i)
		main.toys.add("q_knock_%d" % i, 0, 1, func(_value: int, loud: bool) -> void:
			if loud:
				main.ears.crash("rock_metal%d" % (i % 4), at.global_position + Vector3(0, 0.8, 0), -4.0))
		quests.press(at, Vector3(0, 0.75, 0.2), "Knock on %s's vent" % NAMES[i], func() -> void:
			main.toys.turn("q_knock_%d" % i)
			note(knocked, i, 5)
			if knocked == Array(TURN, TYPE_INT, "", null):
				quests.solve("names"), "names")


func make_sundial(node: Node3D) -> void:
	Toys.tube(node, Vector3(0, 0.42, 0), 0.24, 0.84, ink("6b675c"), 0.20)
	Toys.solid(node, Vector3(0, 0.42, 0), Vector3(0.6, 0.84, 0.6))
	Toys.tube(node, Vector3(0, 0.86, 0), 0.80, 0.05, ink("8a8474"))
	var away: float = atan2(Look.SUN_DIRECTION.x, -Look.SUN_DIRECTION.z)
	var shadow := Toys.box(node, Vector3(sin(away), 0, -cos(away)) * 0.38 + Vector3(0, 0.912, 0), Vector3(0.022, 0.003, 0.76), paint("d9a514"))
	shadow.rotation.y = -away
	Toys.box(node, Vector3(0, 1.0, 0), Vector3(0.015, 0.24, 0.015), ink("8a6a2e"))
	for ring in 3:
		var many: int = RINGS[ring]
		var out: float = [0.30, 0.49, 0.69][ring]
		var plate := Node3D.new()
		plate.position = Vector3(0, 0.888 + (2 - ring) * 0.006, 0)
		node.add_child(plate)
		Toys.tube(plate, Vector3.ZERO, [0.38, 0.59, 0.78][ring], 0.008, Relics.metal(Color(["2e3a36", "26313a", "3a2c24"][ring]), 0.12))
		for k in many:
			var a := k * TAU / many
			var word := Node3D.new()
			word.position = Vector3(sin(a) * out, 0.006, -cos(a) * out)
			word.rotation = Vector3(-PI / 2.0, 0, 0)
			var hold := Node3D.new()
			hold.position = word.position
			hold.rotation.y = -a
			word.position = Vector3.ZERO
			hold.add_child(word)
			plate.add_child(hold)
			Hand.put(word, [str(k + 1), MONTHS[k % 12], str(k * 2 + 2)][ring], Vector3.ZERO, 0.3, [0.11, 0.085, 0.10][ring], Hand.CHALK, Color(0.92, 0.88, 0.74), k)
		var key := "q_ring_%d" % ring
		var step := func(value: int) -> float: return -(away + value * TAU / many)
		main.toys.add(key, SLIPPED[ring], many - 1, func(value: int, loud: bool) -> void:
			create_tween().tween_property(plate, "rotation:y", step.call(value), 0.2)
			if loud:
				main.ears.crash("rock_metal%d" % (ring % 4), node.global_position + Vector3(0, 0.9, 0), -10.0))
		plate.rotation.y = step.call(SLIPPED[ring])
		quests.press(node, Vector3([-0.10, 0.30, 0.68][ring], 0.95, [0.28, 0.42, 0.30][ring]), "Turn the %s ring" % ["inner", "middle", "outer"][ring], func() -> void: main.toys.turn(key), "sundial")
	quests.press(node, Vector3(0, 1.15, 0), "Press the pointer down", func() -> void:
		if posmod(-main.toys.value("q_ring_0"), 12) == HOUR - 1 and posmod(-main.toys.value("q_ring_1"), 12) == MONTH and posmod(-main.toys.value("q_ring_2"), 15) == DAY:
			quests.solve("sundial")
			return
		for ring in 3:
			main.toys.put("q_ring_%d" % ring, SLIPPED[ring])
		quests.wrong("sundial", "All three rings slip back. The shadow did not lie where it should."), "sundial")


func make_lantern(node: Node3D) -> void:
	Toys.box(node, Vector3(0, 0.15, 0), Vector3(0.5, 0.3, 0.5), Relics.wood())
	lantern = Node3D.new()
	add_child(lantern)
	lantern.global_position = node.global_position + Vector3(0, 0.32, 0)
	Toys.tube(lantern, Vector3(0, 0.04, 0), 0.10, 0.08, ink("8b2f22"))
	Toys.tube(lantern, Vector3(0, 0.17, 0), 0.075, 0.18, main.toys.glow(Color(1.0, 0.72, 0.32), 1.4))
	Toys.tube(lantern, Vector3(0, 0.29, 0), 0.10, 0.06, ink("8b2f22"), 0.03)
	main.drones.add_cargo("lantern", "storm lamp", lantern, func(at: Vector3, mine: bool) -> void:
		if Vector2(at.x - STACK.x, at.z - STACK.z).length() < 1.1 and at.y > STACK.y - 0.6:
			lantern.global_position = STACK + Vector3(0, 0.05, 0)
			if mine:
				quests.solve("lantern")
		elif not quests.resting.has("lantern"):
			main.drones.send_back.call_deferred("lantern")
			if mine:
				main.hud.announce("The storm lamp is back on its crate. Somebody keeps bringing it home."))


func _physics_process(delta: float) -> void:
	if quests.nodes.size() < quests.ALL.size():
		return
	watch()
	if left > 0.0:
		left -= delta
		if left <= 0.0:
			main.hud.announce("Time is up. The roosters stand up again.")
			down.clear()
			clear("q_bird", 3)
