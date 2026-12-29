extends "res://scripts/lamps.gd"


func run() -> void:
	var folk: Folk = main.folk
	var player: Player = main.player
	await ticks(60)
	main.open_menu(false)
	check("six people live here", folk.cast.size() == 6, folk.cast.keys())
	for id: String in folk.cast:
		var about: Dictionary = folk.cast[id].about
		var all: Array = about.lines + about.after + about.get("then", []) + [about.get("hail", "")]
		check("%s: every line fits the bubble" % id, all.all(func(text: String) -> bool: return Speech.clean(text) == text and text.length() <= Speech.LONGEST), all.size())
	check("the mustache kneels upstairs", folk.cast.mustache.about.state == "inspect" and folk.cast.mustache.form.global_position.y > 3.0, folk.cast.mustache.form.global_position)
	check("the base node is right below him", Vector2(Power.BOXES[2][0].x, Power.BOXES[2][0].z).distance_to(Vector2(folk.cast.mustache.form.position.x, folk.cast.mustache.form.position.z)) < 4.0 and Power.BOXES[2][0].y < 1.0, Power.BOXES[2][0])
	for id: String in ["mustache", "bald", "quiff"]:
		var one: Dictionary = folk.cast[id]
		var way: Vector3 = one.form.global_basis.z.normalized()
		var spot: Vector3 = one.form.global_position + way * (1.55 if id == "mustache" else 1.35)
		check("%s can be reached" % id, reachable(spot + Vector3(0, 0.6, 0)), spot)
		player.place(spot + Vector3(0, 0.15, 0), atan2(way.x, way.z))
		player.pitch = -0.1
		await ticks(50)
		if one.about.has("hail"):
			check("%s calls out first" % id, one.hailed and one.mouth.has_node("Speech") and one.told == 0, one.told)
		player.camera.look_at(folk.head(id))
		check("one can talk to %s" % id, folk.offer().get("text", "") == "Talk to %s" % one.about.name, folk.offer().get("text"))
		Speech.of(one.mouth, id).shine = 0.0
		folk.talk(id)
		check("%s answers" % id, one.told == 1, one.told)
	for id: String in ["bald", "quiff"]:
		var form: Body = folk.cast[id].form
		form.talking = 0.0
		player.camera.global_position = form.global_position + Vector3(0, 1.4, 2.0)
		await ticks(60)
		for called: String in ["LeftHand", "RightHand"]:
			var hand: Vector3 = form.figure.bones.global_transform * form.figure.bones.get_bone_global_pose(form.figure.at[called]).origin
			check("%s types with the %s" % [id, called], hand.distance_to(form.lap.global_position) < 0.20, hand - form.lap.global_position)
	check("he waits for the base node", not main.makers.running and folk.line("mustache", 4).contains("Blockchain box"), "")
	main.power.put("on_2", 1)
	await ticks(5)
	folk.cast.mustache.mouth.get_node("Speech").shine = 0.0
	folk.talk("mustache")
	check("with power he syncs", main.makers.running and folk.cast.mustache.later == 1 and folk.line("mustache", Folk.THEN).begins_with("It hums"), folk.cast.mustache.later)
	check("others hear the same line", folk.line("mustache", Folk.THEN + 6) == folk.line("mustache", Folk.THEN), "")
	main.power.put_back()
	await ticks(5)
	check("and waits again when it is gone", not main.makers.running, "")
	print("LOCALS %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)
