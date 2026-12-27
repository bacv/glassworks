class_name Explorer
extends Node3D

const EVERY := 360.0
const OFFSET := 95.0
const PACE := 4.9
const SEEN := 95.0
const HEAR := 14.0
const ROUTE := [Vector2(113, -104), Vector2(111, -86), Vector2(112, -67), Vector2(110, -46), Vector2(110, -24), Vector2(110, -3), Vector2(110, 19), Vector2(109, 36), Vector2(87, 36), Vector2(65, 36), Vector2(44, 34), Vector2(22, 33), Vector2(0, 35), Vector2(-3, 37), Vector2(-25, 37), Vector2(-40, 37), Vector2(-45, 39), Vector2(-54, 39), Vector2(-76, 53), Vector2(-80, 54), Vector2(-84, 56)]
const WET := Vector2(23.0, 31.5)
const HOPS := 3
const LINES := ["Can't stop! Something big and round is behind me!", "The map says left. The map always says left.", "If a statue looks at you, put it back!", "Have you seen a golden owl? No? Good!", "Never take the first door!"]
const IDOL := Vector3(-88.0, 0, 59.5)

var main: Node3D
var line: Curve2D
var form: Body
var braid: Array[Node3D] = []
var mouth: Node3D
var along := -1.0
var run := -1
var said := false
var forced := -1.0
var wet_from := 0.0
var wet_to := 0.0
var idol: Node3D
var back_in := 0.0


func _ready() -> void:
	Voice.pin("explorer", 8)
	line = Curve2D.new()
	line.bake_interval = 0.25
	for i in ROUTE.size():
		var bend := Vector2.ZERO
		if i > 0 and i < ROUTE.size() - 1:
			var before: Vector2 = ROUTE[i] - ROUTE[i - 1]
			var after: Vector2 = ROUTE[i + 1] - ROUTE[i]
			bend = (before.normalized() + after.normalized()).normalized() * minf(before.length(), after.length()) * 0.16
		line.add_point(ROUTE[i], -bend, bend)
	for i in int(line.get_baked_length() * 2.0):
		var p := line.sample_baked(i * 0.5)
		if p.x > 100.0 and p.y > WET.x and p.y < WET.y:
			if wet_from == 0.0:
				wet_from = i * 0.5
			wet_to = i * 0.5
	for i in 4:
		await get_tree().physics_frame
	build_idol()


func now_at() -> Array:
	var now := Time.get_unix_time_from_system() + OFFSET
	var s := fmod(now, EVERY) * PACE
	if forced >= 0.0:
		s = forced
	return [int(now / EVERY), s if s <= line.get_baked_length() else -1.0]


func _process(delta: float) -> void:
	if forced >= 0.0:
		forced += delta * PACE
	if back_in > 0.0:
		back_in -= delta
		if back_in <= 0.0:
			main.toys.put("idol", 0)
	var now := now_at()
	var here: Vector3 = main.player.global_position
	if now[1] < 0.0 or Dunes.over_there(here) or Under.below(here):
		leave()
		return
	if not form:
		arrive()
	if now[0] != run:
		run = now[0]
		said = false
	along = now[1]
	var p := line.sample_baked(along)
	var ahead := line.sample_baked(minf(along + 0.4, line.get_baked_length())) - line.sample_baked(maxf(along - 0.4, 0.0))
	var place := Vector3(p.x, form.position.y, p.y)
	var state := "ground"
	if along > wet_from and along < wet_to:
		var hop := (along - wet_from) / (wet_to - wet_from) * HOPS
		place.y = 1.15 * sin(fmod(hop, 1.0) * PI) - 0.15
		state = "air"
	else:
		var hit: Dictionary = main.player.cast(Vector3(p.x, 1.8, p.y), Vector3(p.x, -2.5, p.y))
		if not hit.is_empty():
			place.y = lerpf(place.y, hit.position.y, 1.0 - exp(-delta * 14.0)) if absf(place.y - hit.position.y) < 1.4 else hit.position.y
	form.position = place
	form.rotation.y = lerp_angle(form.rotation.y, atan2(ahead.x, ahead.y), 1.0 - exp(-delta * 9.0))
	var eye := get_viewport().get_camera_3d()
	form.visible = eye != null and eye.global_position.distance_to(place) < SEEN
	if not form.visible:
		return
	form.animate(state, PACE, delta)
	for i in braid.size():
		braid[i].rotation = Vector3(0.18 + 0.10 * sin(form.phase * 2.0 - i * 0.7), 0, 0.22 * sin(form.phase - i * 0.6))
	if state == "ground":
		main.ears.walk(form, delta)
	if here.distance_to(place) < 9.0:
		if not said:
			said = true
			say(LINES[posmod(run, LINES.size())])
			main.feats.mark("eggs", "explorer")


func arrive() -> void:
	form = Body.new(Color("fff1e6"), true)
	for part: MeshInstance3D in form.parts.values():
		part.material_override.set_shader_parameter("shirt", Vector3(0.10, 0.52, 0.55))
		part.material_override.set_shader_parameter("trousers", Vector3(1.5, 1.05, 0.75))
	add_child(form)
	mouth = Node3D.new()
	form.add_child(mouth)
	var hair: Material = main.toys.paint(Color(0.17, 0.09, 0.05))
	var leather: Material = main.toys.paint(Color(0.20, 0.12, 0.08))
	var canvas: Material = main.toys.paint(Color(0.45, 0.33, 0.20))
	var from: Node3D = form.parts["Head"]
	braid = []
	for i in 6:
		var joint := Node3D.new()
		joint.position = Vector3(0, 0.13, -0.125) if i == 0 else Vector3(0, -0.085, 0)
		from.add_child(joint)
		Toys.ball(joint, Vector3(0, -0.04, 0), Vector3(0.066 - i * 0.006, 0.105, 0.066 - i * 0.006), hair)
		braid.append(joint)
		from = joint
	Toys.box(form.parts["Torso"], Vector3(0, 0.27, -0.17), Vector3(0.24, 0.28, 0.12), canvas)
	Toys.box(form.parts["Torso"], Vector3(0, 0.40, -0.18), Vector3(0.26, 0.05, 0.14), leather)
	for part: String in ["ThighL", "ThighR"]:
		var out := 0.095 if part == "ThighL" else -0.095
		Toys.box(form.parts[part], Vector3(out, -0.16, 0), Vector3(0.035, 0.17, 0.09), leather)
		Toys.box(form.parts[part], Vector3(out * 0.5, -0.20, 0), Vector3(0.13, 0.025, 0.15), leather)


func leave() -> void:
	if form:
		form.queue_free()
		form = null
		braid = []
	along = -1.0


func say(text: String) -> void:
	Speech.of(mouth, "explorer").say(text)
	if main.player.global_position.distance_to(form.global_position) < HEAR:
		main.hud.add_line("Explorer", text)


func greeted(by: Vector3, mine: bool) -> void:
	if not form or not form.visible or by.distance_to(form.global_position) > 20.0:
		return
	form.waving = 2.2
	if mine:
		main.feats.mark("jogger", "waved")
	if mine and by.distance_to(form.global_position) < HEAR:
		say("No time! Follow the river!")


func build_idol() -> void:
	var foot: Vector3 = main.play.floor_at(IDOL)
	var stone: Material = main.toys.paint(Color(0.40, 0.41, 0.36))
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.72, 0.22)
	gold.metallic = 0.85
	gold.roughness = 0.25
	gold.emission_enabled = true
	gold.emission = Color(0.9, 0.5, 0.1)
	gold.emission_energy_multiplier = 0.25
	Toys.box(self, foot + Vector3(0, 0.12, 0), Vector3(1.1, 0.24, 1.1), stone)
	Toys.box(self, foot + Vector3(0, 0.55, 0), Vector3(0.55, 0.7, 0.55), stone)
	Toys.box(self, foot + Vector3(0, 0.92, 0), Vector3(0.7, 0.08, 0.7), stone)
	Toys.solid(self, foot + Vector3(0, 0.48, 0), Vector3(0.7, 0.96, 0.7))
	idol = Node3D.new()
	idol.position = foot + Vector3(0, 0.96, 0)
	idol.rotation.y = 0.9
	add_child(idol)
	Toys.ball(idol, Vector3(0, 0.12, 0), Vector3(0.17, 0.24, 0.15), gold)
	Toys.ball(idol, Vector3(0, 0.27, 0.01), Vector3(0.15, 0.13, 0.14), gold)
	for x: float in [-0.045, 0.045]:
		var ear := Toys.tube(idol, Vector3(x, 0.345, 0), 0.018, 0.05, gold, 0.0)
		ear.rotation.z = -x * 5.0
		Toys.ball(idol, Vector3(x * 0.8, 0.285, 0.07), Vector3.ONE * 0.035, main.toys.paint(Color(0.04, 0.04, 0.04)))
	main.toys.add("idol", 0, 1, func(to: int, loud: bool) -> void:
		idol.visible = to == 0
		if loud and to == 1:
			main.ears.crash("grind", idol.global_position, 2.0)
			main.toys.sparkle(idol.global_position, Color(1.0, 0.8, 0.35), 40, 0.8, 1.2))
	main.toys.spot(idol.position + Vector3(0, 0.1, 0), func() -> String: return "Take the golden owl" if main.toys.value("idol") == 0 else "Put it back", func() -> void:
		if main.toys.value("idol") == 0:
			main.toys.put("idol", 1)
			back_in = 90.0
			main.hud.announce("The owl looks at you. Somewhere a very large stone begins to roll.")
			main.feats.mark("eggs", "idol")
		else:
			back_in = 0.0
			main.toys.put("idol", 0)
			main.hud.announce("The stone stops. The owl looks pleased."), 2.2)
