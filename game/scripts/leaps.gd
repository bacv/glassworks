extends "res://scripts/pilot.gd"

const O := Vector3(20, 80, 20)

var seen: Array = []
var player: Player
var top := 0.0
var fast := 0.0


func block(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = O + at + Vector3(0, size.y / 2.0, 0)
	var look := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	look.mesh = mesh
	look.material_override = Relics.metal(Color("5d5a50"), 0.3)
	body.add_child(look)
	main.add_child(body)
	return body


func begin(at: Vector3, yaw := 0.0) -> void:
	player.park.reset()
	player.state = "ground"
	player.velocity = Vector3.ZERO
	player.wish = Vector2.ZERO
	player.want_run = false
	player.place(O + at + Vector3(0, 0.02, 0), yaw)
	for i in 100:
		await tick()
	seen.clear()
	top = 0.0
	fast = 0.0


func tick(jump := false, low := false) -> void:
	player.want_jump = jump
	player.want_low = low
	await get_tree().physics_frame
	top = maxf(top, player.global_position.y - O.y)
	fast = maxf(fast, player.flat_speed())


func run_to(z: float) -> void:
	player.wish = Vector2(0, -1)
	player.want_run = true
	for i in 400:
		if player.global_position.z - O.z <= z:
			return
		await tick()


func until_down(most := 200) -> void:
	await tick()
	for i in most:
		await tick()
		if player.grounded and player.state == "ground":
			return


func did(what: String) -> bool:
	return seen.any(func(one: Array) -> bool: return what in one[0])


func great(what: String) -> bool:
	return seen.any(func(one: Array) -> bool: return what in one[0] and one[1])


func run() -> void:
	player = main.player
	player.driven = true
	main.open_menu(false)
	player.park.did.connect(func(what: String, good: bool) -> void: seen.append([what, good]))
	await ticks(30)
	block(Vector3(0, -1, 0), Vector3(60, 1, 90))
	main.settings.put("parkour", false)
	await begin(Vector3(0, 0, 20))
	await run_to(10)
	await tick(false, true)
	await tick(true)
	await until_down()
	var plain := top
	check("without parkour mode C does nothing", seen.is_empty() and player.flat_speed() < 5.0, [plain, seen])
	main.settings.put("parkour", true)
	await vaults()
	await jumps(plain)
	await walls()
	await ledges()
	await falls()
	var roof := block(Vector3(30, 1.15, 0), Vector3(3, 0.4, 5.0))
	block(Vector3(30, -0.5, 0), Vector3(6, 0.5, 30))
	await begin(Vector3(30, 0, 9))
	await run_to(3.4)
	await tick(false, true)
	var lowest := INF
	for i in 260:
		await tick(i % 40 == 39)
		if absf(player.global_position.z - O.z) < 2.2:
			lowest = minf(lowest, player.hull.shape.height)
		if player.global_position.z - O.z < -4.0:
			break
	check("slides and crawls under a low roof", player.global_position.z - O.z < -3.5 and lowest < 1.0, [player.global_position - O, lowest])
	for i in 10:
		await tick()
	check("and stands up behind it", not player.ducked and player.hull.shape.height > 1.2, player.hull.shape.height)
	await begin(Vector3(30, 0, 6))
	player.wish = Vector2(0, -1)
	player.want_run = true
	for i in 120:
		await tick()
	check("without a slide the low roof stops you", player.global_position.z - O.z > 2.2, player.global_position - O)
	roof.queue_free()
	print("LEAPS %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)


func vaults() -> void:
	var wall := block(Vector3(0, 0, 0), Vector3(6, 0.9, 0.5))
	for one: Array in [[0.25 + 1.6, "Vault", false], [0.25 + 0.8, "Perfect vault", true]]:
		await begin(Vector3(0, 0, 8))
		await run_to(one[1 - 1])
		await tick(false, true)
		check("%s starts from %.1f m" % [one[1], one[0] - 0.25], player.state == "vault" and did(one[1]), seen)
		var low := 9.0
		for i in 60:
			await tick()
			if absf(player.global_position.z - O.z) < 0.05:
				low = player.global_position.y - O.y
			if player.state != "vault":
				break
		var speed := player.flat_speed()
		check("%s ends behind the ledge, faster" % one[1], player.global_position.z - O.z < -0.4 and speed > 5.0 and top < 1.0, [player.global_position - O, speed, top])
	await begin(Vector3(0, 0, 8))
	await run_to(1.0)
	await tick(false, true)
	while player.state == "vault":
		await tick()
	var from := player.global_position
	await tick(true)
	await until_down()
	var far := from.distance_to(player.global_position)
	check("a vault jump goes far", did("Vault jump") and far > 4.6, [far, fast])
	wall.queue_free()
	var deep := block(Vector3(0, 0, -3), Vector3(6, 1.1, 6))
	await begin(Vector3(0, 0, 8))
	await run_to(0.8)
	await tick(false, true)
	await until_down()
	check("onto a deep block the vault ends on top", absf(player.global_position.y - O.y - 1.1) < 0.1, player.global_position - O)
	deep.queue_free()
	var high := block(Vector3(0, 0, 0), Vector3(6, 3, 0.5))
	await begin(Vector3(0, 0, 8))
	await run_to(1.6)
	await tick(false, true)
	await ticks(30)
	check("a high wall cannot be vaulted", not did("ault") and player.global_position.z > O.z, seen)
	high.queue_free()
	await ticks(3)


func jumps(plain: float) -> void:
	await begin(Vector3(0, 0, 20))
	await run_to(12)
	await tick(false, true)
	for i in 36:
		await tick()
	await tick(true)
	await until_down()
	check("a late slide jump is higher and faster", great("Slide jump") and top > plain * 1.15 and fast > 5.8, [top, fast, plain])
	await begin(Vector3(0, 0, 40))
	await run_to(30)
	await tick(true)
	await until_down()
	await tick(true)
	await until_down()
	top = 0.0
	await tick(true)
	await until_down()
	check("the third jump in a row is much higher", did("Second jump") and did("Third jump") and top > plain * 1.4, [top, plain, seen])
	await begin(Vector3(0, 0, 40))
	await run_to(30)
	await tick(true)
	await until_down()
	for i in 20:
		await tick()
	await tick(true)
	check("too late is an ordinary jump", not did("Second jump"), seen)
	await until_down()
	for i in 240:
		await tick()
	check("the extra speed fades", player.park.flow < 0.1 and player.flat_speed() < 5.0, player.park.flow)


func walls() -> void:
	var one := block(Vector3(0, 0, 0), Vector3(8, 9, 0.5))
	var tops := []
	for start: float in [0.25 + 0.65, 0.25 + 1.1]:
		await begin(Vector3(0, 0, 9))
		await run_to(start)
		await tick(true)
		var grabbed := false
		for i in 60:
			await tick()
			grabbed = grabbed or player.state == "hang"
		tops.append(top)
	check("running up a wall is highest one step before it", tops[0] > 1.7 and tops[0] > tops[1] + 0.2, tops)
	var two := block(Vector3(0, 0, 3.2), Vector3(8, 9, 0.5))
	await begin(Vector3(0, 0, 2.4))
	player.want_run = true
	player.wish = Vector2(0, -1)
	for i in 14:
		await tick()
	await tick(true)
	var bounces := 0
	for i in 400:
		var before: int = player.park.bounce
		await tick(player.park.touching != Vector3.ZERO and not player.grounded)
		if player.park.bounce > before:
			bounces += 1
		if player.grounded:
			break
	check("wall jumps can be chained between two walls", bounces >= 4 and top > 3.0, [bounces, top])
	two.queue_free()
	await ticks(3)
	await begin(Vector3(0, 0, 3))
	await run_to(0.9)
	await tick(true)
	bounces = 0
	for i in 200:
		var before: int = player.park.bounce
		await tick(true)
		bounces += int(player.park.bounce > before)
		if player.grounded:
			break
	check("one wall alone cannot be climbed", bounces <= 1 and top < 3.2, [bounces, top])
	one.queue_free()
	await ticks(3)


func hang_on() -> void:
	await begin(Vector3(0, 0, 4))
	await run_to(0.9)
	await tick(true)
	for i in 90:
		await tick()
		if player.state == "hang":
			break


func joint(called: String) -> Vector3:
	var bones: Skeleton3D = player.body.figure.bones
	return bones.global_transform * bones.get_bone_global_pose(player.body.figure.at[called]).origin


func ledges() -> void:
	var wall := block(Vector3(0, 0, -2), Vector3(8, 4.0, 4.5))
	await hang_on()
	check("a high ledge can be grabbed", player.state == "hang", [player.state, player.global_position - O, seen])
	player.wish = Vector2.ZERO
	for i in 40:
		await tick()
	for called: String in ["LeftHand", "RightHand"]:
		var at := joint(called) - O
		check("%s lies on the edge" % called, absf(at.y - 4.0) < 0.10 and absf(at.z - 0.25) < 0.12, at)
	for called: String in ["LeftFoot", "RightFoot"]:
		var at := joint(called) - O
		check("%s stands against the wall" % called, at.z > 0.25 and at.z < 0.5, at)
	var x := player.global_position.x
	player.wish = Vector2(1, 0)
	var worst := 0.0
	for i in 90:
		await tick()
		for called: String in ["LeftHand", "RightHand"]:
			worst = maxf(worst, absf(joint(called).y - O.y - 4.0))
	check("one can move along the ledge", player.state == "hang" and player.global_position.x - x > 1.0 and worst < 0.15, [player.global_position.x - x, worst])
	player.wish = Vector2.ZERO
	await tick(true)
	for i in 90:
		await tick()
	check("and climb up", player.state == "ground" and absf(player.global_position.y - O.y - 4.0) < 0.1 and not did("boost"), player.global_position - O)
	await hang_on()
	for i in 10:
		await tick()
	await tick(true)
	await until_down(200)
	check("at once it is a boost over the edge", great("Ledge boost") and top > 5.1, [top, seen])
	await hang_on()
	for i in 30:
		await tick()
	player.yaw = PI
	player.wish = Vector2.ZERO
	await tick(true)
	await until_down()
	check("looking away leaps from the ledge", did("Ledge leap") and player.global_position.z - O.z > 3.0, player.global_position - O)
	await hang_on()
	for i in 20:
		await tick()
	await tick(false, true)
	check("C lets go", player.state == "ground", player.state)
	await until_down()
	wall.queue_free()
	await ticks(3)


func falls() -> void:
	var tower := block(Vector3(0, 0, 6), Vector3(4, 5.0, 4))
	for roll: bool in [false, true]:
		await begin(Vector3(0, 5.0, 6))
		player.wish = Vector2(0, -1)
		player.want_run = true
		var before := false
		for i in 200:
			var near := player.global_position.y - O.y < 1.0 and not player.grounded
			await tick(false, roll and near and not before)
			before = before or near
			if player.grounded and player.global_position.y - O.y < 0.5:
				break
		await tick()
		if roll:
			check("C before landing rolls and keeps the speed", did("Roll") and player.flat_speed() > 4.0, [seen, player.flat_speed()])
		else:
			check("a high fall without it costs the speed", did("Hard landing") and player.flat_speed() < 3.0, [seen, player.flat_speed()])
	tower.queue_free()
