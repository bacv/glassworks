extends "res://scripts/lamps.gd"


func sweep(from: Vector3, way: Vector3, along: Vector3, long: float) -> Dictionary:
	var paint: Paint = main.paint
	paint.set_physics_process(false)
	for id: int in paint.pieces.keys():
		paint.pieces[id].node.free()
	paint.pieces.clear()
	paint.held = 10
	var hits := 0
	for i in int(long / 0.1):
		var at := from + along * (i * 0.1)
		var hit: Dictionary = main.player.cast(at, at + way * 4.0)
		paint.idle = 0.016
		if hit:
			hits += 1
			paint.dab(hit.position, hit.normal, 1.6)
		else:
			paint.finish()
	paint.finish()
	paint.held = -1
	var worst := 0.0
	var loose := 0
	var stamps := 0
	var ball := SphereShape3D.new()
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.exclude = [main.player.get_rid()]
	for id: int in paint.pieces:
		var arrays: Array = paint.pieces[id].node.mesh.surface_get_arrays(0)
		var all: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for k in range(0, all.size(), 6):
			var middle := (all[k] + all[k + 1]) / 2.0
			var near := 1.0
			for size: float in [0.03, 0.06, 0.12, 0.25, 0.5]:
				ball.radius = size
				query.transform.origin = middle
				if main.player.get_world_3d().direct_space_state.intersect_shape(query, 1):
					near = size
					break
			loose += int(near > 0.12)
			stamps += 1
			worst = maxf(worst, near)
	paint.set_physics_process(true)
	return {"hits": hits, "pieces": paint.pieces.size(), "off": worst, "loose": loose, "stamps": stamps}


func run() -> void:
	await ticks(90)
	var worst := 0.0
	var many := 0
	var total := 0
	var loose := 0
	var stamps := 0
	for room: Dictionary in main.hunt.world.rooms:
		var r: Array = room.rect
		var middle := Vector3(r[0] + r[2], 0, r[1] + r[3]) / 20.0
		for y: float in [0.9, 1.5]:
			for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				var side := way.cross(Vector3.UP)
				var half: float = absf(way.x) * (r[2] - r[0]) / 20.0 + absf(way.z) * (r[3] - r[1]) / 20.0
				for shift: float in [-6.0, -1.0, 4.0]:
					var got := sweep(middle + Vector3(0, y, 0) + way * (half - 2.0) + side * shift, way, (side + Vector3(0, 0.12, 0)).normalized(), 5.0)
					if got.hits < 10:
						continue
					total += 1
					loose += got.loose
					stamps += got.stamps
					many += int(got.off > 0.12)
					if got.off > worst:
						worst = got.off
						print("     %s way %s: %s" % [room.name, way, got])
	check("a stroke stays on what it was sprayed on", loose * 1000 < stamps, "%d of %d sweeps, %d of %d dabs float, worst %.2f m" % [many, total, loose, stamps, worst])
	var wall: Dictionary = main.player.cast(Vector3(4, 1.5, -6), Vector3(4, 1.5, -14))
	var tilted: Vector3 = wall.normal.rotated(Vector3.UP, 0.25)
	var raw := {"k": "paint", "c": 3, "o": main.stones.cut(wall.position), "n": [tilted.x, tilted.y, tilted.z], "p": [0, 0, 30, 0, 60, 0, 90, 0, 120, 0, 180, 0, 260, 0, 340, 0], "w": [60, 60, 60, 60, 60, 60, 60, 60]}
	main.paint.keep(JSON.parse_string(JSON.stringify(raw)))
	var node: MeshInstance3D = main.paint.pieces.values()[-1].node
	var all: PackedVector3Array = node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var away := 0.0
	for k in range(0, all.size(), 6):
		away = maxf(away, absf(((all[k] + all[k + 1]) / 2.0 - wall.position).dot(wall.normal)))
	check("a tilted stroke of an older version is laid on the wall", away < 0.12 and all.size() > 30, [away, all.size()])
	raw.d = [0, 0, 0]
	raw.o[1] += 0.3
	check("a stroke with wrong depths is refused", not main.paint.keep(raw), "")
	raw.d = [0, 70, 150, 230, 300, 450, 650, 850]
	check("a stroke with depths is taken", main.paint.keep(JSON.parse_string(JSON.stringify(raw))), "")
	print("GRAFFITI OK" if loose * 1000 < stamps and away < 0.12 else "GRAFFITI FAILED")
	get_tree().quit()
