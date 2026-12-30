extends Node

var main: Node3D
var failures := 0


func _ready() -> void:
	main.player.driven = true
	run.call_deferred()


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func check(what: String, ok: bool, detail: Variant) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, detail])
	if not ok:
		failures += 1


func stand(p: Vector3, yaw: float, pitch := -0.12) -> void:
	main.player.state = "ground"
	main.player.velocity = Vector3.ZERO
	main.player.wish = Vector2.ZERO
	main.player.place(p, yaw)
	main.player.pitch = pitch
	await ticks(30)
	await get_tree().process_frame
	await get_tree().process_frame


func gaze(at: Vector3) -> void:
	for i in 16:
		main.player.face(at)
		await ticks(1)
	main.player.look_for_items()
	main.use.look()


func before(id: String) -> bool:
	var chair: Dictionary = main.wreck.chairs[id]
	for i in 16:
		var turn: float = chair.yaw + i * TAU / 16.0
		var spot: Vector3 = chair.seat + Vector3(sin(turn), 0, cos(turn)) * 0.95
		var way: Vector3 = (chair.seat - spot).normalized()
		await stand(spot + Vector3(0, 0.1, 0), atan2(-way.x, -way.z), -0.35)
		await gaze((chair.thing.low + chair.thing.high) / 2.0)
		if main.player.grounded and main.player.global_position.distance_to(spot) < 0.3 and main.player.target.get("id", "") == id:
			return true
	return false


func run() -> void:
	var player: Player = main.player
	var wreck: Wreck = main.wreck
	await ticks(10)
	if main.argument("pics"):
		await pictures(main.argument("pics"))
		return
	var whole := wreck.chairs.values().filter(func(one: Dictionary) -> bool: return one.pieces.filter(func(p: Dictionary) -> bool: return not p.mark).size() == 6)
	check("every chair has its six boards", whole.size() == wreck.chairs.size() and whole.size() == 23, "%d of %d" % [whole.size(), wreck.chairs.size()])
	for one: Dictionary in wreck.chairs.values().slice(0, 2):
		print("boards ", one.seat, one.box, one.pieces.map(func(p: Dictionary) -> String: return "%s %s %s" % [p.node.position - one.seat, p.size, p.mark]))
	var straight := wreck.chairs.values().filter(func(one: Dictionary) -> bool: return absf(wrapf(one.yaw / (PI / 2.0), -0.5, 0.5)) < 0.05)
	print("yaws ", wreck.chairs.values().map(func(one: Dictionary) -> int: return roundi(rad_to_deg(one.yaw))))
	var reached: Array[String] = []
	for id: String in wreck.chairs:
		if await before(id):
			reached.append(id)
	check("chairs can be reached and looked at", reached.size() >= 20, "%d, not %s" % [reached.size(), wreck.chairs.keys().filter(func(id: String) -> bool: return not id in reached)])
	var id := reached[0]
	await before(id)
	main.use.look()
	check("a chair offers a seat", main.use.now.get("text", "").begins_with("Sit on the"), main.use.words())
	var stood := player.global_position
	main.use.use()
	await ticks(20)
	check("sits on it", player.state == "sit" and player.shown == "sit" and player.global_position.distance_to(wreck.chairs[id].seat) < 0.1, player.global_position)
	main.use.look()
	await gaze((wreck.chairs[id].thing.low + wreck.chairs[id].thing.high) / 2.0)
	check("the chair can be inspected while sitting", main.use.now.get("text", "").begins_with(wreck.chairs[id].thing.name), main.use.words())
	player.wish = Vector2(0, -1)
	await ticks(2)
	player.wish = Vector2.ZERO
	check("walking stands up at the old place", player.state == "ground" and player.global_position.distance_to(stood) < 0.2, player.global_position)
	await before(id)
	main.stones.news.clear()
	var stones: int = main.stones.pocket
	main.use.look()
	main.use.click(true)
	main.use.click(false)
	await ticks(60)
	check("a click breaks the chair and keeps the stone", wreck.broken.has(id) and main.stones.pocket == stones, main.stones.pocket)
	check("the others are told", main.stones.news.any(func(one: Dictionary) -> bool: return one.k == "wreck" and one.id == id), main.stones.news)
	var low := INF
	var high := -INF
	for one: Dictionary in wreck.chairs[id].pieces:
		if not one.mark:
			low = minf(low, one.node.position.y)
			high = maxf(high, one.node.position.y)
	check("the boards lie on the floor", high - wreck.chairs[id].seat.y < 0.12 and low > wreck.chairs[id].seat.y - 0.01, [low, high])
	await before(id)
	main.use.look()
	check("the heap can still be inspected", main.use.now.get("text", "").begins_with("Broken"), main.use.words())
	var gone := reached[1]
	await before(gone)
	var from: Vector3 = wreck.chairs[gone].seat + Vector3(sin(wreck.chairs[gone].yaw), 0, cos(wreck.chairs[gone].yaw)) * 0.8 + Vector3(0, 1.0, 0)
	main.stones.throw(from, wreck.chairs[gone].seat + Vector3(0, 0.45, 0), true)
	await ticks(60)
	check("a thrown stone breaks a chair", wreck.broken.has(gone), gone)
	main.stones.hear({"k": "wreck", "id": reached[2], "at": [0, 0, 1]}, "x")
	check("a chair broken by somebody else breaks here", wreck.broken.has(reached[2]), reached[2])
	main.stones.hear({"k": "wreck", "id": "nonsense", "at": "x"}, "x")
	check("cans stand ready", main.paint.cans.size() == 15, main.paint.cans.map(func(one: Dictionary) -> Vector3: return one.node.position.snappedf(0.1)))
	for first: int in [0, 5, 10]:
		var tin: Vector3 = main.paint.cans[first + 2].node.position
		var able := false
		for i in 12:
			var out := Vector3(sin(i * TAU / 12.0), 0, cos(i * TAU / 12.0))
			await stand(tin + out * 0.9 + Vector3(0, 0.1, 0), atan2(out.x, out.z), -0.6)
			await gaze(tin + Vector3(0, 0.1, 0))
			if "spray can" in main.use.words() and player.grounded:
				able = true
				break
		check("the cans at %s can be taken" % tin.snappedf(0.1), able, main.use.words())
	main.use.use()
	check("holds a can", main.paint.held >= 0 and "Hold click" in main.use.words(), main.use.words())
	var painted := false
	for yaw: float in [0.0, PI / 2.0, PI, -PI / 2.0]:
		await stand(Vector3(3.0, 0.1, -8.6) if yaw == 0.0 else Vector3(3.0, 0.1, 8.6), yaw, 0.0)
		if main.paint.target():
			painted = true
			break
	check("a wall can be painted", painted, main.paint.target().get("position"))
	main.stones.news.clear()
	main.use.click(true)
	for i in 90:
		player.yaw += 0.006
		await get_tree().process_frame
		await get_tree().physics_frame
	check("shows it while painting", player.shown == "paint", player.shown)
	main.use.click(false)
	await ticks(5)
	var sent: Array = main.stones.news.filter(func(one: Dictionary) -> bool: return one.k == "paint")
	check("paint stays on the wall", main.paint.pieces.size() == sent.size() and sent.size() >= 1, main.paint.pieces.size())
	var longest := 0
	for raw: Dictionary in sent:
		longest = maxi(longest, JSON.stringify(raw).length())
	check("each stroke fits into a message", longest < 400, longest)
	var count: int = main.paint.pieces.size()
	main.stones.hear(JSON.parse_string(JSON.stringify(sent[0])), "x")
	check("a stroke heard again is not drawn twice", main.paint.pieces.size() == count, count)
	var other: Dictionary = JSON.parse_string(JSON.stringify(sent[0]))
	other.o[1] += 0.3
	main.stones.hear(other, "x")
	check("a stroke of somebody else is drawn", main.paint.pieces.size() == count + 1, main.paint.pieces.size())
	for bad: Variant in [{"k": "paint"}, {"k": "paint", "c": 99, "o": [0, 0, 0], "n": [0, 1, 0], "p": [0, 0]}, {"k": "paint", "c": 1, "o": [0, 0, 0], "n": [0, 5, 0], "p": [0, 0]}, {"k": "paint", "c": 1, "o": [0, 0, 0], "n": [0, 1, 0], "p": [0, "x"]}, {"k": "hold", "c": "x"}, {"k": "wreck"}]:
		main.stones.hear(bad, "x")
	check("nonsense is ignored", main.paint.pieces.size() == count + 1, main.paint.pieces.size())
	main.replay.collect()
	check("a newcomer is told everything", main.replay.queue.size() == 1 + int(main.settings.values.woman) + wreck.broken.size() + main.paint.pieces.size(), main.replay.queue.size())
	main.paint.hold(-1)
	await stand(Vector3(-34.2, 0.3, -79.6), 0.9, -0.7)
	main.use.look()
	check("the log at the camp is a seat", main.use.now.get("text", "") == "Sit down", main.use.words())
	main.use.use()
	await ticks(10)
	check("sits by the fire", player.state == "sit", player.global_position)
	player.stand_up()
	await stand(Vector3(-32.6, 0.3, -79.0), atan2(-(-33.25 + 32.6), -(-80.59 + 79.0)), -0.2)
	await gaze(main.folk.head("lena") - Vector3(0, 0.2, 0))
	check("Lena can be talked to", main.use.now.get("text", "") == "Talk to Lena", main.use.words())
	main.stones.news.clear()
	main.use.use()
	await ticks(5)
	check("she answers and the others hear it", main.stones.news.any(func(one: Dictionary) -> bool: return one.k == "line" and one.n == 0), main.stones.news)
	main.stones.hear({"k": "line", "who": "lena", "n": 40.0}, "x")
	main.stones.hear({"k": "line", "who": "nobody", "n": 1.0}, "x")
	check("players do not take her voice", Voice.free_slot(5) != 5, Voice.pins)
	print("ACTS %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)


func shot(folder: String, called: String, eye: Vector3, at: Vector3) -> void:
	var camera := Camera3D.new()
	camera.fov = 55
	camera.near = 0.08
	main.add_child(camera)
	camera.look_at_from_position(eye, at)
	camera.make_current()
	main.look.adapt(eye, 100.0)
	for i in 8:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, called])
	print("SHOT ", called)
	main.player.camera.make_current()
	camera.queue_free()


func pictures(folder: String) -> void:
	var player: Player = main.player
	DirAccess.make_dir_recursive_absolute(folder)
	main.open_menu(false)
	var id := "r02.i05"
	var chair: Dictionary = main.wreck.chairs[id]
	var out := Vector3(sin(chair.yaw), 0, cos(chair.yaw))
	var side := out.cross(Vector3.UP)
	await before(id)
	main.use.sit_on(id)
	await ticks(60)
	await shot(folder, "sit", chair.seat + out * 2.0 + side * 1.5 + Vector3(0, 1.5, 0), chair.seat + Vector3(0, 0.7, 0))
	player.stand_up()
	await before(id)
	main.wreck.smash(id, out, true)
	await ticks(60)
	await shot(folder, "broken", chair.seat + out * 1.6 + side * 1.2 + Vector3(0, 1.5, 0), chair.seat + Vector3(0, 0.1, 0))
	await stand(Vector3(3.0, 0.1, -8.6), 0.0, 0.0)
	var from := Vector3(3.0, 1.5, -9.99)
	for colour in 5:
		main.paint.held = colour
		for i in 24:
			var a := i * TAU / 23.0
			main.paint.dab(from + Vector3(colour * 0.45 - 0.9 + cos(a) * 0.2, sin(a) * 0.35, 0), Vector3.BACK)
		main.paint.finish()
	main.paint.hold(0)
	main.paint.spraying = true
	await ticks(60)
	await shot(folder, "paint", Vector3(5.2, 1.7, -6.9), Vector3(3.0, 1.3, -9.6))
	main.paint.spraying = false
	await shot(folder, "cans", Vector3(4.8, 0.9, 3.6), Vector3(4.8, 0.05, 2.4))
	main.paint.hold(-1)
	await stand(Vector3(-34.2, 0.3, -79.6), -0.1, -0.7)
	main.use.use()
	await ticks(60)
	await shot(folder, "lena", Vector3(-31.6, 1.35, -79.4), Vector3(-33.3, 0.95, -80.6))
	await shot(folder, "camp", Vector3(-30.2, 1.6, -78.0), Vector3(-33.6, 0.6, -80.6))
	get_tree().quit()
