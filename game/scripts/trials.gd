class_name Trials
extends Node3D

const HALL := [Vector3(-8, 2.6, -59.7), Vector3(-14.7, 2.8, -66.7), Vector3(-14.7, 12.3, -64.8), Vector3(-18.6, 14.4, -72.1), Vector3(-26.6, 10.9, -63.3), Vector3(-32.6, 16.7, -51.7), Vector3(-24.6, 13.7, -45.5), Vector3(-16.7, 7.7, -49.6)]
const SKY := [Vector3(20.4, 12.5, 8.7), Vector3(4, 15, 4), Vector3(-12, 16, -2), Vector3(-20, 19, -10), Vector3(-24, 23, -24), Vector3(-13.4, 24, -37.5), Vector3(0.7, 21, -47.3), Vector3(14, 17, -36), Vector3(24, 14, -18), Vector3(30.6, 12.2, 4.3)]
const TIMES := {"hall": 50.0, "sky": 70.0}
const NEST := Vector3(1.0, 16.72, -31.5)
const PERCH := Vector3(-1.5, 16.72, -6.0)
const GONGS := [[Vector3(30.0, 4.6, -4.0), 0.36, 0], [Vector3(36.4, 5.2, -8.8), 0.62, 1], [Vector3(42.4, 4.8, -4.2), 0.48, 2]]
const TIN_TIME := 30.0
const WORDS := [["ASH", "SAND", "RAIN", "COAL"], ["RUST", "SMOKE", "FIRE", "SALT"], ["DUST", "WIND", "BREATH", "SAND"], ["OIL", "COLD", "FIRE", "STEAM"]]
const WAY := [1, 2, 2, 1]
const STRIPES := ["d8342c", "f26a1b", "f2b01e", "", "2f6fd0", "3b2a86", "8e3fc4"]
const GREENS := [2, 10, 11]
const LEVERS := [[Vector3(-30.6, 1.5, -44.01), 2], [Vector3(-33.59, 1.5, -68.95), 1], [Vector3(-6.41, 1.5, -65.0), 3]]
const LEVER_TIME := 25.0
const EYES := [[Vector3(66.15, 1.9, 14.59), 2], [Vector3(74.55, 1.9, 14.59), 2], [Vector3(81.59, 1.9, 8.5), 3], [Vector3(54.41, 1.9, 12.45), 1]]
const AWAKE := 25.0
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
var step := 0
var on := -1
var plates: Array = []
var since := 0.0
var lever_left := 0.0
var arms: Array[Node3D] = []
var eyes: Array[MeshInstance3D] = []
var open := [0.0, 0.0, 0.0, 0.0]
var held := 0.0
var egg: Node3D
var before := {}


func ink(code: String) -> ShaderMaterial:
	return main.toys.paint(Color(code))


func make_magpie(node: Node3D) -> void:
	Toys.box(node, Vector3(0, 0.22, 0), Vector3(0.8, 0.40, 0.5), ink("5b3a22"))
	Toys.box(node, Vector3(0, 0.46, 0), Vector3(0.84, 0.10, 0.54), ink("4a2f1d"))
	Toys.box(node, Vector3(0, 0.38, 0.26), Vector3(0.12, 0.14, 0.03), ink("d9a514"))
	Toys.solid(node, Vector3(0, 0.25, 0), Vector3(0.8, 0.5, 0.5))
	var key := Node3D.new()
	add_child(key)
	key.global_position = PERCH
	var gold: Material = main.toys.glow(Color(1.0, 0.75, 0.25), 1.2)
	Toys.box(key, Vector3(0, 0.05, 0), Vector3(0.34, 0.05, 0.05), gold)
	Toys.box(key, Vector3(0.14, 0.05, 0.06), Vector3(0.05, 0.05, 0.10), gold)
	Toys.tube(key, Vector3(-0.22, 0.05, 0), 0.10, 0.05, gold)
	main.drones.add_cargo("key", "key", key, func(at: Vector3, mine: bool) -> void:
		if at.distance_to(node.global_position) < 1.9:
			key.visible = false
			if mine:
				quests.solve("magpie"))


func make_nest(node: Node3D) -> void:
	Toys.box(node, Vector3(0, 0.35, 0), Vector3(0.36, 0.7, 0.36), ink("d6c79e"))
	Toys.solid(node, Vector3(0, 0.35, 0), Vector3(0.36, 0.7, 0.36))
	egg = Node3D.new()
	add_child(egg)
	egg.global_position = node.global_position + Vector3(0, 0.72, 0)
	Toys.ball(egg, Vector3(0, 0.13, 0), Vector3(0.20, 0.27, 0.20), ink("9fc7c0"))
	var nest := quests.stand(NEST, 0)
	for i in 14:
		var a := TAU * i / 14.0
		var twig := Toys.tube(nest, Vector3(cos(a) * 0.40, 0.08 + 0.05 * (i % 3), sin(a) * 0.40), 0.045, 0.42, ink("6b4226" if i % 2 else "7a5a36"))
		twig.rotation = Vector3(PI / 2.0, -a + 0.35, 0)
	main.drones.add_cargo("egg", "egg", egg, func(at: Vector3, mine: bool) -> void:
		if Vector2(at.x - NEST.x, at.z - NEST.z).length() < 0.75 and at.y > NEST.y - 0.6:
			egg.global_position = NEST + Vector3(0, 0.05, 0)
			if mine:
				quests.solve("nest")
		elif not quests.done("nest"):
			main.drones.send_back.call_deferred("egg")
			if mine:
				main.hud.announce("The egg is back in the Showroom, without a scratch. Somebody looks after it."))


func make_switch(node: Node3D) -> void:
	Toys.tube(node, Vector3(0, -0.4, 0), 0.05, 0.9, ink("2b2d2f"))
	Toys.box(node, Vector3(0, 0.15, 0), Vector3(0.5, 0.3, 0.5), ink("d9a514"))
	Toys.ball(node, Vector3(0, 0.34, 0), Vector3(0.34, 0.20, 0.34), main.toys.glow(Color(1.0, 0.2, 0.12), 1.8))
	main.drones.offer(node.global_position + Vector3(0, 0.3, 0), func() -> String: return "" if quests.done("switch") else "Press the switch", quests.solve.bind("switch"), 2.0)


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
	if struck != Array([0, 1, 2], TYPE_INT, "", null).slice(0, struck.size()):
		struck.assign([0] if i == 0 else [])
		if not quests.done("gongs"):
			main.hud.announce("The echo dies away. That was not their order.")
	elif struck.size() == 3:
		quests.solve("gongs")
		struck.clear()


func make_tins(node: Node3D) -> void:
	Toys.box(node, Vector3(0, 0.82, 0), Vector3(3.4, 0.06, 0.4), ink("5b3a22"))
	for x: float in [-1.5, 1.5]:
		Toys.box(node, Vector3(x, 0.40, 0), Vector3(0.10, 0.80, 0.34), ink("4a2f1d"))
	Toys.solid(node, Vector3(0, 0.42, 0), Vector3(3.4, 0.84, 0.4))
	for i in 5:
		var tin := Toys.tube(node, Vector3(-1.4 + i * 0.7, 0.97, 0), 0.085, 0.24, ink(["d8342c", "2f6fd0", "d9a514", "2f9e4f", "8b9096"][i]))
		tins.append(tin)
		main.toys.add("q_tin_%d" % i, 0, 1, func(value: int, loud: bool) -> void:
			tin.visible = value == 0
			if value and loud:
				main.ears.crash("rock_metal%d" % (randi() % 4), tin.global_position, 2.0)
				main.glass.spray(PackedVector3Array([tin.global_position]), Vector3(0, 1.5, -2.0), Color(0.6, 0.6, 0.6), 6, 0.3))


func hit_tin(i: int) -> void:
	if quests.done("tins"):
		main.toys.put("q_tin_%d" % i, 1)
		return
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
			var at := Vector3(-1.5 + column, 0.012, 1.5 - row)
			plates[row].append(Toys.box(node, at, Vector3(0.86, 0.024, 0.86), ink("6d675c")))
			var word := Toys.words(node, WORDS[row][column], at + Vector3(0, 0.014, 0), 0.0042, Color("f1ece0"))
			word.rotation.x = -PI / 2.0


func walk_tiles() -> void:
	if quests.done("tiles"):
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
	if step < 4 and row == step and column == WAY[step]:
		plates[row][column].material_override = main.toys.glow(Color(1.0, 0.72, 0.3), 1.3)
		step += 1
		main.ears.at("coin", main.player.global_position, -2.0)
		if step == 4:
			quests.solve("tiles")
	elif not (row < step and column == WAY[row]):
		if step > 0:
			main.ears.crash("empty", main.player.global_position, -4.0)
			main.hud.announce("The plates go dark. Start again at the south edge.")
		step = 0
		for line: Array in plates:
			for plate: MeshInstance3D in line:
				plate.material_override = ink("6d675c")


func make_rainbow(node: Node3D) -> void:
	for i in 7:
		Toys.box(node, Vector3(-0.78 + i * 0.26, 0, 0.02), Vector3(0.23, 1.1, 0.04), ink(STRIPES[i] if STRIPES[i] else "b9b2a2"))
	Toys.solid(node, Vector3(0, 0, 0.02), Vector3(1.80, 1.1, 0.04))


func see_paint() -> void:
	if quests.done("rainbow") or main.paint.held < 0 or main.player.global_position.distance_to(quests.nodes.rainbow.global_position) > 7.0:
		return
	var blank: Vector3 = quests.nodes.rainbow.global_position + Vector3(0, 0, 0.04)
	for one: Dictionary in main.paint.pieces.values():
		var at: Vector3 = main.stones.vector(one.raw.o)
		if absf(at.x - blank.x) < 0.15 and absf(at.y - blank.y) < 0.55 and absf(at.z - blank.z) < 0.3 and int(one.raw.c) in GREENS:
			quests.solve("rainbow")
			return


func make_window(node: Node3D) -> void:
	Toys.box(node, Vector3(0, -0.10, 0.06), Vector3(0.10, 0.46, 0.012), ink("b3211c"))
	Toys.box(node, Vector3(0.07, -0.05, 0.065), Vector3(0.08, 0.34, 0.010), ink("98221b")).rotation.z = 0.2
	Toys.ball(node, Vector3(0.02, 0.14, 0.07), Vector3(0.11, 0.09, 0.06), ink("a8281f"))


func make_sprint(_node: Node3D) -> void:
	for i in LEVERS.size():
		var node := quests.stand(LEVERS[i][0], LEVERS[i][1])
		quests.plate(node, Vector2(0.34, 0.62), "26302b")
		var arm := Node3D.new()
		arm.position = Vector3(0, 0, 0.07)
		arm.rotation.x = -0.7
		node.add_child(arm)
		Toys.box(arm, Vector3(0, 0.0, 0.14), Vector3(0.03, 0.03, 0.28), ink("8b9096"))
		Toys.ball(arm, Vector3(0, 0.0, 0.29), Vector3.ONE * 0.075, ink("d8342c"))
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
		var node := quests.stand(one[0], one[1])
		Toys.tube(node, Vector3(0, 0, 0.02), 0.20, 0.05, ink("33393a")).rotation.x = PI / 2.0
		Toys.ball(node, Vector3(0, 0, 0.05), Vector3(0.28, 0.28, 0.14), ink("cfd8dc"))
		eyes.append(Toys.ball(node, Vector3(0, 0, 0.11), Vector3(0.13, 0.13, 0.05), ink("15161a")))


func wake(delta: float) -> void:
	var player: Player = main.player
	var from := player.camera.global_position
	var fresh := false
	for i in 4:
		var node: Node3D = eyes[i].get_parent()
		var at := node.global_position + node.global_basis.z * 0.12
		var was: bool = open[i] > 0.0
		open[i] = maxf(0.0, open[i] - delta)
		if player.lamp.visible and player.global_position.distance_to(at) < 5.0 and (-player.camera.global_basis.z).angle_to(at - from) < 0.30 and player.cast(from, at + node.global_basis.z * 0.1).is_empty():
			open[i] = AWAKE
			fresh = fresh or not was
		var lit: bool = open[i] > 0.0 or quests.done("eyes")
		if lit != eyes[i].get_meta("lit", false):
			eyes[i].set_meta("lit", lit)
			eyes[i].material_override = main.toys.glow(Color(0.4, 1.0, 0.7), 2.0) if lit else ink("15161a")
			main.ears.at("answer" if lit else "blip_lost", at, -4.0)
	if fresh:
		var many: int = open.filter(func(t: float) -> bool: return t > 0.0).size()
		quests.learn("eyes")
		if many == 4:
			quests.solve("eyes")
		elif not quests.done("eyes"):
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
	var near: bool = not quests.done("photo") and Vector2(player.global_position.x - STOOD.x, player.global_position.z - STOOD.z).length() < 2.2 and absf(wrapf(player.yaw - LOOKED, -PI, PI)) < 0.3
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
			if not quests.done("tins"):
				main.hud.announce("Time is up. The tins are back.")
			down.clear()
			for i in 5:
				if main.toys.value("q_tin_%d" % i):
					main.toys.put("q_tin_%d" % i, 0)
	if lever_left > 0.0 and not quests.done("sprint"):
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
