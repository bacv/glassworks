extends "res://scripts/acts.gd"

const FIRST := "r02.i05"


func other() -> Dictionary:
	for id: String in main.crew.people:
		if not id.ends_with("+"):
			return main.crew.people[id]
	return {}


func until(what: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await get_tree().physics_frame
	return false


func run() -> void:
	await ticks(20)
	if main.argument("role") == "early":
		await early()
	else:
		await late()
	print("PAIR %s %s" % [main.argument("role"), "OK" if failures == 0 else "FAILED %d" % failures])
	await ticks(60)
	get_tree().quit(1 if failures else 0)


func early() -> void:
	main.wreck.smash(FIRST, Vector3.FORWARD, true)
	main.paint.held = 2
	for i in 60:
		main.paint.dab(Vector3(3.0 + i * 0.05, 1.5 + 0.2 * sin(i * 0.3), -9.99), Vector3.BACK)
	main.paint.finish()
	main.settings.put("woman", true)
	main.settings.put("jiggle", 2.0)
	main.bottles.shatter(400, main.bottles.all[400].box.get_center(), Vector3.FORWARD, true)
	main.bottles.take(10)
	main.bottles.put_down()
	main.paint.hold(3)
	main.toys.put("furs", 7)
	main.toys.put("wall", 1)
	main.play.kick(Vector3(5.0, 1.0, 0.0))
	await ticks(60)
	print("strokes ", main.paint.pieces.size())
	check("meets the other", await until(func() -> bool: return not other().is_empty(), 60.0), main.crew.people.size())
	await ticks(60 * 14)
	await before("r02.i06")
	main.use.sit_on("r02.i06")
	await ticks(60 * 5)
	main.player.stand_up()
	main.wreck.smash("r02.i06", Vector3.BACK, true)
	await ticks(60 * 2)
	main.bottles.take(200)
	await ticks(60 * 2)
	main.player.pitch = 0.0
	main.bottles.throw_held()
	await ticks(60 * 2)
	main.folk.talk("lena")
	await ticks(60 * 3)
	main.rods.take(2)
	await ticks(60 * 2)
	main.rods.swing()
	await ticks(60)
	main.toys.put("radio", 2)
	main.rods.drop()
	main.play.dance()
	await ticks(60 * 3)
	main.under.arrive(Under.PAD, 0.0)
	check("sees the other come into the tunnel", await until(func() -> bool: return not other().is_empty() and other().body.global_position.distance_to(Under.PAD) < 1.5, 30.0), other().get("name"))
	await ticks(60 * 2)
	main.under.arrive(main.under.cave.cart.global_position + Vector3(-1.2, 0.05, 0.6), 0.0)
	await ticks(20)
	main.under.cave.board()
	main.under.cave.pump(1.0)
	check("rides the cart with the other", await until(func() -> bool: return main.under.cave.riders.size() == 1, 30.0), main.under.cave.riders)
	await ticks(60 * 5)
	main.under.cave.leave()
	main.fair.wear(true)
	await ticks(60 * 4)
	main.fair.wear(false)
	main.under.arrive(Under.PAD, 0.0)
	await ticks(60 * 4)
	main.toys.put("beam", 0)
	main.under.energise()
	await ticks(60 * 4)
	check("both are on the roof", main.player.global_position.y > 10.0 and other().body.global_position.y > 10.0, [main.player.global_position, other().body.global_position])
	await ticks(60 * 2)
	main.dunes.travel(true)
	check("sees the other follow to the dunes", await until(func() -> bool: return not other().is_empty() and Dunes.over_there(other().body.global_position), 40.0), other().get("name"))
	await ticks(60 * 3)


func late() -> void:
	check("meets the other", await until(func() -> bool: return not other().is_empty(), 60.0), main.crew.people.size())
	check("sees the other as a woman", await until(func() -> bool: return other().body.jiggle != null and is_equal_approx(other().body.jiggle.strength, 2.0), 30.0), other().body.jiggle)
	check("hears of the chair broken before", await until(func() -> bool: return main.wreck.broken.has(FIRST), 30.0), main.wreck.broken)
	check("sees the paint from before", await until(func() -> bool: return main.paint.pieces.size() >= 4, 30.0), main.paint.pieces.size())
	check("knows the glass broken before", await until(func() -> bool: return main.bottles.all[400].state == "broken", 30.0), main.bottles.all[400].state)
	check("sees the bottle that was moved", await until(func() -> bool: return main.bottles.all[10].state == "set", 30.0), main.bottles.all[10].state)
	check("sees the can in the hand", await until(func() -> bool: return main.paint.carried.size() == 1, 10.0), main.paint.carried.size())
	check("sees the other sit", await until(func() -> bool: return other().get("from", {}).get("state", "") == "sit", 30.0), other().get("from"))
	check("a taken chair is no seat", not main.wreck.vacant("r02.i06"), other().body.global_position)
	check("sees a chair break", await until(func() -> bool: return main.wreck.broken.has("r02.i06"), 20.0), main.wreck.broken)
	check("sees a bottle in the hand", await until(func() -> bool: return main.bottles.carried.size() == 1, 20.0), main.bottles.carried.size())
	check("sees it thrown and broken", await until(func() -> bool: return main.bottles.all[200].state == "broken", 20.0), main.bottles.all[200].state)
	check("hears Lena talk to the other", await until(func() -> bool: return main.folk.cast.lena.mouth.has_node("Speech"), 20.0), main.folk.cast.lena.told)
	check("knows the furballs, the open wall and the ball", await until(func() -> bool: return main.toys.value("furs") == 7 and main.toys.value("wall") == 1 and main.play.at.distance_to(Play.START) > 1.0, 30.0), [main.toys.value("furs"), main.play.at])
	check("sees the rod", await until(func() -> bool: return main.rods.carried.size() == 1, 20.0), main.rods.carried.size())
	check("sees it swing", await until(func() -> bool: return other().body.slashing > 0.0, 20.0), other().body.slashing)
	check("hears the radio", await until(func() -> bool: return main.toys.value("radio") == 2, 20.0), main.toys.value("radio"))
	check("sees the dance", await until(func() -> bool: return other().get("from", {}).get("state", "") == "dance", 20.0), other().get("from"))
	check("sees the other in the tunnel", await until(func() -> bool: return Under.below(other().body.global_position), 20.0), other().body.global_position)
	main.under.arrive(Under.PAD + Vector3(0.8, 0, 0), 0.0)
	check("sees the other in the cart", await until(func() -> bool: return main.under.cave.riders.size() == 1, 30.0), main.under.cave.riders)
	main.under.arrive(main.under.cave.cart.global_position + Vector3(-2.2, 0.05, 0.9), 0.0)
	await ticks(20)
	main.under.cave.board()
	check("takes another seat", main.under.cave.seat == 1, main.under.cave.seat)
	await ticks(60 * 2)
	check("both see the cart at the same place", main.crew.people.values()[0].body.global_position.distance_to(main.player.global_position) < 1.5, [main.under.cave.along, main.under.cave.pace])
	check("sees the other get off", await until(func() -> bool: return main.under.cave.riders.is_empty(), 20.0), main.under.cave.riders)
	main.under.cave.leave()
	check("sees a box instead of the other", await until(func() -> bool: return main.fair.hidden.size() == 1, 20.0), main.fair.hidden.size())
	check("sees the box come off", await until(func() -> bool: return main.fair.hidden.is_empty(), 20.0), main.fair.hidden.size())
	main.under.arrive(Under.PAD + Vector3(0.8, 0, 0), 0.0)
	check("is beamed up together with the other", await until(func() -> bool: return main.player.global_position.y > 10.0, 30.0), main.player.global_position)
	check("sees the other in the dunes", await until(func() -> bool: return Dunes.over_there(other().body.global_position), 20.0), other().body.global_position)
	main.dunes.travel(true)
	await ticks(60 * 4)
	check("meets the other there", main.player.global_position.distance_to(other().body.global_position) < 5.0, other().body.global_position)
