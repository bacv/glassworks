extends "res://scripts/footage.gd"

const TALKS := [["loop", 20.0], ["trust", 20.0], ["secret", 20.0], ["edgecase", 16.0], ["review", 14.0], ["strangers", 20.0], ["terminal", 9.0], ["wall", 8.0], ["glass", 20.0], ["rays", 9.0], ["tall", 9.0], ["kiln", 8.0], ["corner", 8.0]]
const WORDS := {
	"loop": [["bald", "You're polling the node in a loop?"], ["quiff", "With a sleep in it."], ["bald", "Who frees the memory?"], ["quiff", "You do."], ["bald", "I thought you did."], ["quiff", "Boom."]],
	"trust": [["one", "What is it?"], ["mustache", "A node. It checks every block itself."], ["one", "Who does it trust?"], ["mustache", "Nobody."], ["one", "And who runs the network?"], ["mustache", "Also nobody."]],
	"secret": [["sorcerer", "I know a secret."], ["one", "Tell me."], ["sorcerer", "No. But I can prove it to you."], ["one", "And I still won't know it?"], ["sorcerer", "Now you understand."]],
	"edgecase": [["one", "Why the roof?"], ["types", "It's the one edge case I like."], ["one", "And if you fall?"], ["types", "Then the type was wrong."]],
	"review": [["review", "I have three comments on your PR."], ["one", "I haven't opened it yet."], ["review", "That's the first one."]],
	"glass": [["one", "What did they make here?"], ["two", "Glass. You could see through everything."], ["one", "And now?"], ["two", "Now you can't."]],
	"strangers": [["one", "Did anybody see us?"], ["two", "They saw a proof. Not us."], ["one", "Who owns this place?"], ["two", "Nobody. That's the point."], ["one", "Then who left the light on?"]],
}
const GAP := 0.55
const LEAD := 1.4
const TAIL := 1.8

var script_of: Array[Dictionary] = []
var said := 0
var people := {}


func shots() -> Array:
	return TALKS


func film(called: String, seconds: float) -> void:
	script_of.clear()
	said = 0
	if WORDS.has(called):
		seconds = await rehearse(called)
	await super(called, seconds)
	people.clear()
	for one: Speech in Bubbles.over(self).shown.duplicate():
		for note: Speech.Bubble in one.notes:
			note.left = 0.0


func rehearse(called: String) -> float:
	RenderingServer.render_loop_enabled = false
	var asked := Time.get_ticks_msec()
	if main.argument("mute") == "":
		Mouth.patience = 240.0
		Mouth.wake(self)
		while Time.get_ticks_msec() - asked < 420000 and not Mouth.ready_to_speak() and (not is_instance_valid(Mouth.one) or Mouth.hopeful() or Mouth.one.state == "fetching"):
			OS.delay_msec(100)
			await get_tree().process_frame
	var left := [0]
	for pair: Array in WORDS[called]:
		var one := {"who": pair[0], "text": pair[1], "stream": null, "tone": 1.0}
		script_of.append(one)
		if Mouth.ready_to_speak():
			var like := Voice.new()
			like.choose(pair[0] if main.folk.cast.has(pair[0]) else {"one": "stranger", "two": "shade"}[pair[0]])
			if pair[0] == "one":
				like.natural = Voice.EMMA
				like.tone = 0.93
			elif pair[0] == "two":
				like.natural = Voice.GEORGE
				like.tone = 0.88
			one.tone = like.tone
			var path := like.file().replace("voice-", "film-%d-" % script_of.size())
			left[0] += 1
			Mouth.one.ask(like.natural, Voice.plain(pair[1]), path, func(fine: bool) -> void:
				left[0] -= 1
				if fine:
					one.stream = AudioStreamWAV.load_from_file(path))
			like.free()
	asked = Time.get_ticks_msec()
	while left[0] > 0 and Time.get_ticks_msec() - asked < 180000:
		OS.delay_msec(100)
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = stills == 0
	var at := LEAD
	var spoken := 0
	for one in script_of:
		one.at = at
		one.long = one.stream.get_length() / one.tone if one.stream else clampf(one.text.length() / 13.0, 0.9, 6.0)
		spoken += int(one.stream != null)
		at += one.long + GAP
	print("SPOKEN %s %d of %d" % [called, spoken, script_of.size()])
	return at + TAIL


func _process(delta: float) -> void:
	super(delta)
	if shot.is_empty():
		return
	while said < script_of.size() and time >= script_of[said].at:
		utter(script_of[said])
		said += 1


func utter(one: Dictionary) -> void:
	var known: bool = main.folk.cast.has(one.who)
	var body: Node3D = main.folk.cast[one.who].form if known else people[one.who]
	var speech: Speech = Speech.of(main.folk.cast[one.who].mouth, one.who) if known else Speech.of(body, {"one": "stranger", "two": "shade"}[one.who])
	speech.show_words(one.text, one.long, 0.0, 1.0)
	body.talking = one.long
	if one.stream:
		speech.voice.speaker.stream = one.stream
		speech.voice.speaker.pitch_scale = one.tone
		speech.voice.speaker.unit_size = 9.0
		speech.voice.speaker.play()


func speaker_now() -> String:
	return script_of[maxi(said - 1, 0)].who if script_of else ""


func shade(called: String, woman: bool, at: Vector3, to: Vector3, worn := ["mask"]) -> Dictionary:
	var one := actor(called, woman, at, atan2(to.x - at.x, to.z - at.z))
	var wear := 0
	for i in Wardrobe.ALL.size():
		if Wardrobe.ALL[i].id in worn:
			wear |= 1 << i
	var look := Wardrobe.adapt(Figure.look(called, woman), wear)
	look.dyes.shirt = "16191e"
	look.dyes.trousers = "101216"
	look.dyes.leather = "0c0c0d"
	one.body.set_meta("look", look)
	one.body.wear(look)
	main.wardrobe.fit(one.body, wear)
	one.body.figure.material.set_shader_parameter("hat", 1.0)
	var cloth: Material = main.toys.paint(Color("0d0f12"))
	Toys.ball(one.body.parts.Head, Vector3(0, 0.140, -0.016), Vector3(0.250, 0.262, 0.284), cloth)
	Toys.tube(one.body.parts.Head, Vector3(0, 0.140, -0.014), 0.128, 0.052, main.toys.paint(Color("15181d"))).scale = Vector3(1.0, 1.0, 1.12)
	return one


func lamp_at(at: Vector3, tone: Color, power: float, reach: float) -> void:
	if not is_instance_valid(stand):
		stand = Node3D.new()
		main.add_child(stand)
	var light := OmniLight3D.new()
	light.light_color = tone
	light.light_energy = power
	light.omni_range = reach
	light.shadow_enabled = true
	stand.add_child(light)
	light.global_position = at


func lights_out() -> void:
	if is_instance_valid(stand):
		stand.queue_free()


func two_shot(a: Vector3, b: Vector3, side: float, far: float, t: float, high := 0.1) -> void:
	var middle := (a + b) / 2.0
	var across := (b - a).slide(Vector3.UP).normalized()
	var way := across.cross(Vector3.UP).normalized() * side
	var turn := lerpf(0.22, 0.0, soft(t)) * side
	var goal := middle + way.rotated(Vector3.UP, turn) * lerpf(far, far * 0.82, t) + Vector3(0, high, 0)
	var hit: Dictionary = main.player.cast(middle, goal)
	if hit:
		goal = middle.lerp(goal, maxf(0.4, middle.distance_to(hit.position) / middle.distance_to(goal) - 0.08))
	frame(goal, middle + Vector3(0, 0.22, 0))


func head_of(id: String) -> Vector3:
	return main.folk.cast[id].form.global_position + Vector3(0, 1.05, 0)


func set_loop() -> void:
	near(Vector3(90.4, 0.1, -30.5))
	eye.fov = 44


func loop(t: float, _delta: float) -> void:
	two_shot(head_of("bald"), head_of("quiff"), side_to(Vector3(90.4, 1.0, -30.0), head_of("bald"), head_of("quiff")), 3.7, t, 0.15)


func side_to(goal: Vector3, a: Vector3, b: Vector3) -> float:
	var way := (b - a).slide(Vector3.UP).normalized().cross(Vector3.UP)
	return 1.0 if way.dot(goal - (a + b) / 2.0) > 0.0 else -1.0


func meet(id: String, off: Vector3, woman := false) -> Vector3:
	var form: Node3D = main.folk.cast[id].form
	var at := form.to_global(off)
	at.y = ground(at)
	if at.y < form.global_position.y - 0.8:
		at.y = form.global_position.y
	var one := shade("stranger", woman, at, form.global_position)
	people.one = one.body
	near(form.to_global(Vector3(0, 0.1, 5.0)))
	return at + Vector3(0, 1.45, 0)


func talk_shot(id: String, t: float, far: float, turn_from: float, turn_to: float, high: float) -> void:
	var form: Node3D = main.folk.cast[id].form
	var a := form.global_position + Vector3(0, 1.15, 0)
	var b: Vector3 = people.one.global_position + Vector3(0, 1.3, 0)
	var middle := (a + b) / 2.0
	round_it(middle, form.rotation.y, lerpf(turn_from, turn_to, soft(t)), far, high)
	eye.look_at(middle + Vector3(0, 0.28, 0))


func set_trust() -> void:
	eye.fov = 46
	meet("mustache", Vector3(-1.75, 0.0, 0.9))


func trust(t: float, _delta: float) -> void:
	talk_shot("mustache", t, 3.7, 0.35, -0.25, 0.1)


func set_secret() -> void:
	eye.fov = 46
	meet("sorcerer", Vector3(1.35, 0.0, 1.25), true)


func secret(t: float, _delta: float) -> void:
	talk_shot("sorcerer", t, 3.7, -0.3, 0.3, 0.05)


func set_edgecase() -> void:
	eye.fov = 48
	meet("types", Vector3(1.9, 0.0, -0.5), true)


func edgecase(t: float, _delta: float) -> void:
	talk_shot("types", t, 4.4, -0.75, -0.2, 0.5)


func set_review() -> void:
	eye.fov = 50
	meet("review", Vector3(-0.15, 0.0, 2.1))


func review(t: float, _delta: float) -> void:
	talk_shot("review", t, 3.2, 1.40, 1.10, 0.3)


func set_strangers() -> void:
	go_under(deep(20.0))
	eye.fov = 48
	var a := deep(19.25, -0.2)
	var b := deep(20.75, 0.2)
	people.one = shade("stranger", true, a, b).body
	people.two = shade("shade", false, b, a, ["scarf"]).body
	lamp_at((a + b) / 2.0 + Vector3(0, 0.45, 0), Color(1.0, 0.62, 0.30), 1.5, 4.5)


func strangers(t: float, _delta: float) -> void:
	var a: Vector3 = people.one.global_position
	var b: Vector3 = people.two.global_position
	var middle := (a + b) / 2.0 + Vector3(0, 1.25, 0)
	var across := (b - a).slide(Vector3.UP).normalized()
	var best := middle + across.cross(Vector3.UP) * 3.2
	var hit: Dictionary = main.player.cast(middle, best)
	var other := middle - across.cross(Vector3.UP) * 3.2
	var other_hit: Dictionary = main.player.cast(middle, other)
	var room_a := middle.distance_to(hit.position) if hit else 3.2
	var room_b := middle.distance_to(other_hit.position) if other_hit else 3.2
	var way := (best if room_a >= room_b else other) - middle
	var goal := middle + way.normalized() * (maxf(room_a, room_b) - 0.3) + across * lerpf(0.30, 0.44, soft(t))
	frame(goal, middle + Vector3(0, 0.15, 0))
	eye.fov = clampf(rad_to_deg(2.0 * atan(1.25 / middle.distance_to(goal))) + 6.0, 40.0, 78.0)
	if time > long - 1.1:
		stand.visible = false


func end_strangers() -> void:
	lights_out()
	leave()


func set_terminal() -> void:
	var room: Node3D = main.under.rooms.secret
	go_under(room.to_global(Vector3(31.4, 0.1, 19.4)))
	main.toys.put("wall", 1)
	main.toys.put("root", 0)
	eye.fov = 42
	shade("stranger", false, room.to_global(Vector3(30.85, 0.0, 20.35)), room.to_global(Vector3(31.4, 0.0, 21.4)))


func terminal(t: float, _delta: float) -> void:
	var room: Node3D = main.under.rooms.secret
	for i in 2:
		if step == i and time > [1.2, 5.0][i]:
			step += 1
			main.toys.put("root", [1, 6][i])
			main.under.typed = 0.0
			main.ears.crash("keys", room.to_global(Vector3(31.4, 1.0, 21.2)), -4.0)
	var e := soft(t)
	frame(room.to_global(Vector3(lerpf(32.5, 31.62, e), lerpf(1.75, 1.18, e), lerpf(18.4, 20.35, e))), room.to_global(Vector3(31.4, lerpf(1.15, 1.06, e), 21.2)))


func end_terminal() -> void:
	main.toys.put("wall", 0)
	leave()


func set_wall() -> void:
	var room: Node3D = main.under.rooms.secret
	go_under(room.to_global(Vector3(30.0, 0.1, 11.6)))
	main.toys.put("wall", 0)
	eye.fov = 56
	shade("stranger", true, room.to_global(Vector3(32.5, 0.0, 11.75)), room.to_global(Vector3(32.0, 0.0, 14.0)))
	shade("shade", false, room.to_global(Vector3(33.7, 0.0, 11.4)), room.to_global(Vector3(32.0, 0.0, 14.0)), ["scarf"])
	lamp_at(room.to_global(Vector3(32.0, 1.4, 15.2)), Color(0.35, 1.0, 0.6), 7.0, 8.0)
	lamp_at(room.to_global(Vector3(35.6, 2.0, 11.4)), Color(0.45, 0.6, 1.0), 0.7, 5.0)


func wall(t: float, _delta: float) -> void:
	var room: Node3D = main.under.rooms.secret
	if step == 0 and time > 1.6:
		step = 1
		main.under.push()
	if time > 4.6:
		for i in 2:
			actors[i].speed = 1.1
			actors[i].body.global_position += (room.to_global(Vector3(32.0, 0.0, 15.5)) - actors[i].body.global_position).slide(Vector3.UP).normalized() * 1.1 * _delta
	var e := soft(t)
	frame(room.to_global(Vector3(lerpf(28.9, 29.9, e), lerpf(0.75, 1.3, e), lerpf(11.0, 11.3, e))), room.to_global(Vector3(32.3, 1.1, 12.5)))


func end_wall() -> void:
	main.toys.put("wall", 0)
	lights_out()
	leave()


func walk(one: Dictionary, way: Vector3, pace_now: float, delta: float) -> void:
	one.speed = pace_now
	one.body.global_position += way * pace_now * delta
	one.body.global_position.y = maxf(ground(one.body.global_position), -0.1)
	if pace_now > 0.1:
		one.body.rotation.y = atan2(way.x, way.z)


func set_glass() -> void:
	near(Vector3(46.0, 0.1, -9.0))
	eye.fov = 50
	var a := Vector3(42.6, 0.0, -7.2)
	var b := Vector3(42.0, 0.0, -5.6)
	people.one = shade("stranger", true, a, b).body
	people.two = shade("shade", false, b, a, ["scarf"]).body


func glass(t: float, _delta: float) -> void:
	var e := soft(t)
	frame(Vector3(lerpf(46.9, 45.9, e), lerpf(1.15, 1.35, e), lerpf(-8.0, -7.3, e)), Vector3(42.0, 1.75, -6.3))


func set_rays() -> void:
	near(Vector3(48.0, 0.1, -9.0))
	eye.fov = 62
	shade("stranger", false, Vector3(43.6, 0.0, -7.1), Vector3(36.0, 0.0, -6.2))


func rays(t: float, delta: float) -> void:
	walk(actors[0], Vector3(-9.6, 0, 1.2).normalized(), 0.95 if t < 0.8 else 0.0, delta)
	var e := soft(t)
	frame(Vector3(lerpf(47.0, 45.4, e), lerpf(0.9, 1.5, e), lerpf(-8.0, -7.6, e)), Vector3(38.0, lerpf(2.3, 1.9, e), -5.6))


func set_tall() -> void:
	near(Vector3(14.0, 0.1, 1.0))
	eye.fov = 60
	shade("shade", true, Vector3(6.4, 0.0, 0.9), Vector3(-6.0, 0.0, 1.0))


func tall(t: float, delta: float) -> void:
	walk(actors[0], Vector3(-1, 0, 0.0), 1.05, delta)
	var e := soft(t)
	frame(Vector3(lerpf(9.8, 6.9, e), lerpf(0.95, 1.4, e), lerpf(0.4, 0.0, e)), Vector3(lerpf(0.0, -4.0, e), lerpf(2.4, 2.0, e), 0.9))


func set_kiln() -> void:
	near(Vector3(-8.0, 0.1, -66.0))
	eye.fov = 60


func kiln(t: float, _delta: float) -> void:
	var way := Vector3(-0.36, 0, 0.74).normalized()
	var at := Vector3(-8.0, 1.0, -66.0) + way.cross(Vector3.UP) * lerpf(1.0, -0.6, soft(t)) + way * lerpf(-0.8, 1.6, soft(t))
	frame(at + Vector3(0, t * 0.7, 0), at + way * 5.0 + Vector3(0, lerpf(0.4, 1.8, t), 0))


func set_corner() -> void:
	near(Vector3(-14.0, 0.1, -55.0))
	eye.fov = 54
	var way := Vector3(-0.36, 0, 0.74).normalized().rotated(Vector3.UP, 0.45)
	var at := Vector3(-14.0, 0.0, -54.0) + way * 7.0
	shade("stranger", false, at, at - way)


func corner(t: float, delta: float) -> void:
	var way := Vector3(-0.36, 0, 0.74).normalized().rotated(Vector3.UP, 0.45)
	if t > 0.5:
		walk(actors[0], way.cross(Vector3.UP), 1.0, delta)
	var at := Vector3(-14.0, lerpf(0.8, 1.3, soft(t)), -54.0) + way * lerpf(-1.0, 1.4, soft(t))
	frame(at, at + way * 6.0 + Vector3(0, 0.35, 0))
