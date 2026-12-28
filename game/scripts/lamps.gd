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


func dial(answer: Array) -> void:
	for i in answer.size():
		for k in answer[i]:
			hit("Turn the %s number" % ["first", "second", "third"][i])


func do_fuses() -> void:
	for one: int in Quests.FUSES:
		hit("Touch the fuse", one)


func do_steam() -> void:
	for one: Array in [["Feed", 0], ["Feed", 0], ["Feed", 1], ["Bleed", 0], ["Bleed", 1]]:
		hit(one[0], one[1])


func do_mirrors() -> void:
	for i in 5:
		hit("Turn the mirror", i)


func do_scale() -> void:
	main.stones.pocket = 6
	for i in 6:
		hit("Put a stone")
	hit("Ring")


func do_organ() -> void:
	hit("crank")
	for one: int in Quests.TUNE:
		hit("Play the", one)


func do_roofs() -> void:
	dial([4, 1, 7])


func do_blink() -> void:
	dial(Quests.FLASHES)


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
		var flat := Vector3(want.x, 0, want.z).rotated(Vector3.UP, -one.yaw) / Drones.SPEED
		drones.stick = Vector3(flat.x, clampf(want.y / Drones.LIFT, -1.0, 1.0), flat.z)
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
	for i in 3:
		await throw_at(Trials.GONGS[i][0], Trials.GONGS[i][0] * Vector3(1, 0, 1) + Vector3(0.5, 0.1, 5.0))


func do_tins() -> void:
	for tin in main.quests.trials.tins:
		await throw_at(tin.global_position, tin.global_position * Vector3(1, 0, 1) + Vector3(0, 0.15, 3.0))


func do_tiles() -> void:
	for row in 4:
		main.player.place(quests.nodes.tiles.to_global(Vector3(-1.5 + Trials.WAY[row], 0.05, 1.5 - row)), 0.0)
		await ticks(12)


func do_rainbow() -> void:
	main.player.place(Vector3(-3.45, 0.15, -32.5), 0.0)
	main.paint.hold(2)
	for i in 30:
		main.paint.dab(Vector3(-3.45, 1.1 + i * 0.03, -34.85), Vector3.BACK)
	main.paint.finish()
	await ticks(40)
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
	for id: String in Quests.ALL:
		now = id
		var one: Dictionary = Quests.ALL[id]
		var note: Vector3 = one.note[0] + Vector3(sin(one.note[1] * PI / 2.0), 0, cos(one.note[1] * PI / 2.0)) * 0.1
		check("%s: the note can be read" % id, reachable(note), note)
		check("%s: is closed" % id, not quests.done(id), "")
		if has_method("do_" + id):
			await call("do_" + id)
		await ticks(3)
		check("%s: solved" % id, quests.done(id), one.place)
	check("the lamps burn", quests.solved.size() == Quests.ALL.size(), quests.solved.size())
	print("LAMPS %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)
