extends "res://scripts/jiggle.gd"

const STATES := ["ground", "air", "sit", "talk", "pick_up", "throw", "drink", "paint", "dance", "kick", "climb", "inspect", "lounge", "wave", "sword", "swing", "throwing", "reaching", "nod", "arms", "crouch", "mantle", "land"]
const GESTURES := {"swing": "slash", "throwing": "throw", "reaching": "reach", "nod": "nod", "land": "land"}
const HELPS := "left / right: movement    up / down: speed    S: slow motion    mouse: turn    wheel: zoom    F5: load the clips again"

const MG := {"wears": ["Hair", "Moustache", "Beard"], "dyes": {"shirt": "5b7d8c", "trousers": "2f3c55", "hair": "0b0a0a", "skin": "b98a6c", "leather": "6a4a30"}}

const Ladders := preload("res://scripts/ladders.gd")

var cast: Array[Dictionary] = []
var state := 0
var speed := 0.0
var slow := 1.0
var floor_node: MeshInstance3D
var walked := 0.0
var lifted := 0.0
var film := ""


func _ready() -> void:
	Look.bind_globals()
	stage()
	orbit = 0.6
	distance = 5.2
	middle = AT + Vector3(0, 0.95, 0)
	gather()
	film = argument("film")
	if film:
		record.call_deferred()


func gather() -> void:
	for one in cast:
		one.body.queue_free()
	cast.clear()
	var solo := argument("people") == "woman"
	var looks := [Figure.look("a"), Figure.look("e", true), MG, Figure.look("c", true), Figure.look("d")]
	if solo:
		looks = [looks[1], looks[1]]
	if argument("people") == "mg":
		looks = [MG]
		middle.y = AT.y + 1.45
	for i in looks.size():
		var one := Body.new(looks[i])
		add_child(one)
		one.position = AT + Vector3((i - (looks.size() - 1) / 2.0) * 1.05, 0, 0)
		if solo:
			one.jiggle.strength = Springs.USUAL * i
		one.rotation.y = argument("face", "0").to_float()
		cast.append({"body": one, "ladder": ladder(one.position)})


func ladder(at: Vector3) -> Node3D:
	Ladders.all().append({"x": at.x, "z": at.z, "nx": 0, "nz": 1, "base": at.y, "top": at.y + 3.5, "ex": at.x, "ez": at.z - 1.0})
	var out := Node3D.new()
	add_child(out)
	out.position = at + Vector3(0, 0, -0.4)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.62, 0.48, 0.12)
	for i in 13:
		var rail := MeshInstance3D.new()
		rail.mesh = BoxMesh.new()
		rail.mesh.size = Vector3(0.6, 0.04, 0.04) if i < 11 else Vector3(0.06, 4.4, 0.06)
		rail.position = Vector3(0, 0.3 * (i + 1), 0) if i < 11 else Vector3(-0.3 if i == 11 else 0.3, 2.2, 0)
		rail.material_override = steel
		out.add_child(rail)
	out.visible = false
	return out


func perform(delta: float) -> void:
	var called: String = STATES[state]
	for one in cast:
		var form: Body = one.body
		form.position.y = AT.y + (0.35 + pingpong(lifted * Ladders.PACE, 1.6) if called == "climb" else 0.0)
		if one.has("ladder"):
			one.ladder.visible = called == "climb"
			if called == "climb":
				form.rotation.y = PI
			elif form.rotation.y == PI:
				form.rotation.y = argument("face", "0").to_float()
		if called == "wave" and form.waving <= 0.0:
			form.waving = 2.0
		form.armed = called in ["sword", "swing"]
		if GESTURES.has(called) and form.moves.gesture == "":
			form.moves.do(GESTURES[called], 1.0, called in ["land"])
		form.talking = 1.0 if called == "talk" else 0.0
		form.animate(called if called not in ["wave", "sword", "talk"] and not GESTURES.has(called) else "ground", speed, delta)
	walked += speed * delta
	lifted += delta
	label.text = "%s   %.1f m/s%s" % [called, speed, "   slow" if slow < 1.0 else ""]


func _physics_process(_delta: float) -> void:
	pass


func _process(delta: float) -> void:
	if film:
		return
	perform(delta * slow)
	place(orbit + spun.x, lift + spun.y, distance * zoom)


func place(turn: float, high: float, far: float) -> void:
	camera.position = middle + Basis(Vector3.UP, turn) * Vector3(0, sin(high) * far, cos(high) * far)
	camera.look_at(middle)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.physical_keycode:
			KEY_LEFT: state = posmod(state - 1, STATES.size())
			KEY_RIGHT: state = posmod(state + 1, STATES.size())
			KEY_UP: speed = minf(speed + 0.2, 8.0)
			KEY_DOWN: speed = maxf(speed - 0.2, 0.0)
			KEY_S: slow = 0.2 if slow == 1.0 else 1.0
			KEY_F5:
				Moves.all = {}
				gather()
			KEY_ESCAPE: get_tree().quit()
	else:
		super(event)


func record() -> void:
	var shot := 0
	for text: String in film.split(","):
		var called := text.get_slice(":", 0)
		state = STATES.find(called)
		var pace := text.get_slice(":", 1).to_float()
		speed = speed if argument("take") else pace
		var frames := maxi(text.get_slice(":", 2).to_int(), 1)
		var gap := text.get_slice(":", 3).to_float() if text.get_slice_count(":") > 3 else 0.1
		var wanted := state
		var take := argument("take") != ""
		state = 0 if called in ["kick", "mantle"] else state
		for i in 0 if take else 90:
			perform(1.0 / 60.0)
		state = wanted
		for i in frames:
			for k in 6:
				speed = move_toward(speed, pace, gap / 6.0 * 12.0)
				perform(gap / 6.0)
			place(argument("turn", "0.9").to_float(), 0.12, argument("far", "5.6").to_float())
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%05d_%s_%s_%02d.png" % [argument("into"), shot, called, text.get_slice(":", 1), i])
			shot += 1
	get_tree().quit()
