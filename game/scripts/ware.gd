extends "res://scripts/acts.gd"


func facing(id: int) -> bool:
	var goal: Vector3 = main.bottles.all[id].box.get_center()
	for i in 12:
		var out := Vector3(sin(i * TAU / 12.0), 0, cos(i * TAU / 12.0))
		var spot := goal + out * 1.0
		var hit: Dictionary = main.player.cast(Vector3(spot.x, goal.y + 0.3, spot.z), Vector3(spot.x, goal.y - 2.2, spot.z))
		if hit.is_empty() or absf(hit.position.y - goal.y + 1.0) > 1.2 or not main.player.cast(Vector3(spot.x, goal.y + 0.1, spot.z), goal).is_empty():
			continue
		await stand(hit.position + Vector3(0, 0.08, 0), atan2(out.x, out.z), 0.0)
		for k in 6:
			var way: Vector3 = goal - main.player.camera.global_position
			main.player.yaw = atan2(-way.x, -way.z)
			main.player.pitch = asin(way.normalized().y)
			await get_tree().process_frame
			await get_tree().process_frame
		await ticks(3)
		if main.bottles.near == id:
			return true
	return false


func run() -> void:
	var bottles: Bottles = main.bottles
	await ticks(10)
	if main.argument("pics"):
		await pictures(main.argument("pics"))
		return
	var began := Time.get_ticks_msec()
	check("many bottles can break", bottles.all.size() > 800, bottles.all.size())
	var firm := bottles.all.keys().filter(func(id: int) -> bool: return bottles.all[id].tall < Bottles.LARGEST)
	var found: Array[int] = []
	for i in range(0, firm.size(), 23):
		if await facing(firm[i]):
			found.append(firm[i])
		if found.size() >= 6:
			break
	check("bottles can be looked at", found.size() >= 6, found)
	var id: int = found[0]
	await facing(id)
	main.use.look()
	check("the hint names the bottle", "bottle" in main.use.words(), main.use.words())
	main.stones.news.clear()
	var stones: int = main.stones.pocket
	main.use.put_or_pick()
	check("it is in the hand", bottles.held == id and bottles.all[id].state == "gone" and bottles.hand.is_inside_tree(), main.use.words())
	await ticks(3)
	main.use.put_or_pick()
	await ticks(3)
	check("it can be put down", bottles.held < 0 and bottles.all[id].state == "set", bottles.all[id].box.position)
	check("it stands on something", not main.player.cast(bottles.all[id].node.position + Vector3(0, 0.05, 0), bottles.all[id].node.position - Vector3(0, 0.08, 0)).is_empty(), bottles.all[id].node.position)
	bottles.take(id)
	main.player.pitch = 0.0
	await ticks(3)
	main.use.click(true)
	await ticks(90)
	check("a thrown bottle breaks", bottles.all[id].state == "broken" and bottles.flying.is_empty() and main.stones.pocket == stones, bottles.all[id].state)
	check("shards fly", main.glass.flying.size() >= 10, main.glass.flying.size())
	var kinds: Array = main.stones.news.map(func(one: Dictionary) -> String: return one.get("do", one.k))
	check("the others hear all of it", kinds.slice(0, 4) == ["take", "set", "take", "throw"], kinds)
	var full := {}
	for one: int in bottles.all:
		var near: int = bottles.around(bottles.all[one].box.get_center()).filter(func(o: int) -> bool: return bottles.all[o].box.get_center().distance_to(bottles.all[one].box.get_center()) < 0.4).size()
		if near > full.get("near", 0):
			full = {"id": one, "near": near}
	var goal: Vector3 = bottles.all[full.id].box.get_center()
	var broken := func() -> int: return bottles.all.values().filter(func(one: Dictionary) -> bool: return one.state == "broken").size()
	var before: int = broken.call()
	for i in 24:
		var out := Vector3(sin(i * TAU / 12.0), 0.15 if i < 12 else 1.4, cos(i * TAU / 12.0)).normalized()
		if main.player.cast(goal + out * 1.6, goal + out * 0.2).is_empty():
			main.stones.throw(goal + out * 1.6, goal, true)
			break
	await ticks(90)
	check("a stone clears a part of the shelf", broken.call() - before >= 3, broken.call() - before)
	main.stones.hear(JSON.parse_string(JSON.stringify({"k": "bottle", "do": "hit", "id": found[1], "at": main.stones.cut(bottles.all[found[1]].box.get_center()), "speed": [0, 0, 5]})), "x")
	await ticks(40)
	check("a bottle broken by somebody else breaks here", bottles.all[found[1]].state == "broken", found[1])
	main.stones.hear(JSON.parse_string(JSON.stringify({"k": "bottle", "do": "take", "id": found[2]})), "x")
	main.stones.hear(JSON.parse_string(JSON.stringify({"k": "bottle", "do": "throw", "id": found[2], "at": main.stones.cut(main.player.global_position + Vector3(0, 1.4, 0)), "speed": [3, 0, 3]})), "x")
	await ticks(120)
	check("a bottle thrown by somebody else breaks here", bottles.all[found[2]].state == "broken", bottles.all[found[2]].state)
	for bad: Variant in [{"k": "bottle"}, {"k": "bottle", "do": "take"}, {"k": "bottle", "do": "take", "id": "x"}, {"k": "bottle", "do": "hit", "id": 99999}, {"k": "bottle", "do": "set", "id": 3, "at": "y"}, {"k": "bottle", "do": "lost", "ids": ["x", {}]}, {"k": "bottle", "do": "lost", "ids": 4}, {"k": "bottle", "do": "throw", "id": 3, "at": [0, 0, 0], "speed": [900, 0, 0]}]:
		main.stones.hear(bad, "x")
	check("nonsense is ignored", bottles.all[3].state == "whole" and bottles.flying.is_empty(), bottles.all[3].state)
	bottles.take(found[3])
	bottles.put_down()
	bottles.take(found[4])
	var history: Array = bottles.history()
	var longest: int = history.map(func(one: Dictionary) -> int: return JSON.stringify(one).length()).max()
	check("a newcomer hears it in short messages", longest < 420 and history.size() >= 3, [history.size(), longest])
	bottles.put_down()
	main.dunes.open()
	await ticks(5)
	var beach := bottles.all.keys().filter(func(one: int) -> bool: return one >= Bottles.LOOSE)
	check("bottles lie in the dunes too", beach.size() >= 3, beach.size())
	print("WARE %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)


func pictures(folder: String) -> void:
	var bottles: Bottles = main.bottles
	DirAccess.make_dir_recursive_absolute(folder)
	main.open_menu(false)
	var full := {}
	for one: int in bottles.all:
		if bottles.all[one].box.position.y < 0.6:
			continue
		var middle: Vector3 = bottles.all[one].box.get_center()
		var beside: Array = bottles.around(middle).filter(func(o: int) -> bool: return bottles.all[o].box.get_center().distance_to(middle) < 0.6)
		if beside.size() <= full.get("near", 0):
			continue
		for i in 12:
			var out := Vector3(sin(i * TAU / 12.0), 0.12, cos(i * TAU / 12.0)).normalized()
			var eye := middle + out * 1.5
			if not main.player.cast(middle, eye).is_empty() or not main.player.cast(eye, middle).is_empty():
				continue
			var near: int = beside.filter(func(o: int) -> bool: return main.player.cast(eye, bottles.all[o].box.get_center()).is_empty()).size()
			if near > full.get("near", 0):
				full = {"id": one, "near": near, "way": -out}
	var goal: Vector3 = bottles.all[full.id].box.get_center()
	var way: Vector3 = full.way
	await stand(Vector3(7.5, 0.1, 0.4), 0.0)
	await shot(folder, "shelf", goal - way * 1.5, goal)
	main.stones.throw(goal - way * 1.4, goal, true)
	await ticks(14)
	await shot(folder, "burst", goal - way * 1.5, goal)
	await ticks(80)
	await shot(folder, "after", goal - way * 1.5, goal)
	var left: Array = bottles.around(goal, 2).filter(func(one: int) -> bool: return bottles.all[one].tall < Bottles.LARGEST)
	await stand(Vector3(7.5, 0.1, 0.4), 0.0)
	bottles.take(left[0])
	await ticks(30)
	var here: Vector3 = main.player.global_position
	var front: Vector3 = main.player.body.global_basis.z
	await shot(folder, "hand", here - front * 1.5 + front.cross(Vector3.UP) * 0.9 + Vector3(0, 1.4, 0), here + Vector3(0, 1.0, 0))
	main.dunes.travel(true)
	for i in 400:
		await get_tree().physics_frame
	await stand(Vector3(733.4, 2.0, 7.0), 0.0)
	main.folk.talk("sefa")
	await ticks(60)
	await shot(folder, "sefa", Vector3(729.6, 3.0, 7.7), Vector3(730.95, 2.4, 9.8))
	get_tree().quit()
