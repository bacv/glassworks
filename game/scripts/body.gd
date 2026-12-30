class_name Body
extends Node3D

const BESIDE := 6.0
const AFAR := 20.0
const UNSEEN := 0.2
const FAR := 30.0
const FADE := 0.26
const RIG := {
	"Pelvis": ["", Vector3(0, 0.94, 0)],
	"Torso": ["Pelvis", Vector3(0, 0.08, 0)],
	"Head": ["Torso", Vector3(0, 0.48, 0)],
	"UpperArmL": ["Torso", Vector3(0.17, 0.38, -0.01)],
	"ForeArmL": ["UpperArmL", Vector3(0, -0.28, 0)],
	"HandL": ["ForeArmL", Vector3(0, -0.225, 0)],
	"UpperArmR": ["Torso", Vector3(-0.17, 0.38, -0.01)],
	"ForeArmR": ["UpperArmR", Vector3(0, -0.28, 0)],
	"HandR": ["ForeArmR", Vector3(0, -0.225, 0)],
	"ThighL": ["Pelvis", Vector3(0.09, -0.05, 0)],
	"ShinL": ["ThighL", Vector3(0, -0.42, 0)],
	"FootL": ["ShinL", Vector3(0, -0.40, 0)],
	"ThighR": ["Pelvis", Vector3(-0.09, -0.05, 0)],
	"ShinR": ["ThighR", Vector3(0, -0.42, 0)],
	"FootR": ["ShinR", Vector3(0, -0.40, 0)],
}

var owed := UNSEEN
var parts := {}
var rest := {}
var phase := 0.0
var pose := {}
var gaze := 0.0
var talking := 0.0
var waving := 0.0
var armed := false
var cased := false
var big := 1.0
var jiggle: Springs
var frame: Node3D
var figure: Figure
var given: Array = []
var moves: Moves
var path := ""
var fading := 0.0
var drawn := false
var apart := {}
var shift := Vector3.ZERO
var rise := 0.0
var height := 0.0
var faced := 0.0
var lean := 0.0
var surge := 0.0
var paced := 0.0
var cut := false
var doing := ""
var since := 0.0
var gear: Array[Node3D] = []
var lap: Node3D
var tools: Array[Node3D] = []
var glued := false


func _init(look := {}) -> void:
	wear(look)


func wear(look: Dictionary) -> void:
	var held: Array = given.filter(func(one: Variant) -> bool: return is_instance_valid(one) and not one.is_queued_for_deletion())
	for thing: Node3D in held:
		thing.get_parent().remove_child(thing)
	for old: Node in [frame, jiggle]:
		if old:
			remove_child(old)
			old.queue_free()
	var woman: bool = look.get("woman", false)
	jiggle = null
	parts = {}
	rest = {}
	drawn = false
	gear = []
	frame = Node3D.new()
	frame.name = "Frame"
	frame.visible = not cased
	add_child(frame)
	for part: String in RIG:
		var node := Node3D.new()
		node.name = part
		node.position = RIG[part][1]
		(parts[RIG[part][0]] if RIG[part][0] else frame).add_child(node)
		parts[part] = node
		rest[part] = node.position
	moves = Moves.new(woman)
	figure = Figure.new(self, look)
	frame.add_child(figure)
	moves.legs = figure.legs()
	if woman:
		jiggle = Springs.new(parts)
		add_child(jiggle)
	for thing: Node3D in held:
		parts["HandR"].add_child(thing)
	given = held


func swing(part: String, x: float, z := 0.0, y := 0.0) -> void:
	pose[part] = Vector3(x, y, z)


func equip(on: bool) -> void:
	if gear.is_empty():
		if not on:
			return
		gear = [goggles(), remote()]
		gear[0].visible = false
	if gear[0].visible != on:
		for one in gear:
			one.visible = on
		parts["HandR"].visible = not on


func goggles() -> Node3D:
	var node := Node3D.new()
	parts["Head"].add_child(node)
	var black := Relics.plastic(Color("1c1d20"))
	var grey := Relics.plastic(Color("4a4d52"))
	var cloth := Relics.plastic(Color("b5521c"))
	Toys.box(node, Vector3(0, 0.084, 0.150), Vector3(0.176, 0.098, 0.082), black)
	Toys.box(node, Vector3(0, 0.084, 0.194), Vector3(0.150, 0.074, 0.010), grey)
	Toys.box(node, Vector3(0, 0.070, 0.104), Vector3(0.150, 0.060, 0.030), black)
	Toys.box(node, Vector3(0.052, 0.103, 0.201), Vector3(0.020, 0.020, 0.008), black)
	Toys.ball(node, Vector3(-0.056, 0.104, 0.200), Vector3.ONE * 0.010, Toys.lit(Color(1.0, 0.15, 0.1)))
	for x: float in [-0.066, 0.066]:
		Toys.tube(node, Vector3(x, 0.165, 0.150), 0.0035, 0.075, black).rotation.z = -signf(x) * 0.35
		Toys.ball(node, Vector3(x * 1.20, 0.203, 0.150), Vector3(0.022, 0.014, 0.022), grey)
	var before := Vector3.ZERO
	for i in 17:
		var a := lerpf(-2.35, 2.35, i / 16.0)
		var here := Vector3(sin(a) * 0.112, 0.092, -0.012 - cos(a) * 0.140)
		if i:
			var piece := Toys.box(node, (before + here) / 2.0, Vector3(0.007, 0.034, before.distance_to(here) + 0.006), cloth)
			piece.basis = Basis.looking_at(here - before)
		before = here
	return node


func remote() -> Node3D:
	var node := Node3D.new()
	node.position = Vector3(0, 0.115, 0.315)
	node.rotation.x = 0.45
	parts["Torso"].add_child(node)
	var black := Relics.plastic(Color("24262a"))
	var grey := Relics.plastic(Color("8a8c8e"))
	var steel := Relics.metal(Color("b9bcc0"), 0.2)
	Toys.box(node, Vector3.ZERO, Vector3(0.200, 0.040, 0.125), black)
	Toys.box(node, Vector3(0, 0.021, 0.030), Vector3(0.060, 0.004, 0.036), Toys.lit(Color(0.25, 0.55, 0.45)))
	Toys.box(node, Vector3(0, 0.021, -0.034), Vector3(0.070, 0.004, 0.020), Relics.plastic(Color("c9742a")))
	for x: float in [-0.062, 0.062]:
		Toys.tube(node, Vector3(x, 0.022, 0.006), 0.024, 0.006, grey)
		Toys.tube(node, Vector3(x, 0.036, 0.006), 0.004, 0.026, steel)
		Toys.tube(node, Vector3(x, 0.050, 0.006), 0.009, 0.006, black)
		Toys.box(node, Vector3(x * 1.35, 0.010, 0.066), Vector3(0.026, 0.016, 0.014), grey)
	var rod := Toys.tube(node, Vector3(0.045, 0.085, 0.085), 0.0035, 0.150, steel)
	rod.rotation.x = 0.45
	Toys.box(node, Vector3(0, 0.0, 0.066), Vector3(0.090, 0.030, 0.010), grey)
	return node


func give(thing: Node3D) -> void:
	parts["HandR"].add_child(thing)
	given = given.filter(func(one: Variant) -> bool: return is_instance_valid(one))
	given.append(thing)
	thing.rotation.x = PI / 2.0
	thing.position = Vector3(0, -0.075, -0.05)


func hide_in_box(on: bool) -> void:
	cased = on
	frame.visible = not on


func slash(seconds: float) -> void:
	cut = not cut
	if cut:
		moves.do("slash", 1.6, false, 0.5)
	else:
		moves.do("slash_b", maxf(moves.clips["slash_b"].length / maxf(seconds * 1.5, 0.1), 0.6))


func gesture(called: String, pace := 1.0) -> void:
	moves.do(called, pace, false, 0.5 if called == "throw" else 0.0)


func hold(state := "sit") -> void:
	figure.follow(state, 1.0)


func pace(state: String, speed: float, delta: float, camera: Camera3D) -> void:
	owed += delta
	var every := 0.0
	if camera:
		var far := camera.global_position.distance_to(global_position)
		if far > BESIDE and not in_view(camera):
			every = UNSEEN
		elif far > AFAR:
			every = 0.06 if far > AFAR * 2.0 else 0.03
	if owed >= every:
		animate(state, speed, minf(owed, UNSEEN))
		owed = 0.0


func in_view(camera: Camera3D) -> bool:
	var middle := global_position + Vector3(0, 0.9, 0)
	var side := camera.global_basis.x
	for at: Vector3 in [middle, middle + Vector3(0, 1.0, 0), middle - Vector3(0, 0.9, 0), middle + side, middle - side]:
		if camera.is_position_in_frustum(at):
			return true
	return false


func animate(state: String, speed: float, delta: float) -> void:
	phase += delta * (2.0 + speed * 1.75)
	var drop := 0.0
	pose.clear()
	since = since + delta if state == doing else 0.0
	doing = state
	match state:
		"hang":
			swing("UpperArmL", -2.85, 0.10)
			swing("UpperArmR", -2.85, -0.10)
			swing("ForeArmL", -0.25)
			swing("ForeArmR", -0.25)
			swing("Torso", 0.04)
			swing("Head", -0.35)
			swing("ThighL", -0.55, 0.05)
			swing("ThighR", -0.25, -0.05)
			swing("ShinL", 0.85)
			swing("ShinR", 0.55)
		"vault":
			var t := smoothstep(0.0, 0.12, since)
			swing("Pelvis", 0.12 * t, -0.34 * t)
			swing("Torso", 0.72 * t, -0.08 * t)
			swing("Head", -0.55 * t)
			swing("UpperArmL", -0.75, 0.25)
			swing("ForeArmL", -0.25)
			swing("UpperArmR", 0.55, -0.45)
			swing("ForeArmR", -0.8)
			swing("ThighL", -1.70 * t, 0.10)
			swing("ShinL", 0.55 * t)
			swing("ThighR", -1.25 * t, -0.18)
			swing("ShinR", 1.05 * t)
			drop = -0.60 * t
		"slide":
			swing("Pelvis", -0.75)
			swing("Torso", 0.30)
			swing("Head", 0.35)
			swing("ThighL", -0.92, 0.05)
			swing("ShinL", 0.12)
			swing("ThighR", -1.15, -0.25)
			swing("ShinR", 1.45)
			swing("UpperArmL", 0.75, 0.55)
			swing("ForeArmL", -0.35)
			swing("UpperArmR", -0.65, -0.45)
			swing("ForeArmR", -0.6)
			drop = -0.70
		"roll":
			var t := clampf(since / 0.46, 0.0, 1.0)
			swing("Pelvis", TAU * t if t < 1.0 else 0.0)
			swing("Torso", 0.75)
			swing("Head", 0.55)
			for side: float in [1.0, -1.0]:
				var letter := "L" if side > 0.0 else "R"
				swing("UpperArm" + letter, -1.1, 0.2 * side)
				swing("ForeArm" + letter, -1.5)
				swing("Thigh" + letter, -2.05)
				swing("Shin" + letter, 2.15)
			drop = -0.58 - 0.20 * smoothstep(0.4, 0.65, t)
		"wall":
			swing("Torso", 0.10)
			swing("Head", -0.30)
			swing("UpperArmL", -2.3, 0.2)
			swing("UpperArmR", -1.2, -0.3)
			swing("ForeArmL", -0.5)
			swing("ForeArmR", -0.9)
			swing("ThighL", 0.35)
			swing("ShinL", 0.75)
			swing("ThighR", -1.45)
			swing("ShinR", 1.35)
		"lounge":
			swing("ThighL", -2.02, 0.12)
			swing("ThighR", -1.86, -0.14)
			swing("ShinL", 1.22)
			swing("ShinR", 0.92)
			swing("UpperArmL", -0.62, 0.12)
			swing("UpperArmR", -0.62, -0.12)
			swing("ForeArmL", -0.55)
			swing("ForeArmR", -0.55)
			swing("Torso", 0.10 + 0.012 * sin(phase * 0.6))
			swing("Head", -0.04)
			drop = -0.82
		"pilot":
			swing("UpperArmL", -0.25, 0.14)
			swing("UpperArmR", -0.25, -0.14)
			swing("ForeArmL", -1.20, 0.0, -0.38)
			swing("ForeArmR", -1.20, 0.0, 0.38)
			swing("Head", -0.04 + 0.03 * sin(phase * 0.31), 0.05 * sin(phase * 0.23), 0.07 * sin(phase * 0.17))
		"show":
			swing("UpperArmR", -0.62, -0.16)
			swing("ForeArmR", -1.30 + 0.05 * sin(phase * 0.5), 0.0, 0.25)
		"paint":
			swing("UpperArmR", -1.45 + 0.10 * sin(phase * 0.7), -0.1 + 0.16 * sin(phase * 1.1))
			swing("ForeArmR", -0.15 - 0.10 * sin(phase * 0.7))
	equip(state == "pilot")
	var over := []
	if armed and state not in ["climb", "mantle", "pilot"]:
		over.append("sword")
	elif talking > 0.0 and state == "ground":
		over.append("talk")
	if waving > 0.0:
		waving -= delta
		over.append("wave")
	moves.keep(over, delta)
	var high := global_position.y if is_inside_tree() else 0.0
	rise = lerpf(rise, clampf((high - height) / maxf(delta, 0.001), -2.5, 2.5), 1.0 - exp(-delta * 14.0))
	height = high
	var known := "chat" if talking > 0.0 and state == "sit" else ("ground" if state in ["paint", "pilot", "show"] else ("air" if state in Parkour.SHAPES and state != "mantle" else state))
	var played := moves.play(known, speed, delta, rise)
	var clip: Dictionary = played[0]
	var off: Vector3 = played[1]
	if state in ["hang", "vault", "slide", "roll", "wall"]:
		off = Vector3(0, drop, 0)
	if state == "lounge":
		clip = {}
		off = Vector3(0, drop, 0)
		var turned: Vector3 = pose["Torso"]
		swing("Torso", turned.x, turned.z, gaze * 0.25)
		swing("Head", pose["Head"].x + (0.07 * sin(phase * 2.6) if talking > 0.0 else 0.0), 0.0, gaze * 0.75)
		if talking > 0.0:
			swing("UpperArmR", -0.75 + 0.14 * sin(phase * 1.1), -0.18)
			swing("ForeArmR", -1.1 + 0.35 * sin(phase * 1.7))
	else:
		var turning := wrapf(rotation.y - faced, -PI, PI) / maxf(delta, 0.001)
		faced = rotation.y
		lean = lerpf(lean, clampf(-turning * speed * 0.012, -0.20, 0.20), 1.0 - exp(-delta * 7.0))
		surge = lerpf(surge, clampf((speed - paced) / maxf(delta, 0.001) * 0.012, -0.14, 0.14), 1.0 - exp(-delta * 7.0))
		paced = speed
		if state == "ground":
			clip["Torso"] = Quaternion(Vector3.BACK, lean) * Quaternion(Vector3.RIGHT, surge) * clip["Torso"]
			clip["Head"] = Quaternion(Vector3.BACK, -lean * 0.6) * Quaternion(Vector3.RIGHT, -surge * 0.7) * clip["Head"]
		if gaze:
			clip["Torso"] = Quaternion(Vector3.UP, gaze * 0.25) * clip["Torso"]
			clip["Head"] = Quaternion(Vector3.UP, gaze * 0.6) * clip["Head"]
	var route := "%s %s %d" % [state, pose.keys(), moves.cuts]
	var fresh := route != path
	path = route
	fading = 1.0 if fresh and drawn else move_toward(fading, 0.0, delta / FADE)
	drawn = true
	var left := smoothstep(0.0, 1.0, fading)
	for part: String in parts:
		var node: Node3D = parts[part]
		var target: Quaternion = Quaternion.from_euler(pose[part]) if pose.has(part) else clip.get(part, Quaternion.IDENTITY)
		if jiggle and state != "climb" and part.begins_with("UpperArm"):
			target = Quaternion(Vector3.BACK, 0.09 if part.ends_with("L") else -0.09) * target
		if fresh:
			apart[part] = (target.inverse() * node.quaternion).normalized()
		node.quaternion = target * Quaternion.IDENTITY.slerp(apart[part], left) if left > 0.0 else target
	var pelvis: Node3D = parts["Pelvis"]
	var spot: Vector3 = rest["Pelvis"] + off
	if fresh:
		shift = pelvis.position - spot
	pelvis.position = spot + shift * left
	figure.follow(state, delta)
	if jiggle:
		var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
		if eye and eye.global_position.distance_to(global_position) > FAR:
			jiggle.reset()
		else:
			jiggle.step(delta, state == "sit")
		figure.shake(jiggle)
