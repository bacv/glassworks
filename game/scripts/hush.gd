extends "res://scripts/dig.gd"


func until(ready_when: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < end:
		if ready_when.call():
			return true
		await get_tree().process_frame
	return false


func spoken(text: String, seconds: float) -> bool:
	var got := []
	var path := OS.get_user_data_dir().path_join("hush-%d.wav" % Time.get_ticks_msec())
	Mouth.one.ask(3, text, path, func(fine: bool) -> void: got.append(fine))
	await until(func() -> bool: return not got.is_empty(), seconds)
	return not got.is_empty() and got[0]


func run() -> void:
	await gait()
	await until(func() -> bool: return is_instance_valid(Mouth.one) and Mouth.one.state in ["ready", "missing"], 60.0)
	if not is_instance_valid(Mouth.one) or Mouth.one.state == "missing":
		print("no voice here, that part is skipped")
	else:
		var mouth := Mouth.one
		Mouth.patience = 60.0
		check("speaks", await spoken("Hello there.", 60.0), mouth.state)
		var first := mouth.pid
		var got := []
		mouth.ask(3, "This line is cut off in the middle and has to be said again.", OS.get_user_data_dir().path_join("hush-cut.wav"), func(fine: bool) -> void: got.append(fine))
		OS.kill(first)
		check("a line survives a crash", await until(func() -> bool: return not got.is_empty(), 60.0) and got[0], [got, mouth.state])
		check("with a new helper", mouth.pid != first and mouth.pid > 0, [first, mouth.pid])
		first = mouth.pid
		OS.execute("kill", ["-STOP", str(first)])
		Mouth.patience = 3.0
		await spoken("Nobody hears this.", 5.0)
		await spoken("Nor this.", 5.0)
		Mouth.patience = 60.0
		check("a stuck helper is replaced", await until(func() -> bool: return mouth.state == "ready" and mouth.pid != first and mouth.pid > 0, 60.0), [mouth.state, first, mouth.pid])
		check("and speaks again", await spoken("Here I am again.", 60.0), mouth.state)
		mouth.state = "slow"
		mouth.again = 0.5
		check("a slow spell passes", await until(func() -> bool: return mouth.state == "ready", 5.0), mouth.state)
		for i in Mouth.CRASHES + 1:
			mouth.crashes = i
			mouth.state = "ready"
		mouth.crashes = Mouth.CRASHES
		OS.kill(mouth.pid)
		check("gives up after many crashes", await until(func() -> bool: return mouth.state == "broken", 10.0), mouth.state)
		mouth.again = 0.5
		check("but tries again later", await until(func() -> bool: return mouth.state == "ready", 60.0), mouth.state)
	print("HUSH %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)


func gait() -> void:
	var crew: Crew = main.crew
	var player: Player = main.player
	var mate := Mate.new()
	mate.main = main
	main.add_child(mate)
	main.mate = mate
	player.driven = true
	player.edge = Rect2(-1000, -1000, 2000, 2000)
	await stand(Vector3(-10.0, 0.1, 17.0), -PI / 2.0)
	await ticks(60)
	mate.jump(player.global_position + Vector3(1.2, 0, 0))
	mate.follows = true
	var gap: float = main.argument("tell", "0.1").to_float()
	for running: bool in [false, true]:
		var post: Array = []
		var since := 0.0
		var glides := 0
		var moving := 0
		var stops := 0
		var before := Vector3.INF
		var last := 0.0
		var went := true
		player.want_run = running
		for i in 60 * 16:
			await get_tree().physics_frame
			var delta := get_physics_process_delta_time()
			var heading := PI / 2.0 if fmod(i / 60.0, 8.0) < 4.0 else -PI / 2.0
			player.yaw = heading
			player.wish = Vector2(0, -1) if fmod(i / 60.0, 4.0) < 3.4 else Vector2.ZERO
			since += delta
			if since > gap:
				since = 0.0
				var p := mate.body.global_position
				post.append([crew.clock + randf_range(0.04, 0.12), {"id": "g+", "name": "Robin (agent)", "path": [[p.x, p.y, p.z, mate.body.rotation.y, Crew.STATES.find(mate.state), mate.speed]], "times": [int(crew.clock * 1000.0) + 5000]}])
			while post and post[0][0] <= crew.clock:
				crew.hear(post.pop_front()[1])
			if went and mate.speed == 0.0:
				stops += 1
			went = mate.speed > 0.0
			if crew.people.has("g+"):
				var body: Body = crew.people["g+"].body
				if before.is_finite() and body.position.distance_to(before) / delta > 0.8 and body.position.distance_to(before) < 1.0:
					moving += 1
					if (body.phase - last) / delta < 2.0 + 0.5 * 1.75:
						glides += 1
				before = body.position
				last = body.phase
		check("nobody glides without moving the legs, %s" % ("running" if running else "walking"), moving > 200 and glides < moving / 25, {"moving": moving, "gliding": glides, "stops": stops})
	player.wish = Vector2.ZERO
	mate.stop()
	crew.leave("g+")
