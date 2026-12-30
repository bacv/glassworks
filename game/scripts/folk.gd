class_name Folk
extends Node3D

const REACH := 2.6
const NOTICE := 6.0
const HEAR := 9.0
const HAIL := 5.0
const THEN := 1000
const WHERE := 2000
const DOES := {"inspect": "kneels", "ground": "stands", "show": "stands"}

var main: Node3D
var cast := {}


func _ready() -> void:
	for one: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://people/folk.json")):
		add(one)
	main.use.aims.append(offer)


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


func offer(sight: Sight) -> Dictionary:
	if main.player.state != "ground":
		return {}
	var best := ""
	var least := INF
	for id: String in cast:
		var top := head(id)
		if top.distance_to(main.player.global_position + Vector3(0, 1.2, 0)) > REACH:
			continue
		var foot: Vector3 = cast[id].form.global_position
		var wide := 0.5 if cast[id].about.state == "lounge" else 0.27
		var score := sight.box(Vector3(foot.x - wide, foot.y, foot.z - wide), Vector3(foot.x + wide, top.y + 0.22, foot.z + wide), Sight.LOOSE)
		if score < least:
			least = score
			best = id
	return {"text": "Talk to %s" % cast[best].about.name, "do": talk.bind(best), "score": least} if best else {}


func line(id: String, number: int) -> String:
	var about: Dictionary = cast[id].about
	if number >= WHERE and about.has("where"):
		return about.where[(number - WHERE) % about.where.size()]
	if number >= THEN and about.has("then"):
		return about.then[(number - THEN) % about.then.size()]
	return about.lines[number] if number < about.lines.size() else about.after[(number - about.lines.size()) % about.after.size()]


func turned(id: String) -> bool:
	return main.guests.home if id == "reader" else main.power.value("on_2") == 1


func talk(id: String) -> void:
	var one: Dictionary = cast[id]
	var speech := Speech.of(one.mouth, id)
	if speech.speaking():
		return
	var number: int = one.told
	if one.about.has("then") and turned(id):
		number = THEN + int(one.later)
		one.later += 1
	elif id == "reader" and main.guests.rounds > 0:
		number = WHERE + main.guests.perch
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
	Speech.of(one.mouth, id).tell(text)
	one.form.talking = 1.5 + text.length() * 0.06
	if main.player.global_position.distance_to(one.form.global_position) < HEAR:
		main.hud.add_line(one.about.name.left(1).to_upper() + one.about.name.substr(1), text, true, id)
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
		form.pace(one.about.state, 0.0, delta, camera)


func bodies() -> Array:
	var out: Array = [main.player]
	for one: Dictionary in main.crew.people.values():
		out.append(one.body)
	if main.mate:
		out.append(main.mate)
	return out
