class_name Tale
extends Node3D

const DARK := 0.45
const LINGER := 0.9
const PACE := 15.0
const BAR := 0.105
const STOPS := [
	["hall", "", ["Welcome to the glassworks. It closed years ago. Nobody took their things.", "Thirteen of the things in here hide a treasure. Let me show you how to find one."]],
	["hall2", "W A S D   Walk     SHIFT   Run     SPACE   Jump", ["Walk with W, A, S and D. Hold Shift to run, and press Space to jump.", "Jump at a crate or a ledge, and you climb it."]],
	["note", "E   Read", ["See the small dot in the middle of your screen? Whatever it touches, you can use.", "Put it on a note and press E. The notes tell you how the puzzles work."]],
	["thing", "E   Inspect", ["Things work the same way. Look at one, and press E.", "Your computer then works on it for about ten seconds. You can walk away. It keeps going."]],
	["puzzle", "E   Use", ["There are thirty-six puzzles. Every three of them point to one treasure.", "Look at a part, press E, and watch what changes."]],
	["lock", "", ["Five locks keep the clues to one more treasure.", "Stuck? Press Tab. The notebook has hints, one small step at a time."]],
	["stone", "E   Pick up     CLICK   Throw", ["Stones lie everywhere. Pick one up, and click to throw it."]],
	["window", "E   Pick up a stone     CLICK   Throw", ["Every window in here breaks. Every bottle too. Don't be shy."]],
	["chair", "E   Sit     CLICK   Break", ["Sit on a chair with E. Or break it with a click. It's been a long day."]],
	["can", "E   Take     HOLD CLICK   Paint     Q   Put away", ["Take a spray can, and hold the click to paint. The others see it too."]],
	["drone", "E   Fly     CLICK   Trick     Q   Land", ["These are drones. There are seven, and every one flies differently.", "Click for a trick. Add a direction, and you get another one."]],
	["person", "E   Talk", ["Some people never left. Talk to them. They know things.", "Not all of it is useful."]],
	["ladder", "W   Climb", ["Walk into a ladder to climb it. The roofs are worth it."]],
	["roof", "T   Talk to everybody", ["Press T to talk to the other players. If you see Vis, ask for help. It's an AI, and it's patient."]],
	["end", "C   Claim     TAB   Notebook", ["Think you found a treasure? Then claim it. Only a claim tells you if you were right.", "That's all. The place is yours. Have fun."]],
]

var main: Node3D
var eye: Camera3D
var voice: Voice
var canvas: CanvasLayer
var bars: Array[ColorRect] = []
var cover: ColorRect
var words: Label
var keys: Label
var foot: Label
var playing := false
var hurry := false
var clock := 0.0
var span := 10.0
var from := Vector3.ZERO
var goal := Vector3.ZERO
var at := Vector3.ZERO
var last := Vector3.ZERO
var at_stop := ""
var green := {}
var glow: OmniLight3D


func _ready() -> void:
	eye = Camera3D.new()
	eye.fov = 55
	eye.near = 0.08
	eye.far = 260
	add_child(eye)
	glow = OmniLight3D.new()
	glow.light_color = Color(1.0, 0.90, 0.76)
	glow.omni_range = 5.0
	glow.light_energy = 1.0
	glow.position = Vector3(0.5, 0.5, 0.2)
	glow.visible = false
	eye.add_child(glow)
	voice = Voice.new()
	eye.add_child(voice)
	voice.position = Vector3(0, 0, -0.8)
	voice.natural = Voice.GEORGE
	voice.tone = 0.97
	voice.began.connect(show_line)
	canvas = CanvasLayer.new()
	canvas.layer = 6
	canvas.visible = false
	add_child(canvas)
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas.add_child(bar)
		bars.append(bar)
	words = text(20, Color(1.0, 0.97, 0.88))
	keys = text(17, Color("e6b65a"))
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.06, 0.06, 0.86)
	for side: String in ["left", "right"]:
		back.set("content_margin_" + side, 14)
	for side: String in ["top", "bottom"]:
		back.set("content_margin_" + side, 6)
	keys.add_theme_stylebox_override("normal", back)
	foot = text(16, Color(1.0, 0.97, 0.88, 0.85))
	foot.text = "SPACE  Next      ESC  Skip"
	cover = ColorRect.new()
	cover.color = Color.BLACK
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(cover)


func text(size: int, tone: Color) -> Label:
	Lcd.open()
	var node := Label.new()
	node.add_theme_font_override("font", Lcd.words)
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", tone)
	node.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	node.add_theme_constant_override("outline_size", 5)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(node)
	return node


func lay_out() -> void:
	var screen := get_viewport().get_visible_rect().size
	var high := roundf(screen.y * BAR)
	bars[0].position = Vector2.ZERO
	bars[0].size = Vector2(screen.x, high)
	bars[1].position = Vector2(0, screen.y - high)
	bars[1].size = Vector2(screen.x, high)
	for one: Array in [[words, screen.y - high * 0.5 - 14.0], [foot, high * 0.5 - 8.0]]:
		one[0].size = Vector2(screen.x, 0)
		one[0].position = Vector2(0, one[1])
	keys.visible = keys.text != ""
	keys.size = keys.get_combined_minimum_size()
	keys.position = Vector2((screen.x - keys.size.x) / 2.0, screen.y - high - keys.size.y - 12.0).round()


func grow() -> void:
	if green:
		return
	for part: String in main.look.slots:
		var node: MeshInstance3D = main.look.find_child(part, true, false)
		if not node or not node.mesh:
			continue
		for i in node.mesh.get_surface_count():
			if i < main.look.slots[part].materials.size() and main.look.slots[part].materials[i] in ["leaves", "spray", "strands", "ivy", "fern", "grass"]:
				for p: Vector3 in node.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					green[Vector3i((node.global_transform * p * 4.0).round())] = true


func leafy(a: Vector3, b: Vector3) -> int:
	var count := 0
	var steps := int(a.distance_to(b) * 5.0) + 1
	for i in steps:
		var c := Vector3i((a.lerp(b, i / float(steps)) * 4.0).round())
		for d: Vector3i in [Vector3i.ZERO, Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT]:
			if green.has(c + d):
				count += 1
				break
	return count


func clear_way(a: Vector3, b: Vector3) -> bool:
	return main.player.cast(a, b).is_empty()


func vista(spot: Vector3, out: Vector3, far: float, near: float, high := 0.35, skin := 0.32) -> void:
	at = spot
	grow()
	var best := -INF
	for i in 24:
		var turn := i * TAU / 24.0
		var way := Vector3(sin(turn), 0, cos(turn))
		if out != Vector3.ZERO and way.dot(out.normalized()) < 0.75:
			continue
		var a := spot + way.rotated(Vector3.UP, 0.32) * far + Vector3(0, high + far * 0.12, 0)
		var b := spot + way * near + Vector3(0, high, 0)
		if not clear_way(b, spot + (b - spot).normalized() * skin):
			continue
		var hit: Dictionary = main.player.cast(b, a)
		var room := b.distance_to(hit.position) - 0.35 if hit else b.distance_to(a)
		var end := b.lerp(a, clampf(room / maxf(b.distance_to(a), 0.01), 0.0, 1.0))
		var score := room - leafy(b, spot) * 1.5 - leafy(end, b) * 1.0 - leafy(end, spot) * 0.7 + (way.dot(out.normalized()) * 0.6 if out != Vector3.ZERO else 0.0)
		if score > best:
			best = score
			goal = b
			from = b.lerp(a, clampf(room / maxf(b.distance_to(a), 0.01), 0.0, 1.0))
	if best == -INF:
		goal = spot + Vector3(near, high, near)
		from = goal


func nearest(list: Array, to: Vector3) -> Variant:
	var best: Variant = null
	var least := INF
	for one: Variant in list:
		var p: Vector3 = one if one is Vector3 else one.global_position
		if p.distance_to(to) < least:
			least = p.distance_to(to)
			best = one
	return best


func path(a: Vector3, b: Vector3, look: Vector3) -> void:
	from = a
	goal = b
	at = look


func aim(stop: String) -> void:
	var here := Vector3(8.8, 1.0, 0.4)
	match stop:
		"hall":
			path(Vector3(8.0, 2.3, -4.6), Vector3(4.5, 1.9, -3.8), Vector3(-10, 2.4, 2.5))
		"hall2":
			path(Vector3(3.0, 1.7, -5.6), Vector3(-0.5, 1.6, -3.2), Vector3(-7.5, 2.0, 8))
		"note":
			var best := {}
			for thing: Dictionary in main.hunt.things:
				if thing.type == "hint" and thing.has("out") and (best.is_empty() or middle(thing).distance_to(here) < middle(best).distance_to(here)):
					best = thing
			vista(middle(best), best.out, 3.6, 1.1, 0.0)
		"thing":
			var best := {}
			for thing: Dictionary in main.hunt.things:
				var size: Vector3 = thing.high - thing.low
				if thing.type == "item" and size.y > 0.5 and size.y < 1.3 and thing.low.y < 0.4 and size.x < 1.6 and size.z < 1.6 and (best.is_empty() or middle(thing).distance_to(here) < middle(best).distance_to(here)):
					best = thing
			vista(middle(best), Vector3.ZERO, 4.4, 2.1, 0.6, (best.high - best.low).length() / 2.0 + 0.1)
		"puzzle":
			var node: Node3D = main.quests.nodes.fuses
			vista(node.global_position, node.global_basis.z, 4.0, 1.7, 0.1)
		"lock":
			var node: Node3D = main.locks.nodes.glasses
			vista(node.global_position + Vector3(0, 0.3, 0), node.global_basis.z, 4.0, 1.5, 0.75)
		"stone":
			grow()
			var free: Array = main.stones.lying.map(func(one: Dictionary) -> Vector3: return one.node.global_position).filter(func(p: Vector3) -> bool: return leafy(p + Vector3(0, 0.1, 0), p + Vector3(0, 0.9, 0)) == 0 and p.y < 0.4)
			vista(nearest(free, here), Vector3.ZERO, 2.6, 0.8, 0.45)
		"window":
			var pane := {}
			for one: Dictionary in main.glass.panes:
				if not main.glass.broken.has(main.glass.panes.find(one)) and one.size > 0.5 and one.middle.y < 3.4 and one.middle.y > 1.4 and (pane.is_empty() or one.middle.distance_to(Vector3(8.25, 2.3, 10.1)) < pane.middle.distance_to(Vector3(8.25, 2.3, 10.1))):
					pane = one
			path(pane.middle + Vector3(0.5, 0.2, -3.6), pane.middle + Vector3(0.1, 0.1, -2.2), pane.middle)
			strike(main.glass.panes.find(pane), pane.middle)
		"chair":
			var best := {}
			for id: String in main.wreck.chairs:
				var one: Dictionary = main.wreck.chairs[id]
				if not main.wreck.broken.has(id) and (best.is_empty() or one.seat.distance_to(here) < best.seat.distance_to(here)):
					best = one
			if best:
				vista(best.seat + Vector3(0, 0.45, 0), Vector3.ZERO, 3.8, 2.1, 0.4)
		"can":
			vista(main.paint.cans[2].node.global_position + Vector3(0, 0.1, 0), Vector3.ZERO, 2.4, 0.75, 0.3)
		"drone":
			vista(main.drones.all[0].home + Vector3(0, 0.18, 0), Vector3.ZERO, 3.4, 0.9, 0.4)
		"person":
			var form: Node3D = main.folk.cast.mustache.form
			vista(form.global_position + Vector3(0, 0.6, 0), form.global_basis.z, 3.4, 2.3, 0.05)
		"ladder":
			path(Vector3(21.5, 1.4, 15.5), Vector3(19.5, 3.6, 14.5), Vector3(16.5, 5.0, 11.0))
		"roof":
			path(Vector3(22.0, 13.0, 16.0), Vector3(10.0, 14.5, 17.0), Vector3(-10.0, 9.0, -20.0))
		"end":
			path(Vector3(46.0, 20.0, 34.0), Vector3(38.0, 25.0, 40.0), Vector3(12.0, 4.0, -22.0))


func middle(thing: Dictionary) -> Vector3:
	return (thing.low + thing.high) / 2.0


func strike(id: int, where: Vector3) -> void:
	await get_tree().create_timer(1.6).timeout
	if playing and at_stop == "window" and id >= 0:
		main.glass.smash(id, where, Vector3(0, 0.4, 7.0))
		main.stones.news.append({"k": "pane", "id": id, "at": main.stones.cut(where), "speed": main.stones.cut(Vector3(0, 0.4, 7.0)), "one": true})


func show_line(_whole: String, _seconds: float, _from: float, _to: float) -> void:
	words.text = String(voice.line.get("part", "")).strip_edges()


func fade(to: float) -> void:
	var tween := create_tween()
	tween.tween_property(cover, "color:a", to, DARK * (0.4 if hurry else 1.0))
	await tween.finished


func play() -> void:
	if playing:
		return
	playing = true
	hurry = false
	main.open_menu(false)
	main.hud.visible = false
	canvas.visible = true
	cover.color.a = 1.0
	words.text = ""
	keys.text = ""
	eye.make_current()
	glow.visible = true
	for stop: Array in STOPS:
		at_stop = stop[0]
		hurry = false
		words.text = ""
		keys.text = stop[1]
		aim(stop[0])
		var letters := 0
		for line: String in stop[2]:
			letters += line.length()
		span = letters / PACE + 2.4
		clock = 0.0
		put_eye(0.0)
		main.look.adapt(eye.global_position, 100.0)
		fade(0.0)
		await get_tree().create_timer(0.5).timeout
		for line: String in stop[2]:
			if not playing or hurry:
				break
			voice.say(line, true)
			if not Voice.on:
				words.text = line
			while playing and not hurry and (voice.busy or not voice.queue.is_empty()):
				await get_tree().process_frame
			await wait(LINGER)
		if not playing:
			break
		await fade(1.0)
		voice.queue.clear()
		voice.speaker.stop()
		while voice.busy:
			await get_tree().process_frame
	stop_now()


func wait(seconds: float) -> void:
	var left := seconds
	while playing and not hurry and left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()


func stop_now() -> void:
	playing = false
	at_stop = ""
	voice.queue.clear()
	voice.speaker.stop()
	canvas.visible = false
	glow.visible = false
	main.hud.visible = true
	main.player.camera.make_current()
	main.settings.put("toured", true)


func put_eye(share: float) -> void:
	var t := smoothstep(0.0, 1.0, share) * 0.75 + share * 0.25
	eye.look_at_from_position(from.lerp(goal, t), at)


func _process(delta: float) -> void:
	if not playing:
		return
	clock += delta
	lay_out()
	put_eye(clampf(clock / span, 0.0, 1.0))


func _input(event: InputEvent) -> void:
	if not playing or event is InputEventMouseMotion:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			playing = false
		elif event.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_E, KEY_RIGHT]:
			hurry = true
	elif event is InputEventMouseButton and event.pressed:
		hurry = true
	get_viewport().set_input_as_handled()
