extends "res://scripts/dig.gd"

var frames: Frames
var glass: Glass


func square(id: int) -> Array[int]:
	var ring := frames.corners(id)
	if ring.size() < 4 or absf(glass.panes[id].normal.y) > 0.1:
		return []
	for corner in ring:
		var here: Array[int] = []
		for other: int in glass.parts[glass.panes[id].part].own:
			if glass.panes[other].middle.distance_to(corner) < 0.6 and frames.corners(other).any(func(p: Vector3) -> bool: return p.distance_to(corner) < 0.02):
				here.append(other)
		if here.size() == 4:
			return here
	return []


func through(at: Vector3, n: Vector3) -> bool:
	var hit: Dictionary = main.player.cast(at + n * 0.2, at - n * 0.2)
	return hit.is_empty() or main.look.surface_kind(String(hit.collider.get_parent().name), hit.face_index) not in Frames.BARS


func run() -> void:
	frames = main.frames
	glass = main.glass
	await ticks(20)
	var player: Player = main.player
	var tried := 0
	var passed := 0
	var worst := 0
	var shown := false
	for id in range(0, glass.panes.size(), 97):
		if glass.broken.has(id) or glass.panes[id].size > 1.6:
			continue
		var four := square(id)
		if four.is_empty() or four.any(func(one: int) -> bool: return glass.broken.has(one)):
			continue
		var n: Vector3 = glass.panes[id].normal
		var middle := Vector3.ZERO
		for one in four:
			middle += glass.panes[one].middle / 4.0
		var solid := not through(middle, n)
		for one in four.slice(0, 3):
			glass.smash(one, Vector3.ZERO, Vector3.ZERO, false)
		await ticks(3)
		var still := not through(middle, n)
		var start := Time.get_ticks_usec()
		glass.smash(four[3], Vector3.ZERO, Vector3.ZERO, false)
		glass.catch_up()
		frames._physics_process(0.0)
		worst = maxi(worst, Time.get_ticks_usec() - start)
		await ticks(2)
		tried += 1
		var fine := solid and still and through(middle, n)
		for one in four:
			fine = fine and through(middle.lerp(glass.panes[one].middle, 0.5), n)
		passed += int(fine)
		if not fine:
			print("     pane %d of %s at %s: solid %s, after three %s, open %s" % [id, glass.parts[glass.panes[id].part].node.name, middle, solid, still, through(middle, n)])
	check("the bars go when four panes are gone, not before", tried > 25 and passed == tried, "%d of %d, slowest %.0f ms" % [passed, tried, worst / 1000.0])
	var climbed := 0
	var given := 0
	for id: int in frames.holes.keys():
		var pane: Dictionary = glass.panes[id]
		if climbed + given > 200:
			break
		for side: float in [1.0, -1.0]:
			var n: Vector3 = pane.normal * side
			var spot: Vector3 = pane.middle + n * 0.8
			var ground: Dictionary = player.cast(spot, spot - Vector3(0, 2.4, 0))
			if ground.is_empty() or ground.normal.y < 0.8:
				continue
			player.place(ground.position + Vector3(0, 0.05, 0), atan2(n.x, n.z))
			player.state = "ground"
			player.velocity = Vector3.ZERO
			await ticks(8)
			main.use.look()
			var word: String = main.use.now.get("text", "")
			if not "window" in word:
				continue
			given += 1
			main.use.use()
			await ticks(80)
			var beyond: float = (player.global_position - pane.middle).dot(n)
			if player.state == "ground" and beyond < -0.2 and not player.jammed():
				climbed += 1
			else:
				print("     pane %d at %s side %.0f ends at %s, %s" % [id, pane.middle, side, player.global_position, player.state])
	check("climbs through windows", given > 3 and climbed == given, "%d of %d" % [climbed, given])
	var told := frames.history()
	check("tells who comes later", told.map(func(one: Dictionary) -> int: return one.ids.size()).reduce(func(a: int, b: int) -> int: return a + b, 0) == glass.broken.size(), told.size())
	print("HOLES %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)
