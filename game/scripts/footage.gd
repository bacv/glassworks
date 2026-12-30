extends "res://scripts/trailer.gd"

const MORE := [["beams", 8.0], ["meadow", 8.0], ["bell", 8.0], ["swarm", 7.0], ["chase", 7.0], ["gap", 3.4], ["slide", 3.0], ["cat", 5.5], ["printer", 6.0], ["wizard", 6.0], ["wires", 6.0], ["cart", 9.0], ["tunnel", 7.0], ["arcade", 6.5], ["beam", 5.5]]
const LOOKS := ["amber", "cobalt", "rust", "moss", "plum", "slate", "coral", "olive"]
const DRONES := [0, 1, 2, 4, 5, 6]

var flock: Array[Vector3] = []
var ghosts := []


func shots() -> Array:
	return MORE


func cast_of(many: int, place: Callable, state := "ground") -> void:
	for i in many:
		var at: Array = place.call(i)
		actor(LOOKS[i % LOOKS.size()], i % 2 == 1, at[0], at[1]).state = state


func near(at: Vector3) -> void:
	main.player.place(at, 0.0)


func set_beams() -> void:
	eye.fov = 62


func beams(t: float, _delta: float) -> void:
	var e := soft(t)
	frame(along([Vector3(12.0, 1.5, -4.8), Vector3(8.0, 2.2, -4.4), Vector3(1.5, 4.4, -2.4), Vector3(-3.5, 6.0, 3.0)], e), along([Vector3(0.0, 2.6, 1.0), Vector3(-6.0, 2.8, 1.5), Vector3(-10.0, 2.6, 0.5), Vector3(-9.0, 1.2, -1.5)], e))


func set_meadow() -> void:
	eye.fov = 58


func meadow(t: float, _delta: float) -> void:
	var e := soft(t)
	frame(along([Vector3(29.6, 1.3, 32.2), Vector3(28.8, 2.0, 30.6), Vector3(25.0, 5.0, 27.0), Vector3(14.0, 13.5, 22.0)], e), along([Vector3(12.0, 5.0, 4.0), Vector3(10.0, 5.0, 2.0), Vector3(4.0, 7.0, -8.0), Vector3(-16.0, 13.0, -34.0)], e))


func set_bell() -> void:
	near(Vector3(-24.0, 11.4, -30.0))
	var at := Vector3(-30.3, 28.4, -45.0)
	at.y = ground(at)
	actor("amber", true, at, atan2(Bell.AT.x - at.x, Bell.AT.z - at.z))


func bell(t: float, _delta: float) -> void:
	if step == 0 and time > 1.3:
		step = 1
		actors[0].body.gesture("throw")
		main.bell.ring(false)
		main.birds.scare(Bell.AT * Vector3(1, 0, 1) + Vector3(0, 21.0, 0), 60.0, false)
		for one in main.birds.all:
			if one.state == "waits" and one.from.y > 15.0:
				one.to = Bell.AT + Vector3(randf_range(9.0, 20.0), randf_range(2.0, 9.0), randf_range(-9.0, 9.0))
	elif step == 1 and time > 4.4:
		step = 2
		main.bell.ring(false)
	var e := smoothstep(0.0, 1.0, t)
	var turn := lerpf(1.10, 1.95, e)
	frame(Bell.AT + Vector3(sin(turn), 0, cos(turn)) * lerpf(5.4, 21.0, e * e) + Vector3(0, lerpf(0.4, 6.5, e), 0), Bell.AT + Vector3(0, lerpf(-0.6, -2.5, e), 0))


func set_swarm() -> void:
	near(Vector3(40.0, 0.1, 16.0))
	eye.fov = 64
	flock.clear()
	for i in DRONES.size():
		var one: Dictionary = main.drones.all[DRONES[i]]
		one.state = Drones.FLYING
		one.yaw = -PI / 2.0
		one.faced = one.yaw
		flock.append(Vector3([0.0, -0.8, -0.9, -1.7, -1.8, -2.6][i], [0.0, 0.35, -0.1, 0.6, 0.15, 0.3][i], [0.0, 0.75, -0.8, 1.45, -1.5, 0.1][i]))
		one.node.position = Vector3(24.0, 12.6, -1.0) + flock[i]


func swarm(t: float, _delta: float) -> void:
	var lead := Vector3(24.0 + time * 6.6, 12.6 + sin(time * 0.9) * 0.5, -1.0)
	for i in DRONES.size():
		var one: Dictionary = main.drones.all[DRONES[i]]
		one.quiet = 0.0
		one.goal = lead + flock[i] + Vector3(0, sin(time * 2.3 + i) * 0.2, cos(time * 1.7 + i * 2.0) * 0.25)
		if time > 1.4 + i * 0.75 and step == i:
			step += 1
			var way: String = Drones.KINDS[DRONES[i]].own
			one.flip = {"way": way, "left": main.drones.length(DRONES[i], way) * 1.4, "whole": main.drones.length(DRONES[i], way) * 1.4}
	var e := soft(t)
	frame(lead + Vector3(lerpf(1.3, -0.4, e), lerpf(0.55, 0.05, e), lerpf(-1.3, 2.3, e)), lead + Vector3(-1.7, 0.1, 0))


func end_swarm() -> void:
	for i: int in DRONES:
		main.drones.all[i].flip = {}
		main.drones.go_home(i)


func set_chase() -> void:
	near(Vector3(30.0, 0.1, 30.0))
	eye.fov = 76
	actor("rust", false, Vector3(-14.0, 0.0, 13.5), PI / 2.0)
	var one: Dictionary = main.drones.all[1]
	one.state = Drones.FLYING
	one.yaw = -PI / 2.0
	one.node.position = Vector3(-18.0, 1.8, 13.5)


func chase(_t: float, delta: float) -> void:
	var one := actors[0]
	dash(one, Vector3(1, 0, 0), 6.6, delta)
	one.body.global_position.z = 13.5 + sin(time * 1.5) * 1.1
	var him: Vector3 = one.body.global_position
	var drone: Dictionary = main.drones.all[1]
	drone.quiet = 0.0
	drone.goal = him + Vector3(1.0 + sin(time * 0.9) * 0.4, 1.95 + sin(time * 1.9) * 0.3, sin(time * 1.2 + 0.7) * 0.7)
	var goal := him + Vector3(-2.7, 1.75 + sin(time * 1.3) * 0.3, sin(time * 1.1) * 1.0)
	eye.global_position = goal if delta == 0.0 else eye.global_position.lerp(goal, 1.0 - exp(-delta * 6.0))
	frame(eye.global_position, him + Vector3(1.5, 1.0, 0))
	eye.rotate_object_local(Vector3.BACK, sin(time * 1.1) * 0.13)


func end_chase() -> void:
	main.drones.go_home(1)


func set_gap() -> void:
	near(Vector3(51.0, 0.1, 14.0))
	eye.fov = 74
	for i in 4:
		var at := Vector3(43.0 - i * 1.5, 11.4, [-0.9, 0.9, -2.8, -0.2][i])
		at.y = ground(at)
		actor(LOOKS[i], i % 2 == 1, at, PI / 2.0)


func gap(t: float, delta: float) -> void:
	for i in 4:
		dash(actors[i], Vector3(1, 0, 0), [6.8, 6.9, 6.8, 7.0][i], delta)
	frame(Vector3(lerpf(52.2, 51.4, t), lerpf(5.2, 5.9, t), lerpf(0.4, -0.4, t)), Vector3(51.0, 11.0, -0.8))


func set_slide() -> void:
	near(Vector3(30.0, 0.1, 15.0))
	eye.fov = 56
	stand = Node3D.new()
	main.add_child(stand)
	stand.global_position = Vector3(31.4, 0, 9.6)
	Toys.box(stand, Vector3(0, 1.06, 0), Vector3(0.20, 0.07, 3.6), Relics.wood(Color("7a5a3c")))
	for z: float in [-1.6, 1.6]:
		Toys.box(stand, Vector3(0, 0.51, z), Vector3(0.44, 1.02, 0.44), Relics.wood(Color("8a6a48")))
	actor("amber", true, Vector3(23.0, 0.0, 9.9), PI / 2.0)
	actor("cobalt", false, Vector3(21.4, 0.0, 9.1), PI / 2.0)


func slide(t: float, delta: float) -> void:
	for i in 2:
		var one := actors[i]
		var x: float = one.body.global_position.x
		one.state = "slide" if x > 29.5 and x < 33.6 else ("roll" if x >= 33.6 and x < 35.8 else "ground")
		one.speed = 6.4 if one.state == "ground" else 5.6
		one.body.global_position.x += one.speed * delta
		one.body.global_position.y = maxf(ground(one.body.global_position * Vector3(1, 0, 1)), -0.1)
	var him: Vector3 = actors[0].body.global_position
	frame(Vector3(lerpf(35.2, 38.4, t), lerpf(0.35, 0.8, t), lerpf(12.0, 11.4, t)), Vector3(clampf(him.x, 27.0, 36.5), 0.75, 9.6))


func end_slide() -> void:
	stand.queue_free()


func set_cat() -> void:
	main.guests.home = true
	main.guests.gone_in = 300.0
	main.guests.settle()
	eye.fov = 34


func cat(t: float, _delta: float) -> void:
	var form: Node3D = main.folk.cast.reader.form
	var at: Vector3 = main.guests.cat.global_position + Vector3(0, 0.16, 0)
	round_it(at, form.rotation.y, lerpf(0.75, -0.45, soft(t)), lerpf(1.5, 1.05, t), 0.22)


func close_up(id: String, a: Vector3, b: Vector3, to: Vector3, onto: Vector3, t: float) -> void:
	var form: Node3D = main.folk.cast[id].form
	var e := soft(t)
	frame(form.to_global(a.lerp(b, e)), form.to_global(to.lerp(onto, e)))


func set_printer() -> void:
	near(main.folk.cast.redhat.form.to_global(Vector3(0, 0.1, 4.0)))
	eye.fov = 44


func printer(t: float, _delta: float) -> void:
	close_up("redhat", Vector3(1.1, 1.35, 1.7), Vector3(-0.7, 1.50, 2.6), Vector3(0.55, 1.0, 0.4), Vector3(0.15, 1.20, 0.2), t)


func set_wizard() -> void:
	near(main.folk.cast.sorcerer.form.to_global(Vector3(0, 0.1, 4.0)))
	eye.fov = 50


func wizard(t: float, _delta: float) -> void:
	var form: Node3D = main.folk.cast.sorcerer.form
	round_it(form.global_position + Vector3(0, 1.15, 0), form.rotation.y, lerpf(-0.85, 0.7, soft(t)), lerpf(3.2, 2.0, t), lerpf(-0.3, 0.35, t))


func set_wires() -> void:
	near(main.folk.cast.zones.form.to_global(Vector3(0, 0.1, 4.0)))
	eye.fov = 46


func wires(t: float, _delta: float) -> void:
	close_up("zones", Vector3(-1.25, 0.42, 1.95), Vector3(0.9, 1.15, 2.5), Vector3(-0.2, 0.18, 0.8), Vector3(0.0, 0.45, 0.6), t)


func go_under(at: Vector3) -> void:
	main.dunes.dress(false)
	main.under.dress(true)
	near(at)
	eye.environment = main.under.air
	eye.far = 90.0


func leave() -> void:
	main.dunes.arrive(false)
	near(Vector3(60, 0.3, 44))
	eye.environment = null


func set_cart() -> void:
	var cave: Cave = main.under.cave
	cave.along = 30.0
	cave.pace = 5.6
	go_under(cave.to_global(cave.frame(38.0).origin) + Vector3(0, 0.3, 0))
	eye.fov = 74
	for i in 3:
		actor(LOOKS[i], i % 2 == 1, cave.to_global(cave.frame(30.0).origin), 0.0).state = "sit"


func cart(t: float, _delta: float) -> void:
	var cave: Cave = main.under.cave
	cave.pace = 5.6
	var on := cave.cart.global_transform
	for i in 3:
		actors[i].body.global_transform = on * Transform3D(Basis.IDENTITY, Cave.SEATS[i])
	if time > 4.2 and step < 2:
		step += 1
		pass
	var e := smoothstep(0.35, 0.65, t)
	var from := on * Vector3(lerpf(0.75, 0.55, e), lerpf(1.75, 1.75, e), lerpf(1.9, -2.1, e))
	var to := on * Vector3(0, lerpf(0.85, 0.9, e), lerpf(-0.6, 3.5, e))
	if e > 0.0 and e < 1.0:
		var turn := lerpf(0.0, PI, e)
		from = on * Vector3(sin(turn) * 0.2 + lerpf(0.75, 0.55, e), 1.75, cos(turn) * 2.0 - 0.1)
		to = on * Vector3(0, 0.9, lerpf(-0.6, 3.5, e))
	frame(from, to)


func end_cart() -> void:
	main.under.cave.pace = 0.0
	leave()


func deep(s: float, off := 0.0) -> Vector3:
	return main.under.map.to_global(main.under.burrow.on_floor(0, s, off))


func set_tunnel() -> void:
	go_under(deep(9.0))
	eye.fov = 66
	actor("amber", true, deep(5.0), 0.0)
	actor("slate", false, deep(3.8, 0.4), 0.0)
	var torch := SpotLight3D.new()
	torch.light_color = Color(1.0, 0.92, 0.78)
	torch.light_energy = 9.0
	torch.spot_range = 14.0
	torch.spot_angle = 24.0
	torch.shadow_enabled = true
	torch.position = Vector3(0.22, 1.35, 0.35)
	torch.rotation.y = PI
	actors[0].body.add_child(torch)


func tunnel(t: float, _delta: float) -> void:
	for i in 2:
		var s: float = [5.0, 3.8][i] + time * 1.55
		var at := deep(s, [0.0, 0.35][i])
		var ahead := deep(s + 0.4, [0.0, 0.35][i])
		actors[i].body.global_position = at
		actors[i].body.rotation.y = atan2(ahead.x - at.x, ahead.z - at.z)
		actors[i].speed = 1.55
	var lead := 5.0 + time * 1.55
	frame(deep(lead + lerpf(3.4, 2.5, t), -0.55) + Vector3(0, lerpf(0.65, 1.35, t), 0), deep(lead) + Vector3(0, 1.15, 0))


func end_tunnel() -> void:
	leave()


func set_arcade() -> void:
	var room: Node3D = main.under.rooms.arcade
	go_under(room.to_global(Vector3(7.4, 0.1, 3.4)))
	eye.fov = 60
	for i in 3:
		var at := room.to_global(Vector3([6.6, 8.4, 9.6][i], 0.0, [2.35, 2.35, 3.0][i]))
		actor(LOOKS[i + 1], i % 2 == 0, at, room.global_rotation.y + [PI, PI, -2.3][i])


func arcade(t: float, _delta: float) -> void:
	var room: Node3D = main.under.rooms.arcade
	if step == 0 and time > 2.4:
		step = 1
		actors[2].state = "inspect"
	var e := soft(t)
	frame(room.to_global(Vector3(lerpf(12.0, 6.0, e), lerpf(1.4, 1.75, e), lerpf(6.4, 5.8, e))), room.to_global(Vector3(lerpf(8.4, 8.0, e), 1.15, 1.9)))


func end_arcade() -> void:
	leave()


func set_beam() -> void:
	go_under(Under.PAD + Vector3(2.6, 0.1, 0))
	eye.fov = 62
	var room: Node3D = main.under.rooms.beam
	cast_of(4, func(i: int) -> Array:
		var turn: float = [0, 3, 4, 5][i] * TAU / 6.0
		return [room.to_global(Vector3(22.5, 0.17, 19.6) + Vector3(cos(turn), 0, sin(turn)) * 1.05), room.global_rotation.y + PI + 0.1])


func beam(t: float, _delta: float) -> void:
	if step == 0 and time > 1.1:
		step = 1
		main.ears.crash("beam", Under.PAD + Vector3(0, 1, 0), 0.0)
		for one in actors:
			main.toys.sparkle(one.body.global_position, Color(0.7, 0.88, 1.0), 110, 1.9, 1.9)
	elif step == 1 and time > 2.5:
		step = 2
		for one in actors:
			one.body.visible = false
	var turn: float = lerpf(-0.5, 0.75, soft(t)) + main.under.rooms.beam.global_rotation.y
	round_it(Under.PAD + Vector3(0, 1.05, 0), PI, turn, lerpf(3.6, 3.0, t), lerpf(0.5, 0.0, t))


func end_beam() -> void:
	leave()

