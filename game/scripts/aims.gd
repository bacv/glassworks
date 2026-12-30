extends "res://scripts/lamps.gd"

var told := {}


func floor_at(at: Vector3) -> Vector3:
	var hit: Dictionary = main.player.cast(at + Vector3(0, 0.6, 0), at - Vector3(0, 2.4, 0))
	return hit.position + Vector3(0, 0.05, 0) if hit else Vector3.INF


func stand_by(at: Vector3, far: float, front := Vector3.ZERO) -> bool:
	var player: Player = main.player
	for i in 12:
		var way := Vector3(sin(i * TAU / 12.0), 0, cos(i * TAU / 12.0))
		if front != Vector3.ZERO and way.dot(front) < 0.4:
			continue
		var spot := floor_at(Vector3(at.x, at.y - 0.4, at.z) + way * far)
		if not spot.is_finite() or not player.cast(spot + Vector3(0, 1.1, 0), at + way * 0.25).is_empty():
			continue
		player.state = "ground"
		player.velocity = Vector3.ZERO
		player.place(spot, atan2(way.x, way.z))
		if player.jammed():
			continue
		for turn in 24:
			player.face(at)
			await ticks(1)
		if player.global_position.distance_to(spot) < 0.4 and player.cast(player.camera.global_position, at + (player.camera.global_position - at).normalized() * 0.3).is_empty():
			return true
	return false


func chosen() -> String:
	main.player.look_for_items()
	main.bottles.near = main.bottles.aimed()
	main.use.look()
	return main.use.now.get("text", "")


func measure(kind: String, list: Array) -> void:
	var seen := 0
	var right := 0
	var stuck := 0
	var wrong := []
	for one: Array in list:
		if not await stand_by(one[0], 1.35, one[2] if one.size() > 2 else Vector3.ZERO):
			continue
		seen += 1
		var got := chosen()
		var mine: String = main.player.target.get("id", "")
		if one[1] in got:
			right += 1
		else:
			wrong.append("%s -> %s" % [one[1], got])
		main.player.yaw += 1.1
		await ticks(12)
		if one[1] in chosen() and main.player.target.get("id", "") == mine:
			stuck += 1
	print("AIM  %s: %d of %d picked, %d still picked when looking away; %s" % [kind, right, seen, stuck, wrong.slice(0, 12)])
	check("the dot picks the right %s" % kind, seen > 3 and right >= seen * 0.9, [right, seen])
	check("looking away lets go of the %s" % kind, stuck <= seen * 0.08, stuck)


func run() -> void:
	await ticks(60)
	main.open_menu(false)
	var people := []
	for id: String in main.folk.cast:
		people.append([main.folk.head(id) - Vector3(0, 0.25, 0), "Talk to " + main.folk.cast[id].about.name])
	await measure("person", people)
	var notes := []
	var things := []
	for item: Dictionary in main.player.items:
		(notes if item.type == "hint" else things).append([(item.low + item.high) / 2.0, String(item.name) if not main.wreck.vacant(item.id) else String(item.name).to_lower(), item.get("out", Vector3.ZERO)])
	await measure("note", notes)
	var some := []
	for i in range(0, things.size(), 3):
		some.append(things[i])
	await measure("thing", some)
	var toys := []
	for i in range(0, main.toys.spots.size(), 4):
		var one: Dictionary = main.toys.spots[i]
		var at: Vector3 = main.toys.place(one)
		var text: String = one.text if one.text is String else str(one.text.call())
		if at.is_finite() and text and at.y > -2.0:
			toys.append([at, text])
	await measure("toy", toys)
	var stones := []
	for i in range(0, main.stones.lying.size(), 5):
		stones.append([main.stones.lying[i].node.global_position, "Pick up the stone"])
	await measure("stone", stones)
	get_tree().quit()
