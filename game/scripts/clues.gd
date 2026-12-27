extends "res://scripts/dig.gd"

const HintsGen := preload("res://scripts/gen/hints.gd")


func aim(spot: Vector3, from: Vector3) -> void:
	var player: Player = main.player
	await look_at_spot(spot, from)
	for i in 14:
		var way := (spot - player.camera.global_position).normalized()
		var ahead := -player.camera.global_basis.z
		player.yaw += 2.5 * wrapf(atan2(-way.x, -way.z) - atan2(-ahead.x, -ahead.z), -PI, PI)
		player.pitch += 2.5 * (asin(way.y) - asin(ahead.y))
		for k in 6:
			await get_tree().process_frame
	main.use.look()


func press(called: String, id: String, off: Vector3, times := 1) -> bool:
	var node: Node3D = main.locks.nodes[id]
	var spot := node.to_global(off)
	var from: Vector3 = main.locks.stand(id) + node.global_basis.x * off.x
	for i in times:
		await aim(spot, from)
		if not called in main.use.now.get("text", ""):
			return false
		main.use.use()
	return true


func read_paper(id: String) -> bool:
	var thing: Dictionary = main.hunt.by_id["lock." + id]
	await aim((thing.low + thing.high) / 2.0, main.locks.stand(id))
	if main.player.target.get("id", "") != thing.id:
		return false
	main.inspect(true)
	main.inspect(false)
	return main.locks.has_clue(id)


func run() -> void:
	await ticks(40)
	if main.argument("pics"):
		await pictures(main.argument("pics"))
		return
	var locks: Locks = main.locks
	var plan: Dictionary = locks.plan
	var walls: Array = main.hunt.things.filter(func(t: Dictionary) -> bool: return t.type == "hint")
	check("no note gives a clue away", walls.all(func(t: Dictionary) -> bool: return not Riddles.SIGN in t.text), walls.size())
	check("the same seal gives the same locks", str(Riddles.make({"treasure": plan.key, "hints": ["Treasure: seek x."]}).digits) == str(plan.digits), plan.digits)
	var fine := 0
	for i in 200:
		var other := Riddles.make({"treasure": "seal %d" % i, "hints": []})
		var ways := 0
		for sand in 10:
			for soda in 10:
				for lime in 10:
					if sand + soda + lime == other.recipe[0] + other.recipe[1] + other.recipe[2] and sand == soda * 2 and lime == other.recipe[2]:
						ways += 1
		if ways == 1 and other.recipe.max() < 10 and other.time[0] < 12 and other.time != [4, 0]:
			fine += 1
	check("every recipe has one answer", fine == 200, fine)
	var room_of: Dictionary = {}
	for id: String in Riddles.ALL:
		for spot: String in locks.notes_of(id):
			room_of[spot] = main.hunt.by_id.has(spot)
	check("every note about a lock hangs somewhere", not false in room_of.values(), room_of.size())
	check("nothing is known at the start", Riddles.ALL.all(func(id: String) -> bool: return not locks.heard_of(id)), locks.known)
	main.open_notebook(true)
	check("the notebook opens on the leads", main.hud.notebook.visible and main.hud.journal.body.get_child_count() >= 2, main.hud.journal.body.get_child_count())
	main.open_notebook(false)
	var first: Dictionary = main.hunt.by_id["r00.s2"]
	await look_at_spot((first.low + first.high) / 2.0, Vector3((first.low.x + first.high.x) / 2.0, 0.1, first.low.z + 1.4))
	check("an unread note glints", locks.glints["r00.s2"].visible, player_near())
	check("it is called new", "(new)" in main.use.now.get("text", ""), main.use.words())
	main.inspect(true)
	main.inspect(false)
	await ticks(3)
	check("a read one does not", not locks.glints["r00.s2"].visible, "")
	check("a note opens a lead and gives the place", locks.heard_of("lamp") and locks.found("lamp") and not locks.found("clock"), locks.known)
	locks.hint("clock")
	check("the first hint tells where", locks.found("clock") and "Canteen" in locks.hints("clock")[0] and locks.hints("clock").size() == 1, locks.hints("clock"))
	locks.hint("clock")
	check("the second names the rooms with notes", "Warehouse" in locks.hints("clock")[1] and not locks.time_text(plan.time[0], plan.time[1]) in locks.hints("clock")[1], locks.hints("clock"))
	locks.hint("clock")
	check("the third gives the answer", locks.time_text(plan.time[0], plan.time[1]) in locks.hints("clock")[2], locks.hints("clock")[2])
	locks.follow("safe")
	check("the compass leads to a lock", "foreman's safe" in locks.lead() and " m " in locks.lead(), locks.lead())
	check("the safe can be tried", await press("handle", "safe", Vector3(0, -0.13, 0.12)), main.use.words())
	check("a wrong number does not open it", not locks.is_open("safe"), "")
	main.stones.news.clear()
	for i in 4:
		check("dial %d turns" % (i + 1), await press("dial", "safe", Vector3(-0.225 + i * 0.15, 0.12, 0.12), plan.digits[i]) and main.toys.value("dial_%d" % i) == plan.digits[i], main.toys.value("dial_%d" % i))
	check("the others see the dials", main.stones.news.any(func(one: Dictionary) -> bool: return one.k == "toy" and one.id == "dial_0"), main.stones.news.size())
	await press("handle", "safe", Vector3(0, -0.13, 0.12))
	check("the right number opens it", locks.is_open("safe"), "")
	check("the others see it open", main.stones.news.any(func(one: Dictionary) -> bool: return one.k == "toy" and one.id == "lock_safe" and one.v == 1), "")
	await ticks(80)
	check("the paper can be read", await read_paper("safe"), main.player.target.get("id", ""))
	check("then the compass lets go", locks.goal.is_empty(), locks.goal)
	for i in 3:
		check("lever %d moves" % (i + 1), await press(["Sand", "Soda", "Lime"][i], "levers", Vector3(-0.54 + i * 0.27, -0.02, 0.1), plan.recipe[i]) and main.toys.value("lever_%d" % i) == plan.recipe[i], main.toys.value("lever_%d" % i))
	await press("wheel", "levers", Vector3(0.46, -0.24, 0.12))
	check("the recipe opens the levers", locks.is_open("levers"), "")
	await ticks(80)
	check("their paper can be read", await read_paper("levers"), main.player.target.get("id", ""))
	var backwards: Array = plan.song.duplicate()
	backwards.reverse()
	for i: int in backwards:
		await press(Riddles.SINGERS[i], "glasses", Vector3(-0.52 + i * 0.26, -0.05, 0.12))
	check("a wrong song does nothing", not locks.is_open("glasses") and locks.struck.is_empty(), locks.struck)
	for i: int in plan.song.slice(0, 2):
		await press(Riddles.SINGERS[i], "glasses", Vector3(-0.52 + i * 0.26, -0.05, 0.12))
	main.toys.hear({"k": "toy", "id": "glass_%d" % plan.song[2], "v": 0})
	check("a friend can strike a glass too", locks.struck.size() == 3, locks.struck)
	for i: int in plan.song.slice(3):
		await press(Riddles.SINGERS[i], "glasses", Vector3(-0.52 + i * 0.26, -0.05, 0.12))
	check("the right song opens the glasses", locks.is_open("glasses"), locks.struck)
	await ticks(80)
	check("their paper can be read", await read_paper("glasses"), main.player.target.get("id", ""))
	await press("hour hand", "clock", Vector3(-0.22, 0.05, 0.1), posmod(plan.time[0] - 4, 12))
	await press("minute hand", "clock", Vector3(0.22, 0.05, 0.1), plan.time[1])
	check("the hands stand right", locks.clock_text() == locks.time_text(plan.time[0], plan.time[1]), locks.clock_text())
	await press("chain", "clock", Vector3(0, -0.66, 0.06))
	check("the clock opens", locks.is_open("clock"), "")
	await ticks(80)
	check("its paper can be read", await read_paper("clock"), main.player.target.get("id", ""))
	var wall: Vector3 = locks.nodes.lamp.global_position
	await aim(wall, locks.stand("lamp") + Vector3(0.9, 0, 0))
	await ticks(150)
	check("without a lamp the wall is blank", not locks.is_open("lamp") and not locks.ink.visible, locks.shown)
	main.player.lamp.visible = true
	await ticks(150)
	check("the lamp shows the writing", locks.is_open("lamp") and locks.ink.visible, locks.shown)
	check("it can be read", await read_paper("lamp"), main.player.target.get("id", ""))
	main.player.lamp.visible = false
	var clues: Array = []
	for id: String in Riddles.ALL:
		clues.append_array(plan.clues[id])
	var signed: Array = JSON.parse_string(JSON.parse_string(JSON.parse_string(FileAccess.get_file_as_string("res://hunt.json")).announcement).b).hints
	check("the locks keep every true clue of the hunt", clues.size() == signed.filter(func(text: String) -> bool: return text.begins_with(Riddles.SIGN)).size() and clues.all(func(text: String) -> bool: return text in signed), clues.size())
	check("the agent knows the locks", "clue:" in main.mcp.notebook() if main.mcp else "clue:" in locks.summary(), "")
	locks.suspects = {}
	check("at first everything fits", main.hud.journal.fitting().size() == main.hunt.world.items.size(), main.hud.journal.fitting().size())
	locks.suspects = {"colour": 1}
	var red: int = main.hunt.world.items.filter(func(item: Dictionary) -> bool: return item.colour == "red").size()
	check("a guess leaves fewer", main.hud.journal.fitting().size() == red, red)
	for i in 4:
		main.hud.journal.turn_to(i)
	main.hud.journal.turn_to(0)
	var kept := {"key": plan.key, "read": ["r00.s1", "nonsense", 4], "open": ["safe", "door"], "known": [], "asked": {"safe": 99}, "suspects": {"room": 2}, "follow": "levers"}
	locks.take_up(kept)
	check("a kept notebook is taken up", main.hunt.read.has("r00.s1") and not main.hunt.read.has("nonsense") and locks.asked.safe == 3 and locks.goal.case == "levers", locks.asked)
	kept.key = "another hunt"
	kept.follow = "clock"
	locks.take_up(kept)
	check("one of another hunt is not", locks.goal.case == "levers", locks.goal)
	locks.saved = true
	locks.hint("lamp")
	locks.saved = false
	var many: int = main.hunt.read.size()
	main.hunt.read.clear()
	locks.asked.clear()
	locks.take_up(JSON.parse_string(FileAccess.get_file_as_string(Locks.FILE)))
	check("the notebook survives a restart", many > 5 and main.hunt.read.size() == many and locks.asked.get("lamp", 0) > 0, main.hunt.read.size())
	DirAccess.remove_absolute(Locks.FILE)
	main.open_menu(true)
	await ticks(12)
	check("the menu fits on a small screen", main.hud.menu.get_global_rect().size.y < 720.0, main.hud.menu.get_global_rect().size)
	main.open_menu(false)
	for i in 4:
		main.open_notebook(true)
		main.hud.journal.turn_to(i)
		await ticks(12)
		check("page %s fits too" % Journal.PAGES[i], main.hud.notebook.get_global_rect().size.y < 720.0, main.hud.notebook.get_global_rect().size)
	main.open_notebook(false)
	print("CLUES %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)


func player_near() -> float:
	return main.player.global_position.distance_to(main.locks.glints["r00.s2"].position)


func pictures(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	main.open_menu(false)
	var locks: Locks = main.locks
	var wanted: String = main.argument("only")
	for id: String in Riddles.ALL:
		if wanted and not id in wanted.split(","):
			continue
		var node: Node3D = locks.nodes[id]
		var eye := node.to_global(Vector3(0.5, 0.15, 2.1))
		await stand(node.to_global(Vector3(-1.5, -1.3, 1.6)), 0.0)
		if id == "lamp":
			await aim(node.global_position, locks.stand(id) + Vector3(1.2, 0, 0))
			main.player.lamp.visible = true
			await ticks(150)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(folder + "/lamp.png")
			main.player.lamp.visible = false
			continue
		await shot(folder, id, eye, node.global_position)
		locks.solve(id)
		await ticks(90)
		await shot(folder, id + "_open", node.to_global(Vector3(0.1, 0.1, 1.5)), node.global_position)
	if not wanted or "notebook" in wanted:
		for spot: String in ["r00.s1", "r00.s2", "r05.s0", "r02.s0", "r07.s0", "r01.s0", "r04.s1", "r10.s1", "r08.s1"]:
			main.hunt.read[spot] = true
		locks.solve("safe")
		main.hunt.read["lock.safe"] = true
		locks.hint("clock")
		locks.hint("levers")
		locks.hint("levers")
		locks.follow("levers")
		await stand(Vector3(0, 0.1, -7), 0.0)
		main.open_notebook(true)
		await ticks(10)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder + "/notebook_leads.png")
		locks.suspects = {"kind": 1, "room": 2}
		main.hud.journal.turn_to(1)
		await ticks(10)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder + "/notebook_suspects.png")
		main.open_notebook(false)
		var note: Dictionary = main.hunt.by_id["r12.s0"]
		await stand((note.low + note.high) / 2.0 + Vector3(2.6, -1.2, 0.4), PI / 2.0)
		main.player.yaw = PI / 2.0
		await ticks(40)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder + "/walls.png")
	get_tree().quit()
