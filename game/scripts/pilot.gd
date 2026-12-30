extends "res://scripts/dig.gd"

var drones: Drones


func fly_to(goal: Vector3, limit := 900) -> bool:
	for i in limit:
		if drones.flown < 0:
			return false
		var one: Dictionary = drones.all[drones.flown]
		var way: Vector3 = goal - one.node.position
		if way.length() < 0.5:
			drones.stick = Vector3.ZERO
			return true
		var flat := Vector3(way.x, 0, way.z).rotated(Vector3.UP, -one.yaw)
		drones.stick = Vector3(flat.x, way.y, flat.z).limit_length(1.0) * clampf(way.length() / 3.0, 0.12, 1.0)
		await get_tree().physics_frame
	return false


func run() -> void:
	drones = main.drones
	drones.driven = true
	await ticks(30)
	var player: Player = main.player
	var given := 0
	for i in Drones.PADS.size():
		player.place(Drones.PADS[i] + Vector3(0, 0.1, 1.3), 0.0)
		for k in 20:
			player.face(drones.all[i].node.global_position)
			await ticks(1)
		main.use.look()
		given += int("Fly the drone" in String(main.use.now.get("text", "")))
	check("every pad offers its drone", given == Drones.PADS.size(), given)
	player.place(Drones.PADS[0] + Vector3(0, 0.1, 1.3), 0.0)
	for k in 20:
		player.face(drones.all[0].node.global_position)
		await ticks(1)
	main.use.look()
	main.use.use()
	check("takes off", drones.flown == 0 and player.piloting and drones.eye.current, drones.flown)
	await ticks(50)
	var body: Body = player.body
	check("the pilot wears goggles and holds the controls", player.shown == "pilot" and body.gear.size() == 2 and body.gear.all(func(one: Node3D) -> bool: return one.is_visible_in_tree()) and not body.parts.HandR.visible, player.shown)
	for called: String in ["LeftHand", "RightHand"]:
		var hand: Vector3 = body.figure.bones.global_transform * body.figure.bones.get_bone_global_pose(body.figure.at[called]).origin
		check("%s is at the controls" % called, hand.distance_to(body.gear[1].global_position) < 0.17, hand - body.gear[1].global_position)
	player.reach = 0.1
	player._process(0.0)
	check("the pilot can be seen even with the back to a wall", body.visible, player.reach)
	check("others get the pose", Parkour.shape(Parkour.code("pilot", 0), Parkour.hint("pilot", 0.0)) == "pilot", "")
	check("flies across the hall", await fly_to(Vector3(8, 4.5, 0)), drones.all[0].node.position)
	check("the player stays", player.global_position.distance_to(Drones.PADS[0]) < 2.0, player.global_position)
	var sent: Array = main.stones.news.filter(func(one: Dictionary) -> bool: return one.k == "drone")
	check("others are told", sent.size() > 5, sent.size())
	var box := Node3D.new()
	main.add_child(box)
	box.global_position = Vector3(8, 0.1, 1)
	var landed := []
	drones.add_cargo("test", "box", box, func(at: Vector3, mine: bool) -> void: landed.append([at, mine]))
	await fly_to(Vector3(8, 1.0, 1))
	drones.act()
	check("picks something up", drones.all[0].load == "test", drones.all[0].load)
	await fly_to(Vector3(2, 3.0, 0.5))
	drones.act()
	check("drops it", landed.size() == 1 and landed[0][1] and Vector2(box.global_position.x - 2, box.global_position.z - 0.5).length() < 0.8 and box.global_position.y < 1.2, box.global_position)
	drones.stop()
	await ticks(150)
	check("the goggles come off", player.shown != "pilot" and not body.gear[0].visible and body.parts.HandR.visible, player.shown)
	check("lands when let go", drones.flown < 0 and not player.piloting and player.camera.current and drones.all[0].state == Drones.RESTING, drones.all[0].node.position)
	player.place(drones.all[0].node.position * Vector3(1, 0, 1) + Vector3(0, 0.1, 1.2), 0.0)
	await ticks(20)
	drones.take(0)
	await fly_to(Vector3(0, 3, 0))
	drones.stick = Vector3(0, 0, -1)
	drones.all[0].yaw = PI / 2.0
	for i in 400:
		await get_tree().physics_frame
		if drones.flown < 0:
			break
	check("crashes into a wall at full speed", drones.flown < 0 and drones.all[0].state == Drones.GONE and not drones.all[0].node.visible, drones.all[0].left)
	drones.stick = Vector3.ZERO
	check("cannot be flown while gone", not drones.ready_to_fly(0), "")
	await ticks(60 * 58)
	var early: int = drones.all[0].state
	await ticks(60 * 3)
	check("comes back after a minute", early == Drones.GONE and drones.all[0].state == 0 and drones.all[0].node.visible and drones.ready_to_fly(0), [early, drones.all[0].state])
	var pane := -1
	for id in main.glass.panes.size():
		var one: Dictionary = main.glass.panes[id]
		if one.middle.distance_to(Vector3(4.2, 2.3, 10.1)) < 2.0 and one.size > 0.55:
			pane = id
			break
	var middle: Vector3 = main.glass.panes[pane].middle
	drones.take(0)
	drones.all[0].node.position = middle - Vector3(0, 0, 3.0)
	drones.all[0].yaw = PI
	drones.speed = Vector3.ZERO
	drones.stick = Vector3(0, 0, -0.62)
	var broken: int = main.glass.broken.size()
	await ticks(110)
	check("breaks a window", main.glass.broken.size() > broken, main.glass.broken.size())
	if drones.flown >= 0:
		drones.stop()
	drones.stick = Vector3.ZERO
	var far := []
	for i in Drones.KINDS.size():
		drones.go_home(i)
		drones.take(i)
		drones.all[i].node.position = Vector3(-20, 30, 60)
		drones.all[i].yaw = 0.0
		player.global_position = Vector3(-20, 0.2, 14)
		drones.speed = Vector3(0, 0, -6)
		drones.stick = Vector3.ZERO
		await ticks(60)
		far.append(snappedf(60.0 - drones.all[i].node.position.z, 0.1))
		drones.speed = Vector3(0, 0, -6)
		drones.stick = Vector3(0, 0, -1)
		await ticks(30)
		var fast := -drones.speed.z
		drones.flip(Vector3(0, 0, -1))
		await ticks(int(drones.length(i, "front") * 60.0) + 1)
		check("%s: a front flip does not slow it" % Drones.KINDS[i].name, -drones.speed.z > fast, [fast, drones.speed])
		await ticks(20)
		drones.speed = Vector3.ZERO
		drones.stick = Vector3.ZERO
		var from: Vector3 = drones.all[i].node.position
		drones.flip(Vector3(1, 0, 0))
		await ticks(40)
		var moved: Vector3 = drones.all[i].node.position - from
		check("%s: a roll to the right carries it right and up" % Drones.KINDS[i].name, moved.x > 0.8 and moved.y > 0.15 and moved.y < 1.5, moved)
		await ticks(60)
		drones.flip(Vector3.ZERO)
		check("%s has its own trick" % Drones.KINDS[i].name, drones.all[i].flip.way == Drones.KINDS[i].own, drones.all[i].flip)
		await ticks(120)
		drones.stop()
		drones.go_home(i)
	print("GLIDE metres in one second from 6 m/s: ", far)
	check("they glide differently, and all of them glide", far.min() > 2.5 and far.max() - far.min() > 1.5, far)
	drones.hear({"k": "drone", "n": 2, "s": 1, "at": [-20.0, 3.0, -55.0], "y": 1.0}, "somebody")
	await ticks(60)
	check("sees somebody else fly", drones.all[2].node.position.distance_to(Vector3(-20, 3, -55)) < 0.6 and not drones.ready_to_fly(2), drones.all[2].node.position)
	drones.hear({"k": "drone", "n": 2, "s": 3, "at": [-20.0, 3.0, -55.0], "y": 1.0, "t": 60}, "somebody")
	check("sees it crash", drones.all[2].state == Drones.GONE, drones.all[2].state)
	check("tells who comes later", drones.history().any(func(one: Dictionary) -> bool: return one.k == "drone" and one.n == 2 and one.s == 3), drones.history().size())
	drones.hear({"k": "drone", "n": "x", "s": [], "at": 3}, "somebody")
	drones.hear({"k": "cargo", "id": 7, "n": 0, "at": [0, 0, 0]}, "somebody")
	print("PILOT %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)
