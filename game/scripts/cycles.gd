class_name Cycles
extends Arcade

const WIDE := 50
const HIGH := 53
const CELL := 4.0
const TOP := 26.0
const RATE := 13.0
const GATHER := 6.0
const MOST := 4
const STARTS := [[Vector2i(8, 26), Vector2i(1, 0)], [Vector2i(41, 26), Vector2i(-1, 0)], [Vector2i(25, 7), Vector2i(0, 1)], [Vector2i(25, 45), Vector2i(0, -1)]]
const SKINS := [Color(0.35, 0.85, 1.0), Color(1.0, 0.6, 0.2), Color(0.5, 1.0, 0.45), Color(1.0, 0.4, 0.8)]
const CPU := "program"

var riders := {}
var taken := {}
var phase := "idle"
var timer := 0.0
var joined: Array[String] = []
var host := ""
var winner := ""
var second: Camera3D
var random := RandomNumberGenerator.new()


func prepare() -> void:
	random.randomize()
	second = cabinet(Vector3(1.1, 0, 0))
	main.toys.spot(global_position + Vector3(0, 1.25, 0.2), prompt, sit_at.bind(0), 1.9)
	main.toys.spot(global_position + Vector3(1.1, 1.25, 0.2), prompt, sit_at.bind(1), 1.9)


func title() -> String:
	return "LIGHT CYCLES"


func tone() -> Color:
	return Color(0.05, 0.30, 0.42)


func prompt() -> String:
	if phase == "run":
		return "Watch the race"
	return "Join the race, %d waiting" % joined.size() if phase == "gather" else "Ride a light cycle"


func me() -> String:
	return main.me


func send(what: Dictionary) -> void:
	main.stones.news.append(what.merged({"k": "cycle"}))


func sit_at(which: int) -> void:
	playing = true
	[eye, second][which].make_current()
	main.player.body.rotation.y = global_rotation.y + PI
	main.feats.mark("toys", "cycles")
	start()


func start() -> void:
	if phase == "run":
		return
	if phase != "gather":
		phase = "gather"
		timer = GATHER
		joined = []
		host = me()
	if not me() in joined and joined.size() < MOST:
		joined.append(me())
		say("coin")
		send({"do": "join", "left": snappedf(timer, 0.1)})


func stop() -> void:
	if not playing:
		return
	playing = false
	main.player.camera.make_current()
	joined.erase(me())
	if phase == "run" and riders.has(me()) and riders[me()].alive:
		crash(me())
	elif phase == "gather":
		send({"do": "leave"})
		if joined.is_empty():
			phase = "idle"
		elif host == me():
			host = joined[0]


func called(id: String) -> String:
	if id == me():
		return "YOU"
	if id.begins_with(CPU):
		return "PROGRAM %s" % id.right(1)
	return main.crew.people[id].name.to_upper().left(12) if main.crew.people.has(id) else "SOMEBODY"


func hear(raw: Dictionary, from: String) -> void:
	match raw.get("do"):
		"join":
			if phase in ["idle", "over"]:
				phase = "gather"
				var left: Variant = raw.get("left")
				timer = clampf(left, 0.5, GATHER) if left is float or left is int else GATHER
				joined = [from]
				host = from
			elif phase == "gather" and not from in joined and joined.size() < MOST:
				joined.append(from)
				if host == me() and from < me() and joined.size() == 2 and raw.get("left", 0.0) > timer:
					host = from
			say("coin")
		"leave":
			if phase == "gather":
				joined.erase(from)
				if joined.is_empty():
					phase = "idle"
				elif host == from:
					host = joined[0]
		"go":
			var ids: Variant = raw.get("ids")
			if phase == "run" or not ids is Array or ids.size() < 2 or ids.size() > MOST or ids.any(func(id: Variant) -> bool: return not id is String or id.length() > 80):
				return
			host = from
			begin(ids)
		"turn", "crash":
			var id: String = raw.get("id") if raw.get("id") is String else from
			if phase != "run" or not riders.has(id) or id == me() or (id != from and not (from == host and id.begins_with(CPU))):
				return
			var c: Variant = raw.get("c")
			if not c is Array or c.size() != 2 or c.any(func(v: Variant) -> bool: return not (v is float or v is int)):
				return
			correct(id, Vector2i(int(c[0]), int(c[1])))
			if raw.do == "crash":
				fall(id)
			else:
				var d: Variant = raw.get("d")
				if d is Array and d.size() == 2 and d.all(func(v: Variant) -> bool: return v is float or v is int) and absf(d[0]) + absf(d[1]) == 1.0:
					riders[id].way = Vector2i(int(d[0]), int(d[1]))
					riders[id].clock = 0.35


func begin(ids: Array) -> void:
	riders.clear()
	taken.clear()
	winner = ""
	phase = "run"
	timer = 1.2
	for i in ids.size():
		var from: Vector2i = STARTS[i][0]
		riders[ids[i]] = {"trail": [from] as Array[Vector2i], "way": STARTS[i][1], "alive": true, "skin": SKINS[i], "clock": 0.0, "stuck": 0.0}
		taken[from] = ids[i]
	say("rod_on")


func go() -> void:
	var ids: Array = joined.duplicate()
	var programs := 2 if ids.size() == 1 else (1 if ids.size() == 2 else 0)
	for i in programs:
		ids.append("%s%d" % [CPU, i + 1])
	send({"do": "go", "ids": ids})
	host = me()
	begin(ids)


func vacant(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < WIDE and cell.y < HIGH and not taken.has(cell)


func correct(id: String, cell: Vector2i) -> void:
	var one: Dictionary = riders[id]
	var trail: Array[Vector2i] = one.trail
	var at := trail.rfind(cell)
	one.stuck = 0.0
	if at >= 0:
		for i in range(trail.size() - 1, at, -1):
			if taken.get(trail[i]) == id:
				taken.erase(trail[i])
			trail.remove_at(i)
		return
	var head: Vector2i = trail[-1]
	var gap := cell - head
	if gap.x != 0 and gap.y != 0 or absi(gap.x) + absi(gap.y) > 30:
		return
	while head != cell:
		head += Vector2i(signi(gap.x), signi(gap.y))
		if head.x < 0 or head.y < 0 or head.x >= WIDE or head.y >= HIGH:
			return
		trail.append(head)
		taken[head] = id


func steer(id: String, way: Vector2i) -> void:
	var one: Dictionary = riders[id]
	if not one.alive or way == one.way or way == -one.way:
		return
	if one.trail.size() > 1 and one.trail[-1] - one.trail[-2] != one.way:
		return
	one.way = way
	var head: Vector2i = one.trail[-1]
	var news := {"do": "turn", "c": [head.x, head.y], "d": [way.x, way.y]}
	if id != me():
		news.id = id
	send(news)


func crash(id: String) -> void:
	var head: Vector2i = riders[id].trail[-1]
	var news := {"do": "crash", "c": [head.x, head.y]}
	if id != me():
		news.id = id
	send(news)
	fall(id)


func fall(id: String) -> void:
	var one: Dictionary = riders[id]
	if not one.alive:
		return
	one.alive = false
	say("rod_clash" if id == me() else "blip_lost")
	for cell: Vector2i in one.trail:
		if taken.get(cell) == id:
			taken.erase(cell)
	var left: Array = riders.keys().filter(func(other: String) -> bool: return riders[other].alive)
	if left.size() <= 1:
		phase = "over"
		timer = 5.0
		winner = left[0] if left else id
		if winner == me():
			main.feats.count("races")
			main.hud.announce("You win the race.")
			say("animal")


func think(id: String) -> void:
	var one: Dictionary = riders[id]
	var head: Vector2i = one.trail[-1]
	var ahead := room(head, one.way, 16)
	if ahead > 3 and random.randf() > 0.035:
		return
	var left := Vector2i(one.way.y, -one.way.x)
	var a := room(head, left, 30)
	var b := room(head, -left, 30)
	if maxi(a, b) > ahead:
		steer(id, left if a > b or a == b and random.randf() < 0.5 else -left)


func room(from: Vector2i, way: Vector2i, most: int) -> int:
	var count := 0
	while count < most and vacant(from + way * (count + 1)):
		count += 1
	return count


func advance(delta: float) -> void:
	for id: String in riders.keys():
		var one: Dictionary = riders[id]
		if not one.alive or phase != "run":
			continue
		var own := id == me() or host == me() and id.begins_with(CPU)
		one.clock += delta * RATE
		while one.clock >= 1.0 and one.alive:
			one.clock -= 1.0
			if own and id != me():
				think(id)
			var next: Vector2i = one.trail[-1] + one.way
			if vacant(next):
				one.trail.append(next)
				taken[next] = id
			elif own:
				crash(id)
			else:
				one.stuck += 1.0 / RATE
				if one.stuck > 1.5:
					fall(id)


func step(delta: float, _way: float, press: bool) -> void:
	time += delta
	timer -= delta
	match phase:
		"gather":
			if timer <= 0.0:
				if host == me():
					go()
				elif timer < -3.0:
					phase = "idle"
					joined = []
		"run":
			if timer <= 0.0:
				advance(delta)
		"over":
			if timer <= 0.0:
				phase = "idle"
				joined = []
	if playing and press and phase in ["idle", "over"] and timer < 4.2:
		start()


func paint_screen(to: Control) -> void:
	to.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.005, 0.01, 0.03))
	for i in 11:
		to.draw_line(Vector2(i * 20.0, TOP), Vector2(i * 20.0, SIZE.y), Color(0.10, 0.25, 0.40, 0.5), 1.0)
		to.draw_line(Vector2(0, TOP + i * 21.4), Vector2(SIZE.x, TOP + i * 21.4), Color(0.10, 0.25, 0.40, 0.5), 1.0)
	to.draw_rect(Rect2(0.5, TOP, SIZE.x - 1.0, SIZE.y - TOP - 1.0), Color(0.35, 0.8, 1.0), false, 1.0)
	var x := 4.0
	for id: String in riders:
		var one: Dictionary = riders[id]
		var skin: Color = one.skin if one.alive else Color(one.skin, 0.22)
		to.draw_rect(Rect2(x, 8, 5, 10), skin)
		to.draw_string(font, Vector2(x + 7, 17), called(id).left(8), HORIZONTAL_ALIGNMENT_LEFT, 42, 8, Color(1, 1, 1, 1.0 if one.alive else 0.4))
		x += 49.0
		for cell: Vector2i in one.trail if one.alive else []:
			to.draw_rect(Rect2(cell.x * CELL + 1.0, TOP + cell.y * CELL + 1.0, CELL, CELL), Color(skin, 0.75))
		if one.alive:
			var head: Vector2i = one.trail[-1]
			to.draw_rect(Rect2(head.x * CELL, TOP + head.y * CELL, CELL + 2.0, CELL + 2.0), Color.WHITE)
	if phase == "run" and timer > 0.0:
		banner(to, "READY", Color.WHITE)
	elif phase == "gather":
		banner(to, "RACE IN %d" % maxi(1, ceili(timer)), Color.WHITE, "%d RIDER%s" % [joined.size(), "" if joined.size() == 1 else "S"])
	elif phase == "over":
		banner(to, "%s WIN%s" % [called(winner), "" if winner == me() else "S"], riders[winner].skin if riders.has(winner) else Color.WHITE, "SPACE: AGAIN" if playing else "")
	elif phase == "idle":
		banner(to, "GREETINGS,", Color(0.45, 0.9, 1.0), "USER. RIDE?")


func banner(to: Control, text: String, tone_: Color, under := "") -> void:
	to.draw_rect(Rect2(20, 108, 160, 52), Color(0, 0, 0, 0.75))
	to.draw_string(font, Vector2(20, 130), text, HORIZONTAL_ALIGNMENT_CENTER, 160, 16, tone_)
	to.draw_string(font, Vector2(20, 150), under, HORIZONTAL_ALIGNMENT_CENTER, 160, 12, Color(1.0, 0.85, 0.5))


func _process(delta: float) -> void:
	var near: bool = main.player.global_position.distance_to(global_position) < NEAR
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if near else SubViewport.UPDATE_DISABLED
	if playing and not near:
		stop()
	if playing and not main.player.driven and phase == "run" and riders.has(me()):
		for one: Array in [["left", Vector2i(-1, 0)], ["right", Vector2i(1, 0)], ["forward", Vector2i(0, -1)], ["back", Vector2i(0, 1)]]:
			if Input.is_action_just_pressed(one[0]):
				steer(me(), one[1])
	step(minf(delta, 0.1), 0.0, playing and not main.player.driven and Input.is_action_just_pressed("jump"))
	if near:
		screen.queue_redraw()
