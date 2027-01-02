extends "res://scripts/dig.gd"


func run() -> void:
	await gait()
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
