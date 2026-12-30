extends "res://scripts/dig.gd"

var quests: Quests


func spots_of(words: String) -> Array:
	return main.toys.spots.filter(func(one: Dictionary) -> bool:
		var text: String = one.text if one.text is String else one.text.call()
		return words in text and nodes_near(one.at))


func nodes_near(at: Variant) -> bool:
	return at is Vector3 and at.distance_to(quests.nodes[now].global_position) < 2.5


var now := ""


func hit(words: String, which := 0) -> void:
	var found := spots_of(words)
	if which < found.size():
		found[which].do.call()
	else:
		print("     nothing says \"%s\" (%d)" % [words, which])


func any(words: String, which := 0) -> void:
	var found: Array = main.toys.spots.filter(func(one: Dictionary) -> bool:
		var text: String = one.text if one.text is String else one.text.call()
		return words in text)
	if which < found.size():
		found[which].do.call()
	else:
		print("     nothing anywhere says \"%s\"" % words)


func dial(answer: Array) -> void:
	for i in answer.size():
		for k in answer[i]:
			hit("Turn the %s number" % ["first", "second", "third"][i])
	hit("Try the lock")


func do_fuses() -> void:
	hit("Turn the fuse", 0)
	check("a box without three fuses does nothing", main.toys.value("q_fuses_0") == main.toys.value("q_fuses_0") and not quests.done("fuses"), "")
	for i in 3:
		any("Take the fuse")
	for i in 3:
		hit("Screw in the fuse")
	for one: int in Quests.FUSES:
		hit("Turn the fuse", one)


func do_steam() -> void:
	for one: Array in [["Feed", 0], ["Feed", 0], ["Feed", 0], ["Feed", 0], ["Feed", 1], ["Feed", 1], ["Feed", 1], ["Bleed", 0], ["Bleed", 0], ["Bleed", 0], ["Bleed", 0], ["Bleed", 0], ["Bleed", 1], ["Bleed", 1], ["Bleed", 1], ["Bleed", 1]]:
		any(one[0] + " valve", one[1])
	check("the kettle waits for the whistle", not quests.done("steam"), "")
	any("Pull the whistle")


func do_mirrors() -> void:
	for i in Quests.MIRRORS.size():
		var goal: int = Quests.MIRRORS[i][2]
		for k in 15:
			if goal >= 0 and main.toys.value("q_mirror_%d" % i) != goal:
				any("Turn the mirror", i)


func do_scale() -> void:
	main.stones.pocket = 6
	for i in 6:
		hit("Put a stone")
	any("Ring for")
	check("one weighing is not enough", not quests.done("scale"), "")
	hit("Take a stone")
	any("Ring for")
	hit("Take a stone")
	hit("Take a stone")
	any("Ring for")


func do_organ() -> void:
	any("Play the tape")
	for one: int in Quests.TUNE:
		any("Strike the pipe", one)


func do_roofs() -> void:
	dial([4, 1, 7])


func do_blink() -> void:
	dial(Quests.FLASHES)
	check("the numbers in the order of the lamp are wrong", not quests.done("blink") and main.toys.value("q_blink_0") == 0, "")
	dial([Quests.FLASHES[2], Quests.FLASHES[1], Quests.FLASHES[0]])


func fly(goal: Vector3) -> void:
	var drones: Drones = main.drones
	var start: Vector3 = drones.all[drones.flown].node.position if drones.flown >= 0 else goal
	var last := start
	for i in 1500:
		if drones.flown < 0:
			print("     the drone is lost near %s on the way from %s to %s" % [last, start, goal])
			return
		var one: Dictionary = drones.all[drones.flown]
		last = one.node.position
		var way: Vector3 = goal - last
		if way.length() < 0.5 and drones.speed.length() < 1.2:
			drones.stick = Vector3.ZERO
			return
		var side := Geometry3D.get_closest_point_to_segment(last, start, goal) - last
		var want := (way.normalized() * minf(5.0, way.length() * 1.3) + side * 2.0) * 1.3 - drones.speed * 0.3
		var flat: Vector3 = Vector3(want.x, 0, want.z).rotated(Vector3.UP, -one.yaw) / Drones.KINDS[drones.flown].speed
		drones.stick = Vector3(flat.x, clampf(want.y / Drones.KINDS[drones.flown].lift, -1.0, 1.0), flat.z)
		await get_tree().physics_frame


func take_off(which: int, at: Vector3) -> void:
	main.drones.driven = true
	main.player.place(Drones.PADS[which] + Vector3(0, 0.1, 1.2), 0.0)
	await ticks(5)
	if main.drones.flown >= 0:
		main.drones.stop()
	main.drones.go_home(which)
	main.drones.take(which)
	main.drones.all[which].node.position = at
	main.drones.speed = Vector3.ZERO
	await ticks(2)


func do_magpie() -> void:
	await take_off(6, Trials.PERCH + Vector3(0, 2, 0))
	await fly(Trials.PERCH + Vector3(0, 0.9, 0))
	main.drones.act()
	await fly(Trials.PERCH + Vector3(0, 6, 0))
	await fly(Vector3(5.5, 21, -34))
	await fly(Vector3(5.5, 9, -40.0))
	await fly(Vector3(5.5, 6.4, -40.9))
	main.drones.act()
	main.drones.stop()


func do_nest() -> void:
	await take_off(4, Vector3(90.5, 2.2, -28.5))
	await fly(Vector3(90.5, 1.5, -28.5))
	main.drones.act()
	check("nest: the egg is on the hook", main.drones.all[4].load == "egg", main.drones.all[4].load)
	main.drones.all[4].node.position = Trials.NEST + Vector3(3, 3, 0)
	await fly(Trials.NEST + Vector3(0, 1.4, 0))
	await ticks(30)
	main.drones.act()
	main.drones.stop()


func do_switch() -> void:
	await take_off(2, Vector3(-31.5, 39, -42))
	await fly(Vector3(-31.5, 37.0, -46))
	main.drones.act()
	main.drones.stop()


func do_hall() -> void:
	await take_off(2, Vector3(-20, 2.6, -52))
	for goal: Vector3 in Trials.HALL:
		await fly(goal)
	main.drones.stop()


func do_sky() -> void:
	await take_off(1, Drones.PADS[1] + Vector3(0, 9, 0))
	for goal: Vector3 in Trials.SKY:
		await fly(goal)
	main.drones.stop()


func throw_at(goal: Vector3, from: Vector3) -> void:
	main.player.place(from, 0.0)
	await ticks(4)
	main.stones.throw(from + Vector3(0, 1.5, 0), goal, true)
	await ticks(75)


func do_gongs() -> void:
	for i: int in Trials.ORDER:
		await throw_at(Trials.GONGS[i][0], Trials.GONGS[i][0] * Vector3(1, 0, 1) + Vector3(0.5, 0.1, 5.0))


func open_from(at: Vector3) -> Vector3:
	for a in 24:
		var from := at * Vector3(1, 0, 1) + Vector3(cos(TAU * a / 24.0), 0, sin(TAU * a / 24.0)) * 2.6 + Vector3(0, 0.15, 0)
		if main.frames.fits(from) and main.player.cast(from + Vector3(0, 1.5, 0), at).is_empty():
			return from
	return at + Vector3(0, 0.15, 3.0)


func do_drill() -> void:
	hit("Pull the drill")
	check("a rusted drill does not turn", not quests.done("drill"), "")
	any("Take the oil tin")
	hit("Oil the drill")
	hit("Pull the drill")
	check("a drill without power does not turn", not quests.done("drill"), "")
	for i in Trials.LINES.size():
		if Trials.LINES[i]:
			any("Breaker %d" % (i + 1))
	hit("Pull the drill")


func do_television() -> void:
	for i in 3:
		for k in Trials.AERIALS[i][2]:
			any("Turn the aerial", i)
	check("the aerials alone do not solve it", not quests.done("television"), "")
	hit("Switch the television on")


func do_alarm() -> void:
	any("Press the fire alarm", 3)
	for i in Trials.ALARMS.size():
		check("too few alarms do nothing", not quests.done("alarm"), i)
		any("Press the fire alarm", i)


func do_tapes() -> void:
	for i in 3:
		any("Take the cassette")
	for i in 3:
		hit("Put a cassette")


func do_tins() -> void:
	for tin in main.quests.trials.tins:
		await throw_at(tin.global_position, open_from(tin.global_position))


func do_tiles() -> void:
	for cell: int in Trials.WAY:
		main.player.place(quests.nodes.tiles.to_global(Vector3(-1.5 + cell % 4, 0.05, 1.5 - cell / 4)), 0.0)
		await ticks(12)


func do_rainbow() -> void:
	main.player.place(Vector3(-3.45, 0.15, -32.5), 0.0)
	for turn in 2:
		for stripe: int in Trials.LOST:
			main.paint.hold(Trials.LOST[stripe] if turn else 0)
			for i in 30:
				main.paint.dab(Vector3(-3.60 - 0.78 + stripe * 0.26, 1.1 + i * 0.03, -34.85), Vector3.BACK)
			main.paint.finish()
			await ticks(4)
		await ticks(40)
		check("only the right colours count", quests.done("rainbow") == bool(turn), turn)
	main.paint.hold(-1)


func do_window() -> void:
	var many := 0
	for id: int in main.glass.panes.size():
		var one: Dictionary = main.glass.panes[id]
		if absf(one.middle.x - 45.66) < 0.1 and absf(one.middle.z + 18.21) < 0.45 and one.middle.y < 2.4:
			main.glass.smash(id, Vector3.ZERO, Vector3.ZERO, false)
			many += 1
	await ticks(4)
	main.player.place(Vector3(46.5, 0.1, -18.2), PI / 2.0)
	await ticks(20)
	main.use.look()
	print("     %d panes gone, offered: %s" % [many, main.use.now.get("text", "")])
	main.use.use()
	await ticks(80)


func do_sprint() -> void:
	for i in 3:
		var at: Vector3 = Trials.LEVERS[i][0]
		for one: Dictionary in main.toys.spots:
			if one.at is Vector3 and one.at.distance_to(at) < 0.5:
				one.do.call()


func do_eyes() -> void:
	main.player.lamp.visible = true
	for one: Array in Trials.EYES:
		var out := Vector3(sin(one[1] * PI / 2.0), 0, cos(one[1] * PI / 2.0))
		main.player.place((one[0] + out * 2.0) * Vector3(1, 0, 1) + Vector3(0, 0.15, 0), atan2(out.x, out.z))
		for i in 40:
			var way: Vector3 = one[0] - main.player.camera.global_position
			main.player.yaw = atan2(-way.x, -way.z)
			main.player.pitch = asin(way.normalized().y)
			await get_tree().physics_frame
	main.player.lamp.visible = false


func do_photo() -> void:
	main.player.place(Trials.STOOD + Vector3(0, 0.1, 0), Trials.LOOKED)
	await ticks(90)


func do_vanes() -> void:
	hit("Let the wind brake")
	check("vanes: a wrong setting is refused", not quests.done("vanes"), "")
	for i in 4:
		for k in 15:
			if main.toys.value("q_vane_%d" % i) != Roofs.to_tower(quests.tops.spot("vanes", i + 1)):
				any("Turn the weather vane", i)
	hit("Let the wind brake")


func do_barrels() -> void:
	for one: Array in [[0, 1], [1, 2], [2, 0], [1, 2], [0, 1], [1, 2], [2, 0], [1, 2], [0, 1], [1, 2], [2, 0]]:
		quests.tops.hose = -1
		for to: int in one:
			for spot: Dictionary in main.toys.spots:
				if spot.at is Vector3 and Vector2(spot.at.x - quests.tops.spot("barrels", to + 1).x, spot.at.z - quests.tops.spot("barrels", to + 1).z).length() < 0.1:
					spot.do.call()
	any("Open the tap")


func do_semaphore() -> void:
	hit("Give the signal")
	quests.tops.sent.clear()
	for word: Array in Roofs.WORD:
		for i in 2:
			for k in 7:
				if main.toys.value("q_arm_%d" % i) != word[i]:
					hit("Turn the %s arm" % ["red", "yellow"][i])
		hit("Give the signal")


func do_morse() -> void:
	hit("Tap a long one")
	hit("End of the message")
	check("morse: a wrong word is refused", not quests.done("morse"), "")
	for one: int in Roofs.TAPS:
		hit(["Tap a short one", "Tap a long one"][one])
	hit("End of the message")


func set_dials(answer: Array, marks: Array) -> void:
	hit("Try the handle")
	for i in answer.size():
		for k in answer[i]:
			hit("Turn the %s number" % marks[i])
	hit("Try the handle")


func do_cables() -> void:
	set_dials(Roofs.NUMBERS, Roofs.DYE_NAMES)


func do_meters() -> void:
	set_dials(Roofs.READINGS.map(func(one: Array) -> int: return one[1] - one[0]), ["A", "B", "C", "D"])


func do_rounds() -> void:
	any("Turn the watchman's key", 2)
	for i in 5:
		check("rounds: not before the last box", not quests.done("rounds"), i)
		any("Turn the watchman's key", i)


func do_roosters() -> void:
	for bird: Node3D in quests.tops.birds:
		var at := bird.global_position
		for a in 24:
			var from := at + Vector3(cos(TAU * a / 24.0), 0, sin(TAU * a / 24.0)) * 4.0
			var ground: Dictionary = main.player.cast(from, from - Vector3(0, 4, 0))
			if ground.is_empty() or not main.frames.fits(ground.position + Vector3(0, 0.05, 0)):
				continue
			var hand: Vector3 = ground.position + Vector3(0, 1.5, 0)
			if main.player.cast(hand, at).is_empty():
				main.player.place(ground.position + Vector3(0, 0.05, 0), 0.0)
				await ticks(4)
				main.stones.throw(hand, at, true)
				await ticks(75)
				break


func do_balance() -> void:
	for i in 6:
		for k in [1, 2, 2, 1, 1, 2][i]:
			hit("the weight of %d" % Roofs.WEIGHTS[i])
	hit("Pull the pin")


func do_names() -> void:
	any("vent", 0)
	for i: int in Roofs.TURN:
		any("Knock on %s" % Roofs.NAMES[i])


func do_sundial() -> void:
	hit("Press the pointer")
	check("sundial: a wrong setting is refused", not quests.done("sundial"), "")
	for k in 15:
		if posmod(-main.toys.value("q_ring_2"), 15) != Roofs.DAY:
			hit("Turn the outer ring")
		if posmod(-main.toys.value("q_ring_0"), 12) != Roofs.HOUR - 1:
			hit("Turn the inner ring")
		if posmod(-main.toys.value("q_ring_1"), 12) != Roofs.MONTH:
			hit("Turn the middle ring")
	hit("Press the pointer")


func do_lantern() -> void:
	var home: Vector3 = main.drones.cargo.lantern.home
	await take_off(6, home + Vector3(0, 3, 0))
	await fly(home + Vector3(0, 1.1, 0))
	main.drones.act()
	check("lantern: the lamp is on the hook", main.drones.all[6].load == "lantern", main.drones.all[6].load)
	main.drones.all[6].node.position = Roofs.STACK + Vector3(3, 4, 0)
	await fly(Roofs.STACK + Vector3(0, 1.5, 0))
	await ticks(30)
	main.drones.act()
	await ticks(90)
	main.drones.stop()


func reachable(at: Vector3) -> bool:
	var player: Player = main.player
	for a in 12:
		var spot := at + Vector3(cos(TAU * a / 12.0), 0, sin(TAU * a / 12.0)) * 1.15
		var ground := player.cast(spot, spot - Vector3(0, 3, 0))
		if ground and ground.position.y < at.y and main.frames.fits(ground.position + Vector3(0, 0.05, 0)) and player.cast(ground.position + Vector3(0, 1.2, 0), at).is_empty():
			return true
	return false


func run() -> void:
	quests = main.quests
	await ticks(40)
	var loose: Array = Trials.TAPES + [Trials.TIN_OF_OIL] + Quests.LOOSE.values()
	for part: Vector3 in loose:
		check("a loose part can be reached", reachable(part + Vector3(0, 0.08, 0)), part)
	for part: Array in Trials.AERIALS + Trials.ALARMS + [Trials.BREAKER] + Quests.VALVES + Quests.PIPES:
		var out := Vector3(sin(part[1] * PI / 2.0), 0, cos(part[1] * PI / 2.0)) * 0.36
		check("a part on a wall can be reached", reachable(part[0] + out), part)
	for id: String in quests.tops.plan:
		if id != "cable_runs":
			for i in quests.tops.plan[id].size():
				check("%s: part %d on the roof can be reached" % [id, i], reachable(quests.tops.spot(id, i) + Vector3(0, 1.3, 0)), quests.tops.spot(id, i))
	for id: String in Quests.ALL:
		now = id
		var one: Dictionary = Quests.ALL[id]
		for i in Scraps.ALL[id].size():
			var bit: Array = Scraps.ALL[id][i]
			var wall: bool = bit[2] in ["walls", "chalk"]
			var at: Vector3 = bit[0] + (Vector3(sin(bit[1] * PI / 2.0), 0, cos(bit[1] * PI / 2.0)) * 0.1 if wall else Vector3(0, 0.08, 0))
			check("%s: scrap %d can be read" % [id, i + 1], reachable(at), at)
			quests.read(id, i)
		check("%s: the notebook has the whole text" % id, quests.told(id).length() > 40, "")
		check("%s: is closed" % id, not quests.done(id), "")
		if has_method("do_" + id):
			await call("do_" + id)
		await ticks(3)
		check("%s: solved" % id, quests.done(id), one.place)
		quests.solved.erase(id)
		quests.put_back(id)
		await ticks(3)
		check("%s: everything is back where it began" % id, quests.owns[id].all(func(key: String) -> bool: return main.toys.all[key].value == main.toys.all[key].start), quests.owns[id].filter(func(key: String) -> bool: return main.toys.all[key].value != main.toys.all[key].start))
		if has_method("do_" + id):
			await call("do_" + id)
		await ticks(3)
		check("%s: the next player can solve it too" % id, quests.done(id), one.place)
		quests.put_back(id)
	check("the lamps burn", quests.solved.size() == Quests.ALL.size(), quests.solved.size())
	print("LAMPS %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)
