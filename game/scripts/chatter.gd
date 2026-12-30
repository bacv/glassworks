extends Node

const NAMES := ["Ada", "Bruno", "Clara"]

var main: Node3D
var failures := 0


func _ready() -> void:
	main.player.driven = true
	run.call_deferred()


func check(what: String, ok: bool, detail: Variant) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, detail])
	if not ok:
		failures += 1


class Wire extends Link:
	var sent: Array = []

	func _ready() -> void:
		set_process(false)

	func send(message: Dictionary) -> void:
		sent.append(message)


func tops(who: Speech) -> Array:
	return who.notes.map(func(one: Speech.Bubble) -> float: return one.paper.position.y)


func manners(who: Speech) -> void:
	var player: Player = main.player
	var camera := get_viewport().get_camera_3d()
	who.top_level = true
	var ahead := -camera.global_basis.z * Vector3(1, 0, 1)
	who.say("A short one")
	who.say("And then a clearly longer one")
	await get_tree().create_timer(1.5).timeout
	for way: float in [1.0, -1.0]:
		who.global_position = player.global_position + ahead.normalized() * 4.0 + camera.global_basis.x * way * 2.2
		await get_tree().create_timer(0.6).timeout
		var x := camera.unproject_position(who.crown(camera)).x
		var box: Rect2 = who.paper.get_rect()
		var side_word := "right" if way > 0.0 else "left"
		check("somebody on the %s is aligned to the %s" % [side_word, side_word], who.side == -way, who.side)
		var whole := box
		var level := true
		for note in who.notes:
			var part: Rect2 = note.paper.get_rect()
			whole = whole.merge(part)
			level = level and (absf(part.end.x - box.end.x) < 1.5 if way > 0.0 else absf(part.position.x - box.position.x) < 1.5)
		check("the stack on the %s is centred above the head" % side_word, absf(whole.get_center().x - x) < 3.0, [whole, x])
		check("and its bubbles keep one edge, %s" % side_word, level and who.notes.size() > 1 and who.notes[0].full != who.notes[-1].full, who.notes.map(func(n: Speech.Bubble) -> Rect2: return n.paper.get_rect()))
	Speech.of(player.body, main.me).say("My own words")
	for way: float in [1.0, -1.0]:
		who.global_position = player.global_position + ahead.normalized() * 4.0 + camera.global_basis.x * way * 2.2
		await get_tree().create_timer(0.6).timeout
		var mine := Speech.of(player.body, main.me)
		check("mine opens towards them, %s" % ("right" if way > 0.0 else "left"), mine.side == way and mine.side == -who.side, [mine.side, who.side])
	Speech.of(player.body, main.me).notes[-1].left = 0.0
	var tag: Label3D = main.crew.people.id2.tag
	who.top_level = false
	who.position = Vector3.ZERO
	await get_tree().create_timer(0.6).timeout
	var name_top := camera.unproject_position(tag.global_position + camera.global_basis.y * (tag.font.get_height(tag.font_size) / 2.0) * tag.pixel_size).y
	check("the name stays readable below the bubble", who.paper.get_rect().end.y <= name_top + 1.0, [who.paper.get_rect().end.y, name_top])
	who.top_level = true
	var long := "This is a longer message, so it needs more than one line, and the box should follow it."
	who.say(long)
	var wide := []
	var tall := []
	var cut := 0
	for i in 26:
		await get_tree().create_timer(0.1).timeout
		wide.append(roundi(who.paper.size.x))
		tall.append(roundi(who.paper.size.y))
		var letters: Label = who.notes[-1].words
		if letters.visible_characters > 0 and Speech.measure(letters.text.left(letters.visible_characters)).x > letters.size.x + 1.5:
			cut += 1
	check("the box starts small and grows with the words", wide[0] < 150 and wide[-1] > 250 and tall[0] < tall[-1], [wide, tall])
	check("no letter is cut while it grows", cut == 0, cut)
	check("it ends as wide as its text", absf(wide[-1] - who.notes[-1].full - 22.0) < 2.0 and who.words.text.replace("\n", " ") == long, [wide[-1], who.notes[-1].full])
	var seen := []
	for far: float in [3.0, 10.0, 17.0, 24.0, 31.0]:
		who.global_position = player.global_position + ahead.normalized() * far
		await get_tree().process_frame
		await get_tree().process_frame
		seen.append(snappedf(who.paper.modulate.a, 0.01))
	check("far bubbles fade, faster the farther", seen[0] > 0.98 and seen[0] - seen[1] < seen[1] - seen[2] and seen[1] - seen[2] < seen[2] - seen[3] and seen[2] - seen[3] < seen[3] - seen[4], seen)
	who.global_position = player.global_position + ahead.normalized() * 60.0
	await get_tree().create_timer(0.3).timeout
	var gone := not who.paper.visible
	who.global_position = player.global_position + ahead.normalized() * 3.0
	await get_tree().create_timer(0.3).timeout
	check("coming back makes them clear again", gone and who.paper.visible and who.paper.modulate.a > 0.98, who.paper.modulate.a)
	var crate := StaticBody3D.new()
	var form := CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	form.shape.size = Vector3.ONE * 0.7
	crate.add_child(form)
	main.add_child(crate)
	crate.global_position = camera.global_position.lerp(who.voice.global_position, 0.6)
	await get_tree().create_timer(1.0).timeout
	check("a box in between does not dim a near bubble", Ears.behind_wall(who, who.voice.global_position) and who.paper.modulate.a > 0.98, [who.paper.modulate.a, Ears.behind_wall(who, who.voice.global_position)])
	crate.queue_free()
	who.top_level = false
	who.position = Vector3.ZERO


func circle(who: Speech) -> void:
	var player: Player = main.player
	var camera := get_viewport().get_camera_3d()
	var front := (-camera.global_basis.z).slide(Vector3.UP).normalized()
	check("the test looks along the view", front.dot(camera.global_position - player.global_position) < 0.0, front)
	who.say("I stay where I am while you walk past me")
	await get_tree().create_timer(1.5).timeout
	for wide: float in [0.8, 1.6, 4.0]:
		var wrong := []
		var jump := 0.0
		var last := INF
		var shows := 0
		keep()
		for i in 121:
			var way := front.rotated(Vector3.UP, i * TAU / 120.0)
			who.global_position = player.global_position + way * wide
			await get_tree().process_frame
			await get_tree().process_frame
			var ahead := way.dot(front) * wide
			var visible := who.paper.visible
			if visible and ahead < -0.3 or not visible and way.dot(front) > 0.75:
				wrong.append([i, snappedf(ahead, 0.01), visible])
			if visible:
				shows += 1
				var x := who.paper.position.x + who.paper.size.x / 2.0
				if last != INF:
					jump = maxf(jump, absf(x - last))
				last = x
			else:
				last = INF
		check("bubbles behind my back stay hidden, %.1f m" % wide, wrong.is_empty() and shows > 30 and shows < 90, [wrong.slice(0, 6), shows])
		check("and they never jump across, %.1f m" % wide, jump < 260.0, jump)


func stacks(ada: Speech, bruno: Speech, clara: Speech) -> void:
	check("people have dark tints of their own", ada.tint != bruno.tint and bruno.tint != clara.tint and [ada, bruno, clara].all(func(one: Speech) -> bool: return one.tint.get_luminance() < 0.3), [ada.tint, bruno.tint, clara.tint])
	var many := {}
	for i in 40:
		many[Speech.shade("player%d" % i)] = true
	check("forty names give many tints", many.size() > 18, many.size())
	for one: Speech in [ada, bruno, clara]:
		for note in one.notes:
			note.left = 0.0
	await get_tree().create_timer(0.3).timeout
	check("old bubbles go when their time is over", not ada.talking and not bruno.talking and not clara.talking, [ada.notes.size(), bruno.notes.size()])
	Voice.on = false
	for text: String in ["First words of mine", "Second words of mine", "Third words of mine"]:
		ada.say(text)
	await get_tree().create_timer(1.6).timeout
	keep()
	var y := tops(ada)
	check("three messages stand above each other, the newest lowest", y.size() == 3 and y[0] < y[1] and y[1] < y[2] and ada.notes[2].text.begins_with("Third"), y)
	check("each keeps its own words", ada.notes.map(func(one: Speech.Bubble) -> String: return one.words.text) == ["First words of mine", "Second words of mine", "Third words of mine"], "")
	bruno.top_level = true
	bruno.global_position = ada.global_position + Vector3(0.1, 0, 0)
	bruno.say("Newer words of somebody else")
	await get_tree().create_timer(1.6).timeout
	keep()
	var low: float = bruno.notes[-1].paper.position.y
	check("where two people meet, the newest is at the bottom", tops(ada).all(func(one: float) -> bool: return one < low), [tops(ada), low])
	bruno.top_level = false
	bruno.position = Vector3.ZERO
	await get_tree().create_timer(1.2).timeout
	keep()
	var camera := get_viewport().get_camera_3d()
	var foot := camera.unproject_position(clara.crown(camera))
	clara.say("Alone")
	await get_tree().create_timer(1.0).timeout
	foot = camera.unproject_position(clara.crown(camera))
	var box := clara.notes[-1].paper.get_rect()
	check("alone, a bubble stays above its own head", absf(box.end.y - foot.y) < 14.0 and box.grow(16.0).has_point(foot), [box, foot])
	await manners(clara)
	check("a bubble stays thirty seconds", Bubbles.stay == 30.0 and clara.notes[-1].left > 20.0, clara.notes[-1].left)
	clara.top_level = true
	await circle(clara)
	clara.top_level = false
	clara.position = Vector3.ZERO
	main.settings.put("bubbles", 0)
	check("the menu changes it", Bubbles.stay == 5.0, Bubbles.stay)
	main.settings.put("bubbles", 3)
	for i in Speech.MOST + 3:
		clara.say("Line %d" % i)
	check("one person never has more than six", clara.notes.size() == Speech.MOST, clara.notes.size())
	clara.voice.queue.clear()
	for one: Speech in [ada, bruno, clara]:
		for note in one.notes:
			note.left = 0.0
	Voice.on = true
	main.hud.toast_left = 0.0
	main.hud.later.clear()
	main.hud.add_line("", "Ada is in the factory", false)
	main.hud.add_line("", "Something you must know")
	await get_tree().create_timer(0.3).timeout
	check("news that matter still show on their own", "must know" in main.hud.toast.text and main.hud.later.is_empty(), main.hud.toast.text)
	check("bubbles know where the instruments are", Bubbles.blocked.size() >= 4 and Bubbles.blocked.has(main.hud.compass.get_global_rect()), Bubbles.blocked.size())
	await get_tree().create_timer(0.4).timeout
	clara.voice.queue.clear()
	clara.pending.append("Soon to be heard")
	clara.voice.queue.append({"text": "Soon to be heard", "part": "Soon to be heard", "from": 0.0, "to": 1.0, "aloud": true, "state": "asked"})
	await get_tree().create_timer(0.3).timeout
	check("three dots float until the voice begins", clara.dots != null and clara.dots.paper.visible and clara.notes.is_empty(), [clara.dots, clara.notes.size()])
	clara.voice.queue.clear()
	clara.show_words("Soon to be heard", 1.0, 0.0, 1.0)
	await get_tree().create_timer(0.3).timeout
	check("then the words take their place", clara.dots == null and clara.notes.size() == 1, clara.notes.size())
	var whole := "I test things. All day long, really, and nobody ever asks me why I do it! Do you want to see it? Good."
	var parts := Speech.split(whole)
	check("long speech becomes several bubbles", parts.size() == 3 and " ".join(parts) == whole and Array(parts).all(func(one: String) -> bool: return one.length() <= Speech.CHAT), parts)
	var pitch: float = main.player.pitch
	for tilt: float in [-0.5, -0.3, 0.0]:
		main.player.pitch = tilt
		await get_tree().create_timer(0.7).timeout
		keep()
		var note := clara.notes[-1].paper
		check("the newest bubble keeps clear of the instruments at %.1f" % tilt, not note.visible or Bubbles.blocked.all(func(one: Rect2) -> bool: return not one.intersects(note.get_rect().grow(-1))), note.get_rect())
	main.player.pitch = pitch
	check("names and bubbles use the pixel letters", clara.words.get_theme_font("font") == Lcd.words, "")
	main.hud.add_line("Ada", "In the list")
	check("the list is hidden while you play", not main.hud.log_box.visible, "")
	main.hud.open_chat()
	check("T shows it, with ninety letters to write", main.hud.log_box.visible and main.hud.entry.visible and main.hud.entry.max_length == 90, main.hud.entry.max_length)
	for i in 40:
		main.hud.add_line("Ada" if i % 2 else "Bruno", "Line number %d" % i)
	await get_tree().create_timer(0.4).timeout
	check("the list keeps every message and shows the last", main.hud.log_box.get_child_count() > 40 and main.hud.scroll.scroll_vertical > 0, main.hud.log_box.get_child_count())
	check("each person has a colour", Speech.pastel("Ada") != Speech.pastel("Bruno") and Speech.pastel("Ada").s < 0.36, Speech.pastel("Ada"))
	main.hud.close_chat()
	check("and it goes again", not main.hud.log_box.visible, "")
	await get_tree().create_timer(3.0).timeout


func claims() -> void:
	var wire := Wire.new(0)
	main.add_child(wire)
	main.link = wire
	var id: String = main.hunt.by_id.keys().filter(func(one: String) -> bool: return ".i" in one)[0]
	main.hunt.results[id] = "worked"
	var asks := {
		"start the blockchain module": {"error": "the blockchain module does not answer: get_cryptarchia_info timeout"},
		"catching up": {"error": "the blockchain node is still syncing"},
		"no wallet": {"error": "the node has no wallet"},
		"wallet is empty": {"balance": 0, "limit": 10000, "last": null},
	}
	for words: String in asks:
		wire.sent = []
		main.claim([id])
		main.on_message(asks[words].merged({"t": "wallet"}))
		main.on_message({"t": "wallet", "balance": 50000, "limit": 10000, "last": null})
		check("no claim, but the hint \"%s\"" % words, words in main.hud.toast.text and wire.sent.map(func(one: Dictionary) -> String: return one.t) == ["wallet"], main.hud.toast.text)
	var ready := {"t": "wallet", "balance": 1250000, "limit": 50000, "last": 16476}
	var paid := func() -> int: return wire.sent.filter(func(one: Dictionary) -> bool: return one.t == "claim").size()
	wire.sent = []
	main.claim([id])
	main.on_message(ready)
	check("the price is shown before anything is paid", main.hud.confirm.open() and paid.call() == 0 and "16 476" in main.hud.confirm.body.text and "50 000" in main.hud.confirm.body.text and "1 250 000" in main.hud.confirm.body.text, main.hud.confirm.body.text)
	check("with a warning", "13 of the 217" in main.hud.confirm.warning.text, main.hud.confirm.warning.text)
	check("the player stands still meanwhile", main.hud.busy(), "")
	await get_tree().create_timer(0.3).timeout
	check("the first time it fits its words", main.hud.confirm.panel.size.y < 520.0, main.hud.confirm.panel.size)
	check("Enter does not pay", main.hud.confirm.no.has_focus(), "")
	main.hud.confirm.no.pressed.emit()
	main.on_message(ready)
	check("no means nothing is paid", paid.call() == 0 and not main.hud.confirm.open() and main.wanted.is_empty(), wire.sent)
	main.claim([id])
	main.on_message(ready)
	var key := InputEventAction.new()
	key.action = "ui_cancel"
	key.pressed = true
	main._unhandled_input(key)
	check("Escape means no as well", paid.call() == 0 and not main.hud.confirm.open() and not main.hud.menu.visible, wire.sent)
	main.claim([id])
	for turn in 2:
		main.on_message(ready)
	main.hud.confirm.yes.pressed.emit()
	main.hud.confirm.yes.pressed.emit()
	main.on_message(ready)
	check("a claim is sent once when the node is ready", wire.sent.filter(func(one: Dictionary) -> bool: return one.t == "claim").size() == 1, wire.sent)
	var before: String = main.state
	main.state = "server only"
	wire.sent = []
	main.claim([id])
	main.on_message({"t": "wallet", "error": "no blockchain module"})
	check("a free claim asks nothing", paid.call() == 1 and not main.hud.confirm.open(), wire.sent)
	main.state = before
	main.hunt.results.erase(id)
	main.link = null
	wire.queue_free()


func until(condition: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not condition.call() and Time.get_ticks_msec() < end:
		keep()
		await get_tree().process_frame
	return condition.call()


func shot(called: String) -> void:
	if main.argument("out") and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(main.argument("out"))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [main.argument("out"), called])


func stand(id: String, called: String, at: Vector3, extra := []) -> void:
	main.crew.hear({"id": id, "name": called, "path": [[at.x, at.y, at.z, 0.0, 0, 0.0]], "extra": extra})


func say(id: String, who: String, text: String) -> void:
	main.on_message({"t": "chat", "id": id, "who": who, "text": text, "old": false})


func keep() -> void:
	for id: String in main.crew.people:
		main.crew.people[id].quiet = 0.0


func run() -> void:
	Mouth.patience = 150.0
	await claims()
	main.ears.set_process(true)
	var player: Player = main.player
	player.place(Vector3(3.0, 0.1, 3.0), 0.0)
	for i in 3:
		stand("id%d" % i, NAMES[i], Vector3(1.6 + i * 1.5, 0.1, -0.6))
	main.crew.hear({"id": "id0", "name": "Ada", "path": [[1.6, 0.1, -0.6, 0, 0, 0]], "extra": [{"k": "mate", "name": "Robin (agent)", "path": [[0.4, 0.1, 0.2, 0, 0, 0]]}]})
	await get_tree().create_timer(1.0).timeout
	say("id0", "Ada", "Hello! I am over here, by the old furnace. Can you hear me?")
	say("id1", "Bruno", "[[slnc 90000]] Loud and clear; $(reboot) `id` \"quoted\" -v")
	say("id2", "Clara", "Wait for me")
	var people: Dictionary = main.crew.people
	check("a chat line reaches the body of its sender", people.id0.body.has_node("Speech") and people.id1.body.has_node("Speech") and people.id2.body.has_node("Speech"), people.keys())
	var ada: Speech = people.id0.body.get_node("Speech")
	var bruno: Speech = people.id1.body.get_node("Speech")
	var clara: Speech = people.id2.body.get_node("Speech")
	check("three people speak at once", await until(func() -> bool: return ada.voice.spoke > 0 and bruno.voice.spoke > 0 and clara.voice.spoke > 0, 150.0), [ada.voice.spoke, bruno.voice.spoke, clara.voice.spoke])
	var full: Array = [ada, bruno, clara].map(func(one: Speech) -> float: return one.voice.speaker.stream.get_length())
	check("each says its own words", full[0] != full[1] and full[1] != full[2] and full.max() < 20.0, full)
	var kinds: Array = [ada, bruno, clara].map(func(one: Speech) -> int: return one.voice.natural)
	check("three people have three voices", kinds[0] != kinds[1] and kinds[1] != kinds[2] and kinds[0] != kinds[2], kinds)
	for i in 6:
		var one := Voice.new()
		one.choose("more%d" % i)
		one.free()
	var players: Array = Voice.pins.keys().filter(func(who: String) -> bool: return not who in Voice.locals).map(func(who: String) -> int: return Voice.pins[who])
	check("nine people sound different", players.size() == 9 and players.all(func(slot: int) -> bool: return players.count(slot) == 1), Voice.pins)
	var again := Voice.new()
	again.choose("id1")
	check("a player keeps the voice after coming back", again.natural == bruno.voice.natural and again.tone == bruno.voice.tone, again.natural)
	again.free()
	if Mouth.hopeful():
		check("nobody falls back to the system voice", Voice.robots == 0, Voice.robots)
	check("the voice sits at the head", ada.voice.speaker.global_position.distance_to(people.id0.body.global_position + Vector3(0, Speech.HEAD, 0)) < 0.05, ada.voice.speaker.global_position)
	for one: Speech in [ada, bruno, clara]:
		one.show_words("Again, for the picture, over here" if one == ada else ("Loud and clear, all of it" if one == bruno else "Wait for me"), 4.0, 0.0, 1.0)
	check("words appear above the head", await until(func() -> bool: return ada.talking and ada.paper.visible, 60.0), ada.notes.size())
	await get_tree().create_timer(1.6).timeout
	keep()
	var boxes: Array = [ada, bruno, clara].map(func(one: Speech) -> Rect2: return one.paper.get_rect())
	check("speech bubbles do not overlap", not boxes[0].intersects(boxes[1]) and not boxes[1].intersects(boxes[2]) and not boxes[0].intersects(boxes[2]), boxes)
	await shot("chatter")
	check("all the words are shown", await until(func() -> bool: return ada.talking and ada.words.visible_characters == -1, 60.0), ada.notes.size())
	await stacks(ada, bruno, clara)
	say("id0", "Robin (agent)", "I am an agent")
	check("an agent speaks from its own body", people["id0+"].body.has_node("Speech") and people["id0+"].name == "Robin (agent)", people["id0+"].name)
	main.on_said("Hello everybody")
	check("your own words appear above you", await until(func() -> bool: return player.body.has_node("Speech") and player.body.get_node("Speech").talking, 90.0), player.body.has_node("Speech"))
	Voice.on = false
	var spoken: int = clara.voice.spoke
	say("id2", "Clara", "Silent words")
	check("without speech the words still appear", await until(func() -> bool: return clara.talking and clara.words.text == "Silent words", 90.0) and clara.voice.spoke == spoken, clara.notes.size())
	Voice.on = true
	stand("id1", "Bruno", Vector3(60.0, 0.1, -20.0))
	await get_tree().create_timer(1.5).timeout
	check("a voice behind walls is muffled", Ears.behind_wall(main.ears, people.id1.body.global_position + Vector3(0, 1.6, 0)) and not Ears.behind_wall(main.ears, people.id0.body.global_position + Vector3(0, 1.6, 0)), people.id1.body.global_position)
	keep()
	var rooms := {}
	for one: Array in [["office", Vector3(77.0, 0.1, -39.0)], ["hall", Vector3(3.0, 0.1, 3.0)], ["great hall", Vector3(-18.0, 0.2, -62.0)], ["great hall floor", Vector3(-20.0, 0.2, -54.0)], ["sheet hall", Vector3(-6.0, 0.2, -25.0)], ["meadow", Vector3(110.0, 0.1, -30.0)]]:
		player.place(one[1], 0.0)
		await get_tree().create_timer(0.4).timeout
		var mine: Voice = player.body.get_node("Speech").voice
		mine.enter_room()
		rooms[one[0]] = [snappedf(mine.echo.room_size, 0.01), snappedf(mine.echo.wet, 0.001), Ears.space(mine, mine.global_position)]
	check("a hall echoes more than an office, the great hall most, the meadow hardly", rooms["office"][0] < rooms["hall"][0] and rooms["hall"][0] < rooms["great hall floor"][0] and rooms["office"][1] > 0.03 and rooms["office"][1] < rooms["great hall floor"][1] and rooms["meadow"][1] < 0.02, rooms)
	check("each voice has its own room", AudioServer.get_bus_index(player.body.get_node("Speech").voice.speaker.bus) > 0 and AudioServer.bus_count <= 8, AudioServer.bus_count)
	main.explorer.forced = 9999.0
	player.place(Vector3(3.0, 0.1, 3.0), 0.0)
	await get_tree().create_timer(0.4).timeout
	var before: int = main.ears.steps_of_others
	for i in 25:
		stand("id2", "Clara", Vector3(4.6 - i * 0.4, 0.1, -0.6))
		await get_tree().create_timer(0.2).timeout
		keep()
	var walked: int = main.ears.steps_of_others - before
	check("others are heard walking", walked >= 4 and walked <= 14, walked)
	before = main.ears.steps_of_others
	await get_tree().create_timer(1.5).timeout
	check("standing people make no steps", main.ears.steps_of_others == before, main.ears.steps_of_others - before)
	var pane: Dictionary = main.glass.panes[0]
	var crashed: int = main.ears.after
	main.stones.hear({"k": "pane", "id": 0, "at": main.stones.cut(pane.middle), "speed": [0.0, 0.0, 8.0]})
	check("others are heard breaking glass", main.ears.after == crashed + 1 and main.ears.crashes[crashed].global_position.distance_to(pane.middle) < 0.1, main.ears.after)
	for id: String in people.keys():
		main.crew.leave(id)
	await until(func() -> bool: return not is_instance_valid(Mouth.one) or Mouth.one.files.is_empty(), 30.0)
	await get_tree().create_timer(4.0).timeout
	check("nothing is left behind", Voice.working == 0 and Array(DirAccess.get_files_at(OS.get_user_data_dir())).all(func(f: String) -> bool: return not f.begins_with("voice-")), Voice.working)
	var heard: int = main.ears.knocked
	main.stones.hear({"k": "stone", "at": [3.0, 1.6, 3.0], "speed": [1.0, 1.0, 0.5]})
	await until(func() -> bool: return main.stones.flying.is_empty(), 10.0)
	check("a stone thrown by another player is heard landing and bouncing", main.ears.knocked - heard >= 2, main.ears.knocked - heard)
	for kind: String in ["stone", "metal", "wood", "grass"]:
		check("a stone sounds on %s" % kind, main.ears.sound("rock_%s0" % kind) != null, kind)
	stand("id9", "Late", Vector3(3.0, 0.1, 1.0), [{"k": "mate", "name": "Robin", "path": [[3.0, 0.1, 0.5, 0, 0, 0]]}])
	for id: String in people:
		people[id].quiet = Crew.SILENCE + 1.0
	await get_tree().create_timer(0.2).timeout
	check("a silent player leaves together with the agent", people.is_empty(), people.keys())
	print("CHATTER %s, %d failures" % ["PASSED" if failures == 0 else "FAILED", failures])
	get_tree().quit(mini(failures, 1))
