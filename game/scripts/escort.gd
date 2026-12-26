extends "res://scripts/climb.gd"

const GUEST := "guest"

var clocked := 0


func guest(at: Vector3, manner := "ground", called := "Mia") -> void:
	clocked += 200
	main.crew.hear({"id": GUEST, "name": called, "path": [[at.x, at.y, at.z, 0.0, Crew.STATES.find(manner), 0.0]], "times": [clocked]})


func keep(at: Vector3, manner: String, enough: Callable, most: int) -> int:
	var frame := 0
	while frame < most and not enough.call():
		if frame % 12 == 0:
			guest(at, manner)
		await get_tree().physics_frame
		frame += 1
	return frame


func beside_it(at: Vector3) -> Callable:
	return func() -> bool: return mate.global_position.distance_to(at) <= 2.6 and not mate.on_ladder()


func run() -> void:
	await frames(5)
	space = main.player.get_world_3d().direct_space_state
	mcp = main.mcp if main.mcp else Mcp.new(main.argument("door", "7792").to_int(), "escort")
	if not main.mcp:
		mcp.main = main
		add_child(mcp)
	mcp.enter()
	mate = mcp.mate
	while not mate.ready_to_walk:
		await get_tree().physics_frame
	await call_tool("listen", {"seconds": 0})
	result((await call_tool("follow", {"on": true, "who": "Mia"})).begins_with("ERROR"), "nobody to follow yet")
	var yard := mate.floor_at(Vector3(6.2, 0.1, 1.2))
	guest(yard)
	result("Mia, another player, is in the factory" in await call_tool("listen", {"seconds": 1}), "the agent hears who comes")
	var hall := mate.floor_at(Vector3(-8.1, 0.2, -27.6))
	await keep(hall, "ground", func() -> bool: return main.crew.people[GUEST].body.global_position.distance_to(hall) < 0.3, 300)
	result(await call_tool("follow", {"on": true, "who": "mia"}) == "You follow Mia.", "follows another player by name")
	var took := await keep(hall, "ground", beside_it(hall), 60 * 60)
	result(beside_it(hall).call(), "walks to the other player in %.0f s" % (took / 60.0))
	var ladder: Dictionary = {}
	for one: Dictionary in Mate.Ladders.all():
		if one.top - one.base > 3.0 and mate.route(Mate.Ladders.head(one)).points.size() > 0:
			ladder = one
			break
	var on := Vector3(ladder.x, ladder.top - 0.8, ladder.z)
	await keep(on, "climb", func() -> bool: return main.crew.people[GUEST].body.global_position.distance_to(on) < 0.3, 300)
	var head: Vector3 = Mate.Ladders.head(ladder)
	took = await keep(on, "climb", beside_it(head), 60 * 120)
	result(beside_it(head).call(), "climbs after the other player in %.0f s" % (took / 60.0))
	mate.stop()
	var way: String = ""
	guest(yard)
	await keep(yard, "ground", func() -> bool: return main.crew.people[GUEST].body.global_position.distance_to(yard) < 0.3, 300)
	call_tool("go_to", {"target": "Mia"})
	await frames(2)
	took = await keep(yard, "ground", beside_it(yard), 60 * 90)
	result(beside_it(yard).call(), "go_to finds a player by name in %.0f s" % (took / 60.0))
	await call_tool("follow", {"on": true, "who": "Mia"})
	main.crew.leave(GUEST)
	await frames(3)
	result(not mate.follows and mate.whom.is_empty(), "stops following when the player leaves")
	way = await call_tool("listen", {"seconds": 1})
	result("Mia, another player, left" in way, "the agent hears who leaves")
	await call_tool("follow", {"on": true})
	await stand_player(hall)
	await catch_up("again")
	print("ESCORT %s" % ("OK" if failed == 0 else "FAILED"))
	get_tree().quit(1 if failed else 0)
