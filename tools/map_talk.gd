extends SceneTree

const SCREEN := Vector2(1280, 720)
const METRE := 100.0
const EVERY := 10
const STAY := 6.0
const LONG := "This is a longer message, so it needs more than one line, and the box should follow it while the words appear."
const WORD := "Donaudampfschifffahrtselektrizitaetenhauptbetriebswerkbauunterbeamtengesellschaft yes"
const FILMS := [
	{"name": "seven messages", "me": "", "frames": 900, "feet": {"a": [[0, 900, 500]]}, "says": [[10, "a", "one"], [40, "a", LONG], [70, "a", "three is a little longer"], [100, "a", "four"], [130, "a", WORD], [160, "a", "  six   with \t odd   spaces  "], [190, "a", "seven"]]},
	{"name": "crossing the middle", "me": "", "frames": 700, "feet": {"a": [[0, 400, 400], [100, 400, 400], [400, 900, 420]], "b": [[0, 900, 400], [100, 900, 400], [400, 400, 380]]}, "says": [[10, "a", "I walk to the right"], [30, "b", "And I walk to the left, past you"], [150, "a", LONG], [300, "b", "Here I am"]]},
	{"name": "around my own dot", "me": "me", "frames": 700, "feet": {"me": [[0, 640, 420], [300, 640, 420], [500, 900, 420]], "a": [[0, 900, 400], [150, 900, 400], [350, 420, 400]], "b": [[0, 300, 300]]}, "says": [[10, "me", "Anyone near the kiln?"], [60, "a", "Yes, bring the blue note"], [120, "me", LONG], [200, "b", "Wait for me"], [320, "a", "I am on your left now"]]},
	{"name": "three close together", "me": "", "frames": 800, "feet": {"a": [[0, 700, 400]], "b": [[0, 740, 410]], "c": [[0, 600, 390]]}, "says": [[10, "a", "We stand close"], [25, "b", "Very close, so our words meet in the air"], [60, "c", LONG], [90, "a", "Mine again"], [140, "b", "ok"]]},
	{"name": "at the edges", "me": "", "frames": 700, "feet": {"a": [[0, 5, 300]], "b": [[0, 1275, 300]], "c": [[0, 640, 20]], "d": [[0, 640, 715]]}, "says": [[10, "a", "Left edge, and some more words"], [20, "b", "Right edge, and some more words"], [30, "c", "Top edge, with quite a few words on more than one line"], [40, "d", "Bottom edge"], [80, "c", "Top again"]]},
	{"name": "one leaves", "me": "", "frames": 400, "feet": {"a": [[0, 600, 400]], "b": [[0, 660, 400]]}, "says": [[10, "a", "I have to go"], [30, "b", "See you tomorrow"]], "leaves": [[150, "a"]]},
]

var camera: Camera3D
var stage := Node3D.new()


func _initialize() -> void:
	run.call_deferred()


func spot(keys: Array, frame: int) -> Vector2:
	for i in range(1, keys.size()):
		if frame < keys[i][0]:
			return Vector2(keys[i - 1][1], keys[i - 1][2]).lerp(Vector2(keys[i][1], keys[i][2]), (frame - keys[i - 1][0]) / float(keys[i][0] - keys[i - 1][0]))
	return Vector2(keys[-1][1], keys[-1][2])


func place(body: Node3D, at: Vector2) -> void:
	body.position = Vector3((at.x - SCREEN.x / 2.0) / METRE, (SCREEN.y / 2.0 - at.y) / METRE - Speech.NAME - Speech.ABOVE, 0.0)


func run() -> void:
	root.size = Vector2i(SCREEN)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = SCREEN.y / METRE
	camera.position = Vector3(0, 0, 8)
	root.add_child(camera)
	root.add_child(stage)
	camera.make_current()
	Bubbles.stay = STAY
	Lcd.open()
	var out := {"screen": [SCREEN.x, SCREEN.y], "every": EVERY, "stay": STAY, "line": Speech.measure("a").y, "films": []}
	for film: Dictionary in FILMS:
		out.films.append(await play(film))
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(".pragma library\n\nvar game = %s;\n" % JSON.stringify(out))
	file.close()
	quit()


func play(film: Dictionary) -> Dictionary:
	var people := {}
	for id: String in film.feet:
		var body := Node3D.new()
		stage.add_child(body)
		people[id] = body
	var shots := []
	for frame: int in film.frames:
		for id: String in people:
			place(people[id], spot(film.feet[id], frame))
		Bubbles.here = people[film.me].global_position if film.me else Vector3.INF
		for one: Array in film.get("leaves", []):
			if one[0] == frame:
				people[one[1]].free()
				people.erase(one[1])
		for one: Array in film.says:
			if one[0] == frame:
				Speech.of(people[one[1]], one[1]).say(one[2])
		await process_frame
		if frame % EVERY == 0:
			shots.append(look(people))
	for id: String in people:
		people[id].free()
	await process_frame
	var done := film.duplicate()
	done.shots = shots
	return done


func look(people: Dictionary) -> Dictionary:
	var out := {}
	for id: String in people:
		var speech: Speech = people[id].get_node_or_null("Speech")
		if speech == null or speech.notes.is_empty():
			continue
		var far := speech.global_position.distance_to(Bubbles.here) if Bubbles.here.is_finite() else speech.crown(camera).distance_to(camera.global_position)
		var notes := []
		for note in speech.notes:
			var box: Rect2 = note.paper.get_rect()
			notes.append([note.words.text, note.words.visible_characters, snappedf(box.position.x, 0.1), snappedf(box.position.y, 0.1), snappedf(box.size.x, 0.1), snappedf(box.size.y, 0.1), snappedf(note.paper.modulate.a / Bubbles.clear(far), 0.001)])
		out[id] = {"side": speech.side, "notes": notes}
	return out
