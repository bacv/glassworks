extends Node3D

const WALK := 2.6
const RUN := 4.8
const JUMP := 5.4
const GRAVITY := 14.0
const AT := Vector3(1000, 0, 0)
const SEAT := Vector3(-2.6, 0, -0.42)
const HELP := "up / down or 0 to 6: strength    Tab: take over    WASD, Shift, Space, E: move, run, jump, sit    mouse: look    wheel: zoom    R: start again"
const ACTS := [
	{"name": "Idle", "time": 1.6, "side": 0.55, "far": 2.7},
	{"name": "Walk", "time": 2.4, "way": 1.0, "side": 0.75, "far": 2.25},
	{"name": "Run", "time": 2.6, "way": -1.0, "run": true, "to": -2.6, "side": -0.95, "far": 2.2},
	{"name": "Jump and land", "time": 2.3, "hop": true, "side": 0.45, "far": 2.9},
	{"name": "Quick turns", "time": 2.6, "spin": 0.52, "side": 0.2, "far": 2.1},
	{"name": "Sit down", "time": 1.7, "sit": true, "side": 0.95, "far": 2.3},
	{"name": "Run past", "time": 1.7, "way": 1.0, "run": true, "side": -0.55, "far": 2.2},
]

var body: Body
var camera: Camera3D
var label: Label
var velocity := Vector3.ZERO
var yaw := 0.0
var act := 0
var time := 0.0
var auto := true
var sitting := false
var orbit := 0.55
var lift := 0.10
var distance := 2.7
var spun := Vector2.ZERO
var zoom := 1.0
var middle := Vector3.ZERO
var failures := 0
var shots := {}
var clock := 0.0


func argument(key: String, fallback := "") -> String:
	return get_parent().argument(key, fallback)


func _ready() -> void:
	Look.bind_globals()
	body = Body.new(Color.WHITE, argument("body", "woman") == "woman")
	add_child(body)
	restart()
	if body.jiggle:
		body.jiggle.strength = argument("strength", str(Springs.EXTREME)).to_float()
	if argument("check"):
		set_physics_process(false)
		set_process(false)
		check_all.call_deferred()
		return
	stage()
	for pair: String in argument("shots").split(",", false):
		shots[pair.get_slice(":", 0).to_float()] = pair.get_slice(":", 1)


func restart() -> void:
	body.position = AT
	velocity = Vector3.ZERO
	act = 0
	time = 0.0
	yaw = 0.0
	sitting = false
	middle = AT + Vector3(0, 1.08, 0)
	zoom = argument("zoom", "1").to_float()


func slab(size: Vector3, at: Vector3, texture: String, scale_by: float, shade := 1.0) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = AT + at
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://textures/%s.png" % texture)
	material.albedo_color = Color(shade, shade, shade)
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * scale_by
	material.roughness = 0.95
	node.material_override = material
	add_child(node)


func stage() -> void:
	slab(Vector3(90, 0.2, 60), Vector3(0, -0.1, 0), "concrete", 0.45, 0.8)
	slab(Vector3(90, 5.0, 0.4), Vector3(0, 2.5, -5.0), "brick", 0.5)
	slab(Vector3(90, 0.5, 0.5), Vector3(0, 0.25, -4.9), "cement", 0.5, 0.8)
	for i in 13:
		slab(Vector3(0.28, 5.2, 0.6), Vector3(i * 4.0 - 24.0, 2.6, -4.85), "teal", 0.6, 0.9)
	slab(Vector3(0.62, 0.42, 0.42), SEAT + Vector3(0, 0.21, -0.16), "crate", 1.6)
	slab(Vector3(0.9, 0.9, 0.9), Vector3(-4.7, 0.45, -3.6), "crate", 1.1)
	slab(Vector3(0.7, 0.7, 0.7), Vector3(7.6, 0.35, -3.4), "crate", 1.3)
	var sun := DirectionalLight3D.new()
	sun.look_at_from_position(Vector3.ZERO, Vector3(0.04, -0.52, -0.85))
	sun.light_color = Color(1.0, 0.88, 0.72)
	sun.light_energy = 3.2
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 14.0
	add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.55, 0.66, 0.78)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.62, 0.70, 0.80)
	world.environment.ambient_light_energy = 0.9
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	world.environment.tonemap_exposure = 0.75
	add_child(world)
	camera = Camera3D.new()
	camera.fov = 40
	camera.near = 0.05
	camera.far = 90
	add_child(camera)
	camera.make_current()
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var canvas := CanvasLayer.new()
	label = Label.new()
	label.position = Vector2(28, 20)
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	canvas.add_child(label)
	if not argument("clean"):
		var help: Label = label.duplicate()
		help.text = HELP
		help.position.y = 676
		help.add_theme_font_size_override("font_size", 17)
		canvas.add_child(help)
	add_child(canvas)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask:
		spun -= event.relative * Vector2(0.006, -0.004)
	elif event is InputEventMouseButton and event.pressed:
		zoom = clampf(zoom * {MOUSE_BUTTON_WHEEL_UP: 0.9, MOUSE_BUTTON_WHEEL_DOWN: 1.1}.get(event.button_index, 1.0), 0.35, 2.5)
	elif event is InputEventKey and event.pressed:
		var key: Key = event.physical_keycode
		if key == KEY_ESCAPE:
			get_tree().quit()
		elif key == KEY_TAB and not event.echo:
			auto = not auto
			sitting = false
		elif key == KEY_R:
			restart()
		elif key == KEY_E and not auto:
			sitting = not sitting
		elif body.jiggle and key >= KEY_0 and key <= KEY_6:
			body.jiggle.strength = key - KEY_0
		elif body.jiggle and key in [KEY_UP, KEY_DOWN]:
			body.jiggle.strength = clampf(body.jiggle.strength + (0.25 if key == KEY_UP else -0.25), 0.0, 6.0)


func play(delta: float) -> void:
	var one: Dictionary = ACTS[act]
	time += delta
	var way: float = one.get("way", 0.0)
	if one.has("to") and (body.position.x - AT.x - one.to + velocity.x * 0.09) * way > 0.0:
		way = 0.0
	sitting = one.has("sit")
	if not sitting:
		body.position.z = lerpf(body.position.z, AT.z, 1.0 - exp(-delta * 6.0))
	if way != 0.0:
		yaw = way * PI / 2.0
	elif one.has("spin"):
		yaw = [2.4, 0.0, -2.4, 0.0, 2.6][mini(int(time / one.spin), 4)] if time < one.time - 0.4 else 0.0
	else:
		yaw = 0.0
	move(Vector3(way, 0, 0), one.has("run"), one.has("hop") and time > 0.12 and time < 1.6, delta)
	if time >= one.time:
		time = 0.0
		act = (act + 1) % ACTS.size()


func move(way: Vector3, fast: bool, hop: bool, delta: float) -> void:
	var goal := way * (RUN if fast else WALK)
	var grounded := body.position.y <= 0.0
	var grip := 1.0 - exp(-delta * (11.0 if grounded else 3.0))
	velocity.x = lerpf(velocity.x, goal.x, grip)
	velocity.z = lerpf(velocity.z, goal.z, grip)
	velocity.y -= GRAVITY * delta
	if hop and grounded:
		velocity.y = JUMP
	body.position += velocity * delta
	if sitting:
		var seat := AT + SEAT
		body.position = seat if body.position.distance_to(seat) > 2.0 else body.position.lerp(seat, 1.0 - exp(-delta * 10.0))
		yaw = 0.0
	if body.position.y <= 0.0:
		body.position.y = 0.0
		velocity.y = maxf(velocity.y, 0.0)
	body.rotation.y = lerp_angle(body.rotation.y, yaw, 1.0 - exp(-delta * 12.0))
	var state := "sit" if sitting else ("air" if body.position.y > 0.02 else "ground")
	body.animate(state, Vector2(velocity.x, velocity.z).length(), delta)


func steer(delta: float) -> void:
	var stick := Input.get_vector("left", "right", "forward", "back")
	var way := Basis(Vector3.UP, orbit + spun.x) * Vector3(stick.x, 0, stick.y)
	if way.length() > 0.1:
		sitting = false
		yaw = atan2(way.x, way.z)
	move(way.limit_length(1.0), Input.is_action_pressed("run"), Input.is_physical_key_pressed(KEY_SPACE), delta)


func _physics_process(delta: float) -> void:
	if auto:
		play(delta)
	else:
		steer(delta)


func _process(delta: float) -> void:
	clock += delta
	var one: Dictionary = ACTS[act]
	if auto and argument("side"):
		orbit = argument("side").to_float() + body.rotation.y
	elif auto:
		var soft := 1.0 - exp(-delta * 3.2)
		orbit = lerpf(orbit, one.side + 0.16 * sin(clock * 0.8), soft)
		distance = lerpf(distance, one.far, soft)
	var goal := body.position + Vector3(0, 0.78 if sitting else 1.02, 0)
	goal.y = 1.02 + (body.position.y * 0.75) - (0.24 if sitting else 0.0)
	var follow := 1.0 - exp(-delta * 9.0)
	middle = Vector3(lerpf(middle.x, goal.x, follow), lerpf(middle.y, goal.y, follow), lerpf(middle.z, goal.z, follow))
	var pitch := clampf(lift + spun.y, -0.2, 1.3)
	var out := Vector3(sin(orbit + spun.x) * cos(pitch), sin(pitch), cos(orbit + spun.x) * cos(pitch))
	var eye := middle + Vector3(0, argument("high", "0").to_float(), 0)
	camera.look_at_from_position(eye + out * distance * zoom, eye)
	label.text = "%s      strength %.2f" % [one.name if auto else "Your turn", body.jiggle.strength if body.jiggle else 0.0]
	for at: float in shots.keys():
		if clock >= at:
			var file: String = shots[at]
			shots.erase(at)
			save(file)


func save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(file)
	print("SHOT ", file)
	if shots.is_empty():
		get_tree().quit()


func check(what: String, ok: bool, detail: Variant) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, detail])
	failures += 0 if ok else 1


func most(seen: Dictionary) -> void:
	for called: String in body.jiggle.springs:
		var s: Dictionary = body.jiggle.springs[called]
		seen[called] = maxf(seen.get(called, 0.0), s.local.length())
		seen.sane = seen.get("sane", true) and s.local.is_finite() and s.speed.is_finite() and is_finite(s.flat) and body.jiggle.shape(called).is_finite()
		seen.over = maxf(seen.get("over", 0.0), s.local.length() - Springs.limit(body.jiggle.strength))
		seen.pace = maxf(seen.get("pace", 0.0), s.speed.length())
		seen.sum = seen.get("sum", 0.0) + s.local.length_squared()
		seen.count = seen.get("count", 0) + 1
	var tail: Array[Transform3D] = body.jiggle.links()
	for i in tail.size():
		var gap: float = (tail[i] * Springs.TAIL[i]).distance_to(Springs.TAIL[i])
		seen.tail = maxf(seen.get("tail", 0.0), gap)
		seen.sane = seen.sane and tail[i].is_finite()
	for i in range(1, tail.size()):
		var long: float = (tail[i] * Springs.TAIL[i]).distance_to(tail[i - 1] * Springs.TAIL[i - 1]) / Springs.TAIL[i].distance_to(Springs.TAIL[i - 1])
		seen.long = maxf(seen.get("long", 0.0), long)


func fresh_start(strength: float) -> void:
	restart()
	body.rotation = Vector3.ZERO
	body.phase = 0.0
	body.jiggle.strength = strength
	body.jiggle.reset()


func drive(seconds: float, fps: float, way: float, fast := false, hop := false) -> Dictionary:
	var seen := {}
	yaw = way * PI / 2.0
	for i in roundi(seconds * fps):
		move(Vector3(way, 0, 0), fast, hop, 1.0 / fps)
		most(seen)
	return seen


func whole_round(fps: float) -> Dictionary:
	var seen := {}
	var length := 0.0
	for one: Dictionary in ACTS:
		length += one.time
	for i in roundi(length * fps):
		play(1.0 / fps)
		most(seen)
	return seen


func biggest(seen: Dictionary) -> float:
	return body.jiggle.springs.keys().map(func(called: String) -> float: return seen[called]).max()


func smallest(seen: Dictionary) -> float:
	return body.jiggle.springs.keys().map(func(called: String) -> float: return seen[called]).min()


func brief(seen: Dictionary) -> String:
	return "BustL %.1f BustR %.1f RearL %.1f RearR %.1f tail %.1f cm" % [seen.BustL * 100, seen.BustR * 100, seen.RearL * 100, seen.RearR * 100, seen.tail * 100]


func check_all() -> void:
	await get_tree().process_frame
	var peaks := {}
	for fps: float in [20.0, 60.0, 144.0]:
		fresh_start(Springs.EXTREME)
		var walked := drive(3.0, fps, 1.0)
		check("%d fps: all springs move when walking" % fps, smallest(walked) > 0.006 and walked.tail > 0.03, brief(walked))
		drive(6.0, fps, 0.0)
		var rest := drive(1.0, fps, 0.0)
		check("%d fps: they settle at rest" % fps, biggest(rest) < 0.006 and rest.pace < 0.05 and rest.tail < 0.2, "%s, speed %.3f" % [brief(rest), rest.pace])
		fresh_start(Springs.EXTREME)
		var all := whole_round(fps)
		peaks[fps] = all
		check("%d fps: whole round stays inside the clamp" % fps, all.over <= 0.0005 and all.long <= 1.31, "%s, clamp %.1f, tail stretch %.2f" % [brief(all), Springs.limit(Springs.EXTREME) * 100, all.long])
		check("%d fps: no NaN" % fps, all.sane and walked.sane, all.sane)
	var typical := peaks.values().map(func(seen: Dictionary) -> float: return sqrt(seen.sum / seen.count) * 100.0)
	check("typical displacement is alike at 20, 60 and 144 fps", typical.max() < typical.min() * 1.35, "%.1f, %.1f, %.1f cm" % typical)
	fresh_start(0.0)
	var off := whole_round(60.0)
	check("strength 0 is rigid", biggest(off) == 0.0 and off.tail < 0.0005, brief(off))
	fresh_start(1.0)
	var natural := whole_round(60.0)
	check("strength 1 moves less than the demo", biggest(natural) < biggest(peaks[60.0]) * 0.6 and smallest(natural) > 0.004, brief(natural))
	fresh_start(6.0)
	var wild := whole_round(60.0)
	check("strength 6 stays inside the clamp", wild.sane and wild.over <= 0.0005 and wild.long <= 1.31, brief(wild))
	fresh_start(Springs.EXTREME)
	drive(0.5, 60.0, 0.0)
	var before: int = body.jiggle.resets
	body.position += Vector3(40, 3, -25)
	body.position.y = 0.0
	var jumped := drive(0.5, 60.0, 0.0)
	check("a teleport resets instead of kicking", body.jiggle.resets == before + 1 and biggest(jumped) < 0.008 and jumped.sane, "%s, resets %d" % [brief(jumped), body.jiggle.resets - before])
	fresh_start(Springs.EXTREME)
	drive(1.0, 60.0, 1.0, true)
	before = body.jiggle.resets
	var seen := {}
	for hitch: float in [0.4, 1.0, 0.016, 0.25, 0.0001, 2.0]:
		move(Vector3(1, 0, 0), true, false, hitch)
		most(seen)
	var after := drive(3.0, 60.0, 0.0)
	after = drive(3.0, 60.0, 0.0)
	after = drive(1.0, 60.0, 0.0)
	check("frame hitches up to 2 s do no harm", seen.sane and seen.over <= 0.0005 and seen.long <= 1.31 and biggest(after) < 0.006, "worst %s, later %s" % [brief(seen), brief(after)])
	var start := Time.get_ticks_usec()
	for i in 600:
		body.jiggle.step(1.0 / 60.0)
	print("COST %.0f us per 60 fps step" % ((Time.get_ticks_usec() - start) / 600.0))
	print("JIGGLE %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)
