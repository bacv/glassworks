class_name Folk
extends Node3D

const REACH := 2.6
const NOTICE := 6.0
const HEAR := 9.0
const HAIL := 5.0
const THEN := 1000
const DOES := {"inspect": "kneels"}

var main: Node3D
var cast := {}


func _ready() -> void:
	for one: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://people/folk.json")):
		add(one)
	main.use.extra.append(offer)


func add(one: Dictionary) -> void:
	var at := Vector3(one.at[0], one.at[1], one.at[2])
	var to := Vector3(one.looks_at[0], one.looks_at[1], one.looks_at[2]) - at
	var form := Body.new(one.look)
	form.position = at
	form.scale = Vector3.ONE * float(one.get("size", 1.0))
	form.rotation.y = atan2(to.x, to.z)
	add_child(form)
	if one.id == "mg":
		main.beach.settle.call_deferred(form)
	var mouth := Node3D.new()
	mouth.position.y = {"sit": -0.38, "lounge": -0.80, "inspect": -0.45}.get(one.state, 0.0)
	form.add_child(mouth)
	Voice.pin(one.id, int(one.voice))
	if one.has("tone"):
		Voice.tones[one.id] = float(one.tone)
	cast[one.id] = {"form": form, "mouth": mouth, "about": one, "told": 0, "later": 0, "hailed": not one.has("hail")}


func sits(at: Vector3) -> bool:
	return cast.values().any(func(one: Dictionary) -> bool: return one.form.global_position.distance_to(at) < 0.5)


func head(id: String) -> Vector3:
	return cast[id].form.global_position + Vector3(0, {"sit": 1.2, "lounge": 0.78, "inspect": 1.08}.get(cast[id].about.state, 1.55), 0)


func offer() -> Dictionary:
	var eye: Camera3D = main.player.camera
	var ahead := -eye.global_basis.z
	var bench: Dictionary = main.use.bench() if main.player.state == "ground" else {}
	var seat := ahead.angle_to(bench.at + Vector3(0, 0.45, 0) - eye.global_position) if bench else INF
	var best := ""
	var least := INF
	for id: String in cast:
		var to := head(id) - eye.global_position
		var away := head(id).distance_to(main.player.global_position + Vector3(0, 1.2, 0))
		var angle := ahead.angle_to(to)
		if away < REACH and angle < (0.42 if away > 1.2 else 0.9) and angle < seat - 0.08 and angle < least:
			least = angle
			best = id
	return {"text": "Talk to %s" % cast[best].about.name, "do": talk.bind(best)} if best else {}


func line(id: String, number: int) -> String:
	var about: Dictionary = cast[id].about
	if number >= THEN and about.has("then"):
		return about.then[(number - THEN) % about.then.size()]
	return about.lines[number] if number < about.lines.size() else about.after[(number - about.lines.size()) % about.after.size()]


func talk(id: String) -> void:
	var one: Dictionary = cast[id]
	var speech := Speech.of(one.mouth, id)
	if speech.talking and speech.shine > 0.95 and speech.words.visible_characters >= 0:
		return
	var number: int = one.told
	if one.about.has("then") and main.power.value("on_2") == 1:
		number = THEN + int(one.later)
		one.later += 1
	else:
		one.told += 1
	one.hailed = true
	speak(id, number)
	main.lessons.did("person")
	main.feats.mark("people", id)
	main.stones.news.append({"k": "line", "who": id, "n": number})


func speak(id: String, number: int) -> void:
	var one: Dictionary = cast[id]
	utter(id, line(id, number))


func utter(id: String, text: String) -> void:
	var one: Dictionary = cast[id]
	Speech.of(one.mouth, id).say(text)
	one.form.talking = 1.5 + text.length() * 0.06
	if main.player.global_position.distance_to(one.form.global_position) < HEAR:
		main.hud.add_line(one.about.name.left(1).to_upper() + one.about.name.substr(1), text)
	if main.mate and main.mate.global_position.distance_to(one.form.global_position) < HEAR:
		main.remember("%s, who %s %s, says: %s" % [one.about.name, DOES.get(one.about.state, "sits"), one.about.place, text])


func hear(raw: Dictionary) -> void:
	if raw.get("who") is String and cast.has(raw.who) and (raw.get("n") is float or raw.get("n") is int) and is_finite(raw.n) and raw.n >= 0 and raw.n < 100000:
		speak(raw.who, int(raw.n))


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	for id: String in cast:
		var one: Dictionary = cast[id]
		var form: Node3D = one.form
		var far := camera.global_position.distance_to(form.global_position) if camera else INF
		form.visible = far < 90.0
		if far > 45.0:
			continue
		var near := NOTICE
		var turn := 0.0
		for body: Node3D in bodies():
			var to: Vector3 = body.global_position - form.global_position
			if to.length() < near and to.length() > 0.2:
				near = to.length()
				turn = wrapf(atan2(to.x, to.z) - form.rotation.y, -PI, PI)
		if not one.hailed and main.player.global_position.distance_to(form.global_position) < HAIL and absf(main.player.global_position.y - form.global_position.y) < 1.2 and not main.hud.busy() and not main.player.piloting:
			one.hailed = true
			utter(id, one.about.hail)
		form.gaze = lerpf(form.gaze, clampf(turn, -1.15, 1.15), 1.0 - exp(-delta * 4.0))
		form.talking -= delta
		form.animate(one.about.state, 0.0, delta)


func bodies() -> Array:
	var out: Array = [main.player]
	for one: Dictionary in main.crew.people.values():
		out.append(one.body)
	if main.mate:
		out.append(main.mate)
	return out
