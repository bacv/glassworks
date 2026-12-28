extends Node

const Ladders := preload("res://scripts/ladders.gd")

var main: Node3D
var failed := 0


func _ready() -> void:
	run.call_deferred()


func check(what: String, good: bool, detail: Variant = "") -> void:
	failed += 0 if good else 1
	print("%s  %s  (%s)" % ["PASS" if good else "FAIL", what, detail])


func joint(body: Body, called: String) -> Vector3:
	return body.figure.bones.global_transform * body.figure.bones.get_bone_global_pose(body.figure.at[called]).origin


func run() -> void:
	for i in 90:
		await get_tree().physics_frame
	main.open_menu(false)
	for woman: bool in [false, true]:
		await climb(woman)
		await sit(woman)
	await steps()
	time()
	print("LIMBS OK" if failed == 0 else "LIMBS FAILED %d" % failed)
	get_tree().quit(0 if failed == 0 else 1)


func watch(at: Vector3) -> void:
	main.player.global_position = at + Vector3(0, 0.05, 0)
	main.player.camera.global_position = at + Vector3(3, 1.5, 3)


func climb(woman: bool) -> void:
	var who := "the woman" if woman else "the man"
	var ladder: Dictionary = Ladders.all()[0]
	var body := Body.new({"woman": woman})
	main.add_child(body)
	body.rotation.y = atan2(-ladder.nx, -ladder.nz)
	for up: float in [1.0, -1.0]:
		var worst := 0.0
		var most := 0.0
		var holding := 0
		var swings := 0
		var before := {}
		for i in 120:
			body.global_position = Vector3(ladder.x, ladder.base + (0.3 if up > 0.0 else 3.1) + up * i * Ladders.PACE / 60.0, ladder.z)
			main.player.camera.global_position = body.global_position + Vector3(2, 1, 2)
			var was: Dictionary = body.figure.limbs.duplicate(true)
			body.animate("climb", 2.8, 1.0 / 60.0)
			var held := 0
			for called: String in ["LeftHand", "RightHand", "LeftFoot", "RightFoot"]:
				var one: Dictionary = body.figure.limbs.get(called, {})
				if one.is_empty():
					continue
				if one.held:
					held += 1
				if was.has(called) and one.held != was[called].held:
					swings += 1
				if i > 20 and one.share > 0.99:
					worst = maxf(worst, joint(body, called).distance_to(one.goal))
				var now := joint(body, called)
				if i > 20 and before.has(called):
					most = maxf(most, now.distance_to(before[called]))
				before[called] = now
			if i > 20 and held >= 2:
				holding += 1
		var name := "%s climbing %s" % [who, "up" if up > 0.0 else "down"]
		check(name + ": hands and feet stay on the rungs", worst < 0.06, "%.3f m" % worst)
		check(name + ": no limb jumps", most < 0.13, "%.3f m in one frame" % most)
		check(name + ": holds on with two or more limbs", holding > 90, holding)
		check(name + ": a calm rhythm", swings >= 8 and swings <= 32, "%d changes in 2 s" % swings)
	body.queue_free()
	await get_tree().physics_frame


func sit(woman: bool) -> void:
	var who := "the woman" if woman else "the man"
	var deepest := 0.0
	var highest := 0.0
	var feet := 0.0
	var seats := []
	for id: String in main.wreck.chairs:
		var one: Dictionary = main.wreck.chairs[id]
		seats.append([one.seat + Vector3(sin(one.yaw), 0, cos(one.yaw)) * 0.04, one.yaw])
	for one: Array in main.use.SEATS:
		var to: Vector3 = one[1] - one[0]
		seats.append([Vector3(one[0].x, -0.02, one[0].z), atan2(to.x, to.z)])
	for one: Dictionary in main.dunes.seats:
		seats.append([one.at, one.yaw])
	for one: Array in seats:
		var body := Body.new({"woman": woman})
		main.add_child(body)
		body.global_position = one[0]
		body.rotation.y = one[1]
		main.player.camera.global_position = one[0] + Vector3(1, 1.5, 1)
		for i in 60:
			body.animate("sit", 0.0, 1.0 / 60.0)
		var hip := (joint(body, "LeftUpLeg") + joint(body, "RightUpLeg")) * 0.5
		var hit: Dictionary = body.figure.ray(hip + Vector3(0, 0.4, 0), hip - Vector3(0, 0.6, 0))
		var gap: float = hip.y - hit.position.y - Figure.CUSHION if hit else 1.0
		deepest = minf(deepest, gap)
		highest = maxf(highest, gap)
		for side: String in ["Left", "Right"]:
			var foot := joint(body, side + "Foot")
			var low: Dictionary = body.figure.ray(foot + Vector3(0, 0.12, 0), foot - Vector3(0, 0.5, 0))
			if low:
				feet = maxf(feet, absf(foot.y - body.figure.ankle - low.position.y))
		body.queue_free()
	check("%s sits on every seat" % who, deepest > -0.02 and highest < 0.02, "%d seats, %.3f to %.3f m" % [seats.size(), deepest, highest])
	check("%s has the feet on the floor" % who, feet < 0.03, "%.3f m" % feet)
	await get_tree().physics_frame


func steps() -> void:
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.4, 0.2, 1.0)
	block.add_child(shape)
	main.add_child(block)
	var at := Vector3(8.0, 0.0, 1.0)
	var floor_at: float = main.player.cast(at + Vector3(0, 1, 0), at - Vector3(0, 1, 0)).position.y
	at.y = floor_at
	block.global_position = at + Vector3(0.2, 0.1, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var body := Body.new()
	main.add_child(body)
	body.global_position = at + Vector3(0, 0.2, 0)
	main.player.camera.global_position = at + Vector3(2, 1.5, 2)
	for i in 90:
		body.animate("ground", 0.0, 1.0 / 60.0)
	var left := joint(body, "LeftFoot").y - body.figure.ankle - floor_at
	var right := joint(body, "RightFoot").y - body.figure.ankle - floor_at
	check("one foot on the step, one on the floor", absf(left - 0.2) < 0.035 and absf(right) < 0.035, "%.3f and %.3f m" % [left, right])
	body.queue_free()
	block.queue_free()


func time() -> void:
	var body := Body.new({"woman": true})
	main.add_child(body)
	body.global_position = Vector3(8, 0, 1)
	main.player.camera.global_position = Vector3(10, 1.5, 3)
	var begun := Time.get_ticks_usec()
	for i in 600:
		body.animate("ground", 2.6, 1.0 / 60.0)
	print("TIME one person %.3f ms a frame" % ((Time.get_ticks_usec() - begun) / 600000.0))
	body.queue_free()
