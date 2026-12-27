extends "res://scripts/acts.gd"


class Wire:
	extends Link
	var sent: Array = []

	func _init() -> void:
		super(0)
		greeted = true

	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func send(message: Dictionary) -> void:
		sent.append(message)


func run() -> void:
	await ticks(20)
	if main.argument("pics"):
		await pictures(main.argument("pics"))
		return
	var wire := Wire.new()
	add_child(wire)
	main.link = wire
	var paint: Paint = main.paint
	check("spray gets wider and thinner with distance", Paint.breadth(4.0) > Paint.breadth(0.8) * 3.0 and Paint.strength(Paint.breadth(4.0)) < Paint.strength(Paint.breadth(0.8)) * 0.5, [Paint.breadth(0.8), Paint.breadth(4.0), Paint.strength(Paint.breadth(4.0))])
	paint.held = 1
	for i in 40:
		paint.dab(Vector3(3.0 + i * 0.06, 1.5, -9.99), Vector3.BACK, 4.5)
	paint.finish()
	var raw: Dictionary = paint.pieces.values()[-1].raw
	check("the width travels with the stroke", raw.w.size() * 2 == raw.p.size() and raw.w[0] > 100, raw.w)
	var old: Dictionary = raw.duplicate(true)
	old.erase("w")
	check("strokes of older versions still count", paint.sound(old), old.keys())
	for bad: Variant in ["x", [1], [900], raw.w.map(func(_v: int) -> int: return 9000)]:
		var wrong: Dictionary = raw.duplicate(true)
		wrong.w = bad
		check("a wrong width is refused", not paint.sound(wrong), str(bad).left(40))
	paint.held = -1
	var jogger: Jogger = main.jogger
	var held := 0
	for i in 200:
		var x := lerpf(Jogger.FROM, Jogger.TO, i / 199.0)
		var ground: Dictionary = main.player.cast(Vector3(x, 1.3, Jogger.LANE), Vector3(x, -1.5, Jogger.LANE))
		if ground.is_empty() or not [0.0, 1.0, -1.0, 2.0].any(func(option: float) -> bool: return jogger.clear(x, 1.0, option * Jogger.ASIDE)):
			held += 1
			print("in the way at ", x)
	check("nothing stands in the jogger's way", held == 0, held)
	check("she comes and goes", Jogger.at_time(Jogger.EVERY * 5.0 + 10.0)[1] == 10.0 * Jogger.PACE and Jogger.at_time(Jogger.EVERY * 6.0 - 5.0)[1] < 0.0, Jogger.EVERY)
	await stand(Vector3(0.0, 0.1, Jogger.LANE), 0.0)
	jogger.forced = 40.0
	await ticks(60)
	check("she runs along the tracks", jogger.form != null and jogger.form.jiggle != null, jogger.along)
	var close := INF
	for i in 60 * 14:
		await get_tree().physics_frame
		if jogger.form:
			close = minf(close, Vector2(jogger.form.position.x - main.player.global_position.x, jogger.form.position.z - main.player.global_position.z).length())
		if i == 60 * 5:
			main.wave()
	check("she runs round a player", close > 0.5 and close < 2.0, close)
	check("she says something", jogger.said and jogger.pushed, jogger.pushed)
	jogger.forced = 500.0
	await ticks(5)
	check("she is gone afterwards", jogger.form == null, jogger.along)
	jogger.forced = -1.0
	var birds: Birds = main.birds
	check("pigeons sit in the yard", birds.all.size() >= 24, birds.all.size())
	await stand(Birds.FLOCKS[0] + Vector3(0.5, 0.1, 0.5), 0.0)
	await ticks(60 * 6)
	check("they fly away", birds.all.filter(func(one: Dictionary) -> bool: return one.flock == 0 and one.state == "gone").size() == Birds.MANY, birds.all[0].state)
	await stand(Vector3(7.5, 0.1, 0.4), 0.0)
	await ticks(60 * 40)
	check("they come back", birds.all[0].state == "ground" and birds.all[0].node.position.distance_to(birds.all[0].home) < 1.1, birds.all[0].state)
	var bell: Bell = main.bell
	await stand(Vector3(-30.4, 27.6, -45.4), 0.0)
	check("the belfry has room for the player", main.player.global_position.y > 27.0, main.player.global_position)
	check("the bell can be rung by hand", bell.offer().get("text", "") == "Ring the bell", main.player.global_position)
	var from := Bell.AT + Vector3(1.6, -1.2, 1.4)
	main.stones.throw(from, Bell.AT - Vector3(0, 0.3, 0), true)
	await ticks(60)
	check("a stone rings the bell", bell.rung == 1, bell.rung)
	await ticks(120)
	main.stones.hear({"k": "bell"}, "x")
	check("the others hear it", bell.rung == 2, bell.rung)
	main.wreck.smash(main.wreck.chairs.keys()[3], Vector3.BACK, true)
	var id: int = main.bottles.all.keys()[5]
	main.bottles.shatter(id, main.bottles.all[id].box.get_center(), Vector3.BACK, true)
	await ticks(240)
	var counted := {}
	for one: Dictionary in wire.sent:
		if one.t == "count":
			counted[one.stat] = counted.get(one.stat, 0) + one.n
		elif one.t == "mark":
			counted[one.stat] = counted.get(one.stat, 0) + 1
	check("everything is counted", ["painted", "waves", "jogger", "birds", "bell", "chairs", "glass", "places"].all(func(stat: String) -> bool: return counted.get(stat, 0) > 0), counted)
	var before: int = counted.get("glass", 0)
	main.stones.hear({"k": "bottle", "do": "hit", "id": main.bottles.all.keys()[60], "at": main.stones.cut(main.bottles.all[main.bottles.all.keys()[60]].box.get_center()), "speed": [0, 0, 5]}, "x")
	await ticks(150)
	var glass := 0
	for one: Dictionary in wire.sent:
		glass += one.n if one.t == "count" and one.stat == "glass" else 0
	check("glass broken by somebody else is not mine", glass == before, [before, glass])
	main.on_message({"t": "feat", "id": "oops", "name": "Oops", "text": "Break your first piece of glass"})
	check("an achievement is shown", "Oops" in main.hud.toast.text and main.stones.news.any(func(one: Dictionary) -> bool: return one.k == "feat"), main.hud.toast.text)
	print("FUN %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)


func pictures(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	main.open_menu(false)
	var wall: Dictionary = main.player.cast(Vector3(8.0, 0.8, 15.0), Vector3(8.0, 0.8, 4.0))
	var z: float = wall.position.z + 0.01
	await stand(Vector3(4.0, 0.1, 18.0), 0.0)
	for row in 4:
		main.paint.held = [0, 3, 1, 2][row]
		for i in 40:
			main.paint.dab(Vector3(7.2 + i * 0.045, 1.05 - row * 0.27 + 0.03 * sin(i * 0.4), z), Vector3.BACK, [0.8, 2.0, 3.4, 5.2][row])
		main.paint.finish()
	main.paint.held = -1
	await shot(folder, "spray", Vector3(8.0, 0.8, z + 1.7), Vector3(8.0, 0.65, z))
	await stand(Vector3(2.0, 0.1, 20.6), 0.0)
	main.jogger.forced = 61.0
	await ticks(30)
	var at: Vector3 = main.jogger.form.position
	await shot(folder, "jogger", at + Vector3(4.6, 1.5, 1.9), at + Vector3(1.2, 1.0, 0))
	main.jogger.forced = -1.0
	await shot(folder, "birds", Birds.FLOCKS[4] + Vector3(2.2, 0.9, 1.3), Birds.FLOCKS[4] + Vector3(0, 0.1, 0))
	get_tree().quit()
