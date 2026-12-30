class_name Locks
extends Node3D

const FILE := "user://notebook.json"
const CLOSE := 4.0
const GLINT := 10.0

var asked_of := []
var waiting_here := 0
var main: Node3D
var plan: Dictionary
var nodes := {}
var known := {}
var asked := {}
var opened := {}
var suspects := {}
var goal := {}
var saved := false
var dials: Array[Label3D] = []
var arms: Array[Node3D] = []
var counts: Array[Label3D] = []
var beads: Array[MeshInstance3D] = []
var ringing: Array[AudioStreamPlayer3D] = []
var cups: Array[Node3D] = []
var hands: Array[Node3D] = []
var ink: MeshInstance3D
var shown := 0.0
var struck: Array[int] = []
var mine := false
var glints := {}
var clock := 0.0


func _ready() -> void:
	plan = main.hunt.plan
	saved = not main.argument("run") and not main.argument("shots")
	for id: String in Riddles.ALL:
		var one: Dictionary = Riddles.CASES[id]
		var node := Node3D.new()
		node.position = one.at
		node.rotation.y = one.yaw * PI / 2.0
		add_child(node)
		nodes[id] = node
	hang_ink(nodes.lamp)
	hang_levers(nodes.levers)
	hang_glasses(nodes.glasses)
	hang_clock(nodes.clock)
	hang_safe(nodes.safe)
	for id: String in Riddles.ALL:
		main.toys.add("lock_" + id, 0, 1, open.bind(id))
	main.hunt.told.connect(on_read)
	for thing: Dictionary in main.hunt.things:
		if thing.type == "hint":
			glint(thing)
	restore()


func is_open(id: String) -> bool:
	return main.toys.value("lock_" + id) == 1


func paper_id(id: String) -> String:
	return "lock.%s" % id


func has_clue(id: String) -> bool:
	return main.hunt.read.has(paper_id(id))


func notes_of(id: String) -> Array:
	return plan.spots.keys().filter(func(spot: String) -> bool: return plan.spots[spot].case == id)


func unread(id: String) -> Array:
	return notes_of(id).filter(func(spot: String) -> bool: return not main.hunt.read.has(spot))


func found(id: String) -> bool:
	return known.has(id) or is_open(id)


func heard_of(id: String) -> bool:
	return found(id) or main.hunt.read.has("r00.s1") or unread(id).size() < notes_of(id).size()


func open(value: int, loud: bool, id: String) -> void:
	if value == 0 or opened.has(id):
		return
	opened[id] = true
	known[id] = true
	var node: Node3D = nodes[id]
	var text: String = "\n".join(plan.clues[id]) if plan.clues[id] else "An empty envelope. Somebody was here before the hunt began."
	if id == "lamp":
		ink.mesh = Hand.write(text, 1.9, 0.12, Hand.MILK, hash(text))[0]
	else:
		var door: Node3D = node.get_node("door")
		var swing := create_tween()
		swing.tween_property(door, "rotation:y", -2.0, 0.9 if loud else 0.01).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var sheet: Node3D = node.get_node("sheet")
		sheet.visible = true
	var at: Vector3 = node.global_position if id == "lamp" else node.get_node("sheet").global_position
	main.hunt.add_paper(paper_id(id), {"lamp": "Milk writing", "levers": "Paper behind the levers", "glasses": "Paper behind the glasses", "clock": "Paper in the clock", "safe": "Paper in the safe"}[id], text, at, node.global_basis.z.round(), Riddles.CASES[id].place)
	glint(main.hunt.by_id[paper_id(id)])
	if loud:
		main.ears.crash("hatch", at, 0.0)
		main.toys.sparkle(at + node.global_basis.z * 0.2, Color(1.0, 0.8, 0.45), 40, 0.5, 1.3)
		main.hud.announce("%s: open. Read what is inside." % Riddles.CASES[id].name)
		main.remember("%s in the %s is open now. The paper inside is %s." % [Riddles.CASES[id].name, Riddles.CASES[id].place, paper_id(id)])
	keep()


func solve(id: String) -> void:
	if is_open(id):
		return
	main.toys.put("lock_" + id, 1)
	main.feats.count("locks")
	main.lessons.did("lock")


func wrong(at: Vector3, text: String) -> void:
	main.ears.crash("empty", at, -4.0)
	main.hud.announce(text)


func on_read(thing: Dictionary) -> void:
	var id := String(thing.id)
	if id.begins_with("lock."):
		var many: int = Riddles.ALL.filter(func(one: String) -> bool: return has_clue(one)).size()
		main.hud.announce("Clue %d of %d. Tab opens the notebook." % [many, Riddles.ALL.size()])
		if goal.get("case", "") == id.trim_prefix("lock."):
			goal = {}
	elif plan.spots.has(id):
		var about: String = plan.spots[id].case
		if about.is_empty():
			main.hud.announce("Five locks. They are in the notebook now: press Tab.")
		else:
			if Riddles.CASES[about].place in thing.text:
				known[about] = true
			var left := unread(about).size()
			main.hud.announce("%s: %s" % [Riddles.CASES[about].name, "one more note about it somewhere" if left == 1 else ("%d more notes about it somewhere" % left if left else "that was the last note about it")])
	else:
		main.hud.announce("Only a scribble.")
	keep()


func hint(id: String) -> void:
	asked[id] = mini(int(asked.get(id, 0)) + 1, 3)
	known[id] = true
	keep()


func hints(id: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var step := int(asked.get(id, 0))
	if step > 0:
		out.append(Riddles.CASES[id].what)
	if step > 1:
		var rooms: Array = unread(id).map(func(spot: String) -> String: return main.hunt.by_id[spot].room)
		var once: Array = []
		for room: String in rooms:
			if not room in once:
				once.append(room)
		out.append("Notes about it still hang here: %s." % ", ".join(once) if once else {
			"lamp": "Press F for the lamp, stand close and look straight at the wall.",
			"levers": "Take the lime away from the whole. The rest is three equal parts: two of sand, one of soda.",
			"glasses": "Write down who came first and last, then fit in the pair.",
			"clock": "Start at the train and add the times one after another.",
			"safe": "Four painted numbers. Put them in the order in which the colours cool.",
		}[id])
	if step > 2:
		out.append("The answer: " + answer(id))
	return out


func answer(id: String) -> String:
	match id:
		"levers":
			return "sand %d, soda %d, lime %d, then the wheel." % plan.recipe
		"glasses":
			return "%s." % ", ".join(plan.song.map(func(i: int) -> String: return Riddles.SINGERS[i]))
		"clock":
			return "%s, then the chain." % time_text(plan.time[0], plan.time[1])
		"safe":
			return "%d %d %d %d, then the handle." % plan.digits
	return "shine the hand lamp (F) on the west wall of the Warehouse, near its middle."


static func time_text(hour: int, part: int) -> String:
	return "%d:%02d" % [12 if hour == 0 else hour, part * 15]


func follow(id: String) -> void:
	goal = {} if goal.get("case", "") == id else {"case": id, "name": Riddles.CASES[id].name, "at": nodes[id].global_position}
	keep()


func follow_thing(id: String) -> void:
	var thing: Dictionary = main.hunt.by_id[id]
	goal = {"thing": id, "name": thing.name, "at": (thing.low + thing.high) / 2.0}
	main.lessons.show_to_player(thing)


func lead() -> String:
	if goal.is_empty():
		return ""
	var player: Player = main.player
	var way: Vector3 = goal.at - player.global_position
	var away := Vector2(way.x, way.z).length()
	if away < 2.0 and absf(way.y) < 3.0:
		return "%s  ·  here" % goal.name
	if away > 250.0:
		return "%s  ·  back at the factory" % goal.name
	var turn := wrapf(atan2(-way.x, -way.z) - player.yaw, -PI, PI)
	var side := "ahead" if absf(turn) < 0.4 else ("behind you" if absf(turn) > 2.6 else ("to the left" if turn > 0.0 else "to the right"))
	return "%s  ·  %d m %s" % [goal.name, roundi(away), side]


func here_unread(place: String) -> int:
	var key := [place, main.hunt.read.size(), main.hunt.things.size()]
	if key != asked_of:
		asked_of = key
		waiting_here = count_unread(place)
	return waiting_here


func count_unread(place: String) -> int:
	return main.hunt.things.filter(func(thing: Dictionary) -> bool: return thing.type == "hint" and thing.room == place and not main.hunt.read.has(thing.id)).size()


func summary() -> String:
	var out: PackedStringArray = ["THE FIVE LOCKS. Each keeps one true clue about one treasure:"]
	for id: String in Riddles.ALL:
		var one: Dictionary = Riddles.CASES[id]
		if not heard_of(id):
			out.append("- a lock your team has not heard of yet")
			continue
		var line := "- %s%s: %s" % [one.name, " in the %s (go_to %.1f,%.1f,%.1f)" % [one.place, stand(id).x, stand(id).y, stand(id).z] if found(id) else "", "open" if is_open(id) else "closed"]
		if has_clue(id):
			line += ", clue: \"%s\"" % " ".join(plan.clues[id])
		else:
			line += ", %d of %d notes about it read" % [notes_of(id).size() - unread(id).size(), notes_of(id).size()]
		out.append(line)
	return "\n".join(out)


func stand(id: String) -> Vector3:
	var node: Node3D = nodes[id]
	return (node.global_position + node.global_basis.z * 0.9) * Vector3(1, 0, 1) + Vector3(0, 0.05, 0)


func keep() -> void:
	if not saved:
		return
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"key": plan.key, "read": main.hunt.read.keys(), "open": opened.keys(), "known": known.keys(), "asked": asked, "suspects": suspects, "follow": goal.get("case", "")}))


func restore() -> void:
	if not saved or not FileAccess.file_exists(FILE):
		return
	take_up(JSON.parse_string(FileAccess.get_file_as_string(FILE)))


func take_up(old: Variant) -> void:
	if not old is Dictionary or old.get("key") != plan.key:
		return
	var wanted: Variant = old.get("follow", "")
	var list := func(key: String) -> Array: return old.get(key) if old.get(key) is Array else []
	var steps: Variant = old.get("asked")
	var picks: Variant = old.get("suspects")
	saved = false
	for id: Variant in list.call("open"):
		if id in Riddles.ALL:
			main.toys.all["lock_" + id].value = 1
			open(1, false, id)
	for id: Variant in list.call("read"):
		if id is String and main.hunt.by_id.has(id) and main.hunt.by_id[id].type == "hint":
			main.hunt.read[id] = true
	for id: Variant in list.call("known"):
		if id in Riddles.ALL:
			known[id] = true
	for id: String in Riddles.ALL:
		if steps is Dictionary and (steps.get(id) is float or steps.get(id) is int):
			asked[id] = clampi(int(steps[id]), 0, 3)
	if picks is Dictionary:
		for key: Variant in picks:
			if key is String and (picks[key] is float or picks[key] is int):
				suspects[key] = maxi(0, int(picks[key]))
	if wanted in Riddles.ALL:
		follow(wanted)
	saved = not main.argument("run") and not main.argument("shots")


func glint(thing: Dictionary) -> void:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.16
	node.mesh = quad
	var skin: StandardMaterial3D = main.toys.spark().duplicate()
	skin.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	skin.vertex_color_use_as_albedo = false
	skin.albedo_color = Color(1.0, 0.86, 0.58, 0.0)
	node.material_override = skin
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var out: Vector3 = thing.get("out", Vector3.ZERO)
	var side := Vector3(out.z, 0, -out.x) if out else Vector3.ZERO
	node.position = (thing.low + thing.high) / 2.0 + out * 0.08 + side * 0.20 + Vector3(0, 0.16 if out else 0.55, 0)
	node.visible = false
	add_child(node)
	glints[thing.id] = node


func _process(delta: float) -> void:
	clock += delta
	var player: Player = main.player
	var here := player.global_position
	for id: String in glints:
		var node: MeshInstance3D = glints[id]
		var away := node.position.distance_to(here + Vector3(0, 1.3, 0))
		node.visible = away < GLINT and not main.hunt.read.has(id)
		if node.visible:
			var beat := pow(maxf(0.0, sin(clock * 2.1 + node.position.x)), 6.0)
			node.material_override.albedo_color.a = (0.18 + 0.75 * beat) * smoothstep(GLINT, GLINT * 0.6, away)
			node.scale = Vector3.ONE * (0.7 + 0.6 * beat)
	for id: String in Riddles.ALL:
		if not known.has(id) and id != "lamp" and nodes[id].global_position.distance_to(here + Vector3(0, 1.3, 0)) < CLOSE and player.cast(player.camera.global_position, nodes[id].global_position + nodes[id].global_basis.z * 0.4).is_empty():
			known[id] = true
			main.hud.announce("%s. It is in the notebook." % Riddles.CASES[id].name)
			keep()
	light_ink(delta)


func light_ink(delta: float) -> void:
	var player: Player = main.player
	var from := player.camera.global_position
	var way := ink.global_position - from
	var lit: bool = player.lamp.visible and player.global_position.distance_to(ink.global_position) < 6.5 and (-player.camera.global_basis.z).angle_to(way) < 0.45 and player.cast(from, ink.global_position + ink.global_basis.z * 0.1).is_empty()
	shown = move_toward(shown, 1.0 if lit else (0.25 if opened.has("lamp") else 0.0), delta * (0.6 if lit else 0.4))
	ink.material_override.set_shader_parameter("tint", Color(0.80, 0.93, 1.0, shown))
	ink.visible = shown > 0.01
	if lit and shown > 0.95 and not is_open("lamp"):
		solve("lamp")


func sheet(node: Node3D, at: Vector3, text: String, wide: float) -> void:
	var page := Node3D.new()
	page.name = "sheet"
	page.position = at
	page.visible = false
	node.add_child(page)
	Toys.box(page, Vector3.ZERO, Vector3(wide, wide * 0.72, 0.004), main.toys.paint(Color(0.84, 0.78, 0.62)))
	main.hunt.write(page, text if text else "An empty envelope.", Vector3(0, 0, 0.004), wide * 0.88, 0.00095, Color(0.10, 0.08, 0.10))


func leaf(node: Node3D, hinge: Vector3, size: Vector3, skin: Material) -> Node3D:
	var door := Node3D.new()
	door.name = "door"
	door.position = hinge
	node.add_child(door)
	Toys.box(door, Vector3(size.x / 2.0, 0, 0), size, skin)
	return door


func spot(node: Node3D, at: Vector3, text: Callable, do: Callable, id: String) -> void:
	main.toys.shared(node.to_global(at), func() -> String: return "" if is_open(id) else text.call(), do, 2.0)


func night_lamp(node: Node3D, at: Vector3) -> void:
	Toys.box(node, at - Vector3(0, 0, 0.06), Vector3(0.05, 0.05, 0.10), main.toys.paint(Color(0.12, 0.11, 0.10)))
	Toys.ball(node, at, Vector3.ONE * 0.07, main.toys.glow(Color(1.0, 0.72, 0.42), 2.2))
	Toys.lamp(node, at + Vector3(0, 0, 0.25), Color(1.0, 0.74, 0.46), 0.7, 2.6)


func hang_ink(node: Node3D) -> void:
	var text: String = "\n".join(plan.clues.lamp) if plan.clues.lamp else "Nothing here but milk."
	ink = Hand.put(node, text, Vector3.ZERO, 1.9, 0.12, Hand.MILK, Color(0.80, 0.93, 1.0, 0.0), hash(text))[0]
	ink.visible = false
	Toys.box(node, Vector3(0.0, -0.80, 0.05), Vector3(0.16, 0.02, 0.10), main.toys.paint(Color(0.30, 0.22, 0.14)))
	Toys.tube(node, Vector3(0.0, -0.72, 0.05), 0.032, 0.14, main.toys.paint(Color(0.88, 0.88, 0.84)), 0.026)


func hang_levers(node: Node3D) -> void:
	var toys: Toys = main.toys
	var iron := toys.paint(Color(0.20, 0.22, 0.22))
	var brass := toys.paint(Color(0.62, 0.45, 0.16))
	var red := toys.paint(Color(0.55, 0.09, 0.06))
	Toys.box(node, Vector3(0, 0, 0.03), Vector3(1.44, 0.92, 0.06), iron)
	night_lamp(node, Vector3(0, 0.56, 0.10))
	var called := ["Sand", "Soda", "Lime"]
	for i in 3:
		var x := -0.54 + i * 0.27
		Toys.box(node, Vector3(x, 0.0, 0.062), Vector3(0.04, 0.56, 0.01), toys.paint(Color(0.04, 0.04, 0.04)))
		Toys.words(node, called[i], Vector3(x, 0.38, 0.066), 0.0017, Color(0.92, 0.88, 0.74))
		var arm := Node3D.new()
		arm.position = Vector3(x, -0.25, 0.07)
		node.add_child(arm)
		var bar := Toys.tube(arm, Vector3(0, 0, 0.05), 0.013, 0.10, brass)
		bar.rotation.x = PI / 2.0
		Toys.ball(arm, Vector3(0, 0, 0.11), Vector3.ONE * 0.06, red)
		arms.append(arm)
		counts.append(Toys.words(node, "0", Vector3(x, -0.38, 0.066), 0.0024, Color(0.95, 0.80, 0.45)))
		toys.add("lever_%d" % i, 0, 9, func(value: int, loud: bool) -> void:
			counts[i].text = str(value)
			arms[i].position.y = -0.25 + value * 0.055
			if loud:
				main.ears.crash("lever", arms[i].global_position, -9.0))
		spot(node, Vector3(x, -0.02, 0.1), func() -> String: return "%s: %d shovels. Add one" % [called[i], toys.value("lever_%d" % i)], toys.turn.bind("lever_%d" % i), "levers")
	var wheel := Node3D.new()
	wheel.position = Vector3(0.46, -0.24, 0.12)
	node.add_child(wheel)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.085
	rim.outer_radius = 0.108
	Toys.shape(wheel, Vector3.ZERO, rim, red).rotation.x = PI / 2.0
	for i in 2:
		Toys.box(wheel, Vector3.ZERO, Vector3(0.19, 0.018, 0.018), red).rotation.z = i * PI / 2.0
	sheet(node, Vector3(0.42, 0.13, 0.064), "\n".join(plan.clues.levers), 0.42)
	leaf(node, Vector3(0.18, 0.13, 0.078), Vector3(0.48, 0.38, 0.018), toys.paint(Color(0.30, 0.33, 0.32)))
	spot(node, Vector3(0.46, -0.24, 0.12), func() -> String: return "Turn the wheel and mix", func() -> void:
		create_tween().tween_property(wheel, "rotation:z", wheel.rotation.z - TAU, 1.0).set_trans(Tween.TRANS_CUBIC)
		var set_to := range(3).map(func(i: int) -> int: return toys.value("lever_%d" % i))
		if set_to == plan.recipe:
			solve("levers")
		else:
			wrong(wheel.global_position, "The mixer coughs. That is not the recipe."), "levers")


func hang_glasses(node: Node3D) -> void:
	var toys: Toys = main.toys
	var wood := toys.paint(Color(0.34, 0.23, 0.14))
	night_lamp(node, Vector3(0, 0.58, 0.10))
	Toys.box(node, Vector3(0, -0.16, 0.10), Vector3(1.36, 0.03, 0.22), wood)
	Toys.box(node, Vector3(0, -0.172, 0.216), Vector3(1.36, 0.07, 0.014), wood)
	Toys.box(node, Vector3(0, 0.08, 0.012), Vector3(1.36, 0.80, 0.024), wood)
	for i in 5:
		var tall := 0.13 + i * 0.032
		var cup := Node3D.new()
		cup.position = Vector3(-0.52 + i * 0.26, -0.145, 0.12)
		node.add_child(cup)
		var clear: StandardMaterial3D = main.animals.glass([Color(0.55, 0.85, 0.95), Color(0.60, 0.90, 0.55), Color(0.95, 0.80, 0.40), Color(0.95, 0.50, 0.35), Color(0.75, 0.60, 0.95)][i])
		Toys.tube(cup, Vector3(0, tall / 2.0, 0), 0.034, tall, clear, 0.050)
		cups.append(cup)
		Toys.words(node, Riddles.SINGERS[i], Vector3(cup.position.x, -0.172, 0.2245), 0.0016, Color(0.95, 0.90, 0.75))
		var bell: AudioStreamPlayer3D = toys.sound(cup, "crystal", Vector3.ZERO, 5.0, 34.0)
		bell.pitch_scale = pow(2.0, [12, 9, 7, 4, 0][i] / 12.0)
		ringing.append(bell)
		beads.append(Toys.ball(node, Vector3(-0.16 + i * 0.08, -0.29, 0.03), Vector3.ONE * 0.026, toys.paint(Color(0.10, 0.09, 0.08))))
		toys.add("glass_%d" % i, 0, 1, func(_value: int, loud: bool) -> void:
			if loud:
				strike(i))
		spot(node, Vector3(cup.position.x, -0.05, 0.12), func() -> String: return "Strike %s's glass" % Riddles.SINGERS[i], func() -> void:
			mine = true
			toys.turn("glass_%d" % i)
			mine = false, "glasses")
	sheet(node, Vector3(0, 0.29, 0.027), "\n".join(plan.clues.glasses), 0.42)
	leaf(node, Vector3(-0.24, 0.29, 0.040), Vector3(0.48, 0.34, 0.018), toys.paint(Color(0.46, 0.32, 0.19)))


func strike(i: int) -> void:
	ringing[i].play()
	var tilt := create_tween()
	tilt.tween_property(cups[i], "rotation:z", 0.14, 0.05)
	tilt.tween_property(cups[i], "rotation:z", 0.0, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if is_open("glasses"):
		return
	struck.append(i)
	show_beads()
	if struck.size() < 5:
		return
	var right := struck == Array(plan.song, TYPE_INT, "", null)
	struck.clear()
	if right and mine:
		solve("glasses")
	elif not right:
		if mine:
			wrong(cups[2].global_position, "Five notes, but not their song. Start again.")
		get_tree().create_timer(0.7).timeout.connect(show_beads)


func show_beads() -> void:
	for i in 5:
		beads[i].material_override = main.toys.glow(Color(1.0, 0.75, 0.35), 1.6) if i < struck.size() or is_open("glasses") else main.toys.paint(Color(0.10, 0.09, 0.08))


func hang_clock(node: Node3D) -> void:
	var toys: Toys = main.toys
	var dark := toys.paint(Color(0.10, 0.09, 0.08))
	var brass := toys.paint(Color(0.60, 0.44, 0.18))
	Toys.box(node, Vector3(0, -0.05, 0.03), Vector3(0.86, 1.02, 0.06), toys.paint(Color(0.30, 0.20, 0.13)))
	sheet(node, Vector3(0, 0.05, 0.064), "\n".join(plan.clues.clock), 0.42)
	var door := leaf(node, Vector3(-0.38, 0.05, 0.085), Vector3(0.76, 0.76, 0.02), brass)
	var face := Toys.tube(door, Vector3(0.38, 0, 0.012), 0.35, 0.012, toys.paint(Color(0.88, 0.85, 0.74)))
	face.rotation.x = PI / 2.0
	for i in 12:
		var a := i * TAU / 12.0
		var tick := Toys.box(door, Vector3(0.38 + sin(a) * 0.31, cos(a) * 0.31, 0.020), Vector3(0.012, 0.05 if i % 3 == 0 else 0.028, 0.004), dark)
		tick.rotation.z = -a
		if i % 3 == 0:
			Toys.words(door, str(12 if i == 0 else i), Vector3(0.38 + sin(a) * 0.245, cos(a) * 0.245, 0.021), 0.0019, Color(0.08, 0.07, 0.06))
	for i in 2:
		var hand := Node3D.new()
		hand.position = Vector3(0.38, 0, 0.026 + i * 0.006)
		door.add_child(hand)
		Toys.box(hand, Vector3(0, [0.08, 0.13][i], 0), Vector3([0.026, 0.016][i], [0.19, 0.30][i], 0.005), dark)
		hands.append(hand)
	toys.add("clock_h", 4, 11, func(_v: int, loud: bool) -> void: set_hands(loud))
	toys.add("clock_m", 0, 3, func(_v: int, loud: bool) -> void: set_hands(loud))
	set_hands(false)
	spot(node, Vector3(-0.22, 0.05, 0.1), func() -> String: return "Move the hour hand (%s)" % clock_text(), toys.turn.bind("clock_h"), "clock")
	spot(node, Vector3(0.22, 0.05, 0.1), func() -> String: return "Move the minute hand (%s)" % clock_text(), toys.turn.bind("clock_m"), "clock")
	Toys.tube(node, Vector3(0, -0.62, 0.05), 0.006, 0.18, brass)
	Toys.ball(node, Vector3(0, -0.72, 0.05), Vector3.ONE * 0.045, brass)
	spot(node, Vector3(0, -0.66, 0.06), func() -> String: return "Pull the chain", func() -> void:
		main.ears.crash("coin", node.global_position, -8.0)
		if [toys.value("clock_h"), toys.value("clock_m")] == plan.time:
			solve("clock")
		else:
			wrong(node.global_position, "The clock stays shut. It was not stopped at %s." % clock_text()), "clock")


func clock_text() -> String:
	return time_text(main.toys.value("clock_h"), main.toys.value("clock_m"))


func set_hands(loud: bool) -> void:
	if not main.toys.all.has("clock_m"):
		return
	var part: int = main.toys.value("clock_m")
	hands[0].rotation.z = -(main.toys.value("clock_h") + part / 4.0) * TAU / 12.0
	hands[1].rotation.z = -part * TAU / 4.0
	if loud:
		main.ears.crash("keys", hands[0].global_position, -10.0)


func hang_safe(node: Node3D) -> void:
	var toys: Toys = main.toys
	var green := toys.paint(Color(0.10, 0.17, 0.14))
	var brass := toys.paint(Color(0.62, 0.46, 0.18))
	Toys.box(node, Vector3(0, 0, 0.03), Vector3(0.82, 0.76, 0.06), toys.paint(Color(0.07, 0.11, 0.09)))
	sheet(node, Vector3(0, 0, 0.064), "\n".join(plan.clues.safe), 0.46)
	var door := leaf(node, Vector3(-0.34, 0, 0.09), Vector3(0.68, 0.62, 0.04), green)
	for i in 4:
		var x := 0.34 - 0.225 + i * 0.15
		Toys.box(door, Vector3(x, 0.12, 0.026), Vector3(0.115, 0.15, 0.012), brass)
		dials.append(Toys.words(door, "0", Vector3(x, 0.12, 0.0335), 0.0030, Color(0.06, 0.05, 0.04)))
		toys.add("dial_%d" % i, 0, 9, func(value: int, loud: bool) -> void:
			dials[i].text = str(value)
			if loud:
				main.ears.crash("keys", dials[i].global_position, -10.0))
		spot(node, Vector3(-0.225 + i * 0.15, 0.12, 0.12), func() -> String: return "Turn the %s dial (%d)" % [["first", "second", "third", "fourth"][i], toys.value("dial_%d" % i)], toys.turn.bind("dial_%d" % i), "safe")
	var handle := Node3D.new()
	handle.position = Vector3(0.34, -0.13, 0.05)
	door.add_child(handle)
	Toys.box(handle, Vector3.ZERO, Vector3(0.24, 0.035, 0.03), brass)
	Toys.words(door, "NIGHT SHIFT", Vector3(0.34, -0.24, 0.022), 0.0013, Color(0.75, 0.62, 0.32))
	spot(node, Vector3(0, -0.13, 0.12), func() -> String: return "Try the handle", func() -> void:
		var set_to := range(4).map(func(i: int) -> int: return toys.value("dial_%d" % i))
		var move := create_tween()
		move.tween_property(handle, "rotation:z", -1.2 if set_to == plan.digits else -0.15, 0.15)
		if set_to == plan.digits:
			solve("safe")
		else:
			move.tween_property(handle, "rotation:z", 0.0, 0.2)
			wrong(handle.global_position, "The handle does not move."), "safe")
