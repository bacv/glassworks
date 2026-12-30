class_name Trials
extends Node3D

const HALL := [Vector3(-8, 2.6, -59.7), Vector3(-14.7, 2.8, -66.7), Vector3(-14.7, 12.3, -64.8), Vector3(-18.6, 14.4, -72.1), Vector3(-26.6, 10.9, -63.3), Vector3(-32.6, 16.7, -51.7), Vector3(-24.6, 13.7, -45.5), Vector3(-16.7, 7.7, -49.6)]
const SKY := [Vector3(20.4, 12.5, 8.7), Vector3(4, 15, 4), Vector3(-12, 16, -2), Vector3(-20, 19, -10), Vector3(-24, 23, -24), Vector3(-13.4, 24, -37.5), Vector3(0.7, 21, -47.3), Vector3(14, 17, -36), Vector3(24, 14, -18), Vector3(30.6, 12.2, 4.3)]
const TIMES := {"hall": 50.0, "sky": 70.0}
const NEST := Vector3(1.0, 16.72, -31.5)
const PERCH := Vector3(-1.5, 16.72, -6.0)
const GONGS := [[Vector3(30.0, 4.6, -4.0), 0.36, 0], [Vector3(36.4, 5.2, -8.8), 0.62, 1], [Vector3(42.4, 4.8, -4.2), 0.48, 2]]
const TIN_TIME := 45.0
const TINS := [Vector3(5.0, 1.175, -39.5), Vector3(11.5, 0.84, -36.0), Vector3(11.0, 1.59, -33.6), Vector3(7.0, 1.151, -25.1), Vector3(-4.5, 1.039, -24.1)]
const WORDS := [["ASH", "SAND", "RAIN", "COAL"], ["RUST", "SMOKE", "FIRE", "SALT"], ["DUST", "WIND", "BREATH", "SAND"], ["OIL", "COLD", "FIRE", "STEAM"]]
const WAY := [1, 6, 10, 13, 9, 5, 0]
const ORDER := [0, 1, 2, 1, 0]
const LOST := {1: 5, 3: 2, 6: 7}
const STRIPES := ["d8342c", "", "f2b01e", "", "2f6fd0", "3b2a86", ""]
const LEVERS := [[Vector3(-30.6, 1.5, -44.01), 2], [Vector3(-33.59, 1.5, -68.95), 1], [Vector3(-6.41, 1.5, -65.0), 3]]
const LEVER_TIME := 25.0
const EYES := [[Vector3(66.15, 1.9, 14.59), 2], [Vector3(74.55, 1.9, 14.59), 2], [Vector3(81.59, 1.9, 8.5), 3], [Vector3(54.41, 1.9, 12.45), 1]]
const AWAKE := 25.0
const TIN_OF_OIL := Vector3(25.9, 0.892, -61.6)
const BREAKER := [Vector3(37.73, 1.45, -63.6), 3]
const AERIALS := [[Vector3(14.0, 1.6, -64.9), 2, 4], [Vector3(30.56, 1.6, -73.6), 1, 10], [Vector3(33.0, 1.6, -63.16), 2, 1]]
const ALARMS := [[Vector3(30.0, 1.45, -15.9), 0, "2 OCT 74"], [Vector3(69.8, 1.45, -20.2), 2, "17 MAY 81"], [Vector3(12.0, 1.45, -10.0), 0, "30 AUG 81"], [Vector3(46.0, 1.45, -63.16), 2, "4 FEB 88"], [Vector3(48.1, 1.45, -39.9), 0, "9 NOV 88"], [Vector3(58.0, 1.45, 14.6), 2, "21 JAN 93"]]
const LINES := [0, 1, 1, 0, 1, 0, 0, 1]
const TAPES := [Vector3(6.0, 0.981, 2.0), Vector3(57.0, 1.2, 13.5), Vector3(89.9, 0.8, -30.2)]
const STOOD := Vector3(48.0, 0.0, 22.0)
const LOOKED := 0.55

var main: Node3D
var quests: Quests
var rings := {"hall": [], "sky": []}
var next := {"hall": 0, "sky": 0}
var left := {"hall": 0.0, "sky": 0.0}
var gongs: Array[Node3D] = []
var struck: Array[int] = []
var tins: Array[MeshInstance3D] = []
var down := {}
var tin_left := 0.0
var walked: Array[int] = []
var on := -1
var plates: Array = []
var since := 0.0
var lever_left := 0.0
var arms: Array[Node3D] = []
var eyes: Array[MeshInstance3D] = []
var standby: Array[MeshInstance3D] = []
var open := [0.0, 0.0, 0.0, 0.0]
var held := 0.0
var egg: Node3D
var rung: Array[int] = []
var screen: MeshInstance3D
var before := {}


func ink(code: String) -> ShaderMaterial:
	return Relics.metal(Color(code), 0.45)


func make_drill(node: Node3D) -> void:
	Relics.put(node, "old_drill_press")
	var tin := Relics.put(self, "oil_tin", TIN_OF_OIL, Vector3(0, 0.8, 0))
	main.toys.add("q_oil", 0, 2, func(value: int, loud: bool) -> void:
		tin.visible = value == 0
		if loud:
			main.ears.crash("keys", TIN_OF_OIL if value == 1 else node.global_position, -6.0))
	main.toys.shared(TIN_OF_OIL + Vector3(0, 0.15, 0), func() -> String: return "Take the oil tin" if main.toys.value("q_oil") == 0 else "", func() -> void:
		quests.learn("drill")
		main.toys.put("q_oil", 1)
		main.hud.announce("Machine oil, half full."), 2.0)
	var box := quests.stand(BREAKER[0], BREAKER[1])
	Toys.box(box, Vector3(0, 0, 0.04), Vector3(0.76, 0.38, 0.08), ink("6f7d68"))
	for i in LINES.size():
		var x := (i - 3.5) * 0.088
		var arm := Toys.box(box, Vector3(x, -0.05, 0.10), Vector3(0.045, 0.13, 0.04), Relics.plastic(Color("3a2420")))
		Hand.put(box, str(i + 1), Vector3(x, 0.148, 0.086), 0.2, 0.07, Hand.PEN, Color(0.05, 0.04, 0.05), i)
		var key := "q_line_%d" % i
		main.toys.add(key, 0, 1, func(value: int, loud: bool) -> void:
			arm.position.y = 0.05 if value else -0.05
			if loud:
				main.ears.crash("lever", box.global_position, -8.0))
		quests.press(box, Vector3(x, 0, 0.12), func() -> String: return "Breaker %d is %s. Throw it" % [i + 1, "up" if main.toys.value(key) else "down"], func() -> void: main.toys.turn(key), "drill")
	quests.press(node, Vector3(0, 1.1, 0.35), func() -> String: return "Oil the drill press" if main.toys.value("q_oil") == 1 else "Pull the drill down", func() -> void:
		if main.toys.value("q_oil") == 1:
			main.toys.put("q_oil", 2)
		elif main.toys.value("q_oil") == 0:
			quests.wrong("drill", "It does not move. The spindle has rusted fast.")
		elif range(LINES.size()).any(func(k: int) -> bool: return main.toys.value("q_line_%d" % k) != LINES[k]):
			for k in LINES.size():
				if main.toys.value("q_line_%d" % k):
					main.toys.put("q_line_%d" % k, 0)
			quests.wrong("drill", "The handle moves, but the motor stays dead. All eight breakers are down.")
		else:
			quests.solve("drill"), "drill")


func make_television(node: Node3D) -> void:
	Relics.put(node, "television_02")
	screen = Toys.ball(node, Vector3(0.21, 0.08, 0.20), Vector3.ONE * 0.022, ink("3b3a36"))
	for i in AERIALS.size():
		var at := quests.stand(AERIALS[i][0], AERIALS[i][1])
		Toys.box(at, Vector3(0, 0, 0.03), Vector3(0.12, 0.12, 0.06), Relics.plastic(Color("cbbd96")))
		var rods := Node3D.new()
		rods.position = Vector3(0, 0, 0.09)
		at.add_child(rods)
		Toys.tube(rods, Vector3(0, 0.22, 0), 0.012, 0.44, Relics.metal(Color("3a3d3c"), 0.25))
		for y: float in [0.10, 0.20, 0.30]:
			Toys.box(rods, Vector3(0, y, 0), Vector3(0.42 - y * 0.6, 0.018, 0.018), Relics.metal(Color("3a3d3c"), 0.25))
		Hand.put(at, "ABC"[i], Vector3(0, -0.13, 0.008), 0.2, 0.09, Hand.CHALK, Color(0.80, 0.78, 0.70), i)
		var key := "q_aerial_%d" % i
		main.toys.add(key, 0, 11, func(value: int, loud: bool) -> void:
			rods.rotation.z = -value * TAU / 12.0
			tune()
			if loud:
				main.ears.crash("keys", at.global_position, -6.0))
		quests.press(at, Vector3(0, 0, 0.12), "Turn the aerial", func() -> void:
			main.toys.turn(key)
			tune(), "television")
	quests.press(node, Vector3(0, 0.2, 0.25), "Switch the television on", func() -> void:
		if tune():
			quests.solve("television")
			return
		for i in AERIALS.size():
			if main.toys.value("q_aerial_%d" % i):
				main.toys.put("q_aerial_%d" % i, 0)
		quests.wrong("television", "Snow and a loud bang. All three aerials spring back to twelve."), "television")
	tune()


func tune() -> bool:
	for i in AERIALS.size():
		if not main.toys.all.has("q_aerial_%d" % i) or main.toys.value("q_aerial_%d" % i) != AERIALS[i][2]:
			screen.material_override = main.toys.glow(Color(0.5, 0.08, 0.05), 1.0)
			return false
	return true


func make_alarm(_node: Node3D) -> void:
	for i in ALARMS.size():
		var at := quests.stand(ALARMS[i][0], ALARMS[i][1])
		Relics.put(at, "fire_alarm")
		Toys.box(at, Vector3(0.02, -0.24, 0.012), Vector3(0.15, 0.09, 0.004), main.toys.paint(Color("b9a77c")))
		Hand.put(at, "SEEN " + ALARMS[i][2], Vector3(0.02, -0.24, 0.016), 0.13, 0.018, Hand.PEN, Color(0.10, 0.08, 0.10), i)
		main.toys.add("q_alarm_%d" % i, 0, 1, func(_value: int, loud: bool) -> void:
			if loud:
				main.ears.crash("hatch", at.global_position, 0.0))
		quests.press(at, Vector3(0, 0, 0.12), "Press the fire alarm", func() -> void:
			main.toys.turn("q_alarm_%d" % i)
			rung.append(i)
			if rung.size() > ALARMS.size():
				rung.pop_front()
			if rung == Array(range(ALARMS.size()), TYPE_INT, "", null):
				quests.solve("alarm")
			else:
				main.hud.announce("It rings once and falls silent."), "alarm")


func make_tapes(node: Node3D) -> void:
	Relics.put(node, "cassette_player")
	for i in TAPES.size():
		var tape := Node3D.new()
		tape.position = TAPES[i]
		tape.rotation.y = i * 1.1
		add_child(tape)
		Toys.box(tape, Vector3(0, 0.008, 0), Vector3(0.10, 0.014, 0.064), Relics.plastic(Color("2c2b28")))
		Toys.box(tape, Vector3(0, 0.016, -0.008), Vector3(0.085, 0.002, 0.034), main.toys.paint(Color(["b9593a", "c2b48e", "6f8f9a"][i])))
		main.toys.add("q_tape_%d" % i, 0, 2, func(value: int, loud: bool) -> void:
			tape.visible = value == 0
			if loud:
				main.ears.crash("keys", tape.position if value == 1 else node.global_position, -8.0))
		main.toys.shared(TAPES[i] + Vector3(0, 0.08, 0), func() -> String: return "Take the cassette" if main.toys.value("q_tape_%d" % i) == 0 else "", func() -> void:
			quests.learn("tapes")
			main.toys.put("q_tape_%d" % i, 1)
			main.hud.announce("A cassette. On the label: \"Night shift, part %d\"." % (i + 1)), 1.9)
	quests.press(node, Vector3(0, 0.1, 0.12), "Put a cassette into the player", func() -> void:
		var heard := range(3).filter(func(k: int) -> bool: return main.toys.value("q_tape_%d" % k) == 2).size()
		if main.toys.value("q_tape_%d" % heard) != 1:
			quests.wrong("tapes", "The player waits for part %d of the night shift." % (heard + 1))
			return
		main.toys.put("q_tape_%d" % heard, 2)
		if heard == 2:
			quests.solve("tapes")
		else:
			main.hud.announce("Part %d plays through and clicks off. There is more of it somewhere." % (heard + 1)), "tapes")


func make_magpie(node: Node3D) -> void:
	Relics.put(node, "metal_toolbox", Vector3.ZERO, Vector3.ZERO, 1.7, [], Color("8a9a78"))
	Toys.solid(node, Vector3(0, 0.25, 0), Vector3(0.7, 0.5, 0.5))
	var key := Node3D.new()
	add_child(key)
	key.global_position = PERCH
	var gold: Material = Relics.metal(Color("a8842f"), 0.3)
	Toys.box(key, Vector3(0, 0.05, 0), Vector3(0.34, 0.04, 0.04), gold)
	Toys.box(key, Vector3(0.14, 0.05, 0.05), Vector3(0.05, 0.04, 0.09), gold)
	var bow := TorusMesh.new()
	bow.inner_radius = 0.06
	bow.outer_radius = 0.10
	Toys.shape(key, Vector3(-0.24, 0.05, 0), bow, gold)
	main.drones.add_cargo("key", "key", key, func(at: Vector3, mine: bool) -> void:
		if at.distance_to(node.global_position) < 1.9:
			key.visible = false
			if mine:
				quests.solve("magpie"))


func make_nest(node: Node3D) -> void:
	Toys.box(node, Vector3(0, 0.35, 0), Vector3(0.36, 0.7, 0.36), Relics.wood())
	Toys.solid(node, Vector3(0, 0.35, 0), Vector3(0.36, 0.7, 0.36))
	egg = Node3D.new()
	add_child(egg)
	egg.global_position = node.global_position + Vector3(0, 0.72, 0)
	Toys.ball(egg, Vector3(0, 0.13, 0), Vector3(0.20, 0.27, 0.20), main.toys.paint(Color("8fb0a8")))
	var nest := quests.stand(NEST, 0)
	for i in 14:
		var a := TAU * i / 14.0
		var twig := Toys.tube(nest, Vector3(cos(a) * 0.40, 0.08 + 0.05 * (i % 3), sin(a) * 0.40), 0.045, 0.42, Relics.wood(Color("7a6046" if i % 2 else "94785a")))
		twig.rotation = Vector3(PI / 2.0, -a + 0.35, 0)
	main.drones.add_cargo("egg", "egg", egg, func(at: Vector3, mine: bool) -> void:
		if Vector2(at.x - NEST.x, at.z - NEST.z).length() < 0.75 and at.y > NEST.y - 0.6:
			egg.global_position = NEST + Vector3(0, 0.05, 0)
			if mine:
				quests.solve("nest")
		elif not quests.resting.has("nest"):
			main.drones.send_back.call_deferred("egg")
			if mine:
				main.hud.announce("The egg is back in the Showroom, without a scratch. Somebody looks after it."))


func make_switch(node: Node3D) -> void:
	Toys.tube(node, Vector3(0, -0.4, 0), 0.05, 0.9, ink("2b2d2f"))
	Toys.box(node, Vector3(0, 0.15, 0), Vector3(0.5, 0.3, 0.5), ink("8a7a3a"))
	Toys.ball(node, Vector3(0, 0.34, 0), Vector3(0.34, 0.20, 0.34), main.toys.glow(Color(1.0, 0.2, 0.12), 1.8))
	main.drones.offer(node.global_position + Vector3(0, 0.3, 0), func() -> String: return "" if quests.resting.has("switch") else "Press the switch", quests.solve.bind("switch"), 2.0)


func make_hall(_node: Node3D) -> void:
	hang_rings("hall", HALL, 1.05)


func make_sky(_node: Node3D) -> void:
	hang_rings("sky", SKY, 1.7)


func hang_rings(id: String, path: Array, wide: float) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = wide - 0.06
	mesh.outer_radius = wide + 0.04
	mesh.rings = 28
	mesh.ring_segments = 6
	for i in path.size():
		var ring := Toys.shape(self, path[i], mesh, ink("8b9096"))
		var way: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		ring.basis = Basis(Quaternion(Vector3.UP, way))
		ring.visible = false
		rings[id].append(ring)


func race(id: String, path: Array, wide: float, delta: float) -> void:
	var flown: int = main.drones.flown
	var here: Vector3 = main.drones.all[flown].node.position if flown >= 0 else Vector3.INF
	var show: bool = flown >= 0 and not quests.done(id) and here.distance_to(path[next[id]]) < 60.0
	for i in path.size():
		var ring: MeshInstance3D = rings[id][i]
		ring.visible = show and i >= next[id] and i <= next[id] + 2
		if ring.visible:
			ring.material_override = main.toys.glow(Color(1.0, 0.72, 0.25), 2.2) if i == next[id] else ink("8b9096")
	if flown < 0 or quests.done(id):
		next[id] = 0
		return
	if next[id] > 0:
		left[id] -= delta
		if left[id] <= 0.0:
			next[id] = 0
			main.hud.announce("Time is up. Start again at the first ring.")
			return
	if here.distance_to(path[next[id]]) < wide + 0.1:
		if next[id] == 0:
			left[id] = TIMES[id]
		next[id] += 1
		main.ears.at("coin", here, 0.0)
		if next[id] >= path.size():
			next[id] = 0
			quests.learn(id)
			quests.solve(id)
		else:
			main.hud.announce("Ring %d of %d, %d seconds left" % [next[id], path.size(), ceili(left[id])])


func make_gongs(_node: Node3D) -> void:
	for one: Array in GONGS:
		var gong := Node3D.new()
		gong.position = one[0]
		add_child(gong)
		Toys.tube(gong, Vector3.ZERO, one[1], 0.05, ink("b08d3c")).rotation.x = PI / 2.0
		Toys.ball(gong, Vector3.ZERO, Vector3(one[1] * 0.5, one[1] * 0.5, 0.12), ink("d9a514"))
		for x: float in [-1.0, 1.0]:
			Toys.box(gong, Vector3(x * one[1] * 0.6, one[1] * 0.7 + 0.9, 0), Vector3(0.015, 1.9, 0.015), ink("4a2f1d"))
		gongs.append(gong)
		main.toys.add("q_gong_%d" % one[2], 0, 1, func(_v: int, loud: bool) -> void:
			if loud:
				strike(int(one[2])))


func strike(i: int) -> void:
	main.ears.crash("bell", gongs[i].position, 0.0)
	var swing := create_tween()
	swing.tween_property(gongs[i], "rotation:x", 0.35, 0.12)
	swing.tween_property(gongs[i], "rotation:x", 0.0, 1.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func hit_gong(i: int) -> void:
	main.toys.turn("q_gong_%d" % i)
	quests.learn("gongs")
	struck.append(i)
	if struck.size() > ORDER.size():
		struck.pop_front()
	if struck == Array(ORDER, TYPE_INT, "", null):
		quests.solve("gongs")


func make_tins(_node: Node3D) -> void:
	for i in 5:
		var tin := MeshInstance3D.new()
		tin.position = TINS[i] + Vector3(0, 0.09, 0)
		add_child(tin)
		Relics.put(tin, ["can_rusted", "oil_tin", "can_rusted", "oil_tin", "can_rusted"][i], Vector3(0, -0.09, 0), Vector3(0, i * 1.3, 0), 1.0, [""])
		tins.append(tin)
		main.toys.add("q_tin_%d" % i, 0, 1, func(value: int, loud: bool) -> void:
			tin.visible = value == 0
			if value and loud:
				main.ears.crash("rock_metal%d" % (randi() % 4), tin.global_position, 2.0)
				main.glass.spray(PackedVector3Array([tin.global_position]), Vector3(0, 1.5, -2.0), Color(0.6, 0.6, 0.6), 6, 0.3))


func hit_tin(i: int) -> void:
	quests.learn("tins")
	if down.is_empty():
		tin_left = TIN_TIME
	down[i] = true
	main.toys.put("q_tin_%d" % i, 1)
	if down.size() == 5:
		down.clear()
		quests.solve("tins")
	else:
		main.hud.announce("%d of 5 tins, %d seconds left" % [down.size(), ceili(tin_left)])


func make_tiles(node: Node3D) -> void:
	for row in 4:
		plates.append([])
		for column in 4:
			var at := Vector3(-1.5 + column, 0.010, 1.5 - row)
			plates[row].append(Toys.box(node, at, Vector3(0.86, 0.020, 0.86), ink("5a574e")))
			var word := Node3D.new()
			word.position = at + Vector3(0, 0.013, 0)
			word.rotation = Vector3(-PI / 2.0, 0, ((row * 7 + column * 5) % 9 - 4) * 0.03)
			node.add_child(word)
			Hand.put(word, WORDS[row][column], Vector3.ZERO, 0.7, 0.13, Hand.CHALK, Color(0.70, 0.67, 0.58), row * 4 + column)


func walk_tiles() -> void:
	if quests.resting.has("tiles"):
		return
	var here: Vector3 = quests.nodes.tiles.to_local(main.player.global_position)
	var column := roundi(here.x + 1.5)
	var row := roundi(1.5 - here.z)
	var now := -1
	if main.player.grounded and absf(here.y) < 0.3 and column >= 0 and column < 4 and row >= 0 and row < 4 and absf(here.x + 1.5 - column) < 0.34 and absf(1.5 - here.z - row) < 0.34:
		now = row * 4 + column
	if now == on or now < 0:
		return
	on = now
	quests.learn("tiles")
	walked.append(now)
	if walked.size() > WAY.size():
		walked.pop_front()
	if walked == Array(WAY, TYPE_INT, "", null):
		quests.solve("tiles")


func make_rainbow(node: Node3D) -> void:
	for i in 7:
		Toys.box(node, Vector3(-0.78 + i * 0.26, 0, 0.02), Vector3(0.23, 1.1, 0.04), ink(STRIPES[i] if STRIPES[i] else "b9b2a2"))
	Toys.solid(node, Vector3(0, 0, 0.02), Vector3(1.80, 1.1, 0.04))


func forget(id: String) -> void:
	match id:
		"alarm":
			rung.clear()
		"gongs":
			struck.clear()
		"tiles":
			walked.clear()
		"tins":
			down.clear()
			tin_left = 0.0
		"sprint":
			lever_left = 0.0
		"eyes":
			for i in 4:
				open[i] = 0.0
		"rainbow":
			for key: Variant in main.paint.pieces.keys():
				if on_stripe(main.stones.vector(main.paint.pieces[key].raw.o)) >= 0:
					main.paint.pieces[key].node.queue_free()
					main.paint.pieces.erase(key)


func on_stripe(at: Vector3) -> int:
	var wall: Vector3 = quests.nodes.rainbow.global_position + Vector3(0, 0, 0.04)
	if absf(at.y - wall.y) > 0.55 or absf(at.z - wall.z) > 0.3:
		return -1
	for i: int in LOST:
		if absf(at.x - wall.x + 0.78 - i * 0.26) < 0.13:
			return i
	return -1


func see_paint() -> void:
	if quests.resting.has("rainbow") or main.paint.held < 0 or main.player.global_position.distance_to(quests.nodes.rainbow.global_position) > 7.0:
		return
	var now := {}
	for one: Dictionary in main.paint.pieces.values():
		var i := on_stripe(main.stones.vector(one.raw.o))
		if i >= 0:
			now[i] = int(one.raw.c)
	if LOST.keys().all(func(i: int) -> bool: return now.get(i, -1) == LOST[i]):
		quests.solve("rainbow")


func make_window(node: Node3D) -> void:
	Toys.box(node, Vector3(0, -0.10, 0.06), Vector3(0.10, 0.46, 0.012), ink("b3211c"))
	Toys.box(node, Vector3(0.07, -0.05, 0.065), Vector3(0.08, 0.34, 0.010), ink("98221b")).rotation.z = 0.2
	Toys.ball(node, Vector3(0.02, 0.14, 0.07), Vector3(0.11, 0.09, 0.06), ink("a8281f"))


func make_sprint(_node: Node3D) -> void:
	for i in LEVERS.size():
		var node := quests.stand(LEVERS[i][0], LEVERS[i][1])
		Toys.box(node, Vector3(0, 0, 0.03), Vector3(0.22, 0.46, 0.05), ink("4a5248"))
		Toys.box(node, Vector3(0, -0.14, 0.065), Vector3(0.12, 0.08, 0.04), Relics.plastic(Color("2c2b28")))
		Toys.tube(node, Vector3(0, 1.2, 0.03), 0.018, 1.9, ink("4b4a44"))
		var arm := Node3D.new()
		arm.position = Vector3(0, 0, 0.07)
		arm.rotation.x = -0.7
		node.add_child(arm)
		for x: float in [-0.05, 0.05]:
			Toys.box(arm, Vector3(x, 0.0, 0.11), Vector3(0.012, 0.03, 0.22), Relics.metal(Color("8a6236"), 0.4))
		Toys.tube(arm, Vector3(0, 0.0, 0.24), 0.022, 0.16, Relics.plastic(Color("3a2420"))).rotation.z = PI / 2.0
		arms.append(arm)
		var key := "q_sprint_%d" % i
		main.toys.add(key, 0, 1, func(value: int, loud: bool) -> void:
			create_tween().tween_property(arm, "rotation:x", 0.7 if value else -0.7, 0.2)
			if loud:
				main.ears.crash("lever", node.global_position, 0.0))
		quests.press(node, Vector3(0, 0, 0.2), func() -> String: return "" if main.toys.value(key) else "Pull the lever", func() -> void:
			if range(3).all(func(k: int) -> bool: return main.toys.value("q_sprint_%d" % k) == 0):
				main.hud.announce("Twenty-five seconds. Run!")
			lever_left = LEVER_TIME if lever_left <= 0.0 else lever_left
			main.toys.put(key, 1)
			if range(3).all(func(k: int) -> bool: return main.toys.value("q_sprint_%d" % k) == 1):
				quests.solve("sprint"), "sprint")


func make_eyes(_node: Node3D) -> void:
	for one: Array in EYES:
		var wall := quests.stand(one[0], one[1])
		var node := Node3D.new()
		node.scale = Vector3.ONE * 1.5
		wall.add_child(node)
		Relics.put(node, "security_camera_01", Vector3(0, 0, 0), Vector3.ZERO, 1.0, [], Color("c9b98e"))
		eyes.append(Toys.ball(node, Vector3(0, 0.02, 0.44), Vector3(0.022, 0.022, 0.012), ink("15161a")))
		standby.append(Toys.ball(node, Vector3(0.0, 0.082, 0.43), Vector3.ONE * 0.026, main.toys.glow(Color(1.0, 0.10, 0.04), 3.0)))


func wake(delta: float) -> void:
	var player: Player = main.player
	var from := player.camera.global_position
	var fresh := false
	var blink := Time.get_ticks_msec() % 2400 < 500
	for i in 4:
		standby[i].visible = blink and not eyes[i].get_meta("lit", false)
		var node: Node3D = eyes[i].get_parent()
		var at := node.global_position + node.global_basis.z * 0.12
		var was: bool = open[i] > 0.0
		open[i] = maxf(0.0, open[i] - delta)
		if player.lamp.visible and player.global_position.distance_to(at) < 5.0 and (-player.camera.global_basis.z).angle_to(at - from) < 0.30 and player.cast(from, at + node.global_basis.z * 0.1).is_empty():
			open[i] = AWAKE
			fresh = fresh or not was
		var lit: bool = open[i] > 0.0 or quests.resting.has("eyes")
		if lit != eyes[i].get_meta("lit", false):
			eyes[i].set_meta("lit", lit)
			eyes[i].material_override = main.toys.glow(Color(0.4, 1.0, 0.7), 2.0) if lit else ink("15161a")
			main.ears.at("answer" if lit else "blip_lost", at, -4.0)
	if fresh:
		var many: int = open.filter(func(t: float) -> bool: return t > 0.0).size()
		quests.learn("eyes")
		if many == 4:
			quests.solve("eyes")
		elif not quests.resting.has("eyes"):
			main.hud.announce("%d of 4 eyes are awake" % many)


func make_photo(node: Node3D) -> void:
	Toys.box(node, Vector3(0, 0, 0.012), Vector3(1.04, 0.66, 0.024), ink("4a2f1d"))
	var picture := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.96, 0.54)
	picture.mesh = quad
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_color = Color(0.62, 0.62, 0.62)
	if ResourceLoader.exists("res://textures/photo.png"):
		skin.albedo_texture = load("res://textures/photo.png")
	picture.material_override = skin
	picture.position = Vector3(0, 0, 0.026)
	picture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(picture)


func compare(delta: float) -> void:
	var player: Player = main.player
	var near: bool = not quests.done("photo") and Vector2(player.global_position.x - STOOD.x, player.global_position.z - STOOD.z).length() < 1.5 and absf(wrapf(player.yaw - LOOKED, -PI, PI)) < 0.3
	held = held + delta if near else 0.0
	if held > 1.2:
		quests.solve("photo")


func watch_stones() -> void:
	var now := {}
	for one: Dictionary in main.stones.flying:
		if not one.mine:
			continue
		var id: int = one.node.get_instance_id()
		var a: Vector3 = before.get(id, one.at)
		var b: Vector3 = one.at
		now[id] = b
		if a.distance_to(b) > 4.0:
			continue
		for i in gongs.size():
			var p := Geometry3D.get_closest_point_to_segment(gongs[i].position, a, b)
			if p.distance_to(gongs[i].position) < GONGS[i][1] + 0.08 and not one.has("rang"):
				one.rang = true
				one.speed = one.speed.bounce(Vector3(0, 0, signf(one.speed.z) if one.speed.z else 1.0)) * 0.4
				hit_gong(i)
		for i in tins.size():
			if tins[i].visible and Geometry3D.get_closest_point_to_segment(tins[i].global_position, a, b).distance_to(tins[i].global_position) < 0.20:
				hit_tin(i)
	before = now


func _physics_process(delta: float) -> void:
	if quests.nodes.size() < quests.ALL.size():
		return
	watch_stones()
	race("hall", HALL, 1.05, delta)
	race("sky", SKY, 1.7, delta)
	walk_tiles()
	wake(delta)
	compare(delta)
	if tin_left > 0.0:
		tin_left -= delta
		if tin_left <= 0.0:
			if not quests.resting.has("tins"):
				main.hud.announce("Time is up. The tins are back.")
			down.clear()
			for i in 5:
				if main.toys.value("q_tin_%d" % i):
					main.toys.put("q_tin_%d" % i, 0)
	if lever_left > 0.0 and not quests.resting.has("sprint"):
		lever_left -= delta
		if lever_left <= 0.0:
			main.hud.announce("The levers fall back.")
			for i in 3:
				if main.toys.value("q_sprint_%d" % i):
					main.toys.put("q_sprint_%d" % i, 0)
	if main.player.state == "through" and main.player.way_through[1].distance_to(quests.nodes.window.global_position) < 1.5:
		quests.solve("window")
	since += delta
	if since > 0.4:
		since = 0.0
		see_paint()
