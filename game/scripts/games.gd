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
	var shot_from := Vector3(-10.0, 0.3, 16.7)
	await stand(Vector3(0, 0.1, 17.5), 0.0)
	play.at = play.floor_at(shot_from) + Vector3(0, 0.2, 0)
	var scored := toys.value("goals")
	play.kick(Vector3(-8.0, 1.2, 0.0))
	await ticks(120)
	check("a goal counts", toys.value("goals") == scored + 1 and play.at.distance_to(Play.START) < 1.0, [toys.value("goals"), play.at])
	main.stones.hear({"k": "ball", "at": [3.0, 0.3, 16.0], "speed": [2.0, 1.0, 0.0]}, "x")
	check("a friend's kick moves it", play.at.distance_to(Vector3(3, 0.3, 16)) < 0.1 and not play.sat, play.at)
	await ticks(60 * 5)
	for bad: Variant in [{"k": "ball"}, {"k": "ball", "at": [0, 0, 0]}, {"k": "ball", "at": [9999, 0, 0], "speed": [0, 0, 0]}, {"k": "ball", "at": ["a", 0, 0], "speed": [0, 0, 0]}]:
		main.stones.hear(bad, "x")
	check("nonsense does not move it", play.at.distance_to(Vector3(3, 0.3, 16)) < 8.0, play.at)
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
	check("a newcomer learns about ball and radio", play.history().size() == 1 and toys.history().size() >= 2, [play.history(), toys.history()])
	print("GAMES %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)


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
		["dance", radio + Vector3(0.6, 1.3, 3.2), radio + Vector3(0.2, 0.35, 0), radio + Vector3(1.0, -0.5, 0.9)],
		["whistle", Play.WHISTLE + Vector3(1.9, 0.6, 1.5), Play.WHISTLE + Vector3(0, 0.2, 0), Play.WHISTLE + Vector3(-1.4, -1.2, 0.4)],
		["slab", slab + Vector3(3.2, 0.4, 4.6), slab, slab + Vector3(-1.2, -1.4, 1.4)],
		["booth", box + Vector3(3.6, 1.7, 3.6), box + Vector3(0, 1.3, 0), box + Vector3(-0.4, 0.1, 2.0)],
		["swing", frame.to_global(Vector3(3.4, 1.6, 3.2)), frame.to_global(Vector3(0, 1.2, 0)), frame.to_global(Vector3(0, 0.1, 1.2))],
		["phone", play.ring.position + Vector3(1.3, 0.7, 1.3), play.ring.position, play.ring.position + Vector3(-1.5, -0.8, 0.5)],
		["frozen", Under.AT + Vector3(40.2, 1.7, 10.6), Under.AT + Vector3(41.7, 1.25, 12.95), Vector3.INF],
	]:
		if wanted and wanted != one[0]:
			continue
		player.edge = Rect2(-1000, -1000, 2000, 2000)
		if one[0] == "frozen":
			main.under.arrive(Under.EAST, 0.0)
		else:
			await stand(play.floor_at(one[3]) + Vector3(0, 0.05, 0), 0.6)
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
