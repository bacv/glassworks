class_name Springs
extends Node

const SPRINGS := {
	"BustL": {"part": "Torso", "centre": Vector3(0.072, 0.232, 0.092), "radius": Vector3(0.155, 0.175, 0.180), "out": Vector3(0.12, -0.05, 1.0), "pace": 17.0, "loose": 0.16},
	"BustR": {"part": "Torso", "centre": Vector3(-0.072, 0.232, 0.092), "radius": Vector3(0.155, 0.175, 0.180), "out": Vector3(-0.12, -0.05, 1.0), "pace": 16.2, "loose": 0.16},
	"RearL": {"part": "Pelvis", "centre": Vector3(0.086, -0.070, -0.082), "radius": Vector3(0.160, 0.180, 0.180), "out": Vector3(0.15, 0.0, -1.0), "pace": 19.5, "loose": 0.19},
	"RearR": {"part": "Pelvis", "centre": Vector3(-0.086, -0.070, -0.082), "radius": Vector3(0.160, 0.180, 0.180), "out": Vector3(-0.15, 0.0, -1.0), "pace": 18.6, "loose": 0.19},
}
const GATES := {"Torso": Vector3(0.02, 0.10, 1.0), "Pelvis": Vector3(-0.01, 0.075, -1.0)}
const TAIL: Array[Vector3] = [Vector3(0, 0.212, -0.098), Vector3(0, 0.222, -0.140), Vector3(0, 0.185, -0.180), Vector3(0, 0.120, -0.196), Vector3(0, 0.045, -0.200), Vector3(0, -0.030, -0.198), Vector3(0, -0.105, -0.192), Vector3(0, -0.175, -0.182)]
const GRAVITY := Vector3(0, -9.8, 0)
const RATE := 240.0
const LONGEST := 0.1
const HARDEST := 160.0
const FARTHEST := 0.130
const EXTREME := 3.5
const USUAL := 1.2

@export_range(0.0, 6.0, 0.1) var strength := USUAL

var parts := {}
var skins := {}
var springs := {}
var nodes: Array[Vector3] = []
var speeds: Array[Vector3] = []
var turns: Array[Quaternion] = []
var root_speed := Vector3.ZERO
var root_at := Vector3.ZERO
var root_push := Vector3.ZERO
var calm := 2
var resets := 0


static func limit(amount: float) -> float:
	return FARTHEST * tanh(maxf(amount, 0.0) * 0.25)


func _init(body_parts: Dictionary, materials: Dictionary) -> void:
	parts = body_parts
	skins = materials
	for called: String in SPRINGS:
		springs[called] = {"off": Vector3.ZERO, "speed": Vector3.ZERO, "flat": 0.0, "flat_speed": 0.0, "at": Vector3.ZERO, "was": Vector3.ZERO, "local": Vector3.ZERO}
	for part: String in ["Torso", "Pelvis", "ThighL", "ThighR"]:
		var one: Array = SPRINGS.values().filter(func(s: Dictionary) -> bool: return s.part == home(part))
		skins[part].set_shader_parameter("blobs", 2)
		skins[part].set_shader_parameter("centre", PackedVector3Array(one.map(func(s: Dictionary) -> Vector3: return s.centre)))
		skins[part].set_shader_parameter("radius", PackedVector3Array(one.map(func(s: Dictionary) -> Vector3: return s.radius)))
		skins[part].set_shader_parameter("gate", GATES[home(part)])
	skins["Head"].set_shader_parameter("links", TAIL.size())
	for part: String in parts:
		parts[part].extra_cull_margin = 0.5


static func home(part: String) -> String:
	return "Pelvis" if part.begins_with("Thigh") else part


func reset() -> void:
	calm = 2
	resets += 1


func settle() -> void:
	for called: String in springs:
		var s: Dictionary = springs[called]
		s.off = Vector3.ZERO
		s.speed = Vector3.ZERO
		s.was = Vector3.ZERO
		s.flat = 0.0
		s.flat_speed = 0.0
		s.at = parts[SPRINGS[called].part].global_transform * SPRINGS[called].centre
	var head: Transform3D = parts["Head"].global_transform
	nodes.clear()
	speeds.clear()
	turns.clear()
	for p in TAIL:
		turns.append(head.basis.get_rotation_quaternion())
		nodes.append(head * p)
		speeds.append(Vector3.ZERO)
	root_at = nodes[0]
	root_speed = Vector3.ZERO


func step(delta: float, seated := false) -> void:
	if delta <= 0.0 or not parts["Pelvis"].is_inside_tree():
		return
	var head: Transform3D = parts["Head"].global_transform
	if calm < 2 and (head * TAIL[0]).distance_to(root_at + root_speed * delta) > maxf(0.35, 14.0 * delta):
		reset()
	var begun := calm > 0
	if calm == 2:
		settle()
	calm = maxi(calm - 1, 0)
	var time := minf(delta, LONGEST)
	var count := ceili(time * RATE)
	for called: String in springs:
		wobble(called, delta, time / count, count, begun, seated)
	sway(head, delta, time / count, count, begun)
	show_all()


func wobble(called: String, delta: float, h: float, count: int, begun: bool, seated: bool) -> void:
	var rule: Dictionary = SPRINGS[called]
	var s: Dictionary = springs[called]
	var frame: Transform3D = parts[rule.part].global_transform
	var at: Vector3 = frame * rule.centre
	var speed: Vector3 = (at - s.at) / delta
	var push: Vector3 = Vector3.ZERO if begun else ((s.was - speed) / delta).limit_length(HARDEST)
	s.at = at
	s.was = speed
	var far := limit(strength)
	if far <= 0.0:
		s.off = Vector3.ZERO
		s.speed = Vector3.ZERO
		s.flat = 0.0
		s.flat_speed = 0.0
		s.local = Vector3.ZERO
		return
	var pace: float = rule.pace / (1.0 + 0.07 * maxf(strength - 1.0, 0.0))
	var drag: float = 2.0 * pace * rule.loose / (1.0 + 0.22 * maxf(strength - 1.0, 0.0))
	var gain := 0.40 * strength
	var turn := frame.basis.orthonormalized()
	var pull := (push + GRAVITY - turn * GRAVITY) * gain
	var out: Vector3 = (turn * rule.out).normalized()
	var off: Vector3 = s.off
	var moving: Vector3 = s.speed
	for i in count:
		var stiff := pace * pace * (1.0 + 2.5 * off.length_squared() / (far * far))
		moving += (pull - off * stiff - moving * drag) * h
		off += moving * h
		if off.length() > far:
			var way := off.normalized()
			off = way * far
			moving -= way * maxf(0.0, moving.dot(way)) * 1.25
		var deep := off.dot(out) + far * 0.45
		if deep < 0.0:
			off -= out * deep
			moving -= out * minf(0.0, moving.dot(out)) * 1.25
		if seated and rule.part == "Pelvis" and off.y < -0.004:
			off.y = -0.004
			moving.y = maxf(0.0, moving.y)
		s.flat_speed += (-push.y * 0.0040 * gain * 340.0 / 9.8 - s.flat * 700.0 - s.flat_speed * 7.0) * h
		s.flat = clampf(s.flat + s.flat_speed * h, -0.22, 0.22)
	s.off = off
	s.speed = moving
	s.local = turn.inverse() * off


func sway(head: Transform3D, delta: float, h: float, count: int, begun: bool) -> void:
	var goal := head * TAIL[0]
	var start := root_at
	var speed := (goal - root_at) / delta
	var push := Vector3.ZERO if begun else ((root_speed - speed) / delta).limit_length(HARDEST)
	root_at = goal
	root_speed = speed
	if strength <= 0.0:
		for i in TAIL.size():
			nodes[i] = head * TAIL[i]
			turns[i] = head.basis.get_rotation_quaternion()
			speeds[i] = Vector3.ZERO
		return
	var turn := head.basis.orthonormalized()
	var carried := speed if delta > LONGEST else Vector3.ZERO
	if carried:
		for i in nodes.size():
			nodes[i] += goal - start
		start = goal
	var extra := push * 0.30 * maxf(strength - 1.0, 0.0) + GRAVITY
	var drag := 3.4 / (1.0 + 0.15 * strength)
	var firm := 90.0 / (0.6 + 0.4 * strength)
	var trunk: Transform3D = parts["Torso"].global_transform
	var low := trunk * Vector3(0, -0.05, 0.02)
	var high := trunk * Vector3(0, 0.33, -0.01)
	var skull := head * Vector3(0, 0.165, -0.016)
	var ahead := turn.z
	for k in count:
		nodes[0] = start.lerp(goal, float(k + 1) / count)
		turns[0] = turn.get_rotation_quaternion()
		for i in range(1, nodes.size()):
			var rest := TAIL[i] - TAIL[i - 1]
			var share := float(i) / TAIL.size()
			var before := nodes[i]
			var hold := (nodes[i - 1] + turn * rest - before) * firm * (1.0 - share) * (1.0 - share) + (head * TAIL[i] - before) * 7.0
			hold -= ahead * maxf(0.0, (before - skull).dot(ahead) + 0.05) * 160.0
			speeds[i] += (extra + hold - (speeds[i] - (Vector3.ZERO if carried else speed) * 0.35) * drag) * h
			var next := before + speeds[i] * h
			var free := next
			var way := next - nodes[i - 1]
			var long := rest.length()
			way = way.normalized() * clampf(way.length(), long, long * (1.0 + 0.05 * minf(strength, 5.0))) if way.length() > 0.0001 else turn * rest
			var straight := turns[i - 1] * rest.normalized()
			var bent := straight.angle_to(way)
			var most := 0.45 if i == 1 else 0.8
			if bent > most:
				var axis := straight.cross(way)
				axis = axis.normalized() if axis.length() > 0.00001 else turn.x
				way = straight.rotated(axis, most) * way.length()
			next = nodes[i - 1] + way
			next = outside(next, skull, 0.125)
			next = outside(next, Geometry3D.get_closest_point_to_segment(next, low, high), 0.150)
			way = (next - nodes[i - 1]).normalized()
			nodes[i] = nodes[i - 1] + way * clampf(next.distance_to(nodes[i - 1]), long * 0.9, long * 1.3)
			if i > 1:
				speeds[i - 1] = (speeds[i - 1] - (nodes[i] - free) / h * 0.9).limit_length(14.0)
			speeds[i] = ((nodes[i] - before) / h).limit_length(14.0)
			turns[i] = (Quaternion(straight, way) if straight.dot(way) > -0.99 else Quaternion.IDENTITY) * turns[i - 1]


static func outside(p: Vector3, middle: Vector3, room: float) -> Vector3:
	var d := p - middle
	return middle + d.normalized() * room if d.length() < room and d.length() > 0.0001 else p


func shape(called: String) -> Transform3D:
	var rule: Dictionary = SPRINGS[called]
	var s: Dictionary = springs[called]
	var off: Vector3 = s.local
	var middle: Vector3 = rule.centre
	var out: Vector3 = rule.out.normalized()
	var tip := out * 0.18
	var turned := Basis(Quaternion(out, (tip + off * 0.8).normalized()))
	var long := 1.0 + 2.6 * off.length()
	var basis := Basis()
	if off.length() > 0.0001:
		var way := off.normalized()
		var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		var axes := Basis(way, side, way.cross(side))
		basis = axes * Basis.from_scale(Vector3(long, 1.0 / sqrt(long), 1.0 / sqrt(long))) * axes.transposed()
	var tall: float = 1.0 + s.flat
	basis = turned * basis * Basis.from_scale(Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall)))
	return Transform3D(basis, middle + off) * Transform3D(Basis(), -middle)


func links() -> Array[Transform3D]:
	var inside: Transform3D = parts["Head"].global_transform.affine_inverse()
	var back := inside.basis.get_rotation_quaternion()
	var out: Array[Transform3D] = []
	for i in TAIL.size():
		var turned := (back * turns[i].slerp(turns[mini(i + 1, TAIL.size() - 1)], 0.5)).normalized()
		out.append(Transform3D(Basis(turned), inside * nodes[i]) * Transform3D(Basis(), -TAIL[i]))
	return out


func show_all() -> void:
	var bust := [shape("BustL"), shape("BustR")]
	var rear := [shape("RearL"), shape("RearR")]
	skins["Torso"].set_shader_parameter("moved", bust)
	skins["Pelvis"].set_shader_parameter("moved", rear)
	for part: String in ["ThighL", "ThighR"]:
		var to: Transform3D = parts[part].transform
		skins[part].set_shader_parameter("moved", rear)
		skins[part].set_shader_parameter("to_frame", to)
		skins[part].set_shader_parameter("from_frame", to.affine_inverse())
	skins["Head"].set_shader_parameter("chain", links())
