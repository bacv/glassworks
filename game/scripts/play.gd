class_name Play
extends Node3D

const START := Vector3(6.0, 0.2, 16.6)
const SIZE := 0.16
const GOAL := [Vector3(-14.0, 0.0, 15.4), Vector3(-14.0, 0.0, 18.0)]
const TOUCH := 0.62
const RADIO := Vector3(1.4, 0.0, 7.6)
const TUNES := ["off", "The Night Shift", "Three Bars of Nothing", "Broom Rave"]
const WHISTLE := Vector3(44.0, 1.3, -31.4)
const SLAB := Vector3(-71, 0, -18)
const SWING := Vector3(-47.4, 0, -64.5)
const PHONE := Vector3(76.8, 0, -37.6)
const BOOTHS := [Vector3(-53, 0, -48), Vector3(-77, 0, -24), Vector3(-59, 0, -60), Vector3(28.6, 0, 16.6)]
const STAY := 240.0
const CALLS := [
	"Wake up. Follow the white hare. It ran west.",
	"You have reached the foreman. He left in 1987. Please hold.",
	"Is this the glassworks? I ordered one window. In 1986.",
	"Do not trust the wall. Push the wall.",
	"This is a recording. Good. You are still listening.",
	"We know about the furballs. How many are there now?",
]

var main: Node3D
var ball: Node3D
var at := START
var speed := Vector3.ZERO
var mine := false
var touched := 0.0
var goals := 0
var sat := true
var radio: AudioStreamPlayer3D
var radio_box: Node3D
var note_in := 0.0
var booth: Node3D
var booth_now := -1
var booth_lamp: OmniLight3D
var leaving := false
var clock_shift := 0.0
var seat: Node3D
var swinging := false
var swing_time := 0.0
var ring: AudioStreamPlayer3D
var ring_in := 8.0
var ringing := 0.0
var time := 0.0
var slab_hum: AudioStreamPlayer3D
var swing_yaw := 0.5


func _ready() -> void:
	for i in 3:
		await get_tree().physics_frame
	build_ball()
	build_radio()
	build_whistle()
	build_slab()
	build_booth()
	build_swing()
	build_phone()
	fireflies()


func floor_at(p: Vector3, up := 2.4) -> Vector3:
	var hit: Dictionary = main.player.cast(p + Vector3(0, up, 0), p - Vector3(0, 4, 0))
	return hit.position if not hit.is_empty() else p


func build_ball() -> void:
	ball = Node3D.new()
	add_child(ball)
	var skin: Material = main.toys.paint(Color(0.78, 0.74, 0.66))
	var patch: Material = main.toys.paint(Color(0.10, 0.10, 0.11))
	Toys.ball(ball, Vector3.ZERO, Vector3.ONE * SIZE * 2.0, skin)
	var golden := (1.0 + sqrt(5.0)) / 2.0
	for i in 12:
		var a := -1.0 if i & 1 else 1.0
		var b := -golden if i & 2 else golden
		var way: Vector3 = ([Vector3(0, a, b), Vector3(a, b, 0), Vector3(b, 0, a)][i / 4] as Vector3).normalized()
		var spot := Toys.tube(ball, way * SIZE * 0.955, 0.052, 0.02, patch)
		spot.quaternion = Quaternion(Vector3.UP, way)
	at = floor_at(START) + Vector3(0, SIZE, 0)
	ball.position = at
	var chalk: Material = main.toys.paint(Color(0.85, 0.83, 0.76))
	for post: Vector3 in GOAL:
		var foot := floor_at(post)
		Toys.box(self, foot + Vector3(0, 0.75, 0), Vector3(0.08, 1.5, 0.08), chalk)
		Toys.solid(self, foot + Vector3(0, 0.75, 0), Vector3(0.08, 1.5, 0.08))
	Toys.box(self, floor_at(GOAL[0]).lerp(floor_at(GOAL[1]), 0.5) + Vector3(0, 1.5, 0), Vector3(0.08, 0.08, 2.7), chalk)
	main.toys.add("goals", 0, 9999, func(to: int, loud: bool) -> void:
		if loud and to > 0:
			main.ears.crash("animal", GOAL[0], 2.0)
			main.toys.sparkle(floor_at(GOAL[0]).lerp(floor_at(GOAL[1]), 0.5), Color(1.0, 0.8, 0.4), 60, 1.5, 1.2)
			main.hud.announce("Goal number %d!" % to))


func kick(way: Vector3) -> void:
	speed = way
	mine = true
	sat = false
	touched = 0.28
	main.ears.at("ball", at, clampf(linear_to_db(way.length() / 8.0), -16.0, 0.0))
	main.stones.news.append({"k": "ball", "at": main.stones.cut(at), "speed": main.stones.cut(way)})


func hear(raw: Dictionary) -> void:
	var there: Vector3 = main.stones.vector(raw.get("at"))
	var way: Vector3 = main.stones.vector(raw.get("speed"))
	if not there.is_finite() or not way.is_finite() or there.length() > 300.0 or way.length() > 30.0:
		return
	if raw.get("old", false) is bool and raw.get("old", false) and (mine or not sat):
		return
	if way.length() > 0.5:
		main.ears.at("ball", there, clampf(linear_to_db(way.length() / 8.0), -16.0, 0.0))
	at = there
	speed = way
	mine = false
	sat = way.length() < 0.05


func history() -> Array:
	return [{"k": "ball", "at": main.stones.cut(at), "speed": [0, 0, 0], "old": true}] if at.distance_to(START) > 1.0 else []


func shove() -> void:
	var player: Player = main.player
	var away := at - player.global_position
	if touched > 0.0 or absf(away.y - 0.2) > 0.7 or player.state != "ground":
		return
	away.y = 0.0
	var pace := Vector3(player.velocity.x, 0, player.velocity.z)
	if away.length() < TOUCH and pace.length() > 0.8 and pace.dot(away) > 0.0:
		var way := (away.normalized() + pace.normalized() * 1.4).normalized()
		kick(way * pace.length() * 1.75 + Vector3(0, 0.5 + pace.length() * 0.42, 0))
		main.feats.count("kicks")
		main.lessons.did("ball")


func roll(delta: float) -> void:
	if sat:
		return
	var parts := maxi(1, ceili(speed.length() * delta / 0.12))
	var step := delta / parts
	for i in parts:
		speed.y -= 9.8 * step
		var next := at + speed * step
		var query := PhysicsRayQueryParameters3D.create(at, next + speed.normalized() * SIZE, 1)
		query.exclude = [main.player.get_rid()]
		var wall := get_world_3d().direct_space_state.intersect_ray(query)
		var pane: Dictionary = main.glass.strike(at, next)
		if not pane.is_empty() and speed.length() > 6.5:
			if mine:
				main.feats.broke()
				main.stones.news.append({"k": "pane", "id": pane.id, "at": main.stones.cut(pane.at), "speed": main.stones.cut(speed)})
				main.glass.shatter(pane.id, pane.at, speed)
			speed *= 0.6
		if not wall.is_empty():
			var push := absf(speed.dot(wall.normal))
			at = wall.position + wall.normal * SIZE
			if push > 1.6:
				main.ears.at("ball", at, clampf(linear_to_db(push / 9.0), -22.0, -2.0))
				speed = speed.bounce(wall.normal) * 0.62
			else:
				speed -= wall.normal * speed.dot(wall.normal)
		else:
			at = next
		var below := PhysicsRayQueryParameters3D.create(at, at - Vector3(0, SIZE + 0.02, 0), 1)
		below.exclude = [main.player.get_rid()]
		var ground := get_world_3d().direct_space_state.intersect_ray(below)
		if not ground.is_empty() and speed.y < 0.8:
			at.y = ground.position.y + SIZE
			speed.y = maxf(speed.y, 0.0)
			var flat := Vector3(speed.x, 0, speed.z)
			flat = flat.move_toward(Vector3.ZERO, step * (1.1 + flat.length() * 0.45))
			speed = Vector3(flat.x, speed.y, flat.z)
			if flat.length() < 0.08:
				rest()
				return
		if goal_line():
			return
	if at.y < -6.0 or Vector2(at.x, at.z).length() > 200.0:
		home()


func goal_line() -> bool:
	if at.x < GOAL[0].x and at.x > GOAL[0].x - 0.9 and at.z > GOAL[0].z and at.z < GOAL[1].z and at.y < 1.6:
		if mine:
			main.toys.put("goals", main.toys.value("goals") + 1)
			main.feats.count("goals")
			home()
			main.stones.news.append({"k": "ball", "at": main.stones.cut(at), "speed": [0, 0, 0]})
		return true
	return false


func home() -> void:
	at = floor_at(START) + Vector3(0, SIZE, 0)
	speed = Vector3.ZERO
	sat = true


func rest() -> void:
	speed = Vector3.ZERO
	sat = true
	if mine:
		main.stones.news.append({"k": "ball", "at": main.stones.cut(at), "speed": [0, 0, 0]})


func build_radio() -> void:
	radio_box = Node3D.new()
	radio_box.position = floor_at(RADIO, 1.0)
	radio_box.rotation.y = PI - 0.3
	add_child(radio_box)
	var wood: Material = main.toys.paint(Color(0.36, 0.22, 0.13))
	var cloth: Material = main.toys.paint(Color(0.62, 0.54, 0.38))
	var dark: Material = main.toys.paint(Color(0.12, 0.12, 0.12))
	Toys.box(radio_box, Vector3(0, 0.2, 0), Vector3(0.5, 0.4, 0.4), main.toys.paint(Color(0.45, 0.34, 0.22)))
	Toys.solid(radio_box, Vector3(0, 0.3, 0), Vector3(0.5, 0.6, 0.4))
	Toys.box(radio_box, Vector3(0, 0.55, 0), Vector3(0.52, 0.30, 0.2), wood)
	Toys.box(radio_box, Vector3(-0.09, 0.55, 0.102), Vector3(0.28, 0.23, 0.01), cloth)
	var face := Toys.box(radio_box, Vector3(0.16, 0.61, 0.102), Vector3(0.14, 0.07, 0.01), dark)
	for x: float in [0.12, 0.2]:
		var knob := Toys.tube(radio_box, Vector3(x, 0.49, 0.11), 0.022, 0.025, dark)
		knob.rotation.x = PI / 2.0
	var rod := Toys.tube(radio_box, Vector3(0.2, 0.92, -0.05), 0.004, 0.5, main.toys.paint(Color(0.7, 0.7, 0.7)))
	rod.rotation.z = -0.25
	radio = main.toys.sound(self, "tune0", radio_box.position + Vector3(0, 0.6, 0), 5.0, 42.0, true)
	radio.volume_db = -3.0
	main.toys.add("radio", 0, 3, func(to: int, loud: bool) -> void:
		face.material_override = main.toys.glow(Color(1.0, 0.75, 0.35), 1.6) if to else dark
		if to:
			radio.stream = load("res://sounds/tune%d.ogg" % (to - 1))
			radio.stream.loop = true
			radio.play()
		else:
			radio.stop()
		if loud:
			main.ears.at("lever", radio.position, -14.0))
	main.toys.shared(radio.position, func() -> String:
		var next: int = (main.toys.value("radio") + 1) % TUNES.size()
		return "Switch the radio off" if next == 0 else ("Play \"%s\" on the radio" % TUNES[next]), func() -> void:
			main.toys.turn("radio")
			var now: int = main.toys.value("radio")
			main.hud.announce("\"%s\". Press B to dance." % TUNES[now] if now else "Quiet again."), 2.0)


func build_whistle() -> void:
	var foot := floor_at(WHISTLE, 0.4)
	var brass: Material = main.toys.paint(Color(0.70, 0.52, 0.20))
	var post := foot + Vector3(0, 0.65, 0)
	Toys.tube(self, post, 0.035, 1.3, main.toys.paint(Color(0.25, 0.25, 0.26)))
	var arm := Node3D.new()
	arm.position = foot + Vector3(0, 1.3, 0)
	add_child(arm)
	Toys.tube(arm, Vector3(0, 0.14, 0), 0.05, 0.28, brass)
	var bar := Toys.tube(arm, Vector3(0.13, 0.05, 0), 0.012, 0.3, brass)
	bar.rotation.z = PI / 2.0
	Toys.ball(arm, Vector3(0.29, 0.05, 0), Vector3.ONE * 0.06, main.toys.paint(Color(0.7, 0.1, 0.08)))
	Toys.solid(self, post, Vector3(0.12, 1.4, 0.12))
	var steam := Hearth.new(Vector3.ZERO, 1.0).cloud(40, 1.6, Color(0.8, 0.82, 0.84, 0.35), 0.5, 3.4, 0.06)
	steam.position = arm.position + Vector3(0, 0.3, 0)
	steam.emitting = false
	add_child(steam)
	main.toys.add("whistle", 0, 1, func(_to: int, loud: bool) -> void:
		if not loud:
			return
		main.ears.crash("whistle", arm.position, 6.0)
		steam.emitting = true
		main.birds.scare(Vector3(arm.position.x, 0, arm.position.z), 90.0, false)
		var nod := create_tween()
		nod.tween_property(arm, "rotation:z", -0.35, 0.15)
		nod.tween_interval(1.8)
		nod.tween_property(arm, "rotation:z", 0.0, 0.3)
		nod.tween_callback(func() -> void: steam.emitting = false))
	main.toys.shared(arm.position, "Blow the shift whistle", func() -> void:
		if steam.emitting:
			return
		main.toys.turn("whistle")
		main.feats.mark("toys", "whistle"), 1.9)


func build_slab() -> void:
	var foot := floor_at(SLAB)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.004, 0.004, 0.005)
	black.roughness = 0.12
	black.metallic_specular = 0.7
	Toys.box(self, foot + Vector3(0, 1.45, 0), Vector3(1.36, 3.06, 0.34), black)
	Toys.solid(self, foot + Vector3(0, 1.45, 0), Vector3(1.36, 3.06, 0.34))
	slab_hum = main.toys.sound(self, "rod_hum", foot + Vector3(0, 1.5, 0), 3.0, 16.0, true)
	slab_hum.pitch_scale = 0.42
	slab_hum.volume_db = -8.0
	main.toys.spot(foot + Vector3(0, 1.3, 0), "Touch the slab", func() -> void:
		main.hud.announce("One by four by nine. My word. It is full of glass.")
		main.ears.crash("beam", slab_hum.position, -4.0)
		main.toys.sparkle(foot + Vector3(0, 0.2, 0.3), Color(0.8, 0.85, 1.0), 70, 2.8, 1.8)
		main.feats.mark("eggs", "slab"), 2.2)


func build_booth() -> void:
	booth = Node3D.new()
	add_child(booth)
	var blue: Material = main.toys.paint(Color(0.06, 0.16, 0.42))
	var deep: Material = main.toys.paint(Color(0.04, 0.10, 0.28))
	Toys.box(booth, Vector3(0, 0.06, 0), Vector3(1.4, 0.12, 1.4), deep)
	Toys.box(booth, Vector3(0, 1.2, 0), Vector3(1.16, 2.2, 1.16), blue)
	Toys.box(booth, Vector3(0, 2.42, 0), Vector3(1.32, 0.24, 1.32), deep)
	Toys.box(booth, Vector3(0, 2.6, 0), Vector3(1.05, 0.14, 1.05), blue)
	var beacon := Toys.tube(booth, Vector3(0, 2.78, 0), 0.07, 0.2, main.toys.glow(Color(0.8, 0.9, 1.0), 1.8))
	beacon.name = "beacon"
	for turn in 4:
		var side := Node3D.new()
		side.rotation.y = turn * PI / 2.0
		booth.add_child(side)
		for x: float in [-0.27, 0.27]:
			Toys.box(side, Vector3(x, 1.85, 0.585), Vector3(0.38, 0.4, 0.01), main.toys.glow(Color(1.0, 0.92, 0.7), 0.9))
			Toys.box(side, Vector3(x, 1.85, 0.59), Vector3(0.02, 0.4, 0.02), blue)
			Toys.box(side, Vector3(x, 1.85, 0.59), Vector3(0.38, 0.02, 0.02), blue)
			for y: float in [0.4, 0.88, 1.36]:
				Toys.box(side, Vector3(x, y, 0.585), Vector3(0.38, 0.38, 0.01), deep)
		for x: float in [-0.58, 0.58]:
			Toys.box(side, Vector3(x, 1.2, 0.58), Vector3(0.1, 2.3, 0.1), deep)
		Toys.box(side, Vector3(0, 2.4, 0.665), Vector3(0.98, 0.16, 0.01), main.toys.paint(Color(0.02, 0.02, 0.03)))
		Toys.words(side, "GLASS BOX", Vector3(0, 2.4, 0.675), 0.003, Color(1.3, 1.3, 1.2))
	booth_lamp = Toys.lamp(booth, Vector3(0, 2.8, 0), Color(0.75, 0.85, 1.0), 1.2, 5.0)
	Toys.solid(booth, Vector3(0, 1.2, 0), Vector3(1.26, 2.4, 1.26))
	main.toys.spot(booth, func() -> String: return "" if leaving else "Open the box", enter_booth, 2.4)
	move_booth(place_of_booth(), false)


func now_shared() -> float:
	return Time.get_unix_time_from_system() + clock_shift


func place_of_booth() -> int:
	return int(now_shared() / STAY) * 7 % BOOTHS.size()


func move_booth(to: int, loud: bool) -> void:
	booth_now = to
	if loud:
		leaving = true
		main.ears.crash("booth", booth.position + Vector3(0, 1.5, 0), 2.0)
		await fade_booth(false)
	booth.position = floor_at(BOOTHS[to])
	booth.rotation.y = to * 1.9
	if loud:
		await fade_booth(true)
		main.ears.crash("lever", booth.position + Vector3(0, 1.0, 0), 0.0)
	leaving = false


func fade_booth(on: bool) -> void:
	for i in 24:
		var level := float(i) / 23.0
		booth.visible = (sin(i * 1.55) * 0.5 + 0.5 < level) == on
		await get_tree().create_timer(0.17).timeout
	booth.visible = on
	booth.scale = Vector3.ONE


func enter_booth() -> void:
	main.feats.mark("eggs", "booth")
	main.hud.announce("It is bigger on the inside. It is a tunnel.")
	main.under.step_through(Under.AT + Vector3(24.6, 0.05, 21.4), PI * 0.75)


func build_swing() -> void:
	var foot := floor_at(SWING)
	var frame := Node3D.new()
	frame.position = foot
	frame.rotation.y = swing_yaw
	add_child(frame)
	var wood: Material = main.toys.paint(Color(0.30, 0.22, 0.14))
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.75, 0.75]:
			var leg := Toys.tube(frame, Vector3(x, 1.35, z / 2.0), 0.05, 2.95, wood)
			leg.rotation.x = -atan2(z, 2.75)
		Toys.solid(frame, Vector3(x, 1.0, 0), Vector3(0.12, 2.6, 0.5))
	var bar := Toys.tube(frame, Vector3(0, 2.7, 0), 0.055, 2.3, wood)
	bar.rotation.z = PI / 2.0
	seat = Node3D.new()
	seat.position = Vector3(0, 2.7, 0)
	frame.add_child(seat)
	for x: float in [-0.27, 0.27]:
		Toys.tube(seat, Vector3(x, -1.08, 0), 0.012, 2.16, main.toys.paint(Color(0.55, 0.47, 0.33)))
	Toys.box(seat, Vector3(0, -2.17, 0), Vector3(0.62, 0.04, 0.24), wood)
	main.toys.spot(frame.to_global(Vector3(0, 0.6, 0)), func() -> String: return "" if rider() else "Sit on the swing", ride, 2.2)


func rider() -> Node3D:
	var middle: Vector3 = seat.get_parent().global_position
	for one: Dictionary in main.crew.people.values():
		if one.from.get("state", "") == "sit" and Vector2(one.body.position.x - middle.x, one.body.position.z - middle.z).length() < 1.6:
			return one.body
	return null


func ride() -> void:
	var player: Player = main.player
	if player.state != "ground":
		return
	player.sit(player.global_position, seat.get_parent().global_rotation.y)
	if player.state == "sit":
		swinging = true
		swing_time = 0.0
		main.feats.mark("toys", "swing")


func sway(delta: float) -> void:
	var player: Player = main.player
	var frame: Node3D = seat.get_parent()
	if swinging and player.state != "sit":
		swinging = false
	if swinging:
		swing_time += delta
		seat.rotation.x = sin(swing_time * 2.05) * 0.62 * minf(1.0, swing_time / 7.0)
		player.global_position = seat.to_global(Vector3(0, -2.6, 0.02))
		player.body.rotation.y = frame.global_rotation.y
		return
	var other := rider()
	if other:
		var here := frame.to_local(other.position)
		seat.rotation.x = lerpf(seat.rotation.x, -asin(clampf(here.z / 2.6, -0.8, 0.8)), 1.0 - exp(-delta * 14.0))
	else:
		seat.rotation.x = lerpf(seat.rotation.x, 0.025 * sin(time * 1.1), 1.0 - exp(-delta * 1.2))


func build_phone() -> void:
	var top: Dictionary = main.player.cast(PHONE + Vector3(0, 1.6, 0), PHONE - Vector3(0, 1, 0))
	var foot: Vector3 = top.position if not top.is_empty() else PHONE
	var black: Material = main.toys.paint(Color(0.05, 0.05, 0.055))
	var stand := Node3D.new()
	stand.position = foot
	stand.rotation.y = 0.6
	add_child(stand)
	var lift := 0.0
	if foot.y < 0.4:
		lift = 0.7
		Toys.box(stand, Vector3(0, 0.34, 0), Vector3(0.4, 0.68, 0.34), main.toys.paint(Color(0.34, 0.25, 0.16)))
		Toys.solid(stand, Vector3(0, 0.34, 0), Vector3(0.4, 0.68, 0.34))
	Toys.box(stand, Vector3(0, lift + 0.05, 0), Vector3(0.2, 0.1, 0.17), black)
	var dial := Toys.tube(stand, Vector3(0, lift + 0.1, 0.04), 0.055, 0.02, main.toys.paint(Color(0.75, 0.73, 0.68)))
	dial.rotation.x = 0.3
	var grip := Toys.tube(stand, Vector3(0, lift + 0.15, -0.03), 0.017, 0.2, black)
	grip.rotation.z = PI / 2.0
	for x: float in [-0.1, 0.1]:
		Toys.ball(stand, Vector3(x, lift + 0.135, -0.03), Vector3.ONE * 0.06, black)
	ring = main.toys.sound(self, "phone", foot + Vector3(0, lift + 0.2, 0), 4.0, 30.0)
	main.toys.spot(ring.position, func() -> String: return "Answer the phone" if ringing > 0.0 else "Pick up the phone", answer, 2.0)


func answer() -> void:
	ring.stop()
	main.ears.at("lever", ring.position, -12.0)
	if ringing > 0.0:
		ringing = 0.0
		ring_in = randf_range(60.0, 150.0)
		var line: String = CALLS[randi() % CALLS.size()]
		main.hud.announce("\"%s\"  Click." % line)
		main.hud.add_line("Phone", line)
		main.feats.mark("eggs", "phone")
	else:
		main.hud.announce("Only a dial tone. It says nothing, very politely.")


func fireflies() -> void:
	for p: Vector3 in [Vector3(-56, 0, -70), Vector3(-66, 0, -56), Vector3(-72, 0, -30), Vector3(-52, 0, -38), Vector3(-80, 0, -74)]:
		var out := CPUParticles3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * 0.08
		out.mesh = quad
		out.material_override = main.toys.spark()
		out.amount = 26
		out.lifetime = 7.0
		out.preprocess = 7.0
		out.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		out.emission_box_extents = Vector3(8, 1.1, 8)
		out.gravity = Vector3.ZERO
		out.initial_velocity_min = 0.1
		out.initial_velocity_max = 0.45
		out.spread = 180.0
		out.color = Color(1.9, 2.4, 0.7)
		var blink := Curve.new()
		for k in 9:
			blink.add_point(Vector2(k / 8.0, 1.0 if k % 2 else 0.0))
		out.scale_amount_curve = blink
		out.visibility_range_end = 45.0
		out.position = floor_at(p) + Vector3(0, 1.3, 0)
		add_child(out)


func dance() -> void:
	var player: Player = main.player
	if player.state == "ground" and player.grounded:
		player.dancing = not player.dancing
		if player.dancing:
			main.feats.mark("toys", "dance")


func music_near(p: Vector3) -> bool:
	return radio != null and main.toys.value("radio") > 0 and radio.position.distance_to(p) < 14.0


func _physics_process(delta: float) -> void:
	if ball == null:
		return
	touched -= delta
	shove()
	roll(delta)


func _process(delta: float) -> void:
	time += delta
	if fireless():
		return
	var way := at - ball.position
	if way.length() > 0.001 and way.length() < 2.0:
		var axis := Vector3.UP.cross(way)
		if axis.length() > 0.0001:
			ball.global_rotate(axis.normalized(), way.length() / SIZE)
	ball.position = at
	sway(delta)
	var here: Vector3 = main.player.global_position
	if not leaving and place_of_booth() != booth_now:
		move_booth(place_of_booth(), booth.position.distance_to(here) < 60.0 or BOOTHS[place_of_booth()].distance_to(here) < 60.0)
	booth_lamp.light_energy = 1.0 + 0.6 * sin(time * 2.2)
	if slab_hum.playing != (slab_hum.position.distance_to(here) < 18.0):
		slab_hum.playing = not slab_hum.playing
	if ring.position.distance_to(here) < 24.0:
		ring_in -= delta
		if ring_in < 0.0:
			ring_in = 90.0
			ringing = 15.0
		if ringing > 0.0:
			ringing -= delta
			if not ring.playing:
				ring.play()


func fireless() -> bool:
	return slab_hum == null or ring == null
