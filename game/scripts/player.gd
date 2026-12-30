class_name Player
extends CharacterBody3D

const WALK := 2.6
const RUN := 4.8
const JUMP := 5.4
const GRAVITY := 14.0
const REACH := 1.7
const AIMED := 0.9
const STEP := 0.36
const SOLE := 0.26
const STEEP := 0.64
const SHOULDER := 0.45
const BEHIND := 3.3
const FOV := 62.0
const CLOSE := {"behind": 1.25, "shoulder": 0.50, "fov": 42.0}
const Ladders := preload("res://scripts/ladders.gd")

signal focused(item: Dictionary)

var rival := Callable()
var target_score := INF

var body: Body
var pivot: Node3D
var arm: Node3D
var reach := BEHIND
var zooming := false
var zoom := 0.0
var camera: Camera3D
var lamp: SpotLight3D
var state := "ground"
var shown := "ground"
var yaw := 0.0
var pitch := -0.12
var from := Vector3.ZERO
var to := Vector3.ZERO
var progress := 0.0
var coyote := 0.0
var items: Array[Dictionary] = []
var around: Array[Dictionary] = []
var sorted_at := -1000
var sorted_of := -1
var sorted_from := Vector3.INF
var target := {}
var inspecting := false
var held := false
var piloting := false
var driven := false
var wish := Vector2.ZERO
var want_jump := false
var want_run := false
var want_climb := false
var want_low := false
const TALL := 1.72
const LOW := 0.98
var park := Parkour.new()
var turning := 1.0
var edge := Rect2(-1000, -1000, 2000, 2000)
var trail: Array[Vector3] = []
var wedged := 0.0
var descending := false
var tried := {}
var post := Vector3.ZERO
var rescued := 0
var climbing := {}
var grounded := false
var slipping := Vector3.ZERO
var way_through: Array[Vector3] = []
var slipped := {"at": Vector3.INF, "way": Vector3.ZERO, "left": 0.0}
var checked := 0.0
var seat := ""
var home := Vector3(7.5, 0.1, 0.4)
var stood := Vector3.ZERO
var painting := false
var dancing := false
var leap := 0.0
var leaping := false
var hull := CollisionShape3D.new()
var ducked := false
var strapped := false
var kicked := 0.0
var sole := SphereShape3D.new()
var lens := SphereShape3D.new()


func _ready() -> void:
	park.player = self
	hull.shape = CapsuleShape3D.new()
	hull.shape.radius = 0.28
	duck(false)
	sole.radius = SOLE
	collision_mask = 1 | Glass.LAYER
	add_child(hull)
	floor_snap_length = 0.0
	floor_max_angle = deg_to_rad(50)
	Figure.skip = [get_rid()]
	body = Body.new()
	add_child(body)
	pivot = Node3D.new()
	pivot.top_level = true
	add_child(pivot)
	arm = Node3D.new()
	arm.position = Vector3(SHOULDER, 0, 0)
	pivot.add_child(arm)
	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = 0.08
	camera.position.z = reach
	camera.far = 260
	arm.add_child(camera)
	lamp = SpotLight3D.new()
	lamp.position = Vector3(0.35, -0.25, -0.35)
	lamp.light_color = Color(1.0, 0.86, 0.62)
	lamp.light_energy = 4.5
	lamp.spot_range = 17.0
	lamp.spot_angle = 34.0
	lamp.spot_angle_attenuation = 3.0
	lamp.spot_attenuation = 1.1
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.05
	lamp.visible = false
	pivot.add_child(lamp)
	place(global_position, yaw)


func duck(on: bool) -> void:
	ducked = on
	hull.shape.height = (LOW if on else TALL) - STEP
	hull.position.y = STEP + hull.shape.height / 2.0


func place(p: Vector3, angle: float) -> void:
	global_position = p
	yaw = angle
	body.rotation.y = angle + PI
	pivot.global_position = p + Vector3(0, 1.55, 0)


func _unhandled_input(event: InputEvent) -> void:
	if not piloting and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var fine := turning * lerpf(1.0, 0.6, zoom)
		yaw -= event.relative.x * 0.0026 * fine
		pitch = clampf(pitch - event.relative.y * 0.0024 * fine, -1.2, 0.9)


func read_input() -> void:
	if driven:
		return
	wish = Vector2.ZERO
	want_jump = false
	want_run = false
	want_climb = false
	want_low = false
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or inspecting or held:
		return
	wish = Input.get_vector("left", "right", "forward", "back")
	want_jump = Input.is_action_just_pressed("jump")
	want_run = Input.is_action_pressed("run")
	want_climb = Input.is_action_pressed("jump")
	want_low = Input.is_action_just_pressed("low")


func _physics_process(delta: float) -> void:
	read_input()
	match state:
		"mantle":
			mantle(delta)
		"ladder":
			ladder()
		"through":
			go_through(delta)
		"hang":
			park.hang(delta)
		"vault":
			park.vault(delta)
		"sit":
			velocity = Vector3.ZERO
			if (wish.length() > 0.3 or want_jump) and not strapped:
				stand_up()
		_:
			walk(delta)
	var speed := Vector2(velocity.x, velocity.z).length()
	shown = {"mantle": "mantle", "ladder": "climb", "through": "mantle"}[state] if state in ["mantle", "ladder", "through"] else ("air" if not grounded and coyote > 0.12 else "ground")
	kicked -= delta
	if park.on:
		shown = park.shown(shown)
	if state == "sit":
		shown = "sit"
	elif inspecting:
		shown = "inspect"
	elif piloting and shown == "ground":
		shown = "pilot"
	elif shown == "ground" and kicked > 0.0:
		shown = "kick"
	elif shown == "ground" and painting:
		shown = "paint"
	elif dancing and (shown != "ground" or wish.length() > 0.1):
		dancing = false
	elif dancing:
		shown = "dance"
	if state == "ladder":
		speed = absf(velocity.y) * 2.0
	body.animate(shown, speed, delta)
	look_for_items()
	keep_safe(delta)


func sit(at: Vector3, angle: float, on := "") -> void:
	if state != "ground" or not grounded:
		return
	stood = global_position
	seat = on
	state = "sit"
	velocity = Vector3.ZERO
	global_position = at
	body.rotation.y = angle


func stand_up() -> void:
	if state != "sit":
		return
	state = "ground"
	seat = ""
	velocity = Vector3.ZERO
	global_position = stood


func brink() -> float:
	var ahead := body.global_basis.z
	var edge := INF
	for i in 13:
		var at := global_position + ahead * (0.05 * i)
		var hit := cast(at + Vector3(0, 0.3, 0), at - Vector3(0, 0.3, 0))
		if hit.is_empty() or absf(hit.position.y - global_position.y) > 0.12:
			break
		edge = 0.05 * i
	if edge == INF or edge > 0.59:
		return INF
	for further: float in [0.12, 0.25, 0.4]:
		var at := global_position + ahead * (edge + further)
		if not cast(at + Vector3(0, 0.3, 0), at - Vector3(0, 0.6, 0)).is_empty():
			return INF
	var clear := cast(global_position + Vector3(0, 0.9, 0), global_position + ahead * (edge + 0.5) + Vector3(0, 0.9, 0)).is_empty()
	return edge if clear else INF


func sit_on_brink() -> void:
	var out := brink()
	if out != INF:
		sit(global_position + body.global_basis.z * (out - 0.10) - Vector3(0, 0.45, 0), body.rotation.y)


func kick() -> void:
	kicked = 0.38


func keep_safe(delta: float) -> void:
	if state != "ground":
		return
	var inside := Vector2(global_position.x, global_position.z).clamp(edge.position, edge.end)
	global_position.x = inside.x
	global_position.z = inside.y
	if global_position.y < -8.0:
		rescue()
	checked -= delta
	var due := checked <= 0.0
	if due:
		checked = 0.25
	if due and grounded and (trail.is_empty() or trail[-1].distance_to(global_position) > 1.2) and exits(6) > 5:
		trail.append(global_position)
		if trail.size() > 12:
			trail.pop_front()
	if wish.length() < 0.3 or post.distance_to(global_position) > 0.3:
		post = global_position
		wedged = 0.0
		tried.clear()
	wedged += delta
	tried[posmod(roundi((yaw + atan2(-wish.x, -wish.y)) / (PI / 2.0)), 4)] = true
	if due and wedged > 3.0 and jammed() or wedged > 7.0 and tried.size() > 2:
		wedged = 0.0
		rescue()


func flat_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func jammed() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.278
	capsule.height = (LOW if ducked else TALL) - 0.02 - STEP
	query.shape = capsule
	query.transform = Transform3D(Basis(), global_position + Vector3(0, STEP + 0.01 + capsule.height / 2.0, 0))
	query.exclude = [get_rid()]
	return exits(3) < 3 or not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func exits(enough := 8) -> int:
	var free := 0
	var raised := global_transform.translated(Vector3(0, STEP, 0))
	for i in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * 0.45
		if not test_move(global_transform, way) or not test_move(raised, way):
			free += 1
			if free >= enough:
				break
	return free


func rescue() -> void:
	rescued += 1
	var here := global_position
	while not trail.is_empty():
		var spot: Vector3 = trail.pop_back()
		if spot.distance_to(here) > 1.0:
			velocity = Vector3.ZERO
			place(spot + Vector3(0, 0.05, 0), yaw)
			return
	velocity = Vector3.ZERO
	place(home, yaw)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		zooming = false


func _process(delta: float) -> void:
	zooming = zooming and not piloting and not inspecting
	zoom = move_toward(lerpf(zoom, float(zooming), 1.0 - exp(-delta * 12.0)), float(zooming), delta * 0.2)
	var behind := lerpf(BEHIND, CLOSE.behind, zoom)
	var shoulder := lerpf(SHOULDER, CLOSE.shoulder, zoom)
	camera.fov = lerpf(FOV, CLOSE.fov, zoom)
	var goal := global_position + Vector3(0, 1.15 if inspecting or state == "sit" else 1.55, 0)
	pivot.global_position = pivot.global_position.lerp(goal, 1.0 - exp(-delta * 16.0))
	pivot.rotation = Vector3(pitch, yaw, 0)
	var from := lamp.global_position
	RenderingServer.global_shader_parameter_set("torch_at", Vector4(from.x, from.y, from.z, lamp.light_energy if lamp.visible else 0.0))
	RenderingServer.global_shader_parameter_set("torch_way", -lamp.global_basis.z)
	var middle := pivot.global_position
	var right := pivot.global_basis.x
	var wall := cast(middle, middle + right * (shoulder + 0.25))
	var room := shoulder if wall.is_empty() else clampf(middle.distance_to(wall.position) - 0.25, 0.0, shoulder)
	arm.position.x = room if room < arm.position.x else lerpf(arm.position.x, room, 1.0 - exp(-delta * 6.0))
	var start := middle + right * arm.position.x
	var back := pivot.global_basis.z
	var block := cast(start, start + back * (behind + 0.25))
	var free := behind if block.is_empty() else clampf(start.distance_to(block.position) - 0.25, 0.05, behind)
	free = minf(free, sweep(start, back * behind))
	reach = free if free < reach else lerpf(reach, free, 1.0 - exp(-delta * 8.0))
	camera.position.z = reach
	body.visible = piloting or reach > (0.75 if body.visible else 0.95)


func sweep(from: Vector3, motion: Vector3) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = lens
	query.exclude = [get_rid()]
	query.transform = Transform3D(Basis(), from)
	var state_now := get_world_3d().direct_space_state
	for radius: float in [0.18, 0.12, 0.08]:
		lens.radius = radius
		query.motion = Vector3.ZERO
		if state_now.intersect_shape(query, 1).is_empty():
			query.motion = motion
			return maxf(0.05, motion.length() * state_now.cast_motion(query)[0])
	return 0.05


func walk(delta: float) -> void:
	coyote = 0.0 if grounded else coyote + delta
	var direction := (Basis(Vector3.UP, yaw) * Vector3(wish.x, 0, wish.y)).limit_length(1.0)
	if park.on and park.step(direction, delta):
		return
	var speed := park.pace(want_run) if park.on else (RUN if want_run else WALK)
	var goal := direction * speed
	leaping = leaping and not grounded
	var grip := 11.0 if grounded else (0.6 if leaping else 3.0)
	if park.on and not leaping:
		grip = park.grip(grip)
	velocity.x = lerpf(velocity.x, goal.x, 1.0 - exp(-delta * grip))
	velocity.z = lerpf(velocity.z, goal.z, 1.0 - exp(-delta * grip))
	velocity.y -= GRAVITY * delta
	if direction.length() > 0.1:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(direction.x, direction.z), 1.0 - exp(-delta * 12.0))
	if want_jump:
		if try_mantle():
			return
		if coyote < 0.12:
			velocity.y = JUMP
			if leap and direction.length() > 0.3:
				velocity = direction.normalized() * leap + Vector3(0, JUMP, 0)
				global_position.y += 0.1
				leaping = true
			coyote = 1.0
	elif not grounded and velocity.y < 1.0 and direction.length() > 0.5 and try_mantle():
		return
	climbing = Ladders.grab(self, direction)
	if climbing:
		state = "ladder"
		velocity = Vector3.ZERO
		return
	if grounded and velocity.y <= 0.0:
		slip_past(direction, delta)
		velocity.y = 0.0
	move_and_slide()
	stand(delta)


func ground_below(from: float, to: float) -> float:
	var state_now := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sole
	query.exclude = [get_rid()]
	query.transform = Transform3D(Basis(), global_position + Vector3(0, from + SOLE, 0))
	query.motion = Vector3(0, to - from, 0)
	var free := state_now.cast_motion(query)
	if free[0] >= 1.0:
		return -INF
	if free[0] <= 0.0:
		return global_position.y
	return global_position.y + from + (to - from) * free[0]


func too_steep(height: float) -> bool:
	var above := Vector3(global_position.x, height + 0.3, global_position.z)
	var flat := 0
	for off: Vector3 in [Vector3.ZERO, Vector3(0.2, 0, 0), Vector3(-0.2, 0, 0), Vector3(0, 0, 0.2), Vector3(0, 0, -0.2)]:
		var hit := cast(above + off, above + off - Vector3(0, 0.7, 0))
		if not hit.is_empty() and hit.normal.y > STEEP:
			flat += 1
	return flat == 0


func stand(delta: float) -> void:
	if velocity.y > 0.1:
		grounded = false
		return
	var reach := -0.35 if grounded else -0.02
	var height := ground_below(STEP + 0.12, reach)
	if height == -INF or too_steep(height) and not is_on_floor():
		grounded = false
		return
	grounded = true
	velocity.y = 0.0
	var pace := 2.4 + Vector2(velocity.x, velocity.z).length()
	var next := move_toward(global_position.y, height, pace * delta)
	next = maxf(next, height - STEP * 0.8)
	move_and_collide(Vector3(0, next - global_position.y, 0))


func slip_past(direction: Vector3, delta: float) -> void:
	if direction.length() < 0.5:
		return
	var ahead := direction.normalized()
	slipped.left -= delta
	if slipped.left <= 0.0 or slipped.way.dot(ahead) < 0.985 or slipping == Vector3.ZERO and slipped.at.distance_to(global_position) > 0.06:
		slipping = way_round(ahead)
		slipped = {"at": global_position, "way": ahead, "left": 0.07 if slipping else 1.0}
	if slipping:
		velocity.x = slipping.x
		velocity.z = slipping.z


func way_round(ahead: Vector3) -> Vector3:
	if not test_move(global_transform, ahead * 0.1):
		return Vector3.ZERO
	var side := ahead.cross(Vector3.UP)
	var here := global_transform.translated(-ahead * 0.06)
	for way: Vector3 in [side, -side]:
		if test_move(here, way * 0.15):
			continue
		for off: float in [0.15, 0.3, 0.45, 0.6]:
			if off > 0.15 and test_move(here, way * off):
				break
			if not test_move(here.translated(way * off), ahead * 0.46):
				return way * WALK * 0.6 + ahead * 0.2
	return Vector3.ZERO


func face(spot: Vector3) -> void:
	var way := spot - camera.global_position
	yaw = atan2(-way.x, -way.z)
	pitch = asin(way.normalized().y)


func cast(a: Vector3, b: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a, b)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


func try_mantle() -> bool:
	var ahead := body.global_basis.z
	for reach: float in [0.55, 0.8]:
		var top := global_position + Vector3(0, 2.45, 0) + ahead * reach
		var hit := cast(top, top - Vector3(0, 2.05, 0))
		if hit.is_empty() or hit.normal.y < 0.75:
			continue
		var spot: Vector3 = hit.position + Vector3(0, 0.03, 0)
		if not cast(global_position + Vector3(0, 1.0, 0), Vector3(global_position.x, spot.y + 0.4, global_position.z)).is_empty():
			continue
		if not cast(Vector3(global_position.x, spot.y + 0.4, global_position.z), spot + Vector3(0, 0.4, 0)).is_empty():
			continue
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.30
		capsule.height = 1.72
		var room := PhysicsShapeQueryParameters3D.new()
		room.shape = capsule
		room.transform = Transform3D(Basis(), spot + Vector3(0, 0.89, 0))
		room.exclude = [get_rid()]
		if not get_world_3d().direct_space_state.intersect_shape(room, 1).is_empty():
			continue
		state = "mantle"
		from = global_position
		to = spot
		progress = 0.0
		velocity = Vector3.ZERO
		return true
	return false


func pass_through(points: Array[Vector3]) -> void:
	if state != "ground":
		return
	way_through = points
	state = "through"
	progress = 0.0
	velocity = Vector3.ZERO
	var ahead := points[2] - points[0]
	body.rotation.y = atan2(ahead.x, ahead.z)


func go_through(delta: float) -> void:
	progress = minf(progress + delta / 0.95, 1.0)
	var first := smoothstep(0.0, 0.5, progress)
	var last := smoothstep(0.5, 1.0, progress)
	global_position = way_through[0].lerp(way_through[1], first).lerp(way_through[2], last)
	if progress >= 1.0:
		state = "ground"
		coyote = 1.0


func mantle(delta: float) -> void:
	progress = minf(progress + delta * park.haste() / (0.35 + 0.25 * (to.y - from.y)), 1.0)
	var rise := smoothstep(0.0, 0.7, progress)
	var push := smoothstep(0.55, 1.0, progress)
	global_position = Vector3(lerpf(from.x, to.x, push), lerpf(from.y, to.y, rise), lerpf(from.z, to.z, push))
	if progress >= 1.0:
		state = "ground"
		park.risen()


func ladder() -> void:
	Ladders.climb(self, climbing)


func items_by(eye: Vector3) -> Array[Dictionary]:
	var tick := Engine.get_physics_frames()
	if tick >= sorted_at + 20 or tick < sorted_at or sorted_of != items.size() or eye.distance_to(sorted_from) > 1.0:
		sorted_at = tick
		sorted_of = items.size()
		sorted_from = eye
		around = items.filter(func(item: Dictionary) -> bool: return eye.distance_to(eye.clamp(item.low, item.high)) < REACH + 2.0)
	return around


func look_for_items() -> void:
	if inspecting:
		return
	var best := {}
	var score := INF
	var eye := global_position + Vector3(0, 1.2, 0)
	var sight := Sight.of(self)
	for item in items_by(eye):
		var reach := REACH + (0.4 if item.type == "hint" else 0.0)
		if eye.distance_to(eye.clamp(item.low, item.high)) > reach:
			continue
		var area: AABB = item.get("pick", AABB(item.low, item.high - item.low))
		var s := sight.box(area.position, area.end)
		if s < score and seen(eye, item):
			score = s
			best = item
	if best and rival.is_valid() and rival.call(sight) < score:
		best = {}
		score = INF
	if best.is_empty() and state == "sit" and seat:
		for item in items:
			if item.id == seat:
				best = item
	target_score = score
	if best != target:
		target = best
		focused.emit(target)


func seen(eye: Vector3, item: Dictionary) -> bool:
	var middle: Vector3 = (item.low + item.high) / 2.0
	if item.has("out") and (eye - middle).dot(item.out) < 0.05:
		return false
	var hit := cast(eye, middle)
	if hit.is_empty():
		return true
	return AABB(item.low, item.high - item.low).grow(0.25 if item.type == "hint" else 0.07).has_point(hit.position)
