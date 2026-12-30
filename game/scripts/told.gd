extends "res://scripts/lamps.gd"


func run() -> void:
	await ticks(60)
	var tale: Tale = main.tale
	Voice.on = false
	for stop: Array in Tale.STOPS:
		for line: String in stop[2]:
			check("short enough to read: %s" % line.left(24), line.length() <= 100, line.length())
		tale.aim(stop[0])
		var clear: bool = main.player.cast(tale.goal, tale.goal.lerp(tale.at, 0.5 if stop[0] == "thing" else 0.8)).is_empty() or stop[0] in ["hall", "hall2", "roof", "end"]
		check("%s can be seen" % stop[0], clear and tale.goal.is_finite() and tale.goal.distance_to(tale.at) > 0.4, [tale.from.snappedf(0.1), tale.goal.snappedf(0.1), tale.at.snappedf(0.1), main.place_at(tale.goal)])
	main.settings.values.toured = false
	main.open_menu(true)
	main.hud.resumed.emit()
	await ticks(30)
	check("the first Play starts the tour", tale.playing and tale.eye.current and not main.hud.visible and main.player.held, tale.at_stop)
	for i in 6:
		tale.hurry = true
		await get_tree().create_timer(1.1).timeout
	check("space goes on", tale.at_stop != "hall" and tale.playing, tale.at_stop)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().create_timer(4.0).timeout
	check("Escape ends it", not tale.playing and main.hud.visible and main.player.camera.current and not main.hud.menu.visible, tale.at_stop)
	await ticks(5)
	check("and the player can move", not main.player.held, "")
	main.open_menu(true)
	main.hud.resumed.emit()
	await ticks(5)
	check("the next Play just plays", not tale.playing and not main.hud.menu.visible, "")
	main.hud.guided.emit()
	await ticks(5)
	check("the menu can show it again", tale.playing, "")
	print("TOLD %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)
