class_name Fair
extends Node3D

const BOXES := [Vector3(27.0, 0, -3.2), Vector3(-577.9, 0, 18.4), Vector3(-36.8, 0, -73.6)]
const THROWER := Vector3(20.0, 0, -86.0)
const PLATES := 5
const FUSE := Vector3(100.0, 0, -14.0)
const CODE := [KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT, KEY_B, KEY_A]
const HOOD := Vector3(-565.86, 0, 26.3)

var main: Node3D
var boxed := false
var lid: Node3D
var hidden := {}
var plates: Array[Dictionary] = []
var disc: ArrayMesh
var cooling := 0.0
var typed: Array[int] = []
var heads := 0.0
var hood: Node3D
var hood_seen := 0.0
var rocket_in := 0.0
var still := 0.0


func _ready() -> void:
	for i in 4:
		await get_tree().physics_frame
	for at: Vector3 in BOXES:
		var pile := carton(1.0)
		pile.position = main.play.floor_at(at, 1.0)
		pile.rotation.y = at.x
		add_child(pile)
		main.toys.spot(pile.position + Vector3(0, 0.5, 0), func() -> String: return "" if boxed else "Hide under the cardboard box", wear.bind(true), 2.1)
	main.use.extra.push_front(offer)
	build_thrower()
	build_rocket()
	build_hood()
	main.toys.add("heads", 0, 1, func(_to: int, loud: bool) -> void:
		if loud:
			heads = 45.0
			main.ears.once("coin", -8.0)
			main.hud.announce("Big ideas."))


func carton(size: float) -> Node3D:
	var node := Node3D.new()
	var card: Material = main.toys.paint(Color(0.55, 0.40, 0.25))
	var tape: Material = main.toys.paint(Color(0.70, 0.58, 0.38))
	Toys.box(node, Vector3(0, 0.48 * size, 0), Vector3(0.82, 0.94, 0.72) * size, card)
	Toys.box(node, Vector3(0, 0.955 * size, 0), Vector3(0.10, 0.005, 0.725) * size, tape)
	Toys.box(node, Vector3(0, 0.78 * size, 0.362 * size), Vector3(0.10, 0.36, 0.004) * size, tape)
	Toys.box(node, Vector3(0.24 * size, 0.62 * size, 0.362 * size), Vector3(0.16, 0.05, 0.004) * size, main.toys.paint(Color(0.05, 0.05, 0.05)))
	Toys.words(node, "THIS SIDE UP", Vector3(0, 0.3 * size, 0.366 * size), 0.0022 * size, Color(0.25, 0.12, 0.08)).shaded = true
	return node


func wear(on: bool) -> void:
	if on == boxed:
		return
	boxed = on
	var player: Player = main.player
	if on:
		main.rods.drop()
		main.bottles.put_down()
		main.paint.hold(-1)
		lid = carton(1.0)
		player.add_child(lid)
		player.body.hide_in_box(true)
		main.hud.announce("Nobody ever suspects a box. Keep still when they look.")
		main.feats.mark("eggs", "box")
	else:
		lid.queue_free()
		lid = null
		player.body.hide_in_box(false)
	main.ears.at("rock_wood%d" % randi_range(0, 3), player.global_position + Vector3(0, 0.6, 0), -12.0)
	main.stones.news.append({"k": "box", "on": on})


func offer() -> Dictionary:
	return {"text": "Take the box off", "do": wear.bind(false)} if boxed else {}


func hear(raw: Dictionary, who: String) -> void:
	match raw.get("k"):
		"box":
			if main.crew.people.has(who) and raw.get("on") is bool:
				var body: Body = main.crew.people[who].body
				if is_instance_valid(hidden.get(who)):
					hidden[who].queue_free()
				hidden.erase(who)
				if raw.on:
					hidden[who] = carton(1.0)
					body.add_child(hidden[who])
				body.hide_in_box(raw.on)
				main.crew.people[who].tag.visible = not raw.on
		"plates":
			var turn: Variant = raw.get("n")
			if (turn is float or turn is int) and is_finite(turn):
				fling(int(turn))
		"plate":
			var i: Variant = raw.get("n")
			var at: Vector3 = main.stones.vector(raw.get("at"))
			if (i is float or i is int) and at.is_finite() and at.length() < 1000.0:
				for one in plates.duplicate():
					if one.number == int(i):
						burst(one, at, Vector3(0, 0, 4))
		"rocket":
			launch()


func history() -> Array:
	return [{"k": "box", "on": true}] if boxed else []


func build_thrower() -> void:
	var foot: Vector3 = main.play.floor_at(THROWER, 1.0)
	var steel: Material = main.toys.paint(Color(0.30, 0.33, 0.30))
	var holder := Node3D.new()
	holder.position = foot
	holder.rotation.y = PI
	add_child(holder)
	Toys.box(holder, Vector3(0, 0.25, 0), Vector3(0.7, 0.5, 0.5), steel)
	Toys.solid(holder, Vector3(0, 0.25, 0), Vector3(0.7, 0.5, 0.5))
	var arm := Toys.box(holder, Vector3(0.1, 0.55, 0), Vector3(0.9, 0.04, 0.08), main.toys.paint(Color(0.55, 0.2, 0.12)))
	arm.rotation.y = 0.5
	var board := Node3D.new()
	board.position = Vector3(-0.62, 0, 0.1)
	holder.add_child(board)
	Toys.box(board, Vector3(0, 0.55, 0), Vector3(0.06, 1.1, 0.06), main.toys.paint(Color(0.30, 0.22, 0.14)))
	main.hunt.board(board, Vector3(0, 1.0, -0.04), Vector3(0.62, 0.4, 0.03), Color(0.46, 0.36, 0.24))
	var words := Node3D.new()
	words.rotation.y = PI
	board.add_child(words)
	main.hunt.write(words, "PLATES! Press E, then throw stones.", Vector3(0, 1.0, 0.06), 0.56, 0.002, Color(1.0, 0.98, 0.92))
	main.toys.shared(foot + Vector3(0, 0.55, 0), func() -> String: return "Pull! Five glass plates" if cooling <= 0.0 else "", func() -> void:
		var turn := randi() % 100000
		main.stones.news.append({"k": "plates", "n": turn})
		main.stones.pocket = maxi(main.stones.pocket, Stones.HOLD)
		fling(turn), 2.2)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 18:
		var a := i * TAU / 18.0
		var b := (i + 1) * TAU / 18.0
		for side: float in [1.0, -1.0]:
			var points := [Vector3(0, 0.03 * side, 0), Vector3(cos(a), 0, sin(a)) * 0.17, Vector3(cos(b), 0, sin(b)) * 0.17]
			if side < 0.0:
				points.reverse()
			for p: Vector3 in points:
				tool.set_normal(Vector3(p.x, side * 0.6, p.z).normalized())
				tool.add_vertex(p)
	disc = tool.commit()


func fling(turn: int) -> void:
	if plates.size() > 20:
		return
	cooling = 7.5
	var random := RandomNumberGenerator.new()
	random.seed = turn
	var from: Vector3 = main.play.floor_at(THROWER, 1.0) + Vector3(0, 0.6, 0)
	main.ears.at("lever", from, 0.0)
	for i in PLATES:
		var angle := random.randf_range(-0.5, 0.5)
		plates.append({"number": turn * 10 + i, "wait": 0.6 + i * 1.15, "at": from, "speed": Vector3(sin(angle) * 5.0, random.randf_range(9.5, 11.5), -random.randf_range(3.0, 5.5)), "node": null})


func strike(from: Vector3, to: Vector3) -> Dictionary:
	for one in plates:
		if one.node and Geometry3D.get_closest_point_to_segment(one.at, from, to).distance_to(one.at) < 0.34:
			return one
	return {}


func hit(one: Dictionary, push: Vector3) -> void:
	main.feats.count("plates")
	main.stones.news.append({"k": "plate", "n": one.number, "at": main.stones.cut(one.at)})
	burst(one, one.at, push)


func burst(one: Dictionary, at: Vector3, push: Vector3) -> void:
	if not one.node:
		plates.erase(one)
		return
	var points := PackedVector3Array()
	for p: Vector3 in disc.get_faces():
		points.append(at + p)
	main.bottles.burst(points, push * 0.4, Color(0.95, 0.55, 0.25), at, 0.3)
	one.node.queue_free()
	plates.erase(one)


func fly(delta: float) -> void:
	for one in plates.duplicate():
		if one.wait > 0.0:
			one.wait -= delta
			if one.wait <= 0.0:
				var glass := StandardMaterial3D.new()
				glass.albedo_color = Color(1.0, 0.5, 0.15, 0.85)
				glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				glass.emission_enabled = true
				glass.emission = Color(1.0, 0.45, 0.12)
				glass.emission_energy_multiplier = 0.7
				one.node = Toys.shape(self, one.at, disc, glass)
				main.ears.at("throw", one.at, 2.0)
			continue
		one.speed.y -= 5.6 * delta
		one.speed *= 1.0 - 0.12 * delta
		var next: Vector3 = one.at + one.speed * delta
		var wall: Dictionary = main.player.cast(one.at, next)
		if not wall.is_empty():
			burst(one, wall.position + wall.normal * 0.05, wall.normal * 3.0)
			continue
		one.at = next
		one.node.position = next
		one.node.rotate_y(delta * 14.0)


func build_rocket() -> void:
	var foot: Vector3 = main.play.floor_at(FUSE, 1.0)
	for i in 5:
		var tube := Toys.tube(self, foot + Vector3((i - 2) * 0.16, 0.3, 0), 0.06, 0.6, main.toys.paint([Color(0.6, 0.12, 0.1), Color(0.15, 0.25, 0.5), Color(0.75, 0.6, 0.2)][i % 3]))
		tube.rotation.z = (i - 2) * -0.06
	Toys.box(self, foot + Vector3(0, 0.12, 0), Vector3(0.95, 0.24, 0.24), main.toys.paint(Color(0.34, 0.25, 0.16)))
	main.toys.shared(foot + Vector3(0, 0.5, 0), func() -> String: return "Light the fuse" if rocket_in <= 0.0 else "", func() -> void:
		main.stones.news.append({"k": "rocket"})
		main.feats.mark("toys", "rocket")
		launch(), 2.1)


func launch() -> void:
	if rocket_in > 0.0:
		return
	rocket_in = 20.0
	var from: Vector3 = main.play.floor_at(FUSE, 1.0) + Vector3(0, 0.6, 0)
	main.toys.sparkle(from - Vector3(0, 0.5, 0), Color(1.0, 0.7, 0.3), 30, 0.5, 1.2)
	await get_tree().create_timer(1.4).timeout
	for i in 6:
		shoot(from, i)
		await get_tree().create_timer(0.75).timeout


func shoot(from: Vector3, i: int) -> void:
	var tone: Color = [Color(1.0, 0.55, 0.2), Color(0.4, 0.7, 1.0), Color(0.5, 1.0, 0.5), Color(1.0, 0.4, 0.7), Color(1.0, 0.9, 0.5), Color(0.75, 0.5, 1.0)][i]
	var goal := from + Vector3((i - 2.5) * 4.0, 21.0 + (i % 3) * 3.0, 6.0 - (i % 2) * 5.0)
	var spark := Toys.ball(self, from, Vector3.ONE * 0.16, main.toys.glow(tone, 3.0))
	main.ears.crash("rocket", from, -2.0)
	var rise := create_tween()
	rise.tween_property(spark, "position", goal, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	await rise.finished
	spark.queue_free()
	main.ears.crash("boom", goal, 7.0)
	var bloom := CPUParticles3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * 0.42
	bloom.mesh = mesh
	var solid: StandardMaterial3D = main.toys.spark().duplicate()
	solid.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	bloom.material_override = solid
	bloom.amount = 170
	bloom.lifetime = 2.3
	bloom.one_shot = true
	bloom.explosiveness = 0.97
	bloom.spread = 180.0
	bloom.gravity = Vector3(0, -2.6, 0)
	bloom.initial_velocity_min = 5.0 if i % 2 else 8.0
	bloom.initial_velocity_max = 9.0 if i % 2 else 8.6
	bloom.damping_min = 2.2
	bloom.damping_max = 2.8
	bloom.color = tone * 1.25
	var fade := Curve.new()
	fade.add_point(Vector2(0, 1.0))
	fade.add_point(Vector2(0.6, 0.8))
	fade.add_point(Vector2(1, 0.0))
	bloom.scale_amount_curve = fade
	bloom.position = goal
	add_child(bloom)
	bloom.emitting = true
	var flash := Toys.lamp(self, goal - Vector3(0, 8, 0), tone, 5.0, 30.0)
	var dim := create_tween()
	dim.tween_property(flash, "light_energy", 0.0, 1.3)
	dim.tween_callback(flash.queue_free)
	main.birds.scare(from * Vector3(1, 0, 1), 60.0, false)
	get_tree().create_timer(4.0).timeout.connect(bloom.queue_free)


func build_hood() -> void:
	hood = Node3D.new()
	hood.position = HOOD
	hood.rotation.y = -PI / 2.0
	hood.visible = false
	add_child(hood)
	var body := Body.new({"wears": [], "dyes": {"skin": "141416", "shirt": "141416", "trousers": "101012", "leather": "0c0c0d", "hair": "0c0c0d"}})
	hood.add_child(body)
	Toys.ball(hood, Vector3(0, 1.62, -0.03), Vector3(0.34, 0.40, 0.36), main.toys.paint(Color(0.03, 0.03, 0.035)))
	Toys.ball(hood, Vector3(0, 1.60, 0.10), Vector3(0.21, 0.27, 0.16), main.toys.paint(Color(0.005, 0.005, 0.005)))


func haunt(delta: float) -> void:
	var player: Player = main.player
	var dark: bool = main.toys.value("lamps") == 0
	var near := player.global_position.distance_to(hood.position)
	if hood.visible:
		if near < 9.0 or not dark:
			hood.visible = false
			hood_seen = 40.0
			if near < 12.0:
				main.ears.at("throw", hood.position + Vector3(0, 1, 0), 0.0)
				main.hud.announce("\"Hello, friend.\" Nobody is there.")
				main.feats.mark("eggs", "hood")
	else:
		hood_seen -= delta
		if dark and near > 14.0 and near < 45.0 and hood_seen <= 0.0:
			hood.visible = true


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	typed.append(event.physical_keycode)
	if typed.size() > CODE.size():
		typed.pop_front()
	if typed == Array(CODE, TYPE_INT, "", null):
		typed.clear()
		main.toys.turn("heads")
		main.feats.mark("eggs", "code")


func _process(delta: float) -> void:
	if hood == null:
		return
	cooling -= delta
	rocket_in -= delta
	haunt(delta)
	if boxed and (main.player.state in ["ladder", "mantle", "hang", "vault"] or main.rods.held >= 0 or main.bottles.held >= 0 or main.paint.held >= 0):
		wear(false)
	if boxed:
		var speed := Vector2(main.player.velocity.x, main.player.velocity.z).length()
		lid.rotation.y = main.player.body.rotation.y
		lid.position.y = 0.09 * absf(sin(Time.get_ticks_msec() * 0.011)) if speed > 0.4 else 0.0
	for who: String in hidden.keys():
		if not main.crew.people.has(who):
			hidden.erase(who)
		elif is_instance_valid(hidden[who]):
			hidden[who].position.y = 0.09 * absf(sin(Time.get_ticks_msec() * 0.011)) if main.crew.people[who].from.get("speed", 0.0) > 0.4 else 0.0
	var goal := 2.1 if heads > 0.0 else 1.0
	heads -= delta
	if goal > 1.0 or main.player.body.big > 1.001:
		for body: Body in [main.player.body] + main.crew.people.values().map(func(one: Dictionary) -> Body: return one.body) + main.folk.cast.values().map(func(one: Dictionary) -> Body: return one.form):
			body.big = lerpf(body.big, goal, 1.0 - exp(-delta * 4.0))
			body.parts["Head"].scale = Vector3.ONE * body.big


func _physics_process(delta: float) -> void:
	fly(delta)
