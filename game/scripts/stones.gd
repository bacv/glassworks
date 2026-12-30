class_name Stones
extends Node3D

const HOLD := 6
const REACH := 1.9
const SPEED := 15.0

var main: Node3D
var lying: Array[Dictionary] = []
var around: Array[Dictionary] = []
var sorted_of := -1
var sorted_from := Vector3.INF
var newest := {}
var flying: Array[Dictionary] = []
var pocket := 3
var near := {}
var mesh: ArrayMesh
var material: ShaderMaterial
var news: Array = []


func _ready() -> void:
	mesh = pebble()
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/actor.gdshader")
	material.set_shader_parameter("tint", Color(0.55, 0.53, 0.50))
	material.set_shader_parameter("cloth", 1.0)
	scatter.call_deferred()


func pebble() -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 0.075
	ball.height = 0.11
	ball.radial_segments = 7
	ball.rings = 4
	var arrays := ball.get_mesh_arrays()
	var place: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colours := PackedColorArray()
	for i in place.size():
		var h := absi(hash(place[i].snappedf(0.001)))
		place[i] *= 0.82 + (h % 100) * 0.004
		colours.append(Color(0.5, 0.5, 0.5))
	arrays[Mesh.ARRAY_VERTEX] = place
	arrays[Mesh.ARRAY_COLOR] = colours
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func scatter() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var random := RandomNumberGenerator.new()
	random.seed = 41
	for room: Dictionary in main.hunt.world.rooms:
		var r: Array = room.rect
		var count := clampi(int((r[2] - r[0]) * (r[3] - r[1]) / 2200.0), 6, 40)
		for i in count:
			var p := Vector3(random.randf_range(r[0] + 6, r[2] - 6) / 10.0, 1.0, random.randf_range(r[1] + 6, r[3] - 6) / 10.0)
			var hit: Dictionary = main.player.cast(p, p - Vector3(0, 3, 0))
			if not hit.is_empty() and hit.normal.y > 0.8 and hit.position.y < 0.6:
				lay(hit.position, random.randf() * TAU)


func lay(at: Vector3, angle: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at + Vector3(0, 0.04, 0)
	node.rotation.y = angle
	node.visibility_range_end = 30.0
	add_child(node)
	lying.append({"node": node})


func closest(to: Vector3) -> Dictionary:
	var best := {}
	var least := REACH
	for one in lying:
		var d: float = one.node.position.distance_to(to + Vector3(0, 0.3, 0))
		if d < least:
			least = d
			best = one
	return best


func pick(to: Vector3) -> bool:
	var one := closest(to)
	if one.is_empty():
		return false
	one.node.queue_free()
	lying.erase(one)
	main.ears.at("pick", to, -4.0)
	return true


func close_by(here: Vector3) -> Array[Dictionary]:
	if sorted_of != lying.size() or here.distance_to(sorted_from) > 1.0 or not lying.is_empty() and not is_same(lying[-1], newest):
		sorted_of = lying.size()
		sorted_from = here
		newest = lying[-1] if lying else {}
		around = lying.filter(func(one: Dictionary) -> bool: return one.node.global_position.distance_to(here) < REACH + 2.0)
	return around


func aimed(sight: Sight) -> Dictionary:
	var out := {}
	var least := INF
	for one in close_by(main.player.global_position):
		if one.node.global_position.distance_to(main.player.global_position + Vector3(0, 0.3, 0)) > REACH + 0.6:
			continue
		var score := sight.ball(one.node.global_position, 0.10, Sight.LOOSE)
		if score < least:
			least = score
			out = {"one": one, "score": score}
	return out


func lift(one: Dictionary) -> void:
	if one in lying and pocket < main.wardrobe.room() and pick(one.node.position - Vector3(0, 0.3, 0)):
		pocket += 1


func pick_up() -> void:
	if near:
		lift(near)


func aim() -> void:
	if pocket <= 0:
		main.hud.announce("No stones. Look on the floor for some.")
		return
	pocket -= 1
	var camera: Camera3D = main.player.camera
	var ahead := -camera.global_basis.z
	var from: Vector3 = main.player.global_position + Vector3(0, 1.5, 0) + ahead * 0.35
	main.player.body.rotation.y = atan2(ahead.x, ahead.z)
	main.player.body.gesture("throw", 1.6)
	throw(from, goal_ahead(ahead), true)


func goal_ahead(ahead: Vector3) -> Vector3:
	var camera: Camera3D = main.player.camera
	var goal := camera.global_position + ahead * 30.0
	var query := PhysicsRayQueryParameters3D.create(camera.global_position + ahead * (main.player.reach + 0.1), goal, 1 | Glass.LAYER)
	query.exclude = [main.player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		goal = hit.position
	var bottle: Dictionary = main.bottles.strike(camera.global_position + ahead * maxf(0.0, main.player.reach - 0.3), goal)
	return bottle.at if bottle else goal


func throw(from: Vector3, goal: Vector3, mine: bool) -> void:
	var way := goal - from
	var time := way.length() / SPEED
	launch(from, way.normalized() * SPEED + Vector3(0, 4.9 * minf(time, 1.2), 0), mine)


func launch(from: Vector3, speed: Vector3, mine: bool) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = from
	add_child(node)
	flying.append({"node": node, "at": from, "speed": speed, "mine": mine, "age": 0.0})
	main.ears.at("throw", from, -6.0)
	if mine:
		news.append({"k": "stone", "at": cut(from), "speed": cut(speed)})


func cut(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]


func _physics_process(delta: float) -> void:
	near = aimed(Sight.of(main.player)).get("one", {}) if pocket < main.wardrobe.room() else {}
	for one in flying.duplicate():
		one.age += delta
		one.speed.y -= 9.8 * delta
		var next: Vector3 = one.at + one.speed * delta
		var query := PhysicsRayQueryParameters3D.create(one.at, next, 1)
		query.exclude = [main.player.get_rid()]
		var wall := get_world_3d().direct_space_state.intersect_ray(query)
		var end: Vector3 = wall.position if not wall.is_empty() else next
		var pane: Dictionary = main.glass.strike(one.at, end)
		if not pane.is_empty() and one.speed.length() > 3.0:
			if one.mine:
				main.feats.broke()
			main.glass.shatter(pane.id, pane.at, one.speed)
			if one.mine:
				news.append({"k": "pane", "id": pane.id, "at": cut(pane.at), "speed": cut(one.speed)})
			one.at = pane.at + one.speed.normalized() * 0.03
			one.speed *= 0.72
			one.node.position = one.at
			continue
		if one.mine:
			var plate: Dictionary = main.fair.strike(one.at, end)
			if plate:
				main.fair.hit(plate, one.speed)
				one.speed *= 0.7
		var bottle: Dictionary = main.bottles.strike(one.at, end)
		if bottle and one.speed.length() > 2.5:
			main.bottles.shatter(bottle.id, bottle.at, one.speed, one.mine)
			one.at = bottle.at
			one.speed *= 0.8
			one.node.position = one.at
			continue
		if wall.is_empty():
			one.at = next
			one.node.position = next
			one.node.rotate_x(delta * 9.0)
			if one.age > 8.0:
				one.node.queue_free()
				flying.erase(one)
			continue
		var push := absf(one.speed.dot(wall.normal))
		var struck: String = main.wreck.of_body(wall.collider)
		if struck and one.mine and one.speed.length() > Wreck.HARD:
			main.wreck.smash(struck, one.speed, true)
		if Bell.struck(wall.position) and push > 2.0:
			main.bell.ring(one.mine)
		if push > 3.0:
			main.birds.scare(wall.position, 5.0, one.mine)
		if push > 0.7:
			main.ears.knock(kind(wall), wall.position + wall.normal * 0.1, push)
		one.at = wall.position + wall.normal * 0.03
		one.speed = one.speed.bounce(wall.normal) * 0.42
		one.node.position = one.at
		if one.speed.length() < 0.9 and wall.normal.y > 0.6 or one.age > 8.0:
			lay(wall.position, randf() * TAU)
			one.node.queue_free()
			flying.erase(one)


func kind(hit: Dictionary) -> String:
	if main.wreck.of_body(hit.collider):
		return "wood"
	var part: String = hit.collider.get_parent().name
	if Under.below(hit.position):
		return "stone"
	if Dunes.over_there(hit.position):
		return main.dunes.ground(part)
	if not main.look.slots.has(part):
		return "stone"
	return main.ears.family(main.look.surface_kind(part, hit.face_index))


func hear(raw: Variant, from := "") -> void:
	if not raw is Dictionary:
		return
	match raw.get("k"):
		"wreck":
			main.replay.note(raw)
			main.wreck.hear(raw)
			return
		"paint":
			main.replay.note(raw)
			main.paint.keep(raw)
			return
		"bottle":
			main.replay.note(raw)
			main.bottles.hear(raw, from)
			return
		"toy":
			main.replay.note(raw)
			main.toys.hear(raw)
			return
		"panes":
			main.replay.note(raw)
			main.frames.hear(raw)
			return
		"party":
			main.party.hear(raw, from)
			return
		"call":
			main.talk.hear_call(raw, from)
			return
		"splash":
			main.poles.hear(raw)
			return
		"drone", "cargo":
			main.replay.note(raw)
			main.drones.hear(raw, from)
			return
		"rod":
			main.rods.hear(raw, from)
			return
		"animal":
			main.animals.hear(raw, from)
			return
		"beam":
			var to: Variant = raw.get("to")
			if (to is float or to is int) and to >= 0 and to < Under.TARGETS.size():
				main.under.beam(int(to))
			return
		"cycle":
			main.under.cycles.hear(raw, from)
			return
		"cart", "seat", "chime":
			main.under.cave.hear(raw, from)
			return
		"box", "plates", "plate", "rocket":
			main.fair.hear(raw, from)
			return
		"ball":
			main.replay.note(raw)
			main.play.hear(raw)
			return
		"bell":
			main.bell.ring(false)
			return
		"wave":
			var waver: String = from + ("+" if raw.get("mate") else "")
			if main.crew.people.has(waver):
				main.crew.people[waver].body.waving = 2.0
				main.greet(main.crew.people[waver].body.global_position, false)
			return
		"feat":
			if main.crew.people.has(from):
				main.feats.tell(main.crew.people[from].name, raw)
			return
		"look":
			if main.crew.people.has(from) and raw.get("w") is bool:
				var clothes: Variant = raw.get("c", 0)
				main.dress(main.crew.people[from].body, from, raw.w, int(clothes) & Wardrobe.EVERY if (clothes is float or clothes is int) and is_finite(clothes) else 0)
			return
		"line":
			main.folk.hear(raw)
			return
		"hold":
			if main.crew.people.has(from) and (raw.get("c") is float or raw.get("c") is int):
				main.paint.show_held(from, main.crew.people[from], int(raw.c))
			return
	var at := vector(raw.get("at"))
	var speed := vector(raw.get("speed"))
	if not at.is_finite() or not speed.is_finite() or at.length() > 1000.0 or speed.length() > 40.0:
		return
	match raw.get("k"):
		"stone":
			if main.crew.people.has(from):
				main.crew.people[from].body.gesture("throw", 1.6)
			if flying.size() < 40:
				launch(at, speed, false)
		"pane":
			var id := int(raw.get("id", -1))
			if id >= 0 and id < main.glass.panes.size() and main.glass.panes[id].middle.distance_to(at) < 4.0:
				if raw.get("one") is bool and raw.one:
					main.glass.smash(id, at, speed)
				else:
					main.glass.shatter(id, at, speed)


func vector(raw: Variant) -> Vector3:
	if not raw is Array or raw.size() != 3 or raw.any(func(v: Variant) -> bool: return not (v is float or v is int)):
		return Vector3.INF
	return Vector3(raw[0], raw[1], raw[2])
