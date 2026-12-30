class_name Mate
extends Node3D

signal arrived(how: String)

const NAME := "user://agent.name"
const PACE := 2.6
const HURRY := 5.3
const CLIMB := 1.9
const SPRING := 3.0
const DROP := 4.5
const Ladders := preload("res://scripts/ladders.gd")
const Places := preload("res://scripts/places.gd")

var main: Node3D
var called := "Robin"
var body: Body
var tag: Label3D
var voice: Voice
var speech: Speech
var view: SubViewport
var eye: Camera3D
var path := PackedVector3Array()
var along := 0
var rungs := {}
const TELL := 0.1

var follows := false
var riding := false
var whom := ""
var goal := {}
var speed := 0.0
var state := "ground"
var stooped := 0.0
var dancing := 0.0
var seated := false
var asked := false
var stood := Vector3.ZERO
var again := 0.0
var since := 0.0
var trail: Array = []
var stamps: Array = []
var events: Array[Dictionary] = []
var map: RID
var region: RID
var beyond: RID
var deep: RID
var links := {}
var ready_to_walk := false


func _ready() -> void:
	if FileAccess.file_exists(NAME):
		called = FileAccess.get_file_as_string(NAME).strip_edges().left(16)
	body = Body.new(Figure.look(main.me + "+"))
	add_child(body)
	tag = Label3D.new()
	tag.text = called
	tag.position = Vector3(0, 2.02, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.pixel_size = 0.0045
	Lcd.open()
	tag.font = Lcd.words
	tag.font_size = 33
	tag.outline_size = 10
	tag.modulate = Color(0.62, 0.92, 1.0)
	add_child(tag)
	speech = Speech.of(body, main.me + "+")
	voice = speech.voice
	map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map, 0.15)
	NavigationServer3D.map_set_cell_height(map, 0.05)
	NavigationServer3D.map_set_active(map, true)
	region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(region, map)
	NavigationServer3D.region_set_navigation_mesh(region, load("res://world/nav.res"))
	beyond = NavigationServer3D.region_create()
	var sand: NavigationMesh = load("res://maps/dunes/nav.res")
	sand.cell_size = 0.15
	sand.cell_height = 0.05
	NavigationServer3D.region_set_map(beyond, map)
	NavigationServer3D.region_set_transform(beyond, Transform3D(Basis(), Dunes.AT))
	NavigationServer3D.region_set_navigation_mesh(beyond, sand)
	deep = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(deep, map)
	NavigationServer3D.region_set_transform(deep, Transform3D(Basis(), Under.AT))
	NavigationServer3D.region_set_navigation_mesh(deep, main.under.paths())
	for ladder: Dictionary in Ladders.all():
		join(Ladders.foot(ladder), Ladders.head(ladder), {"ladder": ladder}, 1.0, PACE / CLIMB)
	for hop: Array in load("res://world/nav.res").get_meta("hops", []):
		join(hop[0], hop[1], {"over": hop[2]}, 4.0, 1.0)
	var near: Vector3 = main.player.global_position + main.player.global_basis.x * 1.3
	global_position = near
	settle.call_deferred()


func join(from: Vector3, to: Vector3, how: Dictionary, toll: float, cost: float) -> void:
	var link := NavigationServer3D.link_create()
	NavigationServer3D.link_set_map(link, map)
	NavigationServer3D.link_set_start_position(link, from)
	NavigationServer3D.link_set_end_position(link, to)
	NavigationServer3D.link_set_bidirectional(link, true)
	NavigationServer3D.link_set_enter_cost(link, toll)
	NavigationServer3D.link_set_travel_cost(link, cost)
	links[link] = how


func settle() -> void:
	var beside := global_position
	var end := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0 and floor_at(Dunes.HOME).distance_to(Dunes.HOME) < 5.0 and floor_at(Dunes.LANDING).distance_to(Dunes.LANDING) < 5.0:
			break
	global_position = floor_at(beside)
	for place in Places.all():
		place.erase("stand")
	ready_to_walk = true


func _exit_tree() -> void:
	for link: RID in links:
		NavigationServer3D.free_rid(link)
	NavigationServer3D.free_rid(region)
	NavigationServer3D.free_rid(beyond)
	NavigationServer3D.free_rid(deep)
	NavigationServer3D.free_rid(map)


func floor_at(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(map, p)


func below(p: Vector3) -> Vector3:
	for drop in 6:
		var found := floor_at(p - Vector3(0, drop * 0.5, 0))
		if found.y < p.y + 0.3 and Vector2(found.x - p.x, found.z - p.z).length() < 0.5:
			return Vector3(p.x, found.y, p.z)
	return Vector3(p.x, 0, p.z)


func level(x: float, z: float) -> Vector3:
	var best := Vector3(x, 0, z)
	var least := INF
	var from := Vector3(x, 40, z)
	for i in 40:
		var hit: Dictionary = main.player.cast(from, Vector3(x, -4, z))
		if hit.is_empty():
			break
		var found := floor_at(hit.position)
		if absf(found.y - hit.position.y) < 0.3 and Vector2(found.x - x, found.z - z).length() < 0.5 and absf(found.y - global_position.y) < least:
			least = absf(found.y - global_position.y)
			best = found
		from.y = hit.position.y - 0.05
	return best


func note(what: Dictionary) -> void:
	events.append(what)
	if events.size() > 80:
		events.pop_front()


func on_ladder() -> bool:
	return rungs.has(along) and along < path.size()


func landing() -> int:
	var last := along
	while rungs.has(last + 1):
		last += 1
	return last


func route(to: Vector3) -> Dictionary:
	var ask := NavigationPathQueryParameters3D.new()
	ask.map = map
	ask.start_position = path[landing()] if on_ladder() else global_position
	ask.target_position = to
	ask.path_search_max_polygons = 0
	var answer := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(ask, answer)
	var points := PackedVector3Array()
	var steps := {}
	if answer.path.is_empty():
		return {"points": points, "rungs": steps}
	if on_ladder():
		for i in range(along, landing() + 1):
			steps[points.size()] = rungs[i]
			points.append(path[i])
	for i in answer.path.size():
		if i > 0 and links.has(answer.path_rids[i - 1]):
			var how: Dictionary = links[answer.path_rids[i - 1]]
			if how.has("ladder"):
				by_ladder(points, steps, how.ladder, answer.path[i - 1], answer.path[i])
			else:
				by_hop(points, steps, how.over, answer.path[i - 1], answer.path[i])
		else:
			points.append(answer.path[i])
	return {"points": points, "rungs": steps}


func rung(points: PackedVector3Array, steps: Dictionary, p: Vector3, manner: String, pace: float, yaw: float) -> void:
	steps[points.size()] = {"state": manner, "pace": pace, "yaw": yaw}
	points.append(p)


func by_ladder(points: PackedVector3Array, steps: Dictionary, ladder: Dictionary, from: Vector3, to: Vector3) -> void:
	var yaw := atan2(-ladder.nx, -ladder.nz)
	var up := to.y > from.y
	rung(points, steps, Vector3(ladder.x, from.y, ladder.z), "ground" if up else "climb", CLIMB, yaw)
	rung(points, steps, Vector3(ladder.x, to.y, ladder.z), "climb", CLIMB, yaw)
	rung(points, steps, to, "climb" if up else "ground", CLIMB, yaw)


func by_hop(points: PackedVector3Array, steps: Dictionary, over: float, from: Vector3, to: Vector3) -> void:
	var yaw := atan2(to.x - from.x, to.z - from.z)
	var rise := "climb" if over - from.y > 0.7 else "air"
	rung(points, steps, Vector3(from.x, over, from.z), rise, SPRING, yaw)
	rung(points, steps, Vector3(to.x, over, to.z), rise, SPRING, yaw)
	rung(points, steps, to, "air", DROP, yaw)


func take(way: Dictionary) -> void:
	path = way.points
	rungs = way.rungs
	along = 0


func halt() -> void:
	if on_ladder():
		path = path.slice(0, landing() + 1)
	else:
		path = PackedVector3Array()
		rungs = {}
		along = 0


func go(to: Vector3, face: Vector3) -> bool:
	var way := route(to)
	if way.points.is_empty() or way.points[-1].distance_to(to) > 2.2:
		return false
	take(way)
	goal = {"face": face}
	stooped = 0.0
	return true


func stop() -> void:
	halt()
	follows = false
	goal = {}


func say(text: String) -> void:
	main.hud.add_line(called, text, true, main.me + "+")
	speech.say(text)
	if main.link:
		main.link.send({"t": "chat", "text": text, "as": called + " (agent)"})


func stoop() -> void:
	stooped = 4.0


func turn_to(p: Vector3) -> void:
	if on_ladder():
		return
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		body.rotation.y = atan2(d.x, d.z)


func beside(player: Player) -> Vector3:
	if player.state == "ladder":
		var ladder: Dictionary = player.climbing
		return Ladders.head(ladder) if player.global_position.y > (ladder.base + ladder.top) / 2.0 else Ladders.foot(ladder)
	if player.grounded and player.state == "ground":
		return player.global_position
	var hit := player.cast(player.global_position + Vector3(0, 0.2, 0), player.global_position - Vector3(0, 2.0, 0))
	return Vector3.INF if hit.is_empty() else hit.position


static func zone(p: Vector3) -> int:
	return 1 if Dunes.over_there(p) else (-1 if Under.below(p) else 0)


func cross(there: bool) -> void:
	jump((Dunes.LANDING if there else Dunes.HOME) + Vector3(1.4 if there else 0.0, 0, 0.0 if there else 1.4))


func jump(to: Vector3) -> void:
	seated = false
	asked = false
	halt()
	path = PackedVector3Array()
	rungs = {}
	along = 0
	global_position = floor_at(to)
	arrived.emit("across")


func leader() -> Dictionary:
	if whom.is_empty():
		return {"at": main.player.global_position, "foot": beside(main.player), "sits": main.player.state == "sit" and not main.player.strapped and not main.play.swinging, "yaw": main.player.body.rotation.y}
	if not main.crew.people.has(whom):
		return {}
	var one: Dictionary = main.crew.people[whom]
	var at: Vector3 = one.body.global_position
	return {"at": at, "foot": under(at, String(one.from.get("state", "ground"))), "sits": one.from.get("state", "") == "sit" and not main.under.cave.riders.has(whom), "yaw": one.body.rotation.y}


func under(at: Vector3, manner: String) -> Vector3:
	if manner == "climb":
		for ladder: Dictionary in Ladders.all():
			if Vector2(ladder.x - at.x, ladder.z - at.z).length() < 1.0 and at.y > ladder.base - 0.5 and at.y < ladder.top + 0.5:
				return Ladders.head(ladder) if at.y > (ladder.base + ladder.top) / 2.0 else Ladders.foot(ladder)
	if Dunes.over_there(at) and not main.dunes.map:
		return floor_at(at)
	var hit: Dictionary = main.player.cast(at + Vector3(0, 0.2, 0), at - Vector3(0, 2.0, 0))
	return Vector3.INF if hit.is_empty() else hit.position


func in_cart() -> bool:
	var cave: Cave = main.under.cave
	if not follows or not whom.is_empty() or cave.seat < 0:
		if riding:
			riding = false
			jump(main.player.global_position + Vector3(0.8, 0, 0.3))
		return false
	if not riding and cave.free_seat() < 0:
		return false
	if not riding:
		riding = true
		halt()
	global_position = cave.cart.to_global(Cave.SEATS[2 if cave.seat != 2 else 1])
	body.position.y = 0.0
	body.rotation.y = cave.cart.global_rotation.y
	return true


func _physics_process(delta: float) -> void:
	var player: Player = main.player
	if in_cart():
		state = "sit"
		speed = 0.0
		body.animate(state, 0.0, delta)
		report(delta)
		return
	var ahead := leader() if follows else {}
	if follows and ahead.is_empty():
		stop()
		whom = ""
	if follows and zone(ahead.at) != zone(global_position):
		if zone(ahead.at) + zone(global_position) != 0 and zone(ahead.at) >= 0 and zone(global_position) >= 0:
			cross(Dunes.over_there(ahead.at))
		else:
			jump(ahead.at + Vector3(0.9, 0, 0))
	var far: float = global_position.distance_to(ahead.at) if follows else 0.0
	if seated:
		if along < path.size() or not asked and (not follows or not sits(ahead)):
			rise()
		else:
			state = "sit"
			speed = 0.0
			body.position.y = 0.0
			body.animate(state, 0.0, delta)
			report(delta)
			return
	elif follows and far < 4.5 and speed == 0.0 and sits(ahead) and sit_beside(ahead):
		return
	again -= delta
	if follows and again < 0.0:
		again = 0.35
		var to: Vector3 = ahead.foot
		if to.is_finite() and far > 2.4 and (along >= path.size() or path[-1].distance_to(to) > 1.0):
			var way := route(to)
			if not way.points.is_empty():
				take(way)
				goal = {"face": ahead.at}
		elif to.is_finite() and far <= 2.4:
			halt()
	speed = 0.0
	var manner := "ground"
	if along < path.size():
		var stride := HURRY if path_left() > 14.0 else lerpf(PACE, HURRY, smoothstep(3.0, 6.5, far))
		var left := delta
		while left > 0.0 and along < path.size():
			var step := path[along] - global_position
			var how: Dictionary = rungs.get(along, {})
			var pace: float = how.get("pace", stride)
			manner = how.get("state", "ground")
			speed = pace * (2.0 if manner == "climb" else 1.0)
			if how:
				body.rotation.y = lerp_angle(body.rotation.y, how.yaw, 1.0 - exp(-delta * 9.0))
			if step.length() <= left * pace:
				global_position = path[along]
				left -= step.length() / pace
				along += 1
			else:
				global_position += step.normalized() * left * pace
				if not how and Vector2(step.x, step.z).length() > 0.02:
					body.rotation.y = lerp_angle(body.rotation.y, atan2(step.x, step.z), 1.0 - exp(-delta * 9.0))
				left = 0.0
		if along >= path.size():
			path = PackedVector3Array()
			rungs = {}
			along = 0
			if goal.has("face"):
				turn_to(goal.face)
			arrived.emit("there")
	if manner == "ground":
		var hit := player.cast(global_position + Vector3(0, 0.7, 0), global_position - Vector3(0, 0.6, 0))
		if not hit.is_empty():
			body.position.y = lerpf(body.position.y, hit.position.y - global_position.y, 0.3)
	else:
		body.position.y = lerpf(body.position.y, 0.0, 0.3)
	stooped = maxf(0.0, stooped - delta)
	state = "inspect" if stooped > 0.0 and speed == 0.0 else manner
	dancing = 0.0 if speed > 0.0 else maxf(0.0, dancing - delta)
	if state == "ground" and speed == 0.0 and (dancing > 0.0 or player.dancing and player.global_position.distance_to(global_position) < 6.0):
		state = "dance"
	body.animate(state, speed, delta)
	report(delta)


func sits(ahead: Dictionary) -> bool:
	return ahead.get("sits", false)


func sit_beside(ahead: Dictionary) -> bool:
	var player: Player = main.player
	var turn := Basis(Vector3.UP, ahead.yaw)
	for side: float in [0.72, -0.72]:
		var spot: Vector3 = ahead.at + turn.x * side
		var under_seat := player.cast(spot - turn.z * 0.32 + Vector3(0, 1.0, 0), spot - turn.z * 0.32 + Vector3(0, 0.1, 0))
		if under_seat.is_empty() or absf(under_seat.position.y - ahead.at.y - 0.45) > 0.14:
			continue
		if not player.cast(ahead.at + Vector3(0, 0.95, 0), spot + Vector3(0, 0.95, 0)).is_empty():
			continue
		if main.crew.people.values().any(func(one: Dictionary) -> bool: return one.body.global_position.distance_to(spot) < 0.5):
			continue
		sit_down(spot, ahead.yaw)
		return true
	return false


func sit_down(at: Vector3, yaw: float) -> void:
	halt()
	path = PackedVector3Array()
	rungs = {}
	along = 0
	stood = global_position
	global_position = at
	body.rotation.y = yaw
	seated = true
	arrived.emit("there")


func rise() -> void:
	seated = false
	asked = false
	global_position = stood


func find_seat() -> bool:
	var ahead := leader()
	if not ahead.is_empty() and sits(ahead) and global_position.distance_to(ahead.at) < 5.0 and sit_beside(ahead):
		asked = true
		return true
	var best := 3.2
	var found := {}
	for id: String in main.wreck.chairs:
		var chair: Dictionary = main.wreck.chairs[id]
		if main.wreck.vacant(id) and chair.seat.distance_to(global_position) < best:
			best = chair.seat.distance_to(global_position)
			found = {"at": chair.seat, "yaw": chair.yaw}
	for one: Dictionary in main.dunes.seats:
		if one.at.distance_to(global_position) < best and not main.folk.sits(one.at) and main.player.global_position.distance_to(one.at) > 0.5:
			best = one.at.distance_to(global_position)
			found = one
	if found:
		sit_down(found.at, found.yaw)
		asked = true
	return not found.is_empty()


func report(delta: float) -> void:
	since += delta
	if since > TELL and main.link:
		since = 0.0
		var p := body.global_position
		trail.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(body.rotation.y, 0.01), Crew.STATES.find(state), speed])
		stamps.append(Time.get_ticks_msec())


func path_left() -> float:
	var sum := 0.0
	var at := global_position
	for i in range(along, path.size()):
		sum += at.distance_to(path[i])
		at = path[i]
	return sum


func share() -> Array:
	if trail.is_empty():
		return []
	var out := [{"k": "mate", "name": called, "path": trail.slice(-12), "times": stamps.slice(-12)}]
	trail = []
	stamps = []
	return out


func look_around(turn: float, tilt: float) -> PackedByteArray:
	if view == null:
		view = SubViewport.new()
		view.size = Vector2i(768, 432)
		view.world_3d = get_viewport().world_3d
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		eye = Camera3D.new()
		eye.fov = 75
		eye.near = 0.08
		eye.far = 260
		view.add_child(eye)
		add_child(view)
		eye.current = true
	eye.global_position = body.global_position + Vector3(0, 1.62, 0) + body.global_basis.z * 0.35
	eye.rotation = Vector3(deg_to_rad(tilt), body.rotation.y + PI - deg_to_rad(turn), 0)
	var world_look: Environment = main.look.environment.duplicate()
	world_look.tonemap_exposure = main.look.fitting(eye.global_position)
	eye.environment = world_look
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	return image.save_jpg_to_buffer(0.82) if image else PackedByteArray()
