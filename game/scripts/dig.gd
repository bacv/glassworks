extends "res://scripts/acts.gd"


func look_at_spot(spot: Vector3, from: Vector3) -> void:
	var way := spot - (from + Vector3(0, 1.55, 0))
	await stand(from, atan2(-way.x, -way.z), 0.0)
	var eye: Vector3 = main.player.camera.global_position
	main.player.pitch = atan2(spot.y - eye.y, Vector2(spot.x - eye.x, spot.z - eye.z).length())
	for i in 20:
		await get_tree().process_frame
	main.use.look()


func offered(called: String, spot: Vector3, from: Vector3) -> bool:
	await look_at_spot(spot, from)
	return called in main.use.now.get("text", "")


func walk_to(p: Vector3, limit := 900) -> bool:
	var player: Player = main.player
	for i in limit:
		var way := p - player.global_position
		way.y = 0.0
		if way.length() < 0.5:
			player.wish = Vector2.ZERO
			return true
		player.yaw = atan2(-way.x, -way.z)
		player.wish = Vector2(0, -1)
		await get_tree().physics_frame
	player.wish = Vector2.ZERO
	return false


func run() -> void:
	await ticks(30)
	if main.argument("pics"):
		await pictures(main.argument("pics"))
		return
	var under: Under = main.under
	var toys: Toys = main.toys
	var player: Player = main.player
	var at := Under.AT
	var wood: Vector3 = under.hatches.get_child(0).position
	var trap: Vector3 = under.hatches.get_child(1).position
	check("the hatches lie on the ground", absf(trap.y) < 1.0 and absf(wood.y) < 1.5, [wood, trap])
	player.edge = Rect2(-1000, -1000, 2000, 2000)
	check("the hatch in the south woods can be opened", await offered("Climb down", trap + Vector3(0, 0.15, 0), trap + Vector3(-1.2, 0.1, 0)), main.use.words())
	await stand(Dunes.HOME, 0.0)
	var there := true
	for p: Vector3 in [Vector3(-46, 0, -79.5), Vector3(-55, 0, -76), wood + Vector3(-1.2, 0, 0.6)]:
		there = there and await walk_to(p)
	check("one can walk from the gap in the fence to the hatch", there, player.global_position)
	check("the hatch in the woods can be opened", await offered("Climb down", wood + Vector3(0, 0.15, 0), wood + Vector3(-1.2, 0.1, 0.4)), main.use.words())
	main.use.use()
	await ticks(120)
	check("arrives in the tunnel", Under.below(player.global_position) and player.grounded and under.map.visible and not main.look.visible, player.global_position)
	check("the place has a name", main.place_at(player.global_position) == "shaft under the west woods" and main.place_at(at + Vector3(20, 0, 11.5)) == "tunnel", main.place_at(player.global_position))
	var failed: Array = []
	for p: Vector3 in [Vector3(10, 0, 11.5), Vector3(10, 0, 5), Vector3(10, 0, 11.5), Vector3(9, 0, 11.5), Vector3(9, 0, 17), Vector3(9, 0, 11.5), Vector3(21, 0, 11.5), Vector3(21, 0, 6), Vector3(21, 0, 11.5), Vector3(22, 0, 11.5), Vector3(22, 0, 16.8), Vector3(22, 0, 11.5), Vector3(34, 0, 11.5), Vector3(34, 0, 5), Vector3(34, 0, 11.5), Vector3(44, 0, 11.5)]:
		if not await walk_to(at + p, 700):
			failed.append(p)
			await stand(at + p + Vector3(0, 0.1, 0), 0.0)
	check("all rooms can be walked through", failed.is_empty(), failed)
	check("the way up to the south woods", await offered("south woods", at + Vector3(45.8, 1.3, 11.5), at + Vector3(44.6, 0.05, 11.5)), main.use.words())
	check("a wall is closed", not await walk_to(at + Vector3(32, 0, 15), 200), player.global_position)
	check("a brick is loose", await offered("loose brick", at + Vector3(32.52, 1.23, 12.95), at + Vector3(32.3, 0.05, 11.7)), main.use.words())
	main.use.use()
	await ticks(180)
	await stand(at + Vector3(32, 0.05, 11.7), PI)
	check("behind it is a room", await walk_to(at + Vector3(32, 0, 15), 400) and await walk_to(at + Vector3(31.4, 0, 19.5), 400), player.global_position)
	check("the terminal can be used", await offered("Type", at + Vector3(31.4, 1.05, 21.2), at + Vector3(31.4, 0.05, 20.2)), main.use.words())
	for i in Under.LINES.size() - 1:
		main.use.use()
		await ticks(10)
	check("it tells its story", toys.value("root") == Under.LINES.size() - 1 and under.brown > 0.0, toys.value("root"))
	check("the cake", await offered("cake", at + Vector3(29.0, 0.95, 18.3), at + Vector3(30.0, 0.05, 18.6)), main.use.words())
	check("a rod can be taken", await offered("rod", at + Vector3(8.65, 1.22, 19.72), at + Vector3(8.65, 0.05, 18.4)), main.use.words())
	main.stones.news.clear()
	main.use.use()
	check("holds the rod", main.rods.held >= 0 and "Swing" in main.use.words() and main.stones.news.any(func(one: Dictionary) -> bool: return one.k == "rod"), main.use.words())
	var bench := at + Vector3(5.6, 1.0, 16.8)
	await look_at_spot(bench, at + Vector3(6.7, 0.05, 16.8))
	var whole := main.bottles.all.values().filter(func(one: Dictionary) -> bool: return one.state == "broken").size() as int
	main.use.click(true)
	await ticks(40)
	var after := main.bottles.all.values().filter(func(one: Dictionary) -> bool: return one.state == "broken").size() as int
	check("a swing breaks bottles", after > whole, [whole, after])
	main.use.put_or_pick()
	check("puts it away", main.rods.held == -1 and not player.body.armed, main.rods.held)
	main.crew.hear({"id": "x", "name": "Mia", "path": [[at.x + 9.0, 0.05, at.z + 16.0, 0, 0, 0]]})
	await stand(at + Vector3(9, 0.05, 17.5), 0.0)
	main.stones.hear({"k": "rod", "c": 2.0}, "x")
	check("others show their rod", main.rods.carried.size() == 1 and main.crew.people.x.body.armed, main.rods.carried.size())
	main.rods.take(0)
	main.rods.swing()
	main.crew.people.x.quiet = 0.0
	main.stones.hear({"k": "rod", "s": 1.0}, "x")
	check("two rods clash", main.rods.clashes == 1, main.rods.clashes)
	main.stones.hear({"k": "rod", "c": -1.0}, "x")
	check("others put it away", main.rods.carried.is_empty(), main.rods.carried.size())
	main.rods.drop()
	check("a furball can be stroked", await offered("Stroke", under.furs[0].global_position + Vector3(0, 0.1, 0), at + Vector3(20.9, 0.05, 6.9)), main.use.words())
	var furs := toys.value("furs")
	main.use.use()
	check("then there is one more", toys.value("furs") == furs + 1 and under.furs[furs].visible, toys.value("furs"))
	toys.hear({"id": "furs", "v": 12.0})
	check("others stroke them too", under.furs.filter(func(one: Node3D) -> bool: return one.visible).size() == 12, toys.value("furs"))
	toys.hear({"id": "furs", "v": 3.0, "old": true})
	check("old news does not undo new", toys.value("furs") == 12, toys.value("furs"))
	for bad: Variant in [{"id": "furs"}, {"id": "furs", "v": "x"}, {"id": 4, "v": 1}, {"id": "none", "v": 1}, {"id": "furs", "v": INF}]:
		toys.hear(bad)
	toys.hear({"id": "furs", "v": 9000.0})
	check("nonsense is held back", toys.value("furs") == Under.FURS, toys.value("furs"))
	check("a newcomer hears of it all", toys.history().size() == 3, toys.history())
	check("the lamps have a switch", await offered("lamps off", at + Vector3(3.4, 1.25, 12.94), at + Vector3(3.4, 0.05, 11.8)), main.use.words())
	main.use.use()
	check("it gets dark", not under.lamps[0].visible, under.lamps[0].visible)
	main.use.look()
	main.use.use()
	check("the arcade machine can be played", await offered("Pane Game", at + Vector3(6.6, 1.25, 1.65), at + Vector3(6.6, 0.05, 2.7)), main.use.words())
	main.use.use()
	var arcade: Arcade = under.arcade
	arcade.step(0.016, 0.0, true)
	for i in 60 * 60:
		if not arcade.playing:
			break
		arcade.step(1.0 / 60.0, clampf((arcade.ball.x + 6.0 * sin(i * 0.05) - arcade.paddle) / 8.0, -1, 1), true)
	check("one scores", arcade.score > 200, [arcade.score, arcade.level, arcade.lives])
	main.use.use()
	check("and leaves", not arcade.playing and player.camera.current and toys.value("best") == arcade.score, toys.value("best"))
	var sat := 0
	for seat: Dictionary in main.dunes.seats:
		if Under.below(seat.at):
			await stand(seat.at + Vector3(sin(seat.yaw), 0.05, cos(seat.yaw)) * 0.9, seat.yaw + PI)
			var free_seat: Dictionary = main.use.bench()
			if free_seat:
				player.sit(free_seat.at, free_seat.yaw)
				await ticks(5)
				sat += int(player.state == "sit")
				player.stand_up()
	check("sofa and bench are seats", sat == 4, sat)
	check("the museum gives hints", await offered("empty place", at + Vector3(33.52, 1.05, 2.24), at + Vector3(33.52, 0.05, 3.5)), main.use.words())
	player.edge = Rect2(-1000, -1000, 2000, 2000)
	await ticks(10)
	main.dunes.open()
	main.animals.lay("dunes")
	await ticks(20)
	var lost: Array = []
	for one: Dictionary in Animals.ALL:
		var node: Node3D = main.animals.nodes[one.name]
		var low := absf(node.global_position.y - one.at.y)
		var able := false
		for i in 12:
			var out := Vector3(sin(i * TAU / 12.0), 0, cos(i * TAU / 12.0))
			var from := node.global_position + out * 0.95 + Vector3(0, 0.15, 0)
			var spot: Dictionary = player.cast(from + Vector3(0, 0.6, 0), from - Vector3(0, 1.4, 0))
			if spot.is_empty():
				continue
			if await offered("glass %s" % one.name, node.global_position + Vector3(0, 0.1, 0), spot.position + Vector3(0, 0.05, 0)) and player.global_position.distance_to(node.global_position) < 2.0:
				able = true
				break
		if not able or low > 2.5:
			lost.append([one.name, node.global_position, able])
	check("every animal can be reached and taken", lost.is_empty(), lost)
	main.stones.news.clear()
	main.animals.take(0)
	check("a found animal is told", main.animals.found.size() == 1 and main.stones.news.any(func(one: Dictionary) -> bool: return one.k == "animal"), main.animals.found)
	for to in Under.TARGETS.size():
		under.arrive(Under.PAD + Vector3(0.3, 0.05, 0.2), 0.0)
		await ticks(5)
		toys.put("beam", to)
		main.use.look()
		var word: String = main.use.words()
		main.use.use()
		await ticks(60 * 3)
		var spot: Vector3 = player.global_position
		check("beams to %s" % Under.TARGETS[to][0], "Energise" in word and Vector2(spot.x - Under.TARGETS[to][1].x, spot.z - Under.TARGETS[to][1].z).length() < 3.0 and player.grounded and not under.map.visible and main.look.visible == not Dunes.over_there(spot), [word, spot])
	under.arrive(Under.PAD, 0.0)
	await ticks(5)
	main.stones.hear({"k": "beam", "to": 0.0}, "x")
	await ticks(60 * 3)
	check("a friend can beam me too", not Under.below(player.global_position), player.global_position)
	var mcp := Mcp.new(main.argument("door", "7794").to_int(), "dig")
	mcp.main = main
	main.add_child(mcp)
	mcp.enter()
	var mate: Mate = mcp.mate
	while not mate.ready_to_walk:
		await get_tree().physics_frame
	await stand(Vector3(49.0, 0.1, -30.5), 0.0)
	mate.jump(Vector3(48.0, 0.0, -30.0))
	var said: Dictionary = await mcp.run("go_to", {"target": "tunnel"})
	check("the agent finds the tunnel", Under.below(mate.global_position), said.content[0].text)
	said = await mcp.run("go_to", {"target": "%f,0,%f" % [at.x + 34.0, at.z + 5.0]})
	check("it walks to the museum", mate.global_position.distance_to(at + Vector3(34, 0, 5)) < 1.5, [mate.global_position, said.content[0].text])
	said = await mcp.run("go_to", {"target": "factory"})
	check("and climbs out", not Under.below(mate.global_position), said.content[0].text)
	mate.jump(at + Vector3(4.2, 0, 11.8))
	said = await mcp.run("use", {})
	check("the agent sees what it can use", "lamps" in said.content[0].text, said.content[0].text)
	var lit := toys.value("lamps")
	await mcp.run("use", {"what": "lamps"})
	check("and uses it", toys.value("lamps") != lit, toys.value("lamps"))
	await mcp.run("use", {"what": "lamps"})
	main.dunes.arrive(false, Vector3(6.0, 0.1, 17.0), 0.0)
	mate.jump(Vector3(7.5, 0.0, 17.0))
	main.play.at = main.play.floor_at(Vector3(8.0, 0, 17.6)) + Vector3(0, 0.16, 0)
	said = await mcp.run("use", {"what": "ball"})
	check("the agent kicks the ball", "You kick" in said.content[0].text and main.play.speed.length() > 1.0, said.content[0].text)
	main.play.home()
	var roof := Vector3.INF
	for i in 30:
		var hit: Dictionary = player.cast(Vector3(20.5, 14.0, 7.5 + i * 0.1), Vector3(20.5, 7.0, 7.5 + i * 0.1))
		if hit:
			roof = hit.position
	await stand(roof + Vector3(0, 0.05, -0.2), 0.0)
	mate.jump(roof + Vector3(2.2, 0, -1.2))
	await mcp.run("follow", {"on": true})
	await ticks(60)
	player.sit_on_brink()
	await ticks(90)
	check("the agent sits down beside the player on an edge", player.state == "sit" and mate.seated and mate.state == "sit" and mate.global_position.distance_to(player.global_position) < 0.9 and absf(mate.global_position.y - player.global_position.y) < 0.1, [roof, player.state, player.global_position, mate.global_position, mate.seated])
	player.stand_up()
	await ticks(30)
	check("and gets up again", not mate.seated and mate.global_position.y > 9.0, mate.global_position)
	await mcp.run("follow", {"on": false})
	under.arrive(at + Vector3(5.2, 0.05, 11.8), 0.0)
	mate.jump(at + Vector3(4.2, 0, 11.8))
	await mcp.run("act", {"how": "dance"})
	await ticks(10)
	check("the agent dances", mate.state == "dance", mate.state)
	await mcp.run("follow", {"on": true})
	under.arrive(under.cave.cart.global_position + Vector3(-1.2, 0.05, 0.5), 0.0)
	await ticks(60)
	under.cave.board()
	under.cave.pace = 3.0
	await ticks(60)
	check("the agent rides along", mate.riding and mate.global_position.distance_to(player.global_position) < 2.0 and mate.state == "sit", mate.global_position - at)
	under.cave.pace = 0.0
	under.cave.leave()
	await ticks(60)
	check("and gets off", not mate.riding and mate.global_position.distance_to(player.global_position) < 3.0, mate.global_position - at)
	under.arrive(Under.WEST, 0.0)
	await ticks(60)
	check("it follows into the tunnel", Under.below(mate.global_position) and mate.global_position.distance_to(player.global_position) < 4.0, mate.global_position)
	print("DIG %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)


func pictures(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	main.open_menu(false)
	var at := Under.AT
	var wanted: String = main.argument("only")
	var under: Under = main.under
	var wood: Vector3 = under.hatches.get_child(0).position
	var trap: Vector3 = under.hatches.get_child(1).position
	if not wanted or wanted == "out":
		await stand(wood + Vector3(-2.0, 0.2, 1.0), 0.0)
		await shot(folder, "hatch", wood + Vector3(-2.6, 1.7, 2.6), wood + Vector3(0.2, 0.2, 0))
		await stand(trap + Vector3(-2.0, 0.1, 1.0), 0.0)
		await shot(folder, "trap", trap + Vector3(-2.4, 1.7, 1.6), trap + Vector3(0.2, 0.2, 0))
	if wanted == "out":
		get_tree().quit()
		return
	under.arrive(Under.WEST, -PI / 2.0)
	main.toys.put("furs", 9)
	main.toys.put("wall", 1)
	await ticks(160)
	main.animals.lay("tunnel")
	for called: String in ["owl", "cat", "fox", "swan", "dragon", "whale", "mouse"]:
		main.animals.found[called] = true
	main.animals.show_shelf()
	for one: Array in [
		["corridor", Vector3(3.6, 1.7, 11.5), Vector3(20, 1.2, 11.4), Vector3(8.5, 0.05, 11.8)],
		["arcade", Vector3(12.0, 1.8, 7.6), Vector3(8.6, 1.3, 1.5), Vector3(7.0, 0.05, 2.7)],
		["machine", Vector3(6.75, 1.5, 2.6), Vector3(6.6, 1.3, 1.4), Vector3(9.5, 0.05, 5.0)],
		["workshop", Vector3(11.6, 1.8, 15.0), Vector3(8.4, 1.0, 19.8), Vector3(8.2, 0.05, 18.0)],
		["beam", Vector3(19.0, 2.0, 14.8), Vector3(23.2, 1.2, 19.8), Vector3(22.5, 0.2, 19.6)],
		["furs", Vector3(22.9, 1.7, 8.4), Vector3(19.8, 0.4, 4.4), Vector3(22.8, 0.05, 6.4)],
		["museum", Vector3(34.6, 1.7, 5.6), Vector3(33.8, 1.3, 2.2), Vector3(31.2, 0.05, 4.8)],
		["secret", Vector3(33.6, 1.75, 17.9), Vector3(30.8, 1.0, 21.3), Vector3(32.6, 0.05, 20.6)],
		["screen", Vector3(31.4, 1.2, 20.55), Vector3(31.4, 1.05, 21.3), Vector3(33.6, 0.05, 18.6)],
	]:
		if wanted and wanted != one[0]:
			continue
		await stand(at + one[3], 0.6)
		if one[0] == "workshop":
			main.rods.take(0)
		else:
			main.rods.drop()
		if one[0] == "screen":
			main.toys.put("root", 1)
			main.under.typed = 1000.0
		await ticks(20)
		await shot(folder, one[0], at + one[1], at + one[2])
	get_tree().quit()


func shot(folder: String, called: String, eye: Vector3, at: Vector3) -> void:
	var camera := Camera3D.new()
	camera.fov = 62
	camera.near = 0.08
	camera.environment = main.player.camera.environment
	main.add_child(camera)
	camera.look_at_from_position(eye, at)
	camera.make_current()
	main.look.adapt(eye, 100.0)
	for i in 8:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, called])
	print("SHOT ", called)
	main.player.camera.make_current()
	camera.queue_free()
