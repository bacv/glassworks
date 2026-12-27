class_name Arcade
extends Node3D

const SIZE := Vector2(200, 240)
const ROWS := 6
const COLUMNS := 8
const PANE := Vector2(23, 9)
const TONES := [Color(1.0, 0.45, 0.4), Color(1.0, 0.7, 0.35), Color(0.95, 0.95, 0.5), Color(0.5, 0.95, 0.6), Color(0.45, 0.75, 1.0), Color(0.75, 0.6, 1.0)]
const NEAR := 9.0


class Screen:
	extends Control
	var game: Node3D

	func _draw() -> void:
		game.paint_screen(self)


var main: Node3D
var view: SubViewport
var screen: Screen
var eye: Camera3D
var playing := false
var panes := {}
var paddle := 100.0
var ball := Vector2(100, 200)
var speed := Vector2.ZERO
var served := false
var lives := 0
var score := 0
var level := 0
var time := 0.0
var pushed := 0.0
var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font
	view = SubViewport.new()
	view.size = Vector2i(SIZE)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	screen = Screen.new()
	screen.game = self
	screen.size = SIZE
	view.add_child(screen)
	eye = cabinet(Vector3.ZERO)
	prepare()


func prepare() -> void:
	main.toys.add("best", 0, 99999, func(_to: int, _loud: bool) -> void: pass)
	main.toys.spot(global_position + Vector3(0, 1.25, 0.2), "Play the Pane Game", start, 1.9)
	fresh()


func title() -> String:
	return "PANE GAME"


func tone() -> Color:
	return Color(0.45, 0.12, 0.12)


func cabinet(at: Vector3) -> Camera3D:
	var body := Node3D.new()
	body.position = at
	add_child(body)
	var dark: ShaderMaterial = main.toys.paint(Color(0.12, 0.10, 0.14))
	var side: ShaderMaterial = main.toys.paint(tone())
	Toys.box(body, Vector3(0, 0.45, 0), Vector3(0.66, 0.9, 0.7), dark)
	Toys.box(body, Vector3(0, 1.38, -0.12), Vector3(0.66, 1.0, 0.46), dark)
	Toys.box(body, Vector3(0, 0.96, 0.24), Vector3(0.66, 0.1, 0.26), side)
	for x: float in [-0.35, 0.35]:
		Toys.box(body, Vector3(x, 0.95, -0.03), Vector3(0.04, 1.9, 0.76), side)
	Toys.box(body, Vector3(0, 1.82, -0.02), Vector3(0.66, 0.18, 0.62), main.toys.glow(Color(1.0, 0.75, 0.35), 0.9))
	Toys.words(body, title(), Vector3(0, 1.82, 0.295), 0.0019, Color(0.35, 0.05, 0.05))
	Toys.ball(body, Vector3(-0.15, 1.05, 0.25), Vector3.ONE * 0.05, main.toys.paint(Color(0.8, 0.1, 0.1)))
	Toys.tube(body, Vector3(-0.15, 1.02, 0.25), 0.008, 0.06, dark)
	for x: float in [0.08, 0.18]:
		Toys.tube(body, Vector3(x, 1.015, 0.25), 0.022, 0.02, main.toys.glow(Color(1.0, 0.9, 0.4), 0.8))
	var quad := QuadMesh.new()
	quad.size = Vector2(0.54, 0.648)
	var picture := StandardMaterial3D.new()
	picture.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	picture.albedo_texture = view.get_texture()
	picture.albedo_color = Color(1.5, 1.5, 1.5)
	Toys.shape(body, Vector3(0, 1.36, 0.125), quad, picture)
	Toys.lamp(body, Vector3(0, 1.4, 0.7), Color(0.6, 0.7, 1.0), 0.7, 2.6)
	Toys.solid(body, Vector3(0, 0.95, 0), Vector3(0.74, 1.9, 0.76))
	var lens := Camera3D.new()
	lens.position = Vector3(0, 1.42, 0.86)
	lens.rotation.x = -0.06
	lens.fov = 52.0
	lens.near = 0.05
	body.add_child(lens)
	return lens


func start() -> void:
	playing = true
	lives = 3
	score = 0
	level = 0
	fresh()
	main.ears.at("coin", global_position + Vector3(0, 1.3, 0.3), -8.0)
	eye.make_current()
	main.player.body.rotation.y = global_rotation.y + PI
	main.feats.mark("toys", "arcade")


func stop() -> void:
	if not playing:
		return
	playing = false
	main.player.camera.make_current()
	if score > main.toys.value("best"):
		main.toys.put("best", score)
		main.hud.announce("%d. The best score on this machine." % score)
		if main.link:
			main.link.send({"t": "chat", "text": "%d points at the Pane Game in the tunnel. Beat that." % score})
	elif score > 0:
		main.hud.announce("%d points. The best is %d." % [score, main.toys.value("best")])
	if score >= 500:
		main.feats.mark("eggs", "arcade")


func fresh() -> void:
	panes.clear()
	for row in ROWS:
		for column in COLUMNS:
			if (row + column * (level + 1)) % 5 != 4 or level == 0:
				panes[Vector2i(column, row)] = true
	serve()


func serve() -> void:
	served = false
	ball = Vector2(paddle, 214)
	speed = Vector2.ZERO


func say(called: String) -> void:
	main.ears.at(called, global_position + Vector3(0, 1.3, 0.3), -10.0)


func step(delta: float, way: float, press: bool) -> void:
	time += delta
	paddle = clampf(paddle + way * 190.0 * delta, 22.0, SIZE.x - 22.0)
	if not served:
		ball = Vector2(paddle, 214)
		if press:
			served = true
			speed = Vector2(0.35 if int(time * 10.0) % 2 else -0.35, -1.0).normalized() * (120.0 + level * 18.0)
		return
	var parts := 3
	for i in parts:
		ball += speed * delta / parts
		if ball.x < 4.0 and speed.x < 0.0 or ball.x > SIZE.x - 4.0 and speed.x > 0.0:
			speed.x = -speed.x
			say("blip_wall")
		if ball.y < 26.0 and speed.y < 0.0:
			speed.y = -speed.y
			say("blip_wall")
		if speed.y > 0.0 and ball.y > 217.0 and ball.y < 225.0 and absf(ball.x - paddle) < 23.0:
			speed = Vector2((ball.x - paddle) / 23.0 * 0.95, -1.0).normalized() * minf(speed.length() * 1.02, 260.0)
			say("blip_wall")
		var cell := Vector2i(floori((ball.x - 4.0) / 24.0), floori((ball.y - 40.0) / 10.0))
		if panes.has(cell):
			panes.erase(cell)
			score += 10 * (ROWS - cell.y)
			var middle := Vector2(cell.x * 24.0 + 16.0, cell.y * 10.0 + 45.0)
			if absf(ball.x - middle.x) / 12.0 > absf(ball.y - middle.y) / 5.0:
				speed.x = absf(speed.x) * signf(ball.x - middle.x)
			else:
				speed.y = absf(speed.y) * signf(ball.y - middle.y)
			say("blip_brick")
			if panes.is_empty():
				level += 1
				score += 100
				fresh()
				return
		if ball.y > SIZE.y + 6.0:
			lives -= 1
			say("blip_lost")
			if lives <= 0:
				stop()
			serve()
			return


func paint_screen(to: Control) -> void:
	to.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.02, 0.03, 0.07))
	to.draw_line(Vector2(0, 22), Vector2(SIZE.x, 22), Color(0.4, 0.5, 0.7), 1.0)
	to.draw_string(font, Vector2(6, 16), str(score), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	to.draw_string(font, Vector2(60, 16), "BEST %d" % maxi(score, main.toys.value("best")), HORIZONTAL_ALIGNMENT_CENTER, 80, 11, Color(1.0, 0.85, 0.4))
	for i in lives:
		to.draw_circle(Vector2(SIZE.x - 10 - i * 11, 11), 3.5, Color(0.7, 0.95, 1.0))
	for cell: Vector2i in panes:
		var at := Vector2(cell.x * 24.0 + 4.5, cell.y * 10.0 + 40.5)
		to.draw_rect(Rect2(at, PANE), Color(TONES[cell.y], 0.75))
		to.draw_line(at + Vector2(3, 7), at + Vector2(8, 2), Color(1, 1, 1, 0.8), 1.0)
	to.draw_rect(Rect2(paddle - 20.0, 220.0, 40.0, 5.0), Color(0.85, 0.9, 1.0))
	to.draw_circle(ball, 3.5, Color(1.0, 0.95, 0.8))
	if not playing:
		to.draw_rect(Rect2(20, 125, 160, 58), Color(0, 0, 0, 0.7))
		to.draw_string(font, Vector2(20, 146), "BREAK ALL PANES", HORIZONTAL_ALIGNMENT_CENTER, 160, 14, Color.WHITE)
		if fmod(time, 1.2) < 0.8:
			to.draw_string(font, Vector2(20, 170), "INSERT COIN", HORIZONTAL_ALIGNMENT_CENTER, 160, 13, Color(1.0, 0.85, 0.4))
	elif not served:
		to.draw_string(font, Vector2(20, 160), "SPACE", HORIZONTAL_ALIGNMENT_CENTER, 160, 14, Color.WHITE)


func _process(delta: float) -> void:
	var near: bool = main.player.global_position.distance_to(global_position) < NEAR
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if near else SubViewport.UPDATE_DISABLED
	if not near:
		if playing:
			stop()
		return
	if playing:
		if not main.player.driven:
			step(minf(delta, 0.05), Input.get_axis("left", "right"), Input.is_action_pressed("jump"))
	else:
		time += delta
	screen.queue_redraw()
