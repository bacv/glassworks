extends "res://scripts/dig.gd"


func run() -> void:
	await ticks(40)
	if main.argument("pics"):
		await pictures(main.argument("pics"))
		return
	var play: Play = main.play
	var player: Player = main.player
	var toys: Toys = main.toys
	check("the ball lies in the yard", play.sat and absf(play.at.y - 0.16) < 0.3, play.at)
	await stand(play.at + Vector3(2.4, 0.0, 0.0), PI / 2.0)
	player.wish = Vector2(0, -1)
	player.want_run = true
	var far := 0.0
	var start := play.at
	main.stones.news.clear()
	for i in 200:
		await get_tree().physics_frame
		far = maxf(far, play.at.distance_to(start))
	player.wish = Vector2.ZERO
	player.want_run = false
	check("running into it kicks it", far > 3.0 and main.stones.news.any(func(one: Dictionary) -> bool: return one.k == "ball"), [far, play.at])
	await ticks(60 * 8)
	check("it comes to rest", play.sat and play.at.y > -0.5 and play.at.y < 1.0, play.at)
	var shot_from := Play.START + Vector3(-7.0, 0.1, 0.4)
	await stand(Play.START + Vector3(0, 0.1, 3.0), 0.0)
	play.at = play.floor_at(shot_from) + Vector3(0, 0.2, 0)
	var scored := play.points(0)
	play.kick(Vector3(-8.0, 1.2, 0.0))
	await ticks(120)
	check("a goal counts", play.points(0) == scored + 1 and str(scored + 1) in play.board.text, [play.points(0), play.at, play.board.text])
	await ticks(200)
	check("the ball comes back to the middle", play.at.distance_to(Play.START) < 1.0, play.at)
	play.at = Play.START + Vector3(8.0, 0.2, 3.6)
	play.kick(Vector3(9.0, 1.0, 0.0))
	await ticks(150)
	check("beside the goal is no goal", play.points(1) == 0, [play.points(1), play.at])
	toys.put("goals1", 4)
	play.home()
	play.at = Play.START + Vector3(8.0, 0.2, 0.5)
	play.kick(Vector3(9.0, 1.0, 0.0))
	await ticks(200)
	check("five goals win the match", play.points(1) == 5 and "wins" in main.hud.toast.text, [play.points(1), main.hud.toast.text])
	play.at = Play.START + Vector3(8.0, 0.2, 0.5)
	play.kick(Vector3(9.0, 1.0, 0.0))
	await ticks(200)
	check("then a new match begins", play.points(1) == 1 and play.points(0) == 0, [play.points(0), play.points(1)])
	main.stones.hear({"k": "ball", "at": [3.0, 0.3, 16.0], "speed": [2.0, 1.0, 0.0]}, "x")
	check("a friend's kick moves it", play.at.distance_to(Vector3(3, 0.3, 16)) < 0.1 and not play.sat, play.at)
	await ticks(60 * 5)
	for bad: Variant in [{"k": "ball"}, {"k": "ball", "at": [0, 0, 0]}, {"k": "ball", "at": [9999, 0, 0], "speed": [0, 0, 0]}, {"k": "ball", "at": ["a", 0, 0], "speed": [0, 0, 0]}]:
		main.stones.hear(bad, "x")
	check("nonsense does not move it", play.at.distance_to(Vector3(3, 0.3, 16)) < 8.0, play.at)
	play.at = play.floor_at(Vector3(60, 0, 38)) + Vector3(0, 0.16, 0)
	play.sat = true
	play.lost = Play.LOST - 0.5
	await ticks(10)
	check("a lost ball waits a while", play.at.distance_to(Play.START) > 20.0, play.at)
	await ticks(60)
	check("then it comes back to the pitch", play.at.distance_to(Play.START) < 1.0, play.at)
	play.home()
	await birds_and_explorer()
	var box: Vector3 = play.radio.position
	var able := false
	for i in 12:
		var out := Vector3(sin(i * TAU / 12.0), 0, cos(i * TAU / 12.0))
		if await offered("on the radio", box, box * Vector3(1, 0, 1) + out * 1.2 + Vector3(0, 0.1, 0)):
			able = true
			break
	check("the radio can be switched on", able, main.use.words())
	if able:
		main.use.use()
	check("it plays", toys.value("radio") == 1 and play.music_near(player.global_position), toys.value("radio"))
	play.dance()
	await ticks(20)
	check("the player dances", player.shown == "dance" and Crew.STATES.find(player.shown) == 7, player.shown)
	player.wish = Vector2(0, -1)
	await ticks(5)
	player.wish = Vector2.ZERO
	check("walking ends the dance", player.shown == "ground" and not player.dancing, player.shown)
	able = false
	for i in 12:
		var out := Vector3(sin(i * TAU / 12.0), 0, cos(i * TAU / 12.0))
		if await offered("whistle", Play.WHISTLE, Play.WHISTLE * Vector3(1, 0, 1) + out * 1.0 + Vector3(0, 0.1, 0)):
			able = true
			break
	check("the whistle can be reached", able, main.use.words())
	var before := toys.value("whistle")
	main.use.use()
	check("it blows", toys.value("whistle") != before, toys.value("whistle"))
	var slab: Vector3 = play.slab_hum.position
	player.edge = Rect2(-1000, -1000, 2000, 2000)
	check("the slab can be touched", await offered("slab", slab - Vector3(0, 0.2, 0), play.floor_at(slab + Vector3(0.2, 0, 1.3)) + Vector3(0, 0.05, 0)), main.use.words())
	var frame: Node3D = play.seat.get_parent()
	check("the swing has a free seat", await offered("swing", frame.to_global(Vector3(0, 0.6, 0)), play.floor_at(frame.to_global(Vector3(0, 0, 1.2))) + Vector3(0, 0.05, 0)), main.use.words())
	main.use.use()
	var high := 0.0
	for i in 60 * 12:
		await get_tree().physics_frame
		high = maxf(high, absf(play.seat.rotation.x))
	check("it swings", player.state == "sit" and high > 0.45 and player.global_position.distance_to(frame.global_position) < 2.5, [high, player.global_position])
	player.stand_up()
	await ticks(5)
	check("one can get off", not play.swinging and player.state == "ground", player.global_position)
	main.crew.hear({"id": "y", "name": "Mia", "path": [[frame.global_position.x, frame.global_position.y, frame.global_position.z, 0, 4, 0]]})
	await ticks(10)
	check("a taken swing is not offered", play.rider() != null, play.rider())
	play.clock_shift = 0.0
	var here := play.booth_now
	play.clock_shift = Play.STAY
	await stand(play.floor_at(Play.BOOTHS[here]) + Vector3(2.0, 0.1, 0), 0.0)
	await ticks(60 * 11)
	check("the box moves on", play.booth_now != here and play.booth.visible and not play.leaving, [here, play.booth_now])
	for i in Play.BOOTHS.size():
		play.booth.position = play.floor_at(Play.BOOTHS[i])
		await ticks(3)
		var spot := play.booth.position
		var opened := false
		for k in 8:
			var out := Vector3(sin(k * TAU / 8.0), 0, cos(k * TAU / 8.0))
			if await offered("Open the box", spot + Vector3(0, 0.8, 0), play.floor_at(spot + out * 1.5) + Vector3(0, 0.05, 0)):
				opened = true
				break
		check("the box can be opened at %s" % Play.BOOTHS[i], opened, main.use.words())
	main.use.use()
	await ticks(100)
	check("it is bigger on the inside", main.place_at(player.global_position) == "beam room" and player.grounded, player.global_position)
	main.dunes.arrive(false, Vector3(76.0, 0.1, -36.2), 0.0)
	play.ring_in = 0.5
	await ticks(60)
	check("the phone rings", play.ringing > 0.0, play.ringing)
	able = false
	for i in 12:
		var out := Vector3(sin(i * TAU / 12.0), 0, cos(i * TAU / 12.0))
		if await offered("phone", play.ring.position, play.floor_at(play.ring.position + out * 1.1, 0.2) + Vector3(0, 0.05, 0)):
			able = true
			break
	check("one can answer", able and "Answer" in main.use.words(), main.use.words())
	main.use.use()
	check("somebody speaks", play.ringing == 0.0, main.hud.toast.text)
	play.at = play.floor_at(Play.START + Vector3(4, 0, 0)) + Vector3(0, 0.16, 0)
	check("a newcomer learns about ball and radio", play.history().size() == 1 and toys.history().size() >= 2, [play.history(), toys.history()])
	print("GAMES %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)


func birds_and_explorer() -> void:
	var player: Player = main.player
	var loft: Loft = main.loft
	var foot := loft.foot
	check("the pigeon loft stands on the roof", absf(foot.y - 21.3) < 0.4, foot)
	check("one can feed them", await offered("Feed the pigeons", foot + Vector3(0.95, 0.75, 0.95), foot + Vector3(2.0, 0.1, 1.6)), main.use.words())
	main.use.use()
	await ticks(60 * 9)
	var fed: Array = main.birds.all.filter(func(one: Dictionary) -> bool: return one.state == "ground" and one.fed > 0.0 and one.node.position.distance_to(foot + Loft.GRAIN) < 2.2)
	check("they come and eat beside the player", fed.size() >= 10, fed.size())
	await ticks(60 * 50)
	check("and go home again", main.birds.all.all(func(one: Dictionary) -> bool: return one.home == one.real and one.fed <= 0.0), fed.size())
	var explorer: Explorer = main.explorer
	var long := explorer.line.get_baked_length()
	check("the river lies on her way", explorer.wet_to - explorer.wet_from > 5.0, [explorer.wet_from, explorer.wet_to, long])
	player.edge = Rect2(-1000, -1000, 2000, 2000)
	var blocked: Array = []
	for i in int(long * 2.0) - 2:
		var a := explorer.line.sample_baked(i * 0.5)
		var b := explorer.line.sample_baked(i * 0.5 + 0.5)
		var y: float = main.play.floor_at(Vector3(a.x, 0, a.y), 1.8).y
		if player.cast(Vector3(a.x, y + 0.9, a.y), Vector3(b.x, y + 0.9, b.y)):
			blocked.append(a)
	check("no tree stands in her way", blocked.is_empty(), blocked)
	var near: Array = Play.BOOTHS.filter(func(spot: Vector3) -> bool: return explorer.line.get_closest_point(Vector2(spot.x, spot.z)).distance_to(Vector2(spot.x, spot.z)) < 2.0)
	check("the blue box never lands on her way", near.is_empty(), near)
	await stand(main.play.floor_at(Vector3(60, 0, 38.5)) + Vector3(0, 0.05, 0), PI)
	explorer.forced = 150.0
	var state := {}
	var close := INF
	for i in 60 * 22:
		await get_tree().physics_frame
		if explorer.form:
			close = minf(close, explorer.form.position.distance_to(player.global_position))
	check("she runs past and calls something", explorer.said and close < 5.0, [close, explorer.along])
	explorer.forced = long + 1.0
	await ticks(3)
	check("she is gone in the forest", explorer.form == null, explorer.along)
	explorer.forced = -1.0
	var owl := explorer.idol.global_position
	check("the golden owl can be taken", await offered("golden owl", owl + Vector3(0, 0.1, 0), main.play.floor_at(owl + Vector3(1.3, 0, 0.4)) + Vector3(0, 0.05, 0)), main.use.words())
	main.use.use()
	check("it is gone", not explorer.idol.visible and main.toys.value("idol") == 1, explorer.idol.visible)
	explorer.back_in = 0.1
	await ticks(20)
	check("it comes back", explorer.idol.visible, explorer.idol.visible)
	player.global_position = Dunes.HOME


func pictures(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	main.open_menu(false)
	var play: Play = main.play
	var player: Player = main.player
	var wanted: String = main.argument("only")
	var frame: Node3D = play.seat.get_parent()
	play.clock_shift = 0.0
	var box: Vector3 = play.booth.position
	var radio: Vector3 = play.radio.position
	var slab: Vector3 = play.slab_hum.position
	for one: Array in [
		["ball", play.at + Vector3(2.6, 1.3, 1.6), play.at + Vector3(-3.5, 0.5, -0.4), play.at + Vector3(0.9, 0, 0.2)],
		["pitch", play.at + Vector3(3.0, 5.5, 12.5), play.at + Vector3(-3.0, 0.0, -2.0), play.at + Vector3(0.9, 0, 0.2)],
		["goal", play.at + Vector3(-5.2, 1.6, 3.2), play.at + Vector3(-11.6, 0.9, 0.0), play.at + Vector3(-7.4, 0, 0.6)],
		["loft", main.loft.foot + Vector3(2.9, 1.7, 4.6), main.loft.foot + Vector3(-0.2, 0.8, 0.8), main.loft.foot + Vector3(1.9, 0, 2.2)],
		["explorer", Vector3(57.4, 1.4, 34.6), Vector3(60.0, 1.0, 36.0), Vector3(54.0, 0, 38.0)],
		["owl", main.explorer.idol.position + Vector3(2.0, 0.8, 1.6), main.explorer.idol.position, main.explorer.idol.position + Vector3(-1.5, -1, 0.8)],
		["dance", radio + Vector3(0.6, 1.3, 3.2), radio + Vector3(0.2, 0.35, 0), radio + Vector3(1.0, -0.5, 0.9)],
		["whistle", Play.WHISTLE + Vector3(1.9, 0.6, 1.5), Play.WHISTLE + Vector3(0, 0.2, 0), Play.WHISTLE + Vector3(-1.4, -1.2, 0.4)],
		["slab", slab + Vector3(3.2, 0.4, 4.6), slab, slab + Vector3(-1.2, -1.4, 1.4)],
		["booth", box + Vector3(3.6, 1.7, 3.6), box + Vector3(0, 1.3, 0), box + Vector3(-0.4, 0.1, 2.0)],
		["swing", frame.to_global(Vector3(3.4, 1.6, 3.2)), frame.to_global(Vector3(0, 1.2, 0)), frame.to_global(Vector3(0, 0.1, 1.2))],
		["phone", play.ring.position + Vector3(1.3, 0.7, 1.3), play.ring.position, play.ring.position + Vector3(-1.5, -0.8, 0.5)],
		["frozen", Under.AT + main.under.burrow.on_floor(5, 15.2, -0.6) + Vector3(0, 1.6, 0), Under.AT + main.under.burrow.on_wall(5, 17.0, 1.0, 1.1).origin, Vector3.INF],
	]:
		if wanted and wanted != one[0]:
			continue
		player.edge = Rect2(-1000, -1000, 2000, 2000)
		if one[0] == "frozen":
			main.under.arrive(Under.EAST, 0.0)
		else:
			await stand(play.floor_at(one[3]) + Vector3(0, 0.05, 0), 0.6)
		if one[0] == "loft":
			main.toys.put("grain", 1)
			await ticks(60 * 8)
		if one[0] == "explorer":
			var s: float = main.explorer.line.get_closest_offset(Vector2(60, 36))
			main.explorer.forced = s - 2.5
			await ticks(int(60 * 2.5 / Explorer.PACE))
			main.explorer.set_process(false)
		if one[0] == "dance":
			main.toys.put("radio", 1)
			play.dance()
			await ticks(35)
		if one[0] == "swing":
			play.ride()
			play.swing_time = 8.3
			await ticks(30)
		if one[0] == "whistle":
			main.toys.turn("whistle")
			await ticks(40)
		await shot(folder, one[0], one[1], one[2])
		player.stand_up()
	get_tree().quit()
