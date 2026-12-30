extends "res://scripts/acts.gd"

const AT := Vector3(700, 0, 0)


func arrive(there: bool) -> void:
	for i in 600:
		await get_tree().physics_frame
		if not main.dunes.moving and Dunes.over_there(main.player.global_position) == there:
			break
	await ticks(30)


var seats: Array:
	get: return main.dunes.seats.filter(func(one: Dictionary) -> bool: return Dunes.over_there(one.at))


func run() -> void:
	var player: Player = main.player
	var dunes: Dunes = main.dunes
	await ticks(10)
	if main.argument("pics"):
		await pictures(main.argument("pics"))
		return
	var mcp := Mcp.new(main.argument("door", "7793").to_int(), "voyage")
	mcp.main = main
	main.add_child(mcp)
	mcp.enter()
	var mate: Mate = mcp.mate
	while not mate.ready_to_walk:
		await get_tree().physics_frame
	player.driven = true
	await stand(Vector3(-37.4, 0.6, -80.4), PI / 2.0)
	check("stands in the gap of the fence", player.grounded, player.global_position)
	main.use.look()
	check("the fence itself no longer leads there", main.use.now.get("text", "") != "Walk to the dunes", main.use.words())
	var lost: Array = []
	for p in Trail.points():
		if not await walk_to(Vector3(p.x, 0, p.y)):
			lost.append(p)
	check("the trail can be walked to its end", lost.is_empty(), lost)
	main.use.look()
	check("the path offers the dunes", main.use.now.get("text", "") == "Walk to the dunes", [player.global_position, main.use.words()])
	await mcp.run("follow", {"on": true})
	main.use.use()
	await arrive(true)
	check("comes out in the dunes on firm sand", player.grounded and Dunes.over_there(player.global_position) and absf(player.global_position.y - 2.7) < 0.6, player.global_position)
	check("the factory is put away", not main.look.visible and dunes.map.visible and player.camera.environment == dunes.air, main.look.visible)
	check("the companion comes along", Dunes.over_there(mate.global_position) and mate.global_position.distance_to(player.global_position) < 4.0, mate.global_position)
	check("the place has a name", main.place_at(player.global_position) == "pine wood", main.place_at(player.global_position))
	check("sand underfoot", main.ears.surface(player.global_position) == "sand", main.ears.surface(player.global_position))
	var from := player.global_position
	player.yaw = 0.05
	player.wish = Vector2(0, -1)
	player.want_run = true
	await ticks(60 * 12)
	player.wish = Vector2.ZERO
	player.want_run = false
	check("walks over the dunes", from.distance_to(player.global_position) > 30.0 and player.global_position.y > 0.0, player.global_position)
	await ticks(60 * 6)
	check("the companion keeps up", mate.global_position.distance_to(player.global_position) < 6.0, mate.global_position.distance_to(player.global_position))
	var sat := 0
	print("seats ", seats.map(func(seat: Dictionary) -> float: return snappedf(seat.at.y, 0.01)))
	for seat: Dictionary in seats:
		await stand(seat.at + Vector3(sin(seat.yaw), 0.1, cos(seat.yaw)) * 0.75, seat.yaw + PI, -0.5)
		player.stood = Vector3.ZERO
		if player.grounded and main.use.bench():
			player.sit(main.use.bench().at, main.use.bench().yaw)
			sat += 1 if player.state == "sit" else 0
			player.stand_up()
	check("the seats can be used", sat >= seats.size() - 3, "%d of %d" % [sat, seats.size()])
	var high: Dictionary = Mate.Ladders.all().filter(func(one: Dictionary) -> bool: return one.x > 400.0)[0]
	await stand(Vector3(high.x + high.nx * 0.9, high.base + 0.1, high.z + high.nz * 0.9), atan2(high.nx, high.nz))
	player.wish = Vector2(0, -1)
	player.want_climb = true
	for i in 60 * 8:
		await get_tree().physics_frame
		if player.state == "ground" and player.global_position.y > high.top - 0.3:
			break
	player.wish = Vector2.ZERO
	player.want_climb = false
	await ticks(20)
	check("climbs the beacon", player.global_position.y > high.top - 0.3 and player.grounded, player.global_position)
	var reached := 0
	for called: String in Dunes.PLACES:
		var goal: Vector3 = AT + Dunes.PLACES[called]
		var said: Dictionary = await mcp.run("go_to", {"target": "%f,%f,%f" % [goal.x, goal.y, goal.z]})
		if not said.isError:
			reached += 1
		else:
			print("no way to ", called, " ", goal)
	check("the agent finds its way in the dunes", reached >= Dunes.PLACES.size() - 1, "%d of %d" % [reached, Dunes.PLACES.size()])
	var sefa: Vector3 = main.folk.cast["sefa"].form.global_position
	await mcp.run("go_to", {"target": "%f,%f,%f" % [sefa.x, sefa.y, sefa.z]})
	var around: Dictionary = await mcp.run("look", {})
	check("the agent notices Sefa", "Sefa lives here" in around.content[0].text, around.content[0].text.left(300))
	var mg: Dictionary = main.folk.cast["mg"]
	var spot: Vector3 = mg.form.global_position
	var sand: Dictionary = player.cast(spot + Vector3(0, 2, 0), spot - Vector3(0, 2, 0))
	check("MG sits on the sand", absf(sand.position.y - spot.y) < 0.05 and spot.y > 0.0, spot)
	await stand(spot + Vector3(0.9, 0.1, 0.5), 0.0)
	player.camera.look_at(main.folk.head("mg"))
	check("one can talk to MG", main.folk.offer(Sight.of(player)).get("text", "") == "Talk to MG", main.folk.offer(Sight.of(player)))
	var told := ""
	for i in mg.about.lines.size():
		told += main.folk.line("mg", i)
	check("he tells about the swimmers and the game", "probability guy" in told and "crazy Korean" in told and "UNO" in told, told.left(80))
	check("he does not say his name", not "MG" in told and not mg.about.after.any(func(text: String) -> bool: return "MG" in text), "")
	main.folk.talk("mg")
	check("he speaks", mg.told == 1, mg.told)
	check("two people swim far out, where nobody can follow", main.beach.swimmers.size() == 2 and main.beach.swimmers.all(func(one: Dictionary) -> bool: return one.body.global_position.z < player.edge.position.y - 8.0 and absf(one.body.global_position.y) < 0.6), main.beach.swimmers.map(func(one: Dictionary) -> Vector3: return one.body.global_position))
	var picture: Dictionary = await mcp.run("see", {})
	check("without a screen the agent is told so", picture.isError, picture.content[0])
	var back: Dictionary = await mcp.run("go_to", {"target": "factory"})
	check("the agent walks back to the factory", not back.isError and not Dunes.over_there(mate.global_position), back.content[0].text)
	check("cans stand in the boathouse", main.paint.cans.size() == 20, main.paint.cans.size())
	await stand(Dunes.BACK + Vector3(0, 0.3, 0), 0.0)
	main.use.look()
	check("the way back is offered", main.use.now.get("text", "") == "Walk back to the factory", main.use.words())
	main.use.use()
	await arrive(false)
	check("is back at the end of the trail", player.grounded and player.global_position.distance_to(Dunes.HOME) < 1.5, player.global_position)
	check("the factory is there again", main.look.visible and main.look.sun.visible and not dunes.map.visible and player.camera.environment == null and player.camera.far == Quality.FAR[main.quality.now.far], main.look.visible)
	main.crew.hear({"id": "far", "name": "Mia", "path": [[AT.x + 6.0, 0.6, -60.0, 0.0, 0, 0.0]], "times": [200]})
	await ticks(5)
	var follow: Dictionary = await mcp.run("follow", {"on": true, "who": "Mia"})
	for i in 600:
		await get_tree().physics_frame
		if i % 12 == 0:
			main.crew.hear({"id": "far", "name": "Mia", "path": [[AT.x + 6.0, 0.6, -60.0, 0.0, 0, 0.0]], "times": [400 + i * 17]})
	check("the agent follows a player into the dunes", not follow.isError and Dunes.over_there(mate.global_position), mate.global_position)
	print("VOYAGE %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)



func walk_to(goal: Vector3) -> bool:
	var player: Player = main.player
	for i in 400:
		var way := goal - player.global_position
		way.y = 0
		if way.length() < 0.5:
			player.wish = Vector2.ZERO
			return true
		player.yaw = atan2(-way.x, -way.z)
		player.wish = Vector2(0, -1)
		await get_tree().physics_frame
	player.wish = Vector2.ZERO
	return false


func pictures(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	main.open_menu(false)
	await stand(Vector3(-84.6, 0.6, -128.0), 0.6)
	if main.argument("only") == "path":
		await shot(folder, "path1", Vector3(-36.0, 1.7, -79.8), Vector3(-46.0, 0.0, -85.4))
		await shot(folder, "path2", Vector3(-48.6, 1.7, -90.5), Vector3(-54.0, 0.0, -100.6))
		await shot(folder, "path3", Vector3(-62.0, 1.6, -106.4), Vector3(-72.0, 0.0, -116.6))
		await shot(folder, "path4", Vector3(-81.6, 1.7, -122.6), Vector3(-86.6, 0.7, -127.2))
		get_tree().quit()
		return
	main.dunes.travel(true)
	await arrive(true)
	if main.argument("only") == "mg":
		var mg: Vector3 = main.folk.cast["mg"].form.global_position
		await stand(mg + Vector3(2.2, 0.1, 1.4), 0.0)
		main.folk.talk("mg")
		await ticks(60)
		await shot(folder, "mg", mg + Vector3(1.5, 1.1, -1.7), mg + Vector3(0, 0.45, 0))
		await ticks(60 * 9)
		await shot(folder, "mgback", mg + Vector3(-1.6, 1.5, 2.2), mg + Vector3(0.6, 0.55, -3.0))
		var out: Vector3 = main.beach.swimmers[0].body.global_position
		await shot(folder, "swim", out + Vector3(5.0, 1.8, 3.0), out + Vector3(1.5, 0, -1.0))
		await shot(folder, "shorefar", mg + Vector3(0.6, 1.6, -1.0), mg + Vector3(5.0, 0.2, -70.0))
		await shot(folder, "mgface", mg + Vector3(0.5, 0.9, -1.2), mg + Vector3(0, 0.75, 0))
		get_tree().quit()
		return
	for i in 6:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder + "/landing.png")
	for one: Array in [["dune", Vector3(9.6, 3.0, 44.5), 0.12], ["shore", Vector3(3.0, 0.7, -57.0), 0.6], ["house", Vector3(-20.0, 1.9, -46.5), 1.0]]:
		await stand(AT + one[1] + Vector3(0, 0.6, 0), one[2], -0.1)
		await ticks(40)
		for i in 6:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, one[0]])
		print("SHOT ", one[0], " ", main.player.global_position)
	get_tree().quit()
