extends "res://scripts/jiggle.gd"

const STATES := ["ground", "air", "sit", "talk", "pick_up", "throw", "drink", "paint", "dance", "kick", "climb", "inspect", "lounge", "wave", "sword", "swing", "throwing", "reaching", "nod", "arms", "crouch", "push", "land"]
const GESTURES := {"swing": "slash", "throwing": "throw", "reaching": "reach", "nod": "nod", "land": "land"}
const HELPS := "left / right: movement    up / down: speed    S: slow motion    T: old and new    mouse: turn    wheel: zoom    F5: load the clips again"

var cast: Array[Dictionary] = []
var state := 0
var speed := 0.0
var slow := 1.0
var floor_node: MeshInstance3D
var walked := 0.0
var pair := true
var film := ""


func _ready() -> void:
	Look.bind_globals()
	stage()
	orbit = 0.6
	distance = 5.2
	middle = AT + Vector3(0, 0.95, 0)
	pair = not argument("new")
	gather()
	film = argument("film")
	if film:
		record.call_deferred()


func gather() -> void:
	for one in cast:
		one.body.queue_free()
	cast.clear()
	for i in 3:
		for old: bool in ([false, true] if pair else [false]):
			var one := Body.new(Color(0.62, 0.60, 0.52) if i == 0 else Color.WHITE, i == 1)
			one.classic = old
			add_child(one)
			if i == 2:
				Beach.undress(one, Color(0.02, 0.10, 0.27), Color(0.012, 0.011, 0.013), "actor_mg")
			one.position = AT + Vector3((i - 1) * 1.3, 0, -1.3 if old else 0.0)
			one.rotation.y = argument("face", "0").to_float()
			cast.append({"body": one, "old": old})


func perform(delta: float) -> void:
	var called: String = STATES[state]
	for one in cast:
		var form: Body = one.body
		if called == "wave" and form.waving <= 0.0:
			form.waving = 2.0
		form.armed = called in ["sword", "swing"]
		if GESTURES.has(called) and not form.classic and form.moves.gesture == "":
			form.moves.do(GESTURES[called], 1.0, called == "land")
		if called == "sword" and form.slashing <= -0.8:
			form.slash(0.5)
		elif called == "sword":
			form.slashing -= delta
		form.talking = 1.0 if called == "talk" and form.classic else 0.0
		form.animate(called if called not in ["wave", "sword"] and not GESTURES.has(called) else "ground", speed, delta)
	walked += speed * delta
	label.text = "%s   %.1f m/s%s" % [called, speed, "   slow" if slow < 1.0 else ""]


func _physics_process(_delta: float) -> void:
	pass


func _process(delta: float) -> void:
	if not film:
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
			KEY_T:
				pair = not pair
				gather()
			KEY_F5:
				Moves.all = {}
				gather()
			KEY_ESCAPE: get_tree().quit()
	else:
		super(event)


func record() -> void:
	for text: String in film.split(","):
		var called := text.get_slice(":", 0)
		state = STATES.find(called)
		speed = text.get_slice(":", 1).to_float()
		var frames := maxi(text.get_slice(":", 2).to_int(), 1)
		var gap := text.get_slice(":", 3).to_float() if text.get_slice_count(":") > 3 else 0.1
		for i in 90:
			perform(1.0 / 60.0)
		for i in frames:
			for k in 6:
				perform(gap / 6.0)
			place(argument("turn", "0.9").to_float(), 0.12, argument("far", "5.6").to_float())
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s_%02d.png" % [argument("into"), called, text.get_slice(":", 1), i])
	get_tree().quit()
