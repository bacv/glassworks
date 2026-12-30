class_name Drones
extends Node3D

const PADS := [Vector3(11.0, 0.0, 3.5), Vector3(24.0, -0.03, 14.6), Vector3(-20.0, 0.09, -52.0), Vector3(70.6, 0.09, 6.96), Vector3(93.13, 0.0, -26.87), Vector3(38.0, -0.09, -86.0), Vector3(9.0, 4.5, -40.0)]
const COLOURS := ["e8641b", "2f9e4f", "2f6fd0", "f2b01e", "ff4f8b", "19b5c9", "d8342c"]
const KINDS := [
	{"name": "Fox", "about": "Does everything well.", "speed": 7.6, "lift": 3.8, "grip": 2.8, "glide": 0.75, "flip": 0.55, "kick": 3.4, "hard": 4.6, "own": "spin", "size": 1.0},
	{"name": "Wasp", "about": "Very fast. Breaks easily.", "speed": 10.0, "lift": 4.4, "grip": 3.4, "glide": 0.60, "flip": 0.42, "kick": 4.2, "hard": 3.8, "own": "dash", "size": 0.84},
	{"name": "Feather", "about": "Glides for ages.", "speed": 7.4, "lift": 3.4, "grip": 1.9, "glide": 0.30, "flip": 0.70, "kick": 3.0, "hard": 4.4, "own": "leaf", "size": 1.06},
	{"name": "Mule", "about": "Slow and tough. Good for carrying.", "speed": 6.2, "lift": 3.0, "grip": 3.2, "glide": 1.10, "flip": 0.72, "kick": 2.6, "hard": 7.0, "own": "stomp", "size": 1.22},
	{"name": "Moth", "about": "Turns on the spot. Easy indoors.", "speed": 6.4, "lift": 3.6, "grip": 4.6, "glide": 1.50, "flip": 0.48, "kick": 2.8, "hard": 5.2, "own": "corkscrew", "size": 0.90},
	{"name": "Kite", "about": "Climbs like nothing else.", "speed": 7.2, "lift": 5.6, "grip": 2.4, "glide": 0.50, "flip": 0.60, "kick": 3.4, "hard": 4.4, "own": "rocket", "size": 1.0},
	{"name": "Grasshopper", "about": "Big jumps, double flips.", "speed": 7.8, "lift": 4.0, "grip": 2.6, "glide": 0.65, "flip": 0.50, "kick": 5.2, "hard": 5.0, "own": "double", "size": 0.94},
]
const THIN := 2.2
const AWAY := 60.0
const LEFT := 60.0
const RANGE := 130.0
const PACE := 0.1
const GRAB := 1.7
const REST := 0.16
const SIZE := 0.24
const FLYING := 1
const RESTING := 2
const GONE := 3
const TURNS := {"front": ["Front flip", Vector3(-TAU, 0, 0), Vector3(0, 0, -1)], "back": ["Back flip", Vector3(TAU, 0, 0), Vector3(0, 0, 1)], "left": ["Roll left", Vector3(0, 0, TAU), Vector3(-1, 0, 0)], "right": ["Roll right", Vector3(0, 0, -TAU), Vector3(1, 0, 0)], "spin": ["Spin", Vector3(0, TAU, 0), Vector3(0, 0.5, 0)],
	"dash": ["Barrel dash", Vector3(0, 0, -TAU * 2.0), Vector3(0, 0.3, -1.7)],
	"leaf": ["Falling leaf", Vector3(0, TAU * 1.5, 0), Vector3(0, 0.9, -0.5)],
	"stomp": ["Stomp", Vector3(-TAU, 0, 0), Vector3(0, -1.0, -0.6)],
	"corkscrew": ["Corkscrew", Vector3(0, TAU, TAU), Vector3(0.7, 0.6, -0.5)],
	"rocket": ["Rocket", Vector3(0, TAU * 2.0, 0), Vector3(0, 2.0, 0)],
	"double": ["Double front flip", Vector3(-TAU * 2.0, 0, 0), Vector3(0, 0.8, -0.9)],
}
const SWAY := {"front": -0.35, "back": 0.65, "left": 0.45, "right": 0.45}
const LONG := {"dash": 1.3, "leaf": 1.5, "corkscrew": 1.3, "rocket": 1.4, "double": 1.5}
const HOLD := 0.25
const CLOSE := 0.62
const BRISK := 5.0
const CHAIN := 3.0
const MOST := 3.0
const GUIDE := [
	["W A S D, SPACE, SHIFT", "Fly, up, down. The mouse turns."],
	["CLICK WITH W, S, A OR D", "Front flip, back flip, roll left, roll right"],
	["CLICK ALONE", "Its own trick. Every drone has a different one."],
	["FLY FAST PAST A WALL", "Close shave"],
	["FLY FAST THROUGH A GAP", "Threaded: walls on both sides"],
	["LET GO OF THE KEYS", "It keeps gliding. A trick keeps your speed and pushes you its way."],
	["TRICKS IN A ROW", "A different trick within 3 seconds adds up and makes the drone faster"],
	["Q", "Land and put the controls down"],
]

signal acted(what: String)

var main: Node3D
var all: Array[Dictionary] = []
var flown := -1
var speed := Vector3.ZERO
var eye: Camera3D
var glass: Scope
var canvas: CanvasLayer
var since := 0.0
var shaken := 0.0
var time := 0.0
var spots: Array[Dictionary] = []
var cargo := {}
var driven := false
var stick := Vector3.ZERO
var pitch := -0.1
var aimed := {}
var flow := 0.0
var streak := 0
var turned := -9.0
var last := ""
var shaved := -9.0
var lean := Vector2.ZERO


func _ready() -> void:
	for i in PADS.size():
		var one := {"home": PADS[i], "state": 0, "left": 0.0, "by": "", "quiet": 0.0, "goal": PADS[i] + Vector3(0, REST, 0), "yaw": 0.0, "load": "", "spin": 0.0}
		pad(PADS[i], COLOURS[i])
		one.node = craft(Color(COLOURS[i]))
		one.node.scale = Vector3.ONE * KINDS[i].size
		one.node.position = one.goal
		one.hum = main.toys.sound(one.node, "fire", Vector3.ZERO, 3.0, 34.0)
		one.hum.stream = whirr()
		one.hum.volume_db = -10.0
		all.append(one)
		main.toys.spot(one.node, func() -> String: return "Fly the drone %s" % KINDS[i].name if ready_to_fly(i) else "", take.bind(i))
	eye = Camera3D.new()
	eye.fov = 82
	eye.near = 0.05
	eye.far = 260
	add_child(eye)
	canvas = CanvasLayer.new()
	canvas.layer = 1
	canvas.visible = false
	add_child(canvas)
	glass = Scope.new()
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(glass)


func whirr() -> AudioStreamWAV:
	var count := 11025
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / 22050.0
		var v := 0.0
		for tone: Array in [[164.0, 0.30], [168.0, 0.26], [328.0, 0.22], [492.0, 0.12], [660.0, 0.10], [1320.0, 0.05]]:
			v += tone[1] * (fposmod(tone[0] * t, 1.0) * 2.0 - 1.0)
		data.encode_s16(i * 2, int(v * 9000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	return stream


func pad(at: Vector3, code: String) -> void:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = fposmod(at.x * 1.7, TAU)
	add_child(node)
	var card := Relics.metal(Color("8d6a42"), 0.08)
	var pale := Relics.metal(Color("a98558"), 0.05)
	Toys.box(node, Vector3(0, 0.010, 0), Vector3(0.96, 0.012, 0.70), card)
	for side: float in [-1.0, 1.0]:
		var flap := Toys.box(node, Vector3(side * 0.62, 0.030, 0), Vector3(0.28, 0.010, 0.68), pale)
		flap.rotation.z = side * 0.13
		var lip := Toys.box(node, Vector3(0, 0.026, side * 0.46), Vector3(0.92, 0.010, 0.22), pale)
		lip.rotation.x = -side * 0.10
	Toys.box(node, Vector3(0.05, 0.018, 0.02), Vector3(0.94, 0.003, 0.055), Relics.metal(Color("b9b09a"), 0.05))
	Toys.box(node, Vector3(-0.33, 0.019, 0.23), Vector3(0.20, 0.003, 0.05), main.toys.paint(Color(code).darkened(0.35)))
	var words := Node3D.new()
	words.position = Vector3(0.10, 0.021, 0.26)
	words.rotation.x = -PI / 2.0
	node.add_child(words)
	Hand.put(words, "DO NOT STEP ON IT", Vector3.ZERO, 0.6, 0.045, Hand.PEN, Color(0.08, 0.06, 0.05), hash(code))
	battery(node, Vector3(0.34, 0.052, -0.20), 0.6, main.toys.paint(Color(code).darkened(0.25)))


func battery(to: Node3D, at: Vector3, turn: float, tape: Material) -> void:
	var pack := Node3D.new()
	pack.position = at
	pack.rotation.y = turn
	to.add_child(pack)
	var cell := Relics.plastic(Color("2f5f8a"))
	var steel := Relics.metal(Color("a9adb1"), 0.15)
	for x: float in [-0.024, 0.0, 0.024]:
		for y: float in [-0.012, 0.012]:
			Toys.tube(pack, Vector3(x, y, 0), 0.0115, 0.130, cell).rotation.x = PI / 2.0
			Toys.tube(pack, Vector3(x, y, 0.067), 0.005, 0.006, steel).rotation.x = PI / 2.0
	for z: float in [-0.038, 0.036]:
		Toys.box(pack, Vector3(0, 0, z), Vector3(0.076, 0.052, 0.024), tape)
	for x: float in [-0.012, 0.012]:
		Toys.tube(pack, Vector3(x, 0.022, 0.082), 0.0025, 0.045, main.toys.paint(Color("8a2418") if x > 0 else Color("20201f"))).rotation.x = 0.9


func craft(colour: Color) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	var wood := Relics.metal(Color("9a7a4e"), 0.10)
	var tape: Material = main.toys.paint(colour.darkened(0.25))
	var dark: Material = main.toys.paint(Color("1b1d1f"))
	var steel := Relics.metal(Color("8b9096"), 0.35)
	for turn: float in [0.78, -0.78]:
		Toys.box(node, Vector3(0, 0.004 if turn > 0 else 0.014, 0), Vector3(0.020, 0.010, 0.60), wood).rotation.y = turn
	battery(node, Vector3(0, -0.032, 0.02), 0.0, tape)
	Relics.put(node, "circuit_board", Vector3(0.0, 0.024, 0.01), Vector3.ZERO, 0.36)
	Toys.box(node, Vector3(0, 0.055, 0.075), Vector3(0.058, 0.030, 0.085), dark)
	Toys.box(node, Vector3(0, 0.056, 0.075), Vector3(0.062, 0.033, 0.022), tape)
	Toys.box(node, Vector3(0.012, 0.0, -0.105), Vector3(0.052, 0.040, 0.035), dark)
	Toys.tube(node, Vector3(0.012, 0.0, -0.130), 0.013, 0.022, steel).rotation.x = PI / 2.0
	Toys.box(node, Vector3(-0.006, 0.004, -0.103), Vector3(0.020, 0.046, 0.039), tape)
	Toys.tube(node, Vector3(-0.055, 0.095, 0.09), 0.0025, 0.16, dark).rotation.z = 0.22
	for x: float in [-1.0, 1.0]:
		var skid := Toys.box(node, Vector3(0.10 * x, -0.135, 0), Vector3(0.012, 0.012, 0.26), wood)
		skid.rotation.y = 0.05 * x
		for z: float in [-1.0, 1.0]:
			var leg := Toys.tube(node, Vector3(0.085 * x, -0.068, 0.07 * z), 0.0035, 0.14, steel)
			leg.rotation.z = 0.22 * x
			var hub := Vector3(0.19 * x, 0.022, 0.20 * z)
			Toys.tube(node, hub, 0.017, 0.040, steel)
			Toys.box(node, hub - Vector3(0, 0.020, 0), Vector3(0.040, 0.014, 0.040), tape).rotation.y = 0.78
			var wire := Toys.tube(node, Vector3(0.10 * x, 0.030, 0.105 * z), 0.0025, 0.21, main.toys.paint(Color("8a2418") if x > 0 else Color("20201f")))
			wire.rotation = Vector3(PI / 2.0, 0.74 * x * z, 0.0)
			Toys.ball(node, hub - Vector3(0, 0.032, 0), Vector3.ONE * 0.013, main.toys.glow(Color(0.3, 1.0, 0.45) if z > 0 else Color(1.0, 0.3, 0.2), 1.8))
			var blade := Toys.box(node, hub + Vector3(0, 0.026, 0), Vector3(0.23, 0.003, 0.020), Relics.metal(Color("c9bf9f") if (x > 0) == (z > 0) else Color("3a3d3c"), 0.15))
			blade.name = "blade_%d%d" % [int(x > 0), int(z > 0)]
	return node


func ready_to_fly(i: int) -> bool:
	return flown < 0 and all[i].state in [0, RESTING] and all[i].by == ""


func take(i: int) -> void:
	if not ready_to_fly(i):
		return
	var one := all[i]
	flown = i
	one.state = FLYING
	one.by = main.me
	speed = Vector3(0, 1.2, 0)
	one.yaw = main.player.yaw
	pitch = -0.1
	time = 0.0
	flow = 0.0
	streak = 0
	turned = -9.0
	shaved = -9.0
	last = ""
	lean = Vector2.ZERO
	one.flip = {}
	main.player.piloting = true
	eye.global_transform = view(one)
	eye.make_current()
	canvas.visible = true
	main.hud.corner.visible = false
	main.hud.compass.visible = false
	main.feats.count("flights")
	main.hud.announce("%s. %s Click: %s." % [KINDS[i].name, KINDS[i].about, TURNS[KINDS[i].own][0]])
	main.ears.at("rod_on", one.node.position, -8.0)
	tell(FLYING)


func let_go(crashed := false) -> void:
	if flown < 0:
		return
	var one := all[flown]
	flown = -1
	main.player.piloting = false
	main.player.camera.make_current()
	canvas.visible = false
	main.hud.corner.visible = true
	main.hud.compass.visible = true
	one.by = ""
	if not crashed:
		one.state = RESTING
		one.left = LEFT
		one.goal = under(one.node.position)


func under(at: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(at, at - Vector3(0, 80, 0), 1)
	query.exclude = [main.player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position + Vector3(0, REST, 0) if hit else at


func tell(state: int, i := flown) -> void:
	var one := all[i]
	main.stones.news.append({"k": "drone", "n": i, "s": state, "at": main.stones.cut(one.node.position), "y": snappedf(one.yaw, 0.02), "t": roundi(one.left)})


func crash(at: Vector3) -> void:
	var i := flown
	var one := all[i]
	one.left = AWAY
	tell(GONE, i)
	let_go(true)
	fall(i, at)
	main.hud.announce("The drone crashed. Somebody builds a new one. It stands on its cardboard in a minute.")
	main.feats.count("crashes")


func fall(i: int, at: Vector3) -> void:
	var one := all[i]
	one.state = GONE
	one.by = ""
	one.left = AWAY
	one.node.visible = false
	one.hum.stop()
	if one.load:
		drop(one.load, at)
		one.load = ""
	main.ears.crash("metal%d" % (randi() % 4), at, 4.0)
	main.ears.crash("pane_small0", at, -2.0)
	main.toys.sparkle(at - Vector3(0, 0.2, 0), Color(1.0, 0.62, 0.25), 46, 0.4, 1.0)
	var points := PackedVector3Array()
	for k in 6:
		points.append(at + Vector3(randf_range(-0.2, 0.2), randf_range(-0.05, 0.1), randf_range(-0.2, 0.2)))
	main.glass.spray(points, Vector3(0, 1.4, 0), Color(COLOURS[i]), 26, 0.5)
	main.birds.scare(at, 6.0, false)


func view(one: Dictionary) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(pitch, one.yaw, 0)), one.node.position + Basis(Vector3.UP, one.yaw) * Vector3(0, -0.01, -0.27))


func _unhandled_input(event: InputEvent) -> void:
	if flown >= 0 and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		all[flown].yaw = wrapf(all[flown].yaw - event.relative.x * 0.0026 * main.player.turning, -PI, PI)
		pitch = clampf(pitch - event.relative.y * 0.0024 * main.player.turning, -1.45, 0.9)
	elif flown >= 0 and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		flip(steer())


func flip(want: Vector3) -> void:
	if flown < 0 or not all[flown].get("flip", {}).is_empty():
		return
	var kind: Dictionary = KINDS[flown]
	var way: String = kind.own
	if maxf(absf(want.x), absf(want.z)) > 0.3:
		way = ("right" if want.x > 0.0 else "left") if absf(want.x) > absf(want.z) else ("back" if want.z > 0.0 else "front")
	var one := all[flown]
	one.flip = {"way": way, "left": length(flown, way), "whole": length(flown, way)}
	speed += Basis(Vector3.UP, one.yaw) * TURNS[way][2] * kind.kick + Vector3(0, SWAY.get(way, 0.0) * kind.kick, 0)
	main.ears.at("rod_on", one.node.position, -14.0)
	main.stones.news.append({"k": "drone", "n": flown, "s": FLYING, "at": main.stones.cut(one.node.position), "y": snappedf(one.yaw, 0.02), "t": 0, "f": TURNS.keys().find(way)})


func length(i: int, way: String) -> float:
	return KINDS[i].flip * LONG.get(way, 1.0)


func turned_by(now: Dictionary) -> Vector3:
	return TURNS[now.way][1] * smoothstep(0.0, 1.0, 1.0 - now.left / now.whole)


func twist(node: Node3D, by: Vector3) -> void:
	if absf(by.z) > 0.0001 and absf(by.y) > 0.0001:
		node.rotate_object_local(Vector3.UP, by.y)
		node.rotate_object_local(Vector3.BACK, by.z)
	elif by.length() > 0.0001:
		node.rotate_object_local(by.normalized(), by.length())


func tumble(one: Dictionary, delta: float) -> bool:
	var now: Dictionary = one.get("flip", {})
	if now.is_empty():
		return false
	now.left -= delta
	if now.left <= 0.0:
		one.flip = {}
		return true
	twist(one.node, turned_by(now))
	return false


func did(what: String) -> void:
	streak = (streak + 1 if what != last else 1) if time - turned < CHAIN else 1
	flow = minf(flow + (0.7 if streak > 1 else 0.35), MOST)
	turned = time
	last = what
	main.feats.count("tricks")
	if streak >= 5:
		main.feats.count("combos")
	main.hud.trick(what, streak >= 3, flow, streak)


func shave(node: Node3D) -> void:
	if speed.length() < BRISK or time - shaved < 1.2:
		return
	var way := speed.normalized()
	var side := way.cross(Vector3.UP)
	if side.length() < 0.3:
		return
	side = side.normalized()
	var space := get_world_3d().direct_space_state
	var near_one := [side, -side, Vector3.UP, Vector3.DOWN].map(func(out: Vector3) -> bool:
		var query := PhysicsRayQueryParameters3D.create(node.position, node.position + out * (1.1 if out.y == 0.0 else CLOSE), 1)
		query.exclude = [main.player.get_rid()]
		return not space.intersect_ray(query).is_empty())
	if near_one[0] and near_one[1]:
		shaved = time
		did("Threaded")
		return
	for out: Vector3 in [side, -side]:
		var query := PhysicsRayQueryParameters3D.create(node.position, node.position + out * CLOSE, 1)
		query.exclude = [main.player.get_rid()]
		if not space.intersect_ray(query).is_empty():
			shaved = time
			did("Close shave")
			return


func steer() -> Vector3:
	if driven:
		return stick
	if main.hud.busy() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return Vector3.ZERO
	var flat := Input.get_vector("left", "right", "forward", "back")
	return Vector3(flat.x, Input.get_axis("run", "jump"), flat.y)


func _physics_process(delta: float) -> void:
	time += delta
	if flown >= 0:
		fly(delta)
	for i in all.size():
		var one := all[i]
		if i != flown:
			rest(i, delta)
		var on: bool = one.state == FLYING
		one.spin = move_toward(one.spin, 1.0 if on else 0.0, delta * 1.6)
		if one.spin > 0.0:
			for blade: Node in one.node.get_children():
				if blade.name.begins_with("blade"):
					blade.rotation.y += delta * 46.0 * one.spin
		if on != one.hum.playing and one.state != GONE:
			if on:
				one.hum.play()
			else:
				one.hum.stop()
		if one.load and cargo.has(one.load):
			var item: Dictionary = cargo[one.load]
			item.node.global_position = item.node.global_position.lerp(one.node.position - Vector3(0, 0.34, 0), 1.0 - exp(-delta * 14.0))


func rest(i: int, delta: float) -> void:
	var one := all[i]
	match int(one.state):
		FLYING:
			one.quiet += delta
			var node: Node3D = one.node
			var before := node.position
			node.position = node.position.lerp(one.goal, 1.0 - exp(-delta * 9.0))
			var way := (node.position - before) / maxf(delta, 0.001)
			one.faced = lerp_angle(one.get("faced", node.rotation.y), one.yaw, 1.0 - exp(-delta * 9.0))
			var turn: float = one.faced
			var local := way.rotated(Vector3.UP, -turn)
			node.rotation = Vector3(clampf(local.z * 0.05, -0.4, 0.4), turn, clampf(-local.x * 0.05, -0.4, 0.4))
			tumble(one, delta)
			if one.quiet > 6.0:
				one.state = RESTING
				one.by = ""
				one.left = LEFT
				one.goal = under(node.position)
		RESTING:
			one.node.position = one.node.position.move_toward(one.goal, delta * 2.4)
			one.node.rotation = Vector3(0, one.node.rotation.y, 0)
			one.left -= delta
			if one.left <= 0.0:
				go_home(i)
		GONE:
			one.left -= delta
			if one.left <= 0.0:
				go_home(i)


func go_home(i: int) -> void:
	var one := all[i]
	if one.load:
		drop(one.load, one.node.position)
		one.load = ""
	one.state = 0
	one.goal = one.home + Vector3(0, REST, 0)
	one.node.position = one.goal
	one.node.rotation = Vector3.ZERO
	one.node.visible = true
	main.toys.sparkle(one.home, Color(0.6, 0.9, 1.0), 30, 0.7, 1.2)


func fly(delta: float) -> void:
	var one := all[flown]
	var node: Node3D = one.node
	var want := steer()
	var flat: Vector3 = Vector3(want.x, 0, want.z).limit_length(1.0) * (KINDS[flown].speed + flow)
	var goal: Vector3 = Basis(Vector3.UP, one.yaw) * flat + Vector3(0, clampf(want.y, -1.0, 1.0) * KINDS[flown].lift, 0)
	var home: Vector3 = main.player.global_position - node.position
	if home.length() > RANGE:
		goal += home.normalized() * (home.length() - RANGE) * 1.2
	var kind: Dictionary = KINDS[flown]
	var busy: bool = not one.get("flip", {}).is_empty()
	var level := Vector2(speed.x, speed.z)
	var there := Vector2(goal.x, goal.z)
	var pushed: bool = flat.length() > 0.05 or home.length() > RANGE
	var rate: float = kind.grip if pushed else kind.glide
	if busy and level.length() > there.length():
		rate = HOLD
	level = level.lerp(there, 1.0 - exp(-delta * rate))
	speed = Vector3(level.x, lerpf(speed.y, goal.y, 1.0 - exp(-delta * (2.8 if absf(want.y) > 0.05 or not busy else 1.2))), level.y)
	if time - turned > CHAIN:
		flow = move_toward(flow, 0.0, delta * 1.2)
		streak = 0
	var left := speed * delta
	for again in 3:
		var hit := sweep(node.position, left)
		if hit.is_empty():
			node.position += left
			break
		node.position += left * maxf(0.0, hit.share - 0.02)
		var push := absf(speed.dot(hit.normal))
		if hit.pane >= 0 and speed.length() > THIN:
			main.feats.broke()
			main.glass.smash(hit.pane, hit.at, speed)
			main.stones.news.append({"k": "pane", "id": hit.pane, "at": main.stones.cut(hit.at), "speed": main.stones.cut(speed), "one": true})
			speed *= 0.55
			shaken = 0.5
			left *= 0.3
			continue
		if push > kind.hard:
			crash(node.position)
			return
		if push > 0.8:
			shaken = maxf(shaken, push * 0.12)
			shaved = time
			main.ears.at("metal%d" % (randi() % 4), hit.at, -14.0 + push * 2.0)
		speed = speed.bounce(hit.normal) * 0.35 if push > 0.8 else speed.slide(hit.normal)
		left = left.slide(hit.normal) * (1.0 - hit.share)
		node.position += hit.normal * 0.004
	var local := speed.rotated(Vector3.UP, -one.yaw)
	lean = lean.lerp(Vector2(local.z, -local.x) * 0.045, 0.2)
	node.rotation = Vector3(lean.x, one.yaw, lean.y)
	var now: Dictionary = one.get("flip", {})
	var way_of: String = now.get("way", "")
	if tumble(one, delta):
		did(TURNS[way_of][0])
	shave(node)
	shaken = move_toward(shaken, 0.0, delta * 1.4)
	eye.global_transform = view(one)
	eye.rotation.z = lean.y * 0.45 + sin(time * 61.0) * shaken * 0.05
	eye.rotation.x += cos(time * 53.0) * shaken * 0.04
	if one.get("flip", {}).size():
		twist(eye, turned_by(one.flip))
	one.hum.pitch_scale = 0.92 + 0.05 * speed.length() + 0.10 * want.y
	aimed = near(node.position)
	since += delta
	if since > PACE:
		since = 0.0
		tell(FLYING)
	glass.tell({"up": node.position.y - under(node.position).y + REST - SIZE, "speed": speed.length(), "yaw": one.yaw, "pitch": pitch, "roll": lean.y, "home": wrapf(atan2(-home.x, -home.z) - one.yaw, -PI, PI), "away": home.length(), "signal": clampf(1.15 - home.length() / RANGE, 0.0, 1.0), "time": time, "load": cargo[one.load].name if one.load else "", "text": aimed.get("text", ""), "shaken": shaken})


func sweep(from: Vector3, motion: Vector3) -> Dictionary:
	if motion.length() < 0.00001:
		return {}
	var space := get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = SIZE
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis(), from)
	query.motion = motion
	query.collision_mask = 1 | Glass.LAYER
	query.exclude = [main.player.get_rid()]
	var share := space.cast_motion(query)
	if share[1] >= 1.0:
		return {}
	query.transform.origin = from + motion * share[1]
	query.motion = Vector3.ZERO
	query.margin = 0.01
	var info := space.get_rest_info(query)
	if info.is_empty():
		return {"share": share[0], "normal": -motion.normalized(), "at": from, "pane": -1}
	var normal: Vector3 = info.normal
	if normal.dot(motion) > 0.0:
		normal = -normal
	var pane := -1
	var body: Object = instance_from_id(info.collider_id)
	if body is StaticBody3D and body.collision_layer & Glass.LAYER:
		var way := motion.normalized()
		var struck: Dictionary = main.glass.strike(info.point - normal * -0.2 - way * 0.1, info.point + way * 0.25)
		if struck.is_empty():
			struck = main.glass.strike(info.point + normal * 0.25, info.point - normal * 0.25)
		pane = struck.get("id", -1)
	if pane < 0:
		var way := motion.normalized()
		var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized() * SIZE * 0.8
		var up := side.cross(way)
		for off: Vector3 in [Vector3.ZERO, side, -side, up, -up]:
			pane = main.glass.strike(from + off, query.transform.origin + off + way * (SIZE + 0.3)).get("id", -1)
			if pane >= 0:
				break
	return {"share": share[0], "normal": normal, "at": info.point, "pane": pane}


func offer(at: Variant, text: Variant, do: Callable, reach := GRAB) -> void:
	spots.append({"at": at, "text": text, "do": do, "reach": reach})


func add_cargo(id: String, called: String, node: Node3D, dropped: Callable) -> void:
	cargo[id] = {"name": called, "node": node, "home": node.global_position, "dropped": dropped, "moved": false}


func near(p: Vector3) -> Dictionary:
	var best := {}
	var least := INF
	if all[flown].load:
		return {"text": "Drop the %s" % cargo[all[flown].load].name, "do": release}
	for id: String in cargo:
		var item: Dictionary = cargo[id]
		var away: float = item.node.global_position.distance_to(p)
		if away < GRAB and away < least and item.node.visible and not all.any(func(one: Dictionary) -> bool: return one.load == id):
			least = away
			best = {"text": "Pick up the %s" % item.name, "do": hook.bind(id)}
	for one in spots:
		var at: Vector3 = one.at if one.at is Vector3 else one.at.global_position
		var away := at.distance_to(p)
		if away < one.reach and away < least:
			var text: String = one.text if one.text is String else one.text.call()
			if text:
				least = away
				best = {"text": text, "do": one.do}
	return best


func act() -> void:
	if flown < 0:
		return
	aimed = near(all[flown].node.position)
	if aimed:
		aimed.do.call()
		acted.emit(aimed.text)


func hook(id: String) -> void:
	all[flown].load = id
	cargo[id].moved = true
	main.ears.at("pick", all[flown].node.position, 0.0)
	main.stones.news.append({"k": "cargo", "id": id, "n": flown, "at": main.stones.cut(cargo[id].node.global_position)})


func release() -> void:
	var one := all[flown]
	var id: String = one.load
	one.load = ""
	main.stones.news.append({"k": "cargo", "id": id, "n": -1, "at": main.stones.cut(one.node.position)})
	drop(id, one.node.position, true)


func drop(id: String, from: Vector3, mine := false) -> void:
	var item: Dictionary = cargo[id]
	item.moved = true
	var goal := under(from) - Vector3(0, REST - 0.02, 0)
	item.node.global_position = goal
	main.ears.at("wood%d" % (randi() % 4), goal, -2.0)
	item.dropped.call(goal, mine)


func send_back(id: String) -> void:
	cargo[id].node.global_position = cargo[id].home
	cargo[id].moved = false


func hear(raw: Dictionary, who: String) -> void:
	var number := func(v: Variant) -> bool: return (v is float or v is int) and is_finite(v)
	var at: Vector3 = main.stones.vector(raw.get("at"))
	if not at.is_finite() or at.length() > 1000.0 or not number.call(raw.get("n")):
		return
	var n := int(raw.n)
	if raw.k == "cargo":
		var id: Variant = raw.get("id")
		if not id is String or not cargo.has(id):
			return
		for one in all:
			if one.load == id:
				one.load = ""
		if n >= 0 and n < all.size():
			all[n].load = id
			cargo[id].moved = true
		elif raw.get("old") is bool and raw.old:
			if not cargo[id].moved:
				cargo[id].moved = true
				cargo[id].node.global_position = at
				cargo[id].dropped.call(at, false)
		else:
			drop(id, at)
		return
	if n < 0 or n >= all.size() or not number.call(raw.get("s")) or not number.call(raw.get("y")):
		return
	var one := all[n]
	if n == flown:
		if who > main.me:
			return
		let_go()
	match int(raw.s):
		FLYING:
			if one.state != FLYING:
				one.node.visible = true
				one.node.position = at if one.node.position.distance_to(at) > 3.0 else one.node.position
			one.state = FLYING
			one.by = who
			one.quiet = 0.0
			one.goal = at
			one.yaw = float(raw.y)
			if number.call(raw.get("f")) and int(raw.f) >= 0 and int(raw.f) < TURNS.size():
				var way: String = TURNS.keys()[int(raw.f)]
				one.flip = {"way": way, "left": length(n, way), "whole": length(n, way)}
		RESTING:
			one.state = RESTING
			one.by = ""
			one.node.visible = true
			one.goal = under(at)
			if one.node.position.distance_to(at) > 6.0:
				one.node.position = at
			one.left = clampf(float(raw.t) if number.call(raw.get("t")) else LEFT, 1.0, LEFT)
		GONE:
			if one.state != GONE:
				if raw.get("old") is bool and raw.old:
					one.state = GONE
					one.node.visible = false
				else:
					fall(n, at)
			one.left = clampf(float(raw.t) if number.call(raw.get("t")) else AWAY, 1.0, AWAY)


func stop() -> void:
	if flown < 0:
		return
	var i := flown
	all[i].left = LEFT
	tell(RESTING, i)
	let_go()


func history() -> Array:
	var out: Array = []
	for i in all.size():
		if all[i].state in [RESTING, GONE]:
			out.append({"k": "drone", "n": i, "s": all[i].state, "at": main.stones.cut(all[i].node.position), "y": 0.0, "t": roundi(all[i].left), "old": true})
	for id: String in cargo:
		if cargo[id].moved and not all.any(func(one: Dictionary) -> bool: return one.load == id):
			out.append({"k": "cargo", "id": id, "n": -1, "at": main.stones.cut(cargo[id].node.global_position), "old": true})
	return out
