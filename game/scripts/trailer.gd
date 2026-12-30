extends Node

const SHOTS := [["roofs", 5.4], ["paint", 6.0], ["node", 6.5], ["puzzles", 8.0], ["sofa", 5.5], ["edge", 5.5], ["sea", 7.5], ["book", 5.5], ["windows", 7.0], ["leap", 2.1], ["sheets", 3.4], ["bottles", 3.0], ["rise", 10.0]]
const RIDDLES := ["steam", "gongs", "tiles", "rainbow", "fuses"]
const PANES := [9.6, 19.5, 31.8, 43.5, 62.9]
const WALL := Vector3(36.0, 1.6, 3.456)
const DARK := 0.22

var main: Node3D
var eye: Camera3D
var cover: ColorRect
var actors: Array[Dictionary] = []
var shot := ""
var long := 1.0
var time := 0.0
var step := 0
var views := []
var cans := []
var hits := []
var stills := 0
var glow: OmniLight3D
var stand: Node3D
var pace := PackedFloat32Array()


func _ready() -> void:
	process_priority = 20
	main.player.driven = true
	eye = Camera3D.new()
	eye.near = 0.06
	eye.far = 420
	main.add_child(eye)
	glow = OmniLight3D.new()
	glow.light_color = Color(1.0, 0.90, 0.76)
	glow.omni_range = 9.0
	glow.position = Vector3(0.8, 0.9, 0.2)
	eye.add_child(glow)
	var canvas := CanvasLayer.new()
	canvas.layer = 9
	cover = ColorRect.new()
	cover.color = Color.BLACK
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(cover)
	add_child(canvas)
	run.call_deferred()


func shots() -> Array:
	return SHOTS


func run() -> void:
	stills = int(main.argument("stills", "0"))
	RenderingServer.render_loop_enabled = false
	var only: String = main.argument("only")
	for i in 40:
		await get_tree().process_frame
	main.open_menu(false)
	main.hud.visible = false
	for id: String in main.folk.cast:
		main.folk.cast[id].hailed = true
	Voice.on = false
	Bubbles.over(self).visible = true
	get_window().content_scale_factor = maxf(1.0, get_window().size.y / 720.0)
	if main.argument("best"):
		finest()
	main.player.place(Vector3(60, 0.3, 44), 0.0)
	eye.make_current()
	RenderingServer.render_loop_enabled = stills == 0
	for one: Array in shots():
		if only and not one[0] in only.split(","):
			continue
		await film(one[0], one[1])
	get_tree().quit()


func finest() -> void:
	var view := get_viewport()
	view.msaa_3d = Viewport.MSAA_4X
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = 1.5
	view.positional_shadow_atlas_size = 4096
	main.look.air.set_shader_parameter("steps", 40)
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)


func film(called: String, seconds: float) -> void:
	long = seconds
	time = 0.0
	step = 0
	hits = []
	eye.fov = 58
	eye.far = 620.0 if called == "sea" else 420.0
	glow.light_energy = {"sheets": 1.6, "puzzles": 1.3, "node": 0.4}.get(called, 0.0)
	call("set_" + called)
	for one in actors:
		one.body.animate(one.state, one.speed, 0.0)
	call(called, 0.0, 0.0)
	main.look.adapt(eye.global_position, 100.0)
	shot = called
	print("FILM %s starts %d" % [called, Engine.get_process_frames()])
	if stills:
		for k in stills:
			var goal := long * (k + 0.5) / stills
			while time < goal:
				await get_tree().process_frame
			shot = ""
			cover.color.a = 0.0
			main.look.adapt(eye.global_position, 100.0)
			for turn in 2:
				await get_tree().process_frame
				RenderingServer.force_draw(false)
			var dir: String = main.argument("out")
			DirAccess.make_dir_recursive_absolute(dir)
			get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [dir, called, k])
			shot = called
	else:
		while time < long:
			await get_tree().process_frame
	shot = ""
	for one in actors:
		one.body.queue_free()
	actors.clear()
	if has_method("end_" + called):
		call("end_" + called)


func _process(delta: float) -> void:
	main.player.visible = false
	if shot.is_empty():
		return
	if stills:
		delta = 1.0 / 24.0
	time += delta
	var t := clampf(time / long, 0.0, 1.0)
	call(shot, t, delta)
	for one in actors:
		one.body.animate(one.state, one.speed, delta)
	cover.color.a = maxf(1.0 - time / DARK, 1.0 - (long - time) / DARK)


func actor(id: String, woman: bool, at: Vector3, turn: float) -> Dictionary:
	var body := Body.new(Figure.look(id, woman))
	main.add_child(body)
	body.global_position = at
	body.rotation.y = turn
	var one := {"body": body, "state": "ground", "speed": 0.0, "vy": 0.0, "air": false}
	actors.append(one)
	return one


func soft(t: float) -> float:
	return smoothstep(0.0, 1.0, t) * 0.6 + t * 0.4


func frame(from: Vector3, to: Vector3) -> void:
	if from.distance_to(to) > 0.05:
		eye.look_at_from_position(from, to)


func round_it(middle: Vector3, front: float, turn: float, far: float, high: float) -> void:
	var way := Vector3(sin(front + turn), 0, cos(front + turn))
	var goal := middle + way * far + Vector3(0, high, 0)
	var hit: Dictionary = main.player.cast(middle, goal)
	if hit:
		goal = middle + (goal - middle) * maxf(0.3, (middle.distance_to(hit.position) - 0.3) / middle.distance_to(goal))
	frame(goal, middle)


func along(points: Array, t: float) -> Vector3:
	var s := clampf(t, 0.0, 0.9999) * (points.size() - 1)
	var i := int(s)
	var a: Vector3 = points[maxi(i - 1, 0)]
	var b: Vector3 = points[i]
	var c: Vector3 = points[i + 1]
	var d: Vector3 = points[mini(i + 2, points.size() - 1)]
	return b.cubic_interpolate(c, a, d, s - i)


func smash_near(at: Vector3, far: float, push: Vector3, most := 3) -> void:
	var glass: Glass = main.glass
	var done := 0
	for i in glass.panes.size():
		if done < most and not glass.broken.has(i) and glass.panes[i].middle.distance_to(at) < far:
			glass.smash(i, glass.panes[i].middle, push)
			done += 1


func ground(at: Vector3) -> float:
	var hit: Dictionary = main.player.cast(at + Vector3(0, 1.6, 0), at - Vector3(0, 12, 0))
	return hit.position.y if hit else -1.0


func dash(one: Dictionary, way: Vector3, speed: float, delta: float) -> void:
	var body: Body = one.body
	var at := body.global_position + way * speed * delta
	var floor_here := ground(at)
	var ahead := ground(at + way * 0.8)
	if not one.air and (ahead < at.y - 0.7 or ahead > at.y + 0.35):
		one.air = true
		one.vy = 5.4 if ahead < at.y - 0.7 else 4.9
	if one.air:
		one.vy -= 11.0 * delta
		at.y += one.vy * delta
		if one.vy < 0.0 and at.y <= floor_here:
			one.air = false
			at.y = floor_here
	else:
		at.y = move_toward(at.y, floor_here, delta * 5.0)
	body.global_position = at
	body.rotation.y = atan2(way.x, way.z)
	one.state = "air" if one.air else "ground"
	one.speed = speed


func set_roofs() -> void:
	for i in 4:
		var at := Vector3(25.5 - [0.0, 1.5, 0.9, 2.3][i], 11.5, [-0.9, 0.9, -2.8, -0.2][i])
		at.y = ground(at)
		actor(["amber", "cobalt", "rust", "moss"][i], i % 2 == 1, at, PI / 2.0)


func roofs(t: float, delta: float) -> void:
	for i in 4:
		dash(actors[i], Vector3(1, 0, 0), [6.3, 6.35, 6.25, 6.45][i], delta)
	var lead := Vector3.ZERO
	for one in actors:
		lead += one.body.global_position / 4.0
	var goal := lead + Vector3(lerpf(-4.6, -4.4, t), lerpf(3.2, 3.4, t), lerpf(2.8, 3.6, t))
	eye.global_position = goal if delta == 0.0 else eye.global_position.lerp(goal, 1.0 - exp(-delta * 5.0))
	frame(eye.global_position, lead + Vector3(0.9, 0.6, 0))


func set_paint() -> void:
	main.paint.set_physics_process(false)
	main.paint.held = 3
	main.paint.points = PackedVector3Array()
	main.paint.faces = PackedVector3Array()
	var painter := actor("amber", false, WALL + Vector3(-0.1, -1.6, 0.85), PI)
	painter.body.give(main.paint.tin(3))
	var pilot := actor("cobalt", true, WALL + Vector3(-1.7, -1.6, 2.3), 0.9)
	pilot.state = "pilot"
	var drone: Dictionary = main.drones.all[1]
	drone.state = Drones.FLYING
	drone.node.position = WALL + Vector3(0.6, 0.9, 3.0)


func paint(t: float, delta: float) -> void:
	var lines := [[Vector2(-0.42, 0.62), Vector2(-0.22, 0.66), Vector2(0.42, -0.62)], [Vector2(0.02, 0.06), Vector2(-0.2, -0.28), Vector2(-0.44, -0.62)]]
	var s := clampf((time - 0.4) / 3.4, 0.0, 1.0) * 2.0
	var i := mini(int(s), 1)
	if s < 2.0 and delta > 0.0:
		if i != step:
			step = i
			main.paint.finish()
		var p: Vector2 = lines[i][0].lerp(lines[i][1], (s - i) * 2.0) if s - i < 0.5 else lines[i][1].lerp(lines[i][2], (s - i) * 2.0 - 1.0)
		main.paint.idle += delta
		main.paint.dab(WALL + Vector3(p.x, p.y, 0), Vector3(0, 0, 1), 1.25)
		actors[0].body.global_position.x = lerpf(actors[0].body.global_position.x, WALL.x + p.x - 0.35, 0.06)
		actors[0].state = "paint"
	elif main.paint.points:
		main.paint.finish()
		actors[0].state = "ground"
	var drone: Dictionary = main.drones.all[1]
	drone.quiet = 0.0
	drone.goal = WALL + Vector3(0.7 + sin(time * 1.3) * 0.6, 0.75 + sin(time * 2.1) * 0.2, 2.9 + cos(time * 1.1) * 0.5)
	drone.yaw = time * 0.7
	var e := soft(t)
	frame(WALL + Vector3(lerpf(1.5, 3.4, e), lerpf(0.1, 0.35, e), lerpf(1.3, 5.6, e)), WALL + Vector3(lerpf(-0.1, -0.5, e), lerpf(0.1, -0.35, e), lerpf(0.0, 1.3, e)))


func end_paint() -> void:
	main.paint.held = -1
	main.paint.set_physics_process(true)
	main.drones.go_home(1)


func set_node() -> void:
	main.power.put("on_2", 1)


func node(t: float, _delta: float) -> void:
	var form: Node3D = main.folk.cast.mustache.form
	var f := form.global_basis.z
	var spin := smoothstep(0.12, 0.62, t)
	var from := form.global_position + f.rotated(Vector3.UP, lerpf(-0.5, 0.45, soft(t))) * lerpf(3.4, 2.3, soft(t)) + Vector3(0, lerpf(1.9, 1.35, t), 0)
	var light := (Vector3(-27.0, 8.6, -14.2) - from).normalized()
	var him := (form.global_position + Vector3(0, 0.75, 0) + f * 0.35 - from).normalized()
	frame(from, from + light.slerp(him, spin) * 3.0)


func set_puzzles() -> void:
	views = []
	for id: String in RIDDLES:
		var node_of: Node3D = main.locks.nodes[id] if main.locks.nodes.has(id) else main.quests.nodes[id]
		main.tale.vista(node_of.global_position + Vector3(0, 0.15, 0), node_of.global_basis.z, 2.8, 1.15, 0.3)
		views.append([main.tale.from, main.tale.goal, main.tale.at])


func puzzles(t: float, _delta: float) -> void:
	var s := minf(t * views.size(), views.size() - 0.001)
	var i := int(s)
	var v: Array = views[i]
	var side: Vector3 = (v[1] - v[2]).cross(Vector3.UP).normalized() * lerpf(-0.35, 0.35, s - i)
	frame(v[0].lerp(v[1], lerpf(0.25, 0.95, s - i)) + side, v[2])
	if i != step:
		step = i
		main.look.adapt(eye.global_position, 100.0)


func set_sofa() -> void:
	pass


func sofa(t: float, _delta: float) -> void:
	round_it(Vector3(90.4, 0.85, -35.7), 0.0, lerpf(-1.05, 1.05, soft(t)), lerpf(2.9, 2.2, t), 0.45)


func set_edge() -> void:
	pass


func edge(t: float, _delta: float) -> void:
	round_it(Vector3(54.0, 8.75, 8.2), -PI / 2.0, lerpf(-1.35, 1.25, soft(t)), lerpf(4.6, 3.0, t), lerpf(1.6, 0.5, t))


func set_sea() -> void:
	main.dunes.open()
	main.dunes.arrive(true)
	eye.environment = main.player.camera.environment


func sea(t: float, _delta: float) -> void:
	var mg: Vector3 = main.folk.cast.mg.form.global_position
	var out: Vector3 = mg + Vector3(0, 0, -40)
	if main.beach.swimmers.size() == 2:
		out = (main.beach.swimmers[0].body.global_position + main.beach.swimmers[1].body.global_position) / 2.0
	var e := 0.5 * t + 0.5 * smoothstep(0.3, 0.6, t)
	var way := out - mg
	var at := along([mg + Vector3(1.7, 1.35, -2.6), mg + Vector3(1.1, 1.1, -1.5), mg + way * 0.55 + Vector3(0.5, 1.6, 0), out - way.normalized() * 7.0 + Vector3(-1.0, 1.5, 0), out - way.normalized() * 4.3 + Vector3(-0.4, 0.95, 0)], e)
	var look := (mg + Vector3(0, 0.6, 0)).lerp(out + Vector3(0, 0.2, 0), smoothstep(0.26, 0.42, e))
	frame(at, look)


func end_sea() -> void:
	main.dunes.arrive(false)
	main.player.place(Vector3(60, 0.3, 44), 0.0)
	eye.environment = null


func set_book() -> void:
	main.guests.home = true
	main.guests.gone_in = 300.0
	main.guests.settle()


func book(t: float, _delta: float) -> void:
	var form: Node3D = main.folk.cast.reader.form
	var cat: Vector3 = main.guests.cat.global_position
	var middle := (form.global_position + Vector3(0, 0.95, 0)).lerp(cat + Vector3(0, 0.15, 0), 0.4)
	round_it(middle, form.rotation.y, lerpf(-0.95, 0.75, soft(t)), lerpf(2.7, 1.9, t), 0.4)


func set_windows() -> void:
	eye.fov = 88
	pace = PackedFloat32Array([0.0])
	for i in 720:
		var slow := false
		for wall: float in PANES:
			slow = slow or (i * 0.1 > wall - 2.8 and i * 0.1 < wall + 1.2)
		pace.append(pace[-1] + (4.0 if slow else 1.0))


func flown(t: float) -> float:
	var goal := t * pace[-1]
	var i := clampi(pace.bsearch(goal), 1, pace.size() - 1)
	return (i - 1 + (goal - pace[i - 1]) / (pace[i] - pace[i - 1])) / float(pace.size() - 1)


func windows(t: float, delta: float) -> void:
	var a := Vector3(42.96, 3.86, -59.5)
	var b := Vector3(46.3, 7.2, 12.0)
	var at := a.lerp(b, flown(t))
	var way := (b - a).normalized()
	var roll := 0.16 * sin(time * 2.3) + (TAU * smoothstep(0.90, 1.0, t))
	frame(at, at + way + Vector3(0, -0.02, 0))
	eye.rotate_object_local(Vector3.BACK, roll)
	if delta > 0.0:
		smash_near(at + way * 2.2, 1.6, -way * 2.0 + Vector3(0, 0.8, 0), 8)


func set_leap() -> void:
	eye.fov = 56
	actor("amber", false, Vector3(7.7, 0.05, 3.4), 0.0)
	actor("moss", true, Vector3(8.9, 0.05, 2.3), 0.0)


func leap(t: float, delta: float) -> void:
	for i in 2:
		var one := actors[i]
		var z: float = [3.4, 2.3][i] + time * 6.2
		var past := z - 10.12
		var high := maxf(0.0, 1.5 * (1.0 - pow(past / 2.6, 2.0)))
		one.body.global_position = Vector3([7.7, 8.9][i], 0.05 + high, minf(z, 19.0))
		one.state = "ground" if high <= 0.0 else ("vault" if past < 0.6 else "air")
		one.speed = 6.2 if z < 19.0 else 0.0
		if delta > 0.0 and absf(past) < 0.7:
			smash_near(one.body.global_position + Vector3(0, 0.9, 0.3), 1.2, Vector3(0, 1.4, 6.0), 8)
	frame(Vector3(lerpf(10.6, 12.6, t), lerpf(1.7, 2.3, t), lerpf(14.6, 18.6, t)), Vector3(8.3, lerpf(2.0, 1.2, t), lerpf(10.1, 13.4, t)))


func set_sheets() -> void:
	actor("rust", false, Vector3(-27.5, 0.12, -20.2), PI / 2.0)


func sheets(t: float, delta: float) -> void:
	var one := actors[0]
	var x := -27.5 + time * 5.6
	one.body.global_position = Vector3(x, ground(Vector3(x, 0.3, -20.2)), -20.2)
	one.speed = 5.6
	if delta > 0.0:
		for z: float in [-18.9, -21.4]:
			smash_near(Vector3(x + 0.2, 1.2, z), 0.9, Vector3(2.5, 1.0, -2.0 if z < -20.0 else 2.0), 2)
	frame(Vector3(x + 3.6, lerpf(1.1, 1.7, t), -20.0 + sin(time) * 0.3), Vector3(x, 1.0, -20.2))


func set_bottles() -> void:
	eye.fov = 42
	cans = []
	stand = Node3D.new()
	main.add_child(stand)
	stand.global_position = Vector3(31.0, 0, 7.2)
	var wood := Relics.wood(Color("7a5a3c"))
	Toys.box(stand, Vector3(0, 0.90, 0), Vector3(3.1, 0.05, 0.30), wood)
	for x: float in [-1.2, 1.2]:
		Toys.box(stand, Vector3(x, 0.44, 0), Vector3(0.44, 0.88, 0.40), Relics.wood(Color("8a6a48")))
	for i in 8:
		var at := stand.global_position + Vector3(-1.3 + i * 0.37, 0.925, 0)
		var before: Array = main.bottles.all.keys()
		main.bottles.add_loose(40 + i, at)
		for id: Variant in main.bottles.all:
			if not id in before:
				cans.append([id, at])


func bottles(t: float, _delta: float) -> void:
	var middle := stand.global_position + Vector3(0, 1.05, 0)
	frame(middle + Vector3(lerpf(-1.9, -0.6, t), lerpf(0.05, 0.30, t), lerpf(1.35, 1.9, t)), middle + Vector3(lerpf(-0.75, 0.45, t), 0.02, 0))
	while step < mini(int((time - 0.45) / 0.26), cans.size()):
		main.bottles.smash(cans[step][0], Vector3(2.4, 1.6, 0.6))
		step += 1


func end_bottles() -> void:
	stand.queue_free()


func set_rise() -> void:
	eye.fov = 60


func rise(t: float, delta: float) -> void:
	var e := soft(t)
	eye.fov = lerpf(62.0, 40.0, smoothstep(0.45, 1.0, t))
	var at := along([Vector3(91.6, 1.75, -26.57), Vector3(95.0, 1.95, -26.57), Vector3(99.0, 2.6, -26.57), Vector3(104.0, 14.0, -26.0), Vector3(92.0, 33.0, -22.0), Vector3(66.0, 44.0, -14.0)], e)
	var look := along([Vector3(82.0, 1.5, -28.0), Vector3(82.0, 1.7, -28.0), Vector3(80.0, 2.2, -28.5), Vector3(56.0, 2.0, -34.0), Vector3(20.0, 4.0, -40.0), Vector3(-14.0, 12.0, -44.0)], e)
	frame(at, look)
	if delta > 0.0 and at.x > 95.0 and at.x < 98.5:
		smash_near(Vector3(96.54, at.y, at.z), 1.5, Vector3(4, 0.8, 0), 8)
