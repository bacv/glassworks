extends "res://scripts/gang.gd"


func wheel(at: Vector2, way := MOUSE_BUTTON_WHEEL_DOWN, times := 1) -> void:
	for i in times:
		for down: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = way
			event.pressed = down
			event.factor = 1.0
			event.position = at
			event.global_position = at
			get_viewport().push_input(event, true)
		await get_tree().process_frame


func fits(roll: ScrollContainer, last: Control) -> bool:
	return roll.get_global_rect().grow(1.0).encloses(last.get_global_rect())


func key(down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_V
	event.keycode = KEY_V
	event.pressed = down
	Input.parse_input_event(event)
	await get_tree().process_frame


func right(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = down
	get_viewport().push_input(event, true)
	await ticks(60)


func zooms() -> void:
	var player: Player = main.player
	main.settings.put("zoom", 0)
	player.place(Vector3(20, 0.1, 13), 0.0)
	await ticks(60)
	var wide := player.camera.fov
	var far := player.reach
	await right(true)
	var seen := player.camera.unproject_position(player.global_position + Vector3(0, 1.55, 0)) / get_viewport().get_visible_rect().size
	check("holding the right button zooms in", player.camera.fov < wide - 15.0 and player.reach < far - 1.5, [player.camera.fov, player.reach])
	check("the head is on the left and in the picture", seen.x > 0.1 and seen.x < 0.4 and seen.y > 0.2 and seen.y < 0.8 and player.body.visible, seen)
	await right(false)
	check("letting go zooms out again", absf(player.camera.fov - wide) < 0.5 and absf(player.reach - far) < 0.1, [player.camera.fov, player.reach])
	main.settings.put("zoom", 1)
	await right(true)
	await right(false)
	check("a click keeps the zoom if set so", player.zooming and player.zoom > 0.9, player.zoom)
	await right(true)
	await right(false)
	check("a second click ends it", not player.zooming and player.zoom < 0.1, player.zoom)
	await right(true)
	main.open_menu(true)
	await right(false)
	check("the menu ends the zoom", not player.zooming, "")
	await right(true)
	check("no zoom inside the menu", not player.zooming, "")
	main.open_menu(false)
	main.settings.put("zoom", 0)


func colours() -> void:
	main.paint.hold(Paint.WHEEL[0])
	var seen := {}
	for i in Paint.WHEEL.size():
		await key(true)
		await get_tree().create_timer(0.03, true, false, true).timeout
		await key(false)
		await get_tree().process_frame
		seen[main.paint.held] = true
	check("sixteen taps on V go through every colour", seen.size() == Paint.WHEEL.size() and main.paint.held == Paint.WHEEL[0], seen.size())
	await key(true)
	var since := Time.get_ticks_msec()
	while Time.get_ticks_msec() - since < 400:
		await get_tree().process_frame
	await key(false)
	await ticks(2)
	check("holding V keeps the colour", main.paint.held == Paint.WHEEL[0], main.paint.held)
	var pan := InputEventPanGesture.new()
	pan.delta = Vector2(0, 0.3)
	for i in 4:
		get_viewport().push_input(pan, true)
	await ticks(2)
	check("a short slide on the touchpad gives the next colour", main.paint.held == Paint.WHEEL[1], main.paint.held)
	main.paint.hold(-1)
	await key(true)
	await key(false)
	check("without a can V changes nothing", main.paint.held == -1, main.paint.held)


func run() -> void:
	await ticks(20)
	var hud: Hud = main.hud
	get_window().size = Vector2i(1280, 720)
	main.open_menu(true)
	for i in hud.pages.get_child_count():
		hud.show_page(i)
		await ticks(8)
		var called := hud.tabs[i].text
		var roll: ScrollContainer = hud.rolls[i]
		var body: Control = roll.get_child(0).get_child(0)
		var shown := body.get_children().filter(func(one: Node) -> bool: return one is Control and one.visible)
		var last: Control = shown[-1]
		check("%s: the menu stays on the screen %s" % [called, hud.menu.get_global_rect()], Rect2(0, 0, 1280, 720).encloses(hud.menu.get_global_rect()), "")
		check("%s: the page stays inside the menu" % called, roll.get_global_rect().end.y <= hud.menu.get_global_rect().end.y, "")
		var long := not fits(roll, last)
		print("     %s %s: %d of %d" % [called, "scrolls" if long else "fits", roll.size.y, body.size.y])
		await wheel(roll.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN, 40 + int(body.size.y / 25.0))
		await ticks(4)
		check("%s: the wheel reaches the last line" % called, fits(roll, last), "")
		await wheel(roll.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_UP, 40 + int(body.size.y / 25.0))
		await ticks(4)
		check("%s: and back to the top" % called, roll.scroll_vertical == 0, "")
	hud.show_page(2)
	await ticks(8)
	var bar: HSlider = hud.controls.size
	hud.rolls[2].ensure_control_visible(bar)
	await ticks(4)
	var before: float = bar.value
	var was: int = hud.rolls[2].scroll_vertical
	await wheel(bar.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_UP if was > 0 else MOUSE_BUTTON_WHEEL_DOWN, 1)
	await ticks(4)
	check("the wheel over a slider leaves the setting alone", is_equal_approx(bar.value, before), "")
	check("and scrolls the page", hud.rolls[2].scroll_vertical != was, "")
	hud.show_page(2)
	await ticks(4)
	var pan := InputEventPanGesture.new()
	pan.position = hud.rolls[2].get_global_rect().get_center()
	pan.delta = Vector2(0, 2)
	for i in 30:
		get_viewport().push_input(pan, true)
	await ticks(4)
	check("the touchpad scrolls a page too", hud.rolls[2].scroll_vertical > 0, hud.rolls[2].scroll_vertical)
	main.open_menu(false)
	await colours()
	await zooms()
	for id: String in Quests.ALL:
		main.quests.known[id] = 3
	main.open_notebook(true)
	hud.journal.turn_to(4)
	await ticks(8)
	var notes: ScrollContainer = hud.journal.roll
	await wheel(notes.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN, 160)
	await ticks(4)
	check("the notebook scrolls to its last lamp", notes.scroll_vertical > 200 and fits(notes, hud.journal.body.get_child(-1)), "")
	hud.journal.turn_to(0)
	await ticks(4)
	check("another page starts at its top", notes.scroll_vertical == 0, "")
	hud.journal.turn_to(1)
	await ticks(8)
	var pick: OptionButton = hud.journal.body.find_children("*", "OptionButton", true, false)[1]
	pick.show_popup()
	await ticks(8)
	var popup := pick.get_popup()
	check("a long list stays on the screen: %d choices, %d high" % [popup.item_count, popup.size.y], popup.position.y >= 0 and popup.position.y + popup.size.y <= 720, "")
	popup.hide()
	main.open_notebook(false)
	var party: Party = main.party
	for i in 9:
		party.seen["g%d" % i] = {"mode": "hide", "phase": "gather", "host": O, "who": {O: {"role": "hide", "out": false}}, "at": Vector3.ZERO, "left": 0.0, "win": ""}
	party.set_physics_process(false)
	party.open(true)
	await ticks(10)
	check("many games stay on the screen %s" % party.panel.get_global_rect(), Rect2(0, 0, 1280, 720).encloses(party.panel.get_global_rect()), "")
	await wheel(party.roll.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN, 90)
	await ticks(4)
	check("and the wheel reaches the button Close", fits(party.roll, party.rows.get_child(-1)), "")
	party.seen.clear()
	await ticks(10)
	check("with few games the panel is small again: %d" % party.panel.size.y, party.panel.size.y < 520.0, "")
	var items: Array = main.hunt.world.items
	main.on_message({"t": "verdict", "who": "Ada", "mine": true, "found": true, "place": 1, "item": items[0].hash, "prize": null})
	check("the first treasure counts as 1 of 13", main.hud.banner.get_child(1).text == "You found the treasure of the five locks first.\nYou have found 1 of 13 treasures.", main.hud.banner.get_child(1).text)
	main.on_message({"t": "verdict", "who": "Ada", "mine": true, "found": true, "place": 3, "item": items[1].hash, "prize": 4})
	check("the second as 2 of 13", main.hud.banner.get_child(1).text == "You found treasure no. 4, after 2 others.\nYou have found 2 of 13 treasures.", main.hud.banner.get_child(1).text)
	main.on_message({"t": "verdict", "who": "Ben", "mine": false, "found": true, "place": 1, "item": null, "prize": 7})
	check("somebody else's find shows no score", main.hud.banner.get_child(0).text == "A treasure was found" and main.hud.banner.get_child(1).text == "Ben found treasure no. 7 first.", main.hud.banner.get_child(1).text)
	print("SCROLLS ", "OK" if failures == 0 else "FAILED")
	get_tree().quit(1 if failures else 0)
