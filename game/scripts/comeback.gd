extends "res://scripts/drill.gd"

const Ladders := preload("res://scripts/ladders.gd")
const START := Vector3(7.5, 0.1, 0.4)


func begin() -> Resume:
	var player: Player = main.player
	if Dunes.over_there(player.global_position) or Under.below(player.global_position):
		main.dunes.arrive(false)
	await at(START, 1.35)
	if main.resume:
		main.resume.free()
	main.resume = Resume.new()
	main.resume.main = main
	main.add_child(main.resume)
	return main.resume


func back(p: Vector3, facing := 0.5, state := 0) -> void:
	var resume := await begin()
	await resume.hear({"t": "place", "at": [p.x, p.y, p.z, facing, state, 0.0], "server": true})
	await ticks(60)


func lands(what: String, p: Vector3, off := 0.15, facing := 0.5, state := 0) -> void:
	await back(p, facing, state)
	var player: Player = main.player
	var flat := Vector2(player.global_position.x - p.x, player.global_position.z - p.z).length()
	var faces := absf(angle_difference(player.body.rotation.y, facing)) < 0.01
	check(what, player.grounded and player.state == "ground" and flat < off and not player.jammed() and faces and not main.resume.waiting, [p.snappedf(0.01), player.global_position.snappedf(0.01), player.grounded, player.jammed(), faces])


func run() -> void:
	var player: Player = main.player
	await ticks(10)
	await lands("the hall, at the same spot and facing the same way", Vector3(17, 0, 0), 0.15, -2.0)
	await lands("the mezzanine", Vector3(-17.85, 3.47, 6.1))
	check("and not below it", absf(player.global_position.y - 3.47) < 0.15, player.global_position)
	await lands("the west gallery", Vector3(-32.3, 8.0, -64.0))
	check("at its height", absf(player.global_position.y - 8.0) < 0.2, player.global_position)
	await lands("the roof of the Furnace Hall", Vector3(16.5, 9.35, 9.0))
	check("on the roof", absf(player.global_position.y - 9.35) < 0.3, player.global_position)

	await lands("the tunnel", Under.WEST + Vector3(0, -0.05, 0), 0.3)
	check("with the tunnel around", main.under.map.visible and not main.look.visible and player.edge.has_point(Vector2(player.global_position.x, player.global_position.z)), player.edge)
	var beach := Dunes.LANDING + Vector3(1.0, 0, -8.0)
	main.dunes.open()
	await ticks(3)
	var sand := player.cast(beach + Vector3(0, 6, 0), beach - Vector3(0, 6, 0))
	await lands("the dunes", sand.position)
	check("with the dunes around", main.dunes.map.visible and not main.look.visible and absf(player.global_position.y - sand.position.y) < 0.2, player.global_position)
	await lands("home again from the dunes", Vector3(17, 0, 0))
	check("with the factory around", main.look.visible and not main.dunes.map.visible, main.look.visible)

	var blocked := 0
	var stuck: Array = []
	for thing: Dictionary in main.hunt.things:
		var low: Vector3 = thing.low
		var middle: Vector3 = (low + thing.high) / 2.0
		if thing.type != "item" or thing.high.y - low.y < 0.5:
			continue
		await begin()
		player.global_position = Vector3(middle.x, low.y, middle.z)
		if not player.jammed():
			continue
		blocked += 1
		await back(Vector3(middle.x, low.y, middle.z))
		var off := player.global_position.distance_to(Vector3(middle.x, low.y, middle.z))
		if not player.grounded or player.jammed() or off > 4.5 or player.exits() < 5:
			stuck.append([thing.id, off, player.global_position.snappedf(0.1)])
		if blocked == 12:
			break
	check("inside %d things, always beside them" % blocked, blocked == 12 and stuck.is_empty(), stuck)

	await lands("in the air, the floor below", Vector3(17, 5.0, 0))
	check("down on the floor", absf(player.global_position.y) < 0.2, player.global_position)
	var ladder: Dictionary = Ladders.all()[1]
	var half := Vector3(ladder.x, (ladder.base + ladder.top) / 2.0, ladder.z)
	await lands("half way up a ladder, firm ground near it", half, 4.1, 0.5, 2)
	var chair: Dictionary = main.wreck.chairs.values()[0]
	await lands("on a chair, standing beside it", chair.seat, 1.6, 0.5, 4)
	check("not on the seat", player.global_position.y < chair.seat.y + 0.2, [player.global_position, chair.seat])
	var cart: Node3D = main.under.cave.cart
	await lands("in the mine cart, standing beside it", cart.global_position, 4.1)
	check("not in it", player.global_position.distance_to(cart.global_position) > 0.5, [player.global_position, cart.global_position])
	await back(Vector3(17, -300, 0))
	check("nowhere, the normal start", player.global_position.distance_to(START) < 0.3, player.global_position)

	for wrong: Variant in [null, [], [1, 2], ["a", 0, 0, 0, 0, 0], [5000, 0, 0, 0, 0, 0], "far"]:
		var resume := await begin()
		await resume.hear({"t": "place", "at": wrong, "server": false})
		await ticks(5)
		check("%s, the normal start" % str(wrong), player.global_position.distance_to(START) < 0.3 and not resume.waiting, player.global_position)

	var own := await begin()
	await own.hear({"t": "place", "at": [17, 0, 0, 0, 0, 0], "server": false})
	check("no server, the own copy", player.global_position.distance_to(Vector3(17, 0, 0)) < 0.3, player.global_position)
	await own.hear({"t": "place", "at": [-17.85, 3.47, 6.1, 0, 0, 0], "server": true})
	check("a second answer moves nobody", player.global_position.distance_to(Vector3(17, 0, 0)) < 0.3, player.global_position)
	var late := await begin()
	late.spent = Resume.WAIT
	late.waiting = false
	await late.hear({"t": "place", "at": [17, 0, 0, 0, 0, 0], "server": true})
	check("an answer after the wait moves nobody", player.global_position.distance_to(START) < 0.3, player.global_position)
	var moved := await begin()
	player.wish = Vector2(0, -1)
	await ticks(30)
	player.wish = Vector2.ZERO
	var here := player.global_position
	await moved.hear({"t": "place", "at": [17, 0, 0, 0, 0, 0], "server": true})
	check("who has moved is left alone", player.global_position.distance_to(here) < 0.3 and here.distance_to(START) > 0.5, [here, player.global_position])
	print("COMEBACK ", "PASSED" if failures == 0 else "FAILED %d" % failures)
	get_tree().quit(1 if failures else 0)
