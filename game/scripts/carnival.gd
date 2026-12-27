extends "res://scripts/dig.gd"


func run() -> void:
	await ticks(60)
	if main.argument("pics"):
		await pictures(main.argument("pics"))
		return
	var player: Player = main.player
	var under: Under = main.under
	var cave: Cave = under.cave
	var fair: Fair = main.fair
	var at := Under.AT
	under.arrive(Under.WEST, 0.0)
	await ticks(10)
	var failed := await roam({"down the west line": at + under.burrow.on_floor(9, 13.0, 0.5), "cave": at + Vector3(24.0, -1.6, 45.6), "shore": at + Vector3(36.6, -1.7, 43.8), "up the east line": at + under.burrow.on_floor(10, 6.0, 0.4), "cellar": at + Vector3(27.0, 0.0, 22.4)})
	check("the mine line and the cave can be walked", failed.is_empty(), failed)
	var clear := true
	var long := cave.line.get_baked_length()
	for i in int(long / 0.5):
		var here: Transform3D = cave.global_transform * cave.frame(i * 0.5)
		for x: float in [-0.42, 0.42]:
			var side: Vector3 = here * Vector3(x, 0.8, 0)
			if not player.cast(here * Vector3(0, 0.8, 0), side).is_empty() or not player.cast(side, side + here.basis.z * 0.5).is_empty():
				clear = false
				print("blocked at ", here.origin - at)
	check("nothing blocks the cart", clear and long > 40.0, long)
	var spot: Vector3 = cave.cart.global_position
	check("the cart can be boarded", await offered("mine cart", spot, spot + cave.cart.global_basis * Vector3(0.75, 0.05, 1.5)), main.use.words())
	main.stones.news.clear()
	main.use.use()
	check("sits in the cart", cave.seat == 0 and player.state == "sit" and main.stones.news.any(func(one: Dictionary) -> bool: return one.k == "seat"), [cave.seat, player.state])
	player.wish = Vector2(0, -1)
	await ticks(10)
	player.wish = Vector2.ZERO
	check("the keys do not throw one out", player.state == "sit", player.state)
	for i in 14:
		cave.pump(1.0)
		await ticks(26)
	check("pumping makes it fast", cave.pace > 4.5 and cave.pace <= Cave.FAST, cave.pace)
	await ticks(60 * 4)
	check("the rider moves along", player.global_position.distance_to(cave.cart.global_position) < 0.8 and player.global_position.distance_to(spot) > 5.0, player.global_position)
	main.crew.hear({"id": "x", "name": "Mia", "path": [[at.x + 27.0, 0.05, at.z + 24.0, 0, 4, 0]]})
	main.stones.hear({"k": "seat", "n": 1.0}, "x")
	await ticks(5)
	check("a friend rides along", main.crew.people.x.body.global_position.distance_to(cave.cart.global_position) < 1.0 and cave.free_seat() == 2, main.crew.people.x.body.global_position)
	main.stones.hear({"k": "cart", "s": 30.0, "v": 2.0}, "x")
	check("the friend can pump too", is_equal_approx(cave.pace, 2.0) and absf(cave.along - 30.0) < 25.0, [cave.along, cave.pace])
	main.use.look()
	main.use.use()
	await ticks(20)
	check("one can get off", cave.seat == -1 and player.state == "ground" and player.grounded and not player.strapped, player.global_position - at)
	for bad: Variant in [{"k": "cart"}, {"k": "cart", "s": "a", "v": 1}, {"k": "seat", "n": "x"}, {"k": "seat", "n": 99}, {"k": "chime", "n": 77}, {"k": "chime"}, {"k": "plate", "n": 1}, {"k": "plates"}, {"k": "box"}]:
		main.stones.hear(bad, "x")
	cave.along = 4.0
	cave.pace = 6.0
	await stand(cave.to_global(cave.frame(7.0).origin) + Vector3(0, 0.05, 0), 0.0)
	cave.along = 4.0
	cave.pace = 6.0
	await ticks(40)
	check("standing on the line is a bad idea", cave.knocked > 0.0, player.global_position - at)
	cave.pace = 0.0
	await ticks(60)
	check("a crystal can be struck", await offered("Strike crystal", at + Cave.CRYSTALS[2] + Vector3(0, 1.1, 0), at + Cave.CRYSTALS[2] + Vector3(0, 0.05, -1.6)), main.use.words())
	for i in [3, 4, 2, 0]:
		main.stones.hear({"k": "chime", "n": float(i)}, "x")
	check("four notes are not enough", cave.party == 0.0, cave.party)
	cave.strike(1)
	check("the fifth is answered", cave.party > 0.0, cave.party)
	var cycles: Cycles = under.cycles
	for x: float in [0.0, 1.1]:
		var seat := cycles.to_global(Vector3(x, 0.05, 1.1))
		check("a light cycle seat is free, %.1f" % x, await offered("light cycle", cycles.to_global(Vector3(x, 1.25, 0.2)), seat), main.use.words())
	main.stones.news.clear()
	main.use.use()
	check("a race gathers", cycles.playing and cycles.phase == "gather" and cycles.joined == [main.me], [cycles.phase, cycles.joined])
	await ticks(60 * 8)
	check("programs fill the grid", cycles.phase == "run" and cycles.riders.size() == 3 and main.stones.news.any(func(raw: Dictionary) -> bool: return raw.get("do") == "go"), [cycles.phase, cycles.riders.size()])
	cycles.steer(main.me, Vector2i(0, 1))
	await ticks(10)
	check("one can steer", not cycles.riders.has(main.me) or not cycles.riders[main.me].alive or cycles.riders[main.me].way == Vector2i(0, 1), cycles.riders[main.me].way)
	for i in 60 * 90:
		if cycles.phase != "run":
			break
		await get_tree().physics_frame
	check("a race ends with a winner", cycles.phase == "over" and cycles.riders.has(cycles.winner), [cycles.phase, cycles.winner])
	cycles.stop()
	await ticks(60 * 6)
	main.stones.hear({"k": "cycle", "do": "join", "left": 5.0}, "x")
	check("a friend's race can be joined", cycles.phase == "gather" and cycles.host == "x", [cycles.phase, cycles.host])
	cycles.sit_at(0)
	main.stones.hear({"k": "cycle", "do": "go", "ids": ["x", main.me]}, "x")
	check("the friend starts it", cycles.phase == "run" and cycles.host == "x" and cycles.riders.size() == 2, cycles.riders.size())
	await ticks(100)
	main.stones.hear({"k": "cycle", "do": "turn", "c": [16.0, 26.0], "d": [0.0, 1.0]}, "x")
	check("and turns", cycles.riders.x.way == Vector2i(0, 1), cycles.riders.x.trail[-1])
	for bad: Variant in [{"do": "turn"}, {"do": "turn", "c": [1], "d": 3}, {"do": "turn", "c": ["a", 2], "d": [0, 1]}, {"do": "crash", "c": null}, {"do": "go", "ids": [1, 2]}, {"do": "go"}, {}, {"do": "crash", "id": main.me, "c": [2, 2]}, {"do": "turn", "c": [10.0, 26.0], "d": ["a", 1]}]:
		main.stones.hear(bad.merged({"k": "cycle"}), "x")
	check("nonsense does not end it", cycles.phase == "run" and cycles.riders[main.me].alive, cycles.phase)
	var races: Variant = main.feats.get("counts")
	main.stones.hear({"k": "cycle", "do": "crash", "c": [16.0, 30.0]}, "x")
	check("the last one wins", cycles.phase == "over" and cycles.winner == main.me, [cycles.winner, races])
	cycles.stop()
	await ticks(60 * 6)
	cycles.sit_at(0)
	await ticks(20)
	main.stones.hear({"k": "cycle", "do": "join", "left": 6.0}, "!")
	await ticks(60 * 9)
	check("a race starts even when the other rider never starts it", cycles.phase == "run" and cycles.riders.has("!") and cycles.riders.has(main.me), [cycles.phase, cycles.host, main.me])
	cycles.stop()
	await ticks(30)
	main.stones.hear({"k": "cycle", "do": "crash", "c": [0, 0]}, "!")
	main.toys.put("lamps", 0)
	await stand(at + Vector3(17.0, 0.05, 21.2), -PI / 2.0)
	await ticks(10)
	check("somebody stands in the dark", fair.hood.visible, fair.hood.visible)
	var gaze := player.cast(player.global_position + Vector3(0, 1.5, 0), fair.hood.position + Vector3(0, 1.4, 0))
	check("and can be seen across the cellar", gaze.is_empty(), gaze.get("position", Vector3.ZERO) - at)
	await stand(fair.hood.position + Vector3(-5.5, 0.1, -0.6), -PI / 2.0)
	await ticks(10)
	check("and is gone", not fair.hood.visible, fair.hood.visible)
	main.toys.put("lamps", 1)
	var deep: Vector3 = fair.get_child(1).position
	check("the box in the tunnel can be reached", await offered("cardboard box", deep + Vector3(0, 0.5, 0), deep + Vector3(1.0, 0.1, 0.3)), [main.use.words(), deep - at])
	main.dunes.arrive(false)
	await ticks(20)
	var box: Vector3 = fair.get_child(0).position
	check("a box to hide under", await offered("cardboard box", box + Vector3(0, 0.5, 0), box + Vector3(-1.3, 0.1, 0.2)), [main.use.words(), box])
	main.use.use()
	check("hides", fair.boxed and not player.body.frame.visible and main.stones.news.any(func(one: Dictionary) -> bool: return one.k == "box"), fair.boxed)
	check("a newcomer sees the box", fair.history().size() == 1, fair.history())
	main.use.look()
	check("and can take it off", "Take the box off" in main.use.words(), main.use.words())
	main.use.use()
	check("is back", not fair.boxed and player.body.frame.visible, fair.boxed)
	main.crew.hear({"id": "x", "name": "Mia", "path": [[4.0, 0.05, 17.0, 0, 0, 0]]})
	main.stones.hear({"k": "box", "on": true}, "x")
	check("others hide as well", not main.crew.people.x.body.frame.visible and fair.hidden.size() == 1, fair.hidden.size())
	main.stones.hear({"k": "box", "on": false}, "x")
	check("and come out", main.crew.people.x.body.frame.visible, fair.hidden.size())
	var thrower: Vector3 = main.play.floor_at(Fair.THROWER, 1.0)
	check("the machine throws plates", await offered("Pull!", thrower + Vector3(0, 0.55, 0), thrower + Vector3(-0.3, 0.05, 1.3)), main.use.words())
	main.use.use()
	check("with stones to throw", fair.plates.size() == Fair.PLATES and main.stones.pocket == Stones.HOLD, fair.plates.size())
	await ticks(80)
	var high := 0.0
	for one: Dictionary in fair.plates:
		high = maxf(high, one.at.y)
	check("they fly", high > 3.0, high)
	var one: Dictionary = fair.plates[0]
	main.stones.flying.append({"node": MeshInstance3D.new(), "at": one.at - Vector3(0.6, 0, 0), "speed": Vector3(30, 0, 0), "mine": true, "age": 0.0})
	main.stones.add_child(main.stones.flying[-1].node)
	await ticks(6)
	check("a stone breaks one", fair.plates.size() == Fair.PLATES - 1 and main.stones.news.any(func(raw: Dictionary) -> bool: return raw.k == "plate"), fair.plates.size())
	main.stones.hear({"k": "plate", "n": float(fair.plates[0].number), "at": main.stones.cut(fair.plates[0].at)}, "x")
	check("a friend breaks another", fair.plates.size() == Fair.PLATES - 2, fair.plates.size())
	await ticks(60 * 12)
	check("the rest fall down", fair.plates.is_empty(), fair.plates.size())
	var fuse: Vector3 = main.play.floor_at(Fair.FUSE, 1.0)
	check("the fuse can be lit", await offered("Light the fuse", fuse + Vector3(0, 0.5, 0), fuse + Vector3(0.2, 0.05, -1.3)), main.use.words())
	main.use.use()
	await ticks(60 * 9)
	check("the rockets go up", fair.rocket_in > 0.0 and not "Light" in main.use.words(), fair.rocket_in)
	for key: Key in Fair.CODE:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = true
		fair._unhandled_key_input(event)
	await ticks(60)
	check("an old code gives big heads", player.body.big > 1.8, player.body.big)
	print("CARNIVAL %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)


func pictures(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	main.open_menu(false)
	var player: Player = main.player
	var cave: Cave = main.under.cave
	var fair: Fair = main.fair
	var at := Under.AT
	var wanted: String = main.argument("only")
	main.under.arrive(Under.WEST, 0.0)
	cave.along = 9.0
	await stand(cave.to_global(cave.frame(9.0).origin) + Vector3(0, 0.1, -1.2), 0.0)
	cave.board()
	await ticks(20)
	if wanted == "race":
		cave.leave()
		var cycles: Cycles = main.under.cycles
		await stand(cycles.to_global(Vector3(0.5, 0.05, 1.6)), 0.0)
		cycles.sit_at(0)
		while cycles.phase != "run" or cycles.timer > -1.6:
			await get_tree().physics_frame
		await shot(folder, "race", cycles.to_global(Vector3(0.0, 1.42, 0.86)), cycles.to_global(Vector3(0.0, 1.36, 0.1)))
		await shot(folder, "cabinets", cycles.to_global(Vector3(2.2, 1.6, 2.8)), cycles.to_global(Vector3(0.4, 1.2, 0)))
		get_tree().quit()
		return
	if not wanted or wanted == "cave":
		var here := cave.cart.global_position
		await shot(folder, "cart", here + cave.cart.global_basis * Vector3(-0.35, 1.15, 2.5), here + Vector3(0, 0.7, 0))
		cave.party = 7.0
		await shot(folder, "crystals", at + Vector3(29.0, 0.0, 42.6), at + Vector3(32.4, -1.2, 46.4))
	cave.leave()
	main.dunes.arrive(false)
	await ticks(10)
	if not wanted or wanted == "yard":
		await stand(Vector3(-4.0, 0.1, 18.6), 0.0)
		fair.wear(true)
		await shot(folder, "box", Vector3(-1.8, 1.5, 17.0), Vector3(-4.6, 0.5, 19.4))
		fair.wear(false)
		fair.fling(3)
		while not fair.plates[0].node or fair.plates[0].at.y < 3.5:
			await get_tree().physics_frame
		fair.set_physics_process(false)
		await shot(folder, "plates", fair.plates[0].at + Vector3(-1.2, -1.6, -2.6), fair.plates[0].at)
		fair.set_physics_process(true)
		main.fair.launch()
		await ticks(60 * 3 + 50)
		await shot(folder, "rockets", Vector3(6.0, 1.6, 14.6), Vector3(17.0, 15.0, 26.0))
		fair.heads = 20.0
		await stand(Vector3(3.0, 0.1, 15.0), 0.0)
		await ticks(60)
		await shot(folder, "heads", Vector3(4.2, 1.5, 17.0), Vector3(3.0, 1.2, 15.0))
	get_tree().quit()
