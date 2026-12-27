class_name Body
extends Node3D

const FAR := 30.0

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
var slashing := 0.0
var slash_time := 1.0
var jiggle: Springs
var tone := Color.WHITE
var frame: Node3D
var given: Array = []


func _init(tint := Color.WHITE, woman := false) -> void:
	tone = tint
	wear(woman)


func wear(woman: bool) -> void:
	var held: Array = given.filter(func(one: Variant) -> bool: return is_instance_valid(one) and not one.is_queued_for_deletion())
	for thing: Node3D in held:
		thing.get_parent().remove_child(thing)
	for old: Node in [frame, jiggle]:
		if old:
			remove_child(old)
			old.queue_free()
	jiggle = null
	parts = {}
	rest = {}
	frame = load("res://world/actor_f.glb" if woman else "res://world/actor.glb").instantiate()
	add_child(frame)
	frame.visible = not cased
	var skins := {}
	var shared := ShaderMaterial.new()
	for node: MeshInstance3D in frame.find_children("*", "MeshInstance3D", true, false):
		var material := ShaderMaterial.new() if woman else shared
		material.shader = load("res://shaders/actor_f.gdshader" if woman else "res://shaders/actor.gdshader")
		material.set_shader_parameter("tint", tone)
		if woman:
			material.set_shader_parameter("paint_map", load("res://world/actor_f.png"))
		else:
			material.set_shader_parameter("cloth", 1.0)
		node.material_override = material
		skins[String(node.name)] = material
		parts[String(node.name)] = node
		rest[String(node.name)] = node.position
	if woman:
		jiggle = Springs.new(parts, skins)
		add_child(jiggle)
	for thing: Node3D in held:
		parts["ForeArmR"].add_child(thing)
	given = held


func swing(part: String, x: float, z := 0.0, y := 0.0) -> void:
	pose[part] = Vector3(x, y, z)


func give(thing: Node3D) -> void:
	parts["ForeArmR"].add_child(thing)
	given = given.filter(func(one: Variant) -> bool: return is_instance_valid(one))
	given.append(thing)
	thing.rotation.x = PI / 2.0
	thing.position = Vector3(0, -0.29, -0.06)


func hide_in_box(on: bool) -> void:
	cased = on
	frame.visible = not on


func slash(seconds: float) -> void:
	slashing = seconds
	slash_time = seconds


func animate(state: String, speed: float, delta: float) -> void:
	var stride := clampf(speed / 4.6, 0.0, 1.0)
	phase += delta * (2.0 + speed * 1.75)
	var s := sin(phase)
	var c := cos(phase)
	var drop := 0.0
	pose.clear()
	match state:
		"air":
			swing("ThighL", -0.75)
			swing("ShinL", 1.0)
			swing("ThighR", 0.15)
			swing("ShinR", 0.7)
			swing("UpperArmL", -0.5, 0.9)
			swing("UpperArmR", -0.5, -0.9)
			swing("ForeArmL", -0.6)
			swing("ForeArmR", -0.6)
			swing("Torso", 0.12)
		"climb":
			var k := sin(phase * 1.3)
			swing("UpperArmL", -2.5 + k * 0.4, 0.1)
			swing("UpperArmR", -2.5 - k * 0.4, -0.1)
			swing("ForeArmL", -0.5 - k * 0.3)
			swing("ForeArmR", -0.5 + k * 0.3)
			swing("ThighL", -0.9 - k * 0.5)
			swing("ThighR", -0.9 + k * 0.5)
			swing("ShinL", 1.3 + k * 0.3)
			swing("ShinR", 1.3 - k * 0.3)
			swing("Head", -0.3)
		"inspect":
			swing("ThighL", -1.45)
			swing("ShinL", 1.75)
			swing("ThighR", -0.25)
			swing("ShinR", 1.8)
			swing("Torso", 0.45)
			swing("Head", 0.25)
			swing("UpperArmL", -0.9, 0.15)
			swing("UpperArmR", -1.05, -0.1)
			swing("ForeArmL", -0.8)
			swing("ForeArmR", -0.7)
			drop = -0.42
		_:
			var breathe := sin(phase * 0.6) * (1.0 - stride)
			swing("ThighL", -s * 0.75 * stride)
			swing("ThighR", s * 0.75 * stride)
			swing("ShinL", (0.35 + 0.65 * maxf(0.0, c)) * stride)
			swing("ShinR", (0.35 + 0.65 * maxf(0.0, -c)) * stride)
			swing("UpperArmL", s * 0.65 * stride, 0.08)
			swing("UpperArmR", -s * 0.65 * stride, -0.08)
			swing("ForeArmL", -0.25 - 0.5 * stride)
			swing("ForeArmR", -0.25 - 0.5 * stride)
			swing("Torso", 0.05 + 0.13 * stride + breathe * 0.012, 0.0, s * 0.1 * stride)
			swing("Head", -0.05 * stride + breathe * 0.02)
			drop = -absf(c) * 0.045 * stride
	match state:
		"sit":
			swing("ThighL", -1.5, 0.06)
			swing("ThighR", -1.5, -0.06)
			swing("ShinL", 1.5)
			swing("ShinR", 1.5)
			swing("UpperArmL", -0.55, 0.1)
			swing("UpperArmR", -0.55, -0.1)
			swing("ForeArmL", -0.75)
			swing("ForeArmR", -0.75)
			swing("Torso", 0.06 + 0.012 * sin(phase * 0.6))
			swing("Head", 0.0)
			drop = -0.40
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
		"paint":
			swing("UpperArmR", -1.45, -0.1 + 0.05 * s)
			swing("ForeArmR", -0.15)
		"dance":
			var beat := phase * 2.6
			var bounce := absf(sin(beat))
			var groove := sin(beat * 0.5)
			var bar := fposmod(phase * 0.21, 3.0)
			swing("ThighL", -0.32 * bounce, 0.10)
			swing("ThighR", -0.32 * bounce, -0.10)
			swing("ShinL", 0.62 * bounce)
			swing("ShinR", 0.62 * bounce)
			swing("Torso", 0.06 + 0.07 * bounce, 0.14 * groove, 0.3 * groove)
			swing("Head", 0.14 * bounce, 0.0, -0.2 * groove)
			if bar < 1.0:
				swing("UpperArmL", -2.5 - 0.3 * groove, 0.35)
				swing("UpperArmR", -2.5 + 0.3 * groove, -0.35)
				swing("ForeArmL", -0.5 - 0.4 * bounce)
				swing("ForeArmR", -0.5 - 0.4 * bounce)
			elif bar < 2.0:
				swing("UpperArmL", -0.9 + 0.7 * groove, 0.3)
				swing("UpperArmR", -0.9 - 0.7 * groove, -0.3)
				swing("ForeArmL", -1.5)
				swing("ForeArmR", -1.5)
			else:
				swing("UpperArmL", -0.2, 1.35 + 0.3 * groove)
				swing("UpperArmR", -0.2, -1.35 + 0.3 * groove)
				swing("ForeArmL", -0.3, 0.7 * groove)
				swing("ForeArmR", -0.3, 0.7 * groove)
			drop = -0.05 * bounce
		"kick":
			swing("ThighR", -1.25)
			swing("ShinR", 0.25)
			swing("Torso", -0.18)
			swing("UpperArmL", -0.5, 0.5)
	if gaze or talking > 0.0:
		var turned: Vector3 = pose.get("Torso", Vector3.ZERO)
		swing("Torso", turned.x, turned.z, turned.y + gaze * 0.25)
		swing("Head", pose.get("Head", Vector3.ZERO).x + (0.07 * sin(phase * 2.6) if talking > 0.0 else 0.0), 0.0, gaze * 0.75)
	if talking > 0.0:
		swing("UpperArmR", -0.75 + 0.14 * sin(phase * 1.1), -0.18)
		swing("ForeArmR", -1.1 + 0.35 * sin(phase * 1.7))
	if waving > 0.0:
		waving -= delta
		swing("UpperArmL", -2.75, 0.28)
		swing("ForeArmL", -0.25, 0.55 * sin(waving * 11.0))
	if armed and state != "climb":
		swing("UpperArmR", -0.75, -0.12)
		swing("ForeArmR", -0.95)
		if slashing > 0.0:
			slashing -= delta
			var t := 1.0 - maxf(slashing, 0.0) / slash_time
			var sweep := sin(minf(t * 1.5, 1.0) * PI)
			swing("UpperArmR", lerpf(-2.3, -0.9, smoothstep(0.05, 0.55, t)), lerpf(-0.9, 0.55, smoothstep(0.05, 0.55, t)))
			swing("ForeArmR", lerpf(-1.1, -0.1, sweep))
			swing("Torso", 0.15, 0.0, lerpf(-0.45, 0.4, smoothstep(0.05, 0.6, t)))
	var blend := 1.0 - exp(-delta * (24.0 if state == "kick" else (30.0 if slashing > 0.0 else 14.0)))
	for part: String in parts:
		var target: Vector3 = pose.get(part, Vector3.ZERO)
		var node: Node3D = parts[part]
		if jiggle and state != "climb" and part.begins_with("UpperArm"):
			target.z += 0.09 if part.ends_with("L") else -0.09
		node.rotation = node.rotation.lerp(target, blend)
	var pelvis: Node3D = parts["Pelvis"]
	pelvis.position.y = lerpf(pelvis.position.y, rest["Pelvis"].y + drop, blend)
	if jiggle:
		var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
		if eye and eye.global_position.distance_to(global_position) > FAR:
			jiggle.reset()
		else:
			jiggle.step(delta, state == "sit")
