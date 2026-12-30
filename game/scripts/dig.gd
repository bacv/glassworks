extends "res://scripts/acts.gd"


func look_at_spot(spot: Vector3, from: Vector3) -> void:
	var way := spot - (from + Vector3(0, 1.55, 0))
	await stand(from, atan2(-way.x, -way.z), 0.0)
	var eye: Vector3 = main.player.camera.global_position
	main.player.pitch = atan2(spot.y - eye.y, Vector2(spot.x - eye.x, spot.z - eye.z).length())
	for i in 14:
		main.player.face(spot)
		await get_tree().physics_frame
	main.player.look_for_items()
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


const OLD := {"west": Rect2(0, 10, 3, 3), "south": Rect2(43, 10, 3, 3), "arcade": Rect2(5, 1, 9, 8), "shop": Rect2(5, 14, 8, 6), "beam": Rect2(18, 14, 9, 9), "store": Rect2(18, 3, 6, 6), "museum": Rect2(30, 2, 8, 7), "secret": Rect2(28, 10, 7, 12)}


func moved(p: Vector3) -> Vector3:
	for called: String in OLD:
		if OLD[called].has_point(Vector2(p.x, p.z)):
			return main.under.rooms[called].to_global(p)
	push_error("no room for %s" % p)
	return p


func path_to(goal: Vector3) -> PackedVector3Array:
	var map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map, 0.15)
	NavigationServer3D.map_set_cell_height(map, 0.05)
	NavigationServer3D.map_set_active(map, true)
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(region, map)
	NavigationServer3D.region_set_transform(region, Transform3D(Basis(), Under.AT))
	NavigationServer3D.region_set_navigation_mesh(region, main.under.paths())
	while NavigationServer3D.map_get_iteration_id(map) == 0:
		await get_tree().physics_frame
	for i in 3:
		await get_tree().physics_frame
	var out := NavigationServer3D.map_get_path(map, main.player.global_position, goal, true)
	NavigationServer3D.free_rid(region)
	NavigationServer3D.free_rid(map)
	return out


func roam(goals: Dictionary) -> Array:
	var failed: Array = []
	for called: String in goals:
		var goal: Vector3 = goals[called]
		var way := await path_to(goal)
		var there := not way.is_empty() and Vector2(way[-1].x - goal.x, way[-1].z - goal.z).length() < 0.8
		for p in way:
			there = there and await walk_to(p, 500)
		if not there:
			failed.append([called, main.player.global_position - Under.AT, way[-1] - Under.AT if way else Vector3.INF])
			await stand(goal + Vector3(0, 0.2, 0), 0.0)
	return failed


func run() -> void:
	await ticks(30)
	if main.argument("pics"):
		await pictures(main.argument("pics"))
		return
	var under: Under = main.under
	var toys: Toys = main.toys
	var player: Player = main.player
	var at := Under.AT
	var wood: Vector3 = under.lids[0]
	var trap: Vector3 = under.lids[1]
	check("the hatches lie on the ground", absf(trap.y) < 1.0 and absf(wood.y) < 1.5, [wood, trap])
	player.edge = Rect2(-1000, -1000, 2000, 2000)
	check("a buried hatch says nothing from two metres", not await offered("leaves", trap + Vector3(0, 0.15, 0), trap + Vector3(-1.9, 0.1, 0)), main.use.words())
	check("steps on it sound like metal", main.ears.surface(trap + Vector3(0.1, 0.05, 0)) == "metal", "")
	check("the leaves can be pushed aside", await offered("Push the leaves", trap + Vector3(0, 0.15, 0), trap + Vector3(-0.6, 0.1, 0)), main.use.words())
	main.use.use()
	await ticks(4)
	check("the hatch in the south woods can be opened", await offered("Climb down", trap + Vector3(0, 0.15, 0), trap + Vector3(-1.2, 0.1, 0)), main.use.words())
	await stand(Vector3(-38.6, 0.0, -80.0), 0.0)
	var there := true
	for p: Vector3 in [Vector3(-46, 0, -79.5), Vector3(-55, 0, -76), wood + Vector3(-1.2, 0, 0.6)]:
		there = there and await walk_to(p)
	check("one can walk from the gap in the fence to the hatch", there, player.global_position)
	await offered("Push the leaves", wood + Vector3(0, 0.15, 0), wood + Vector3(-0.6, 0.1, 0.2))
	main.use.use()
	await ticks(4)
	check("the hatch in the woods can be opened", await offered("Climb down", wood + Vector3(0, 0.15, 0), wood + Vector3(-1.2, 0.1, 0.4)), main.use.words())
	main.use.use()
	await ticks(120)
	check("arrives in the tunnel", Under.below(player.global_position) and player.grounded and under.map.visible and not main.look.visible, player.global_position)
	check("the place has a name", main.place_at(player.global_position) == "shaft under the west woods" and main.place_at(at + under.burrow.on_floor(0, 9.0)) == "tunnel", main.place_at(player.global_position))
	var b: Burrow = under.burrow
	var failed := await roam({"arcade": moved(Vector3(10, 0, 5)), "store": moved(Vector3(21, 0, 6.4)), "museum": moved(Vector3(33, 0, 4.4)), "beam": moved(Vector3(22, 0, 16.8)), "fire": at + b.on_floor(1, 6.2), "shop": moved(Vector3(9, 0, 17)), "south": moved(Vector3(44.4, 0, 11.5))})
	check("all rooms can be walked through", failed.is_empty(), failed)
	check("the way up to the south woods", await offered("south woods", moved(Vector3(45.8, 1.3, 11.5)), moved(Vector3(44.6, 0.05, 11.5))), main.use.words())
	check("a wall is closed", not await walk_to(moved(Vector3(32, 0, 15)), 200), player.global_position)
	check("a brick is loose", await offered("loose brick", moved(Vector3(32.52, 1.23, 12.95)), moved(Vector3(32.3, 0.05, 11.7))), main.use.words())
	main.use.use()
	await ticks(180)
	await stand(moved(Vector3(32, 0.05, 11.7)), PI)
	check("behind it is a room", await walk_to(moved(Vector3(32, 0, 15)), 400) and await walk_to(moved(Vector3(31.4, 0, 19.5)), 400), player.global_position)
	check("the terminal can be used", await offered("Type", moved(Vector3(31.4, 1.05, 21.2)), moved(Vector3(31.4, 0.05, 20.2))), main.use.words())
	for i in Under.LINES.size() - 1:
		main.use.use()
		await ticks(10)
	check("it tells its story", toys.value("root") == Under.LINES.size() - 1 and under.brown > 0.0, toys.value("root"))
	check("the cake", await offered("cake", moved(Vector3(29.0, 0.95, 18.3)), moved(Vector3(30.0, 0.05, 18.6))), main.use.words())
	check("a rod can be taken", await offered("rod", moved(Vector3(8.65, 1.22, 19.72)), moved(Vector3(8.65, 0.05, 18.4))), main.use.words())
	main.stones.news.clear()
	main.use.use()
	check("holds the rod", main.rods.held >= 0 and "Swing" in main.use.words() and main.stones.news.any(func(one: Dictionary) -> bool: return one.k == "rod"), main.use.words())
	var bench := moved(Vector3(5.6, 1.0, 16.8))
	await look_at_spot(bench, moved(Vector3(6.7, 0.05, 16.8)))
	var whole := main.bottles.all.values().filter(func(one: Dictionary) -> bool: return one.state == "broken").size() as int
	main.use.click(true)
	await ticks(40)
	var after := main.bottles.all.values().filter(func(one: Dictionary) -> bool: return one.state == "broken").size() as int
	check("a swing breaks bottles", after > whole, [whole, after])
	main.use.put_or_pick()
	check("puts it away", main.rods.held == -1 and not player.body.armed, main.rods.held)
	main.crew.hear({"id": "x", "name": "Mia", "path": [[moved(Vector3(9, 0, 16)).x, 0.05, moved(Vector3(9, 0, 16)).z, 0, 0, 0]]})
	await stand(moved(Vector3(9, 0.05, 17.5)), 0.0)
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
	check("a furball can be stroked", await offered("Stroke", under.furs[0].global_position + Vector3(0, 0.1, 0), moved(Vector3(20.9, 0.05, 6.9))), main.use.words())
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
	check("the lamps have a switch", await offered("lamps off", under.switch_at, at + b.on_floor(0, 4.6)), main.use.words())
	main.use.use()
	check("it gets dark", under.power == 0.0 and not under.works.glowing[0].visible, under.power)
	main.use.look()
	main.use.use()
	check("the arcade machine can be played", await offered("Pane Game", moved(Vector3(6.6, 1.25, 1.65)), moved(Vector3(6.6, 0.05, 2.7))), main.use.words())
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
	check("the museum gives hints", await offered("empty place", moved(Vector3(33.52, 1.05, 2.24)), moved(Vector3(33.52, 0.05, 3.5))), main.use.words())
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
	said = await mcp.run("go_to", {"target": "%f,0,%f" % [moved(Vector3(34, 0, 5)).x, moved(Vector3(34, 0, 5)).z]})
	check("it walks to the museum", mate.global_position.distance_to(moved(Vector3(34, 0, 5))) < 1.5, [mate.global_position, said.content[0].text])
	said = await mcp.run("go_to", {"target": "factory"})
	check("and climbs out", not Under.below(mate.global_position), said.content[0].text)
	mate.jump(at + b.on_floor(0, 4.2))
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
	under.arrive(at + b.on_floor(0, 5.2) + Vector3(0, 0.05, 0), 0.0)
	mate.jump(at + b.on_floor(0, 4.2))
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
	await hidden_button()
	print("DIG %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)


func pictures(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	main.open_menu(false)
	var at := Under.AT
	var wanted: String = main.argument("only")
	var under: Under = main.under
	var wood: Vector3 = under.lids[0]
	var trap: Vector3 = under.lids[1]
	if wanted == "out":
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
	var b: Burrow = under.burrow
	var arcade: Node3D = under.rooms.arcade
	var shop: Node3D = under.rooms.shop
	var beam: Node3D = under.rooms.beam
	var store: Node3D = under.rooms.store
	var museum: Node3D = under.rooms.museum
	var secret: Node3D = under.rooms.secret
	var up := Vector3(0, 1.6, 0)
	for one: Array in [
		["shaft", Vector3(5.9, 1.7, 21.3), Vector3(4.2, 2.2, 19.2), Vector3(5.2, 0.05, 19.8)],
		["corridor", b.on_floor(0, 3.6) + up, b.on_floor(0, 9.0) + Vector3(0, 1.1, 0), b.on_floor(0, 10.6, 0.4)],
		["bend", b.on_floor(0, 11.4) + up, b.on_floor(0, 17.0) + Vector3(0, 1.0, 0), b.on_floor(0, 15.0, 0.3)],
		["cellar", Vector3(21.6, 1.6, 22.2), Vector3(29.5, 0.9, 25.6), Vector3(26.2, 0.0, 22.6)],
		["cellar2", Vector3(33.0, 1.6, 25.8), Vector3(25.0, 0.8, 22.4), Vector3(28.6, 0.0, 25.6)],
		["fire", b.on_floor(1, 1.6) + up, b.on_floor(1, 7.0) + Vector3(0, 0.7, 0), Vector3(20, 0.1, 22)],
		["toarcade", b.on_floor(2, 3.0) + up, b.on_floor(2, 9.0) + Vector3(0, 1.0, 0), b.on_floor(2, 7.2, 0.3)],
		["east", b.on_floor(5, 9.4) + up, b.on_floor(5, 15.0) + Vector3(0, 1.0, 0), b.on_floor(5, 13.0, 0.3)],
		["south", b.on_floor(7, 3.0) + up, b.on_floor(7, 9.0) + Vector3(0, 1.0, 0), b.on_floor(7, 7.6, 0.3)],
		["mine", b.on_floor(9, 2.0) + up, b.on_floor(9, 9.0) + Vector3(0, 1.0, 0), b.on_floor(9, 7.0, 0.6)],
		["cave", Vector3(20.6, 0.3, 43.0), Vector3(31.0, -1.3, 46.8), Vector3(26.0, -1.5, 43.0)],
		["cave2", Vector3(38.6, 0.2, 45.0), Vector3(25.0, -1.2, 45.8), Vector3(33.6, -1.5, 44.3)],
		["arcade", arcade.transform * Vector3(12.0, 1.8, 7.6), arcade.transform * Vector3(8.6, 1.3, 1.5), arcade.transform * Vector3(7.0, 0.05, 2.7)],
		["workshop", shop.transform * Vector3(11.6, 1.8, 15.0), shop.transform * Vector3(8.4, 1.0, 19.8), shop.transform * Vector3(8.2, 0.05, 18.0)],
		["beam", beam.transform * Vector3(19.0, 2.0, 14.8), beam.transform * Vector3(23.2, 1.2, 19.8), beam.transform * Vector3(22.5, 0.2, 19.6)],
		["furs", store.transform * Vector3(22.9, 1.7, 8.4), store.transform * Vector3(19.8, 0.4, 4.4), store.transform * Vector3(22.8, 0.05, 6.4)],
		["museum", museum.transform * Vector3(34.6, 1.7, 5.6), museum.transform * Vector3(33.8, 1.3, 2.2), museum.transform * Vector3(31.2, 0.05, 4.8)],
		["button", secret.transform * Vector3(29.1, 1.35, 21.8), secret.transform * Vector3(28.38, 0.98, 21.0), secret.transform * Vector3(32.6, 0.05, 20.6)],
		["secret", secret.transform * Vector3(33.6, 1.75, 17.9), secret.transform * Vector3(30.8, 1.0, 21.3), secret.transform * Vector3(32.6, 0.05, 20.6)],
	]:
		if wanted and not one[0] in wanted.split(","):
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


func hidden_button() -> void:
	var room: Node3D = main.under.rooms.secret
	var button := room.to_global(Vector3(28.38, 0.98, 21.0))
	var was: bool = main.settings.values.woman
	main.toys.put("wall", 1)
	check("the menu does not offer another body", not main.hud.menu.find_children("*", "Label", true, false).any(func(one: Label) -> bool: return "woman" in one.text or "Jiggle" in one.text), "")
	check("the button is not offered from the front", not await offered("hidden button", button, room.to_global(Vector3(29.6, 0.1, 19.9))), main.use.words())
	check("the button behind the machine is found", await offered("hidden button", button, room.to_global(Vector3(28.7, 0.1, 21.55))), main.use.words())
	main.use.use()
	await ticks(3)
	check("it changes the body", main.settings.values.woman != was and (main.player.body.jiggle != null) != was, main.settings.values.woman)
	main.use.look()
	main.use.use()
	await ticks(3)
	check("and back", main.settings.values.woman == was and (main.player.body.jiggle != null) == was, main.settings.values.woman)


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
