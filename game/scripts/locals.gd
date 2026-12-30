extends "res://scripts/lamps.gd"


func run() -> void:
	var folk: Folk = main.folk
	var player: Player = main.player
	await ticks(60)
	main.open_menu(false)
	check("fifteen people live here", folk.cast.size() == 15, folk.cast.keys())
	for id: String in folk.cast:
		var about: Dictionary = folk.cast[id].about
		var all: Array = about.lines + about.after + about.get("then", []) + about.get("where", []) + [about.get("hail", "")]
		check("%s: every line fits the bubble" % id, all.all(func(text: String) -> bool: return Speech.clean(text) == text and text.length() <= Speech.LONGEST), all.size())
	check("the mustache kneels upstairs", folk.cast.mustache.about.state == "inspect" and folk.cast.mustache.form.global_position.y > 3.0, folk.cast.mustache.form.global_position)
	check("the base node is right below him", Vector2(Power.BOXES[2][0].x, Power.BOXES[2][0].z).distance_to(Vector2(folk.cast.mustache.form.position.x, folk.cast.mustache.form.position.z)) < 4.0 and Power.BOXES[2][0].y < 1.0, Power.BOXES[2][0])
	var guests := ["specs", "types", "zones", "cucumber", "review", "sorcerer", "redhat", "reader", "chair"]
	for id: String in ["mustache", "bald", "quiff"] + guests:
		var one: Dictionary = folk.cast[id]
		var way: Vector3 = one.form.global_basis.z.normalized()
		var spot: Vector3 = one.form.global_position + way * (1.55 if id in ["mustache", "zones"] else 1.35)
		if id in ["types", "cucumber"]:
			way = -one.form.global_basis.x.normalized() if id == "cucumber" else -one.form.global_basis.z.normalized()
			spot = one.form.global_position + way * 1.2
		check("%s can be reached" % id, reachable(spot + Vector3(0, 0.6, 0)), spot)
		player.place(spot + Vector3(0, 0.15, 0), atan2(way.x, way.z))
		player.pitch = -0.1
		await ticks(50)
		if one.about.has("hail"):
			check("%s calls out first" % id, one.hailed and one.mouth.has_node("Speech") and one.told == 0, one.told)
		for turn in 5:
			player.face(folk.head(id) - Vector3(0, 0.2, 0))
			await ticks(1)
		var offered: String = folk.offer(Sight.of(player)).get("text", "")
		check("one can talk to %s" % id, offered == "Talk to %s" % one.about.name, offered)
		Speech.of(one.mouth, id).hush()
		Speech.of(one.mouth, id).voice.busy = false
		folk.talk(id)
		check("%s answers" % id, one.told == 1, one.told)
	for id: String in ["bald", "quiff"]:
		var form: Body = folk.cast[id].form
		form.talking = 0.0
		player.place(form.global_position + form.global_basis.z * 1.9 + Vector3(0, 0.1, 0), form.rotation.y)
		await ticks(90)
		form.talking = 0.0
		await ticks(40)
		for called: String in ["LeftHand", "RightHand"]:
			var hand: Vector3 = form.figure.bones.global_transform * form.figure.bones.get_bone_global_pose(form.figure.at[called]).origin
			check("%s types with the %s" % [id, called], hand.distance_to(form.lap.global_position) < 0.20, hand - form.lap.global_position)
	for id: String in guests:
		var o: Vector3 = folk.cast[id].form.global_position
		var close: Array = main.toys.spots.filter(func(one: Dictionary) -> bool:
			var p: Vector3 = main.toys.place(one)
			return p.is_finite() and p.distance_to(o + Vector3(0, 0.9, 0)) < 1.2)
		check("%s stands in nobody's way" % id, close.is_empty(), close.size())
	var her: Vector3 = main.guests.cat.global_position
	check("Bagira sits up high", her.y > 1.5 and reachable(her + Vector3(0, 0.2, 0)), her)
	for id: String in ["zones", "mustache"]:
		var form: Body = folk.cast[id].form
		player.place(form.global_position + form.global_basis.z * 1.9 + Vector3(0, 0.1, 0), form.rotation.y)
		await ticks(120)
		var tallest := 0.0
		for i in 40:
			await ticks(15)
			tallest = maxf(tallest, form.figure.bones.get_bone_global_pose(form.figure.at.Hips).origin.y)
		check("%s stays on his knees" % id, tallest < 0.75, tallest)
	player.place(folk.cast.zones.form.global_position + folk.cast.zones.form.global_basis.z * 2.2 + Vector3(0, 0.1, 0), 0.0)
	await ticks(10)
	var bead: Vector3 = main.guests.beads[0][0].position
	await ticks(20)
	check("messages run along the channels", main.guests.channels.size() == 4 and bead.distance_to(main.guests.beads[0][0].position) > 0.02, main.guests.beads.size())
	check("the database has rows", main.guests.rows.size() == 21, main.guests.rows.size())
	main.guests.printing = 50.0
	main.guests.fabricate(0.0)
	var half: int = main.guests.layers.filter(func(one: Node3D) -> bool: return one.visible).size()
	check("a hat grows on the printer", half > 8 and half < Guests.LAYERS, half)
	check("the reader misses her", folk.line("reader", folk.cast.reader.told).length() > 0 and not folk.turned("reader"), "")
	var before: Vector3 = her
	main.guests.tell_her()
	check("she goes home", main.guests.home and main.guests.cat.global_position.distance_to(folk.cast.reader.form.global_position) < 1.5 and main.guests.cat.global_position.distance_to(before) > 5.0, main.guests.cat.global_position)
	folk.cast.reader.mouth.get_node("Speech").hush()
	folk.cast.reader.mouth.get_node("Speech").voice.busy = false
	var told: int = folk.cast.reader.told
	folk.talk("reader")
	check("and the reader is happy", folk.cast.reader.later == 1 and folk.line("reader", Folk.THEN).begins_with("You found her"), folk.cast.reader.later)
	check("she stays five minutes", main.guests.gone_in > 299.0, main.guests.gone_in)
	main.guests.gone_in = 0.01
	await ticks(3)
	check("then she slips out to another place", not main.guests.home and main.guests.rounds == 1 and main.guests.perch != 0, main.guests.perch)
	check("and there is a hint for every place", folk.cast.reader.about.where.size() == Guests.PERCHES.size(), folk.cast.reader.about.where.size())
	folk.cast.reader.mouth.get_node("Speech").hush()
	folk.cast.reader.mouth.get_node("Speech").voice.busy = false
	folk.talk("reader")
	check("the reader knows where", folk.cast.reader.mouth.get_node("Speech").voice.queue.any(func(one: Dictionary) -> bool: return one.text in folk.line("reader", Folk.WHERE + main.guests.perch)) and folk.cast.reader.told == told, folk.cast.reader.told)
	for i in Guests.PERCHES.size():
		main.guests.home = false
		main.guests.perch = i
		main.guests.settle()
		await ticks(2)
		var c: Vector3 = main.guests.cat.global_position
		check("place %d is real and can be reached" % i, absf(c.y - Guests.PERCHES[i][0].y) < 0.05 and reachable(c + Vector3(0, 0.2, 0)) and main.place_at(c) in folk.line("reader", Folk.WHERE + i), [c, main.place_at(c)])
	check("the mustache does not care", not folk.turned("mustache"), "")
	check("he waits for the base node", not main.makers.running and folk.line("mustache", 4).contains("Blockchain box"), "")
	main.power.put("on_2", 1)
	await ticks(5)
	folk.cast.mustache.mouth.get_node("Speech").hush()
	folk.cast.mustache.mouth.get_node("Speech").voice.busy = false
	folk.talk("mustache")
	check("with power he syncs", main.makers.running and folk.cast.mustache.later == 1 and folk.line("mustache", Folk.THEN).begins_with("It hums"), folk.cast.mustache.later)
	check("others hear the same line", folk.line("mustache", Folk.THEN + 6) == folk.line("mustache", Folk.THEN), "")
	main.power.put_back()
	await ticks(5)
	check("and waits again when it is gone", not main.makers.running, "")
	print("LOCALS %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)
