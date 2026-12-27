class_name Rods
extends Node3D

const COLOURS := [Color(0.25, 0.55, 1.0), Color(0.25, 1.0, 0.35), Color(1.0, 0.16, 0.12), Color(0.72, 0.3, 1.0)]
const NAMES := ["blue", "green", "red", "violet"]
const LONG := 0.95
const PACE := 0.42
const REACH := 1.75
const DUEL := 2.3
const MEET := 0.45

var main: Node3D
var held := -1
var hand: Node3D
var carried := {}
var rest := 0.0
var count := 0
var swung := {}
var clock := 0.0
var clashes := 0
var hum: AudioStreamPlayer3D


func _ready() -> void:
	hum = main.toys.sound(self, "rod_hum", Vector3.ZERO, 1.6, 12.0, true)
	hum.volume_db = -14.0


func make(colour: int, lit := true) -> Node3D:
	var node := Node3D.new()
	Toys.tube(node, Vector3(0, 0.03, 0), 0.021, 0.24, main.toys.paint(Color(0.16, 0.16, 0.17)))
	Toys.tube(node, Vector3(0, 0.155, 0), 0.027, 0.03, main.toys.paint(Color(0.62, 0.48, 0.24)))
	Toys.tube(node, Vector3(0, -0.095, 0), 0.025, 0.02, main.toys.paint(Color(0.62, 0.48, 0.24)))
	var tone: Color = COLOURS[colour]
	Toys.tube(node, Vector3(0, 0.17 + LONG / 2.0, 0), 0.012, LONG, main.toys.glow(tone.lerp(Color.WHITE, 0.45), 2.2))
	Toys.tube(node, Vector3(0, 0.17 + LONG / 2.0, 0), 0.03, LONG + 0.03, main.toys.glow(Color(tone, 0.6), 2.0))
	if lit:
		Toys.lamp(node, Vector3(0, 0.65, 0), tone, 1.3, 4.5)
	return node


func take(colour: int) -> void:
	main.bottles.put_down()
	main.paint.hold(-1)
	drop(false)
	held = colour
	hand = make(colour)
	main.player.body.give(hand)
	main.player.body.armed = true
	main.ears.at("rod_on", main.player.global_position + Vector3(0, 1.2, 0), -6.0)
	main.stones.news.append({"k": "rod", "c": colour})
	main.feats.mark("rods", NAMES[colour])
	main.lessons.did("rod")
	main.hud.announce("A blown glass rod. It should not glow by itself.")


func drop(tell := true) -> void:
	if held < 0:
		return
	held = -1
	hand.queue_free()
	hand = null
	main.player.body.armed = false
	if tell:
		main.stones.news.append({"k": "rod", "c": -1})


func swing() -> void:
	if held < 0 or rest > 0.0:
		return
	rest = PACE
	count += 1
	var body: Body = main.player.body
	var ahead: Vector3 = -Basis(Vector3.UP, main.player.yaw).z
	body.rotation.y = atan2(ahead.x, ahead.z)
	slash(body, main.player.global_position, "")
	main.stones.news.append({"k": "rod", "s": count % 2})
	get_tree().create_timer(0.13).timeout.connect(strike.bind(ahead))


func slash(body: Body, at: Vector3, who: String) -> void:
	body.slash(PACE)
	main.ears.at("rod_swing%d" % (count % 2), at + Vector3(0, 1.2, 0), -5.0)
	swung[who] = clock
	for other: String in swung:
		if other != who and clock - swung[other] < MEET:
			var there := where(other)
			if there.is_finite() and there.distance_to(at) < DUEL:
				clash((there + at) / 2.0 + Vector3(0, 1.25, 0))
				swung.clear()
				return


func where(who: String) -> Vector3:
	if who.is_empty():
		return main.player.global_position
	return main.crew.people[who].body.global_position if main.crew.people.has(who) else Vector3.INF


func clash(at: Vector3) -> void:
	clashes += 1
	main.ears.crash("rod_clash", at, 0.0)
	main.toys.sparkle(at - Vector3(0, 0.3, 0), Color(1.0, 0.95, 0.8), 24, 0.6, 0.5)
	var flash := Toys.lamp(self, at, Color.WHITE, 5.0, 7.0)
	var fade := create_tween()
	fade.tween_property(flash, "light_energy", 0.0, 0.25)
	fade.tween_callback(flash.queue_free)
	main.feats.count("duels")


func strike(ahead: Vector3) -> void:
	if held < 0:
		return
	var player: Player = main.player
	var side := ahead.cross(Vector3.UP)
	var struck := 0
	for tall: float in [1.55, 1.25, 0.95, 0.6]:
		for turn: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
			var from := player.global_position + Vector3(0, tall, 0)
			var to := from + (ahead + side * turn).normalized() * REACH
			var wall := player.cast(from, to)
			if not wall.is_empty():
				to = wall.position + (to - from).normalized() * 0.05
			var speed := (ahead * 5.0 + side * 4.0 * (1.0 if count % 2 else -1.0))
			var bottle: Dictionary = main.bottles.strike(from, to)
			if bottle and struck < 3:
				struck += 1
				main.bottles.shatter(bottle.id, bottle.at, speed, true)
				continue
			var pane: Dictionary = main.glass.strike(from, to)
			if not pane.is_empty() and struck < 3:
				struck += 1
				main.feats.broke()
				main.glass.shatter(pane.id, pane.at, speed)
				main.stones.news.append({"k": "pane", "id": pane.id, "at": main.stones.cut(pane.at), "speed": main.stones.cut(speed)})
	if main.use.chair:
		main.wreck.smash(main.use.chair, ahead, true)
	elif struck == 0:
		var hit := player.cast(player.global_position + Vector3(0, 1.2, 0), player.global_position + Vector3(0, 1.2, 0) + ahead * REACH)
		if not hit.is_empty():
			main.toys.sparkle(hit.position - Vector3(0, 0.1, 0), COLOURS[held], 14, 0.2, 0.4)
			main.ears.knock("stone", hit.position, 3.0)


func hear(raw: Dictionary, who: String) -> void:
	if not main.crew.people.has(who):
		return
	var body: Body = main.crew.people[who].body
	var colour: Variant = raw.get("c")
	if (colour is float or colour is int) and is_finite(colour):
		if is_instance_valid(carried.get(who)):
			carried[who].queue_free()
		carried.erase(who)
		body.armed = false
		if colour >= 0 and colour < COLOURS.size():
			carried[who] = make(int(colour))
			body.give(carried[who])
			body.armed = true
	elif raw.has("s") and carried.has(who):
		slash(body, body.global_position, who)


func _process(delta: float) -> void:
	clock += delta
	rest -= delta
	if held >= 0 and (main.paint.held >= 0 or main.bottles.held >= 0):
		drop()
	var near := Vector3.INF
	var camera: Camera3D = main.player.camera
	for who: String in [""] + carried.keys():
		if who.is_empty() and held < 0:
			continue
		var at := where(who)
		if at.is_finite() and camera.global_position.distance_to(at) < camera.global_position.distance_to(near):
			near = at
	if near.is_finite() != hum.playing:
		hum.playing = near.is_finite()
	if near.is_finite():
		hum.global_position = near + Vector3(0, 1.2, 0)
