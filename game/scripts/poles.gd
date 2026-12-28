class_name Poles
extends Node3D

const X := -51.95
const TOPS := [[-90.0, 1.18], [-94.0, 1.31], [-98.0, 1.44], [-102.0, 1.12], [-106.0, 1.25], [-110.0, 1.38], [-114.0, 1.06], [-118.0, 1.19], [-122.0, 1.32]]
const LEDGE := Vector3(-51.3, 1.45, -85.7)
const WIDE := 0.34
const LEAP := 5.35
const SHALLOW := 3
const UNDER := 0.75
const BORDER := -92.0
const ASIDE := 9.0

var main: Node3D
var built := false
var dry := true
var sinking := 0.0
var best := 0
var wall: PhysicsBody3D
var through := false


func build() -> void:
	built = true
	wall = main.dunes.map.get_node_or_null("static/edge/body")
	for one: Array in TOPS:
		var at := Dunes.AT + Vector3(X, one[1], one[0])
		Toys.tube(self, at - Vector3(0, 0.04, 0), WIDE, 0.09, main.toys.paint(Color("4a3d2e")))
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var round_one := CylinderShape3D.new()
		round_one.radius = WIDE
		round_one.height = 1.0
		shape.shape = round_one
		body.add_child(shape)
		add_child(body)
		body.position = at - Vector3(0, 0.5, 0)


func gate(player: Player) -> void:
	var here := player.global_position - Dunes.AT
	var wanted := near(player.global_position)
	if wall and wanted != through:
		through = wanted
		if through:
			player.add_collision_exception_with(wall)
		else:
			player.remove_collision_exception_with(wall)
	if here.z < BORDER and here.z > -140.0:
		player.global_position.x = Dunes.AT.x + clampf(here.x, X - ASIDE, X + ASIDE)


func near(p: Vector3) -> bool:
	var here := p - Dunes.AT
	return absf(here.x - X) < 14.0 and here.z < -84.0


func springy(p: Vector3) -> bool:
	var here := p - Dunes.AT
	return built and here.y > 0.8 and here.z < -83.5 and absf(here.x - X) < 2.4


func on_pole(p: Vector3) -> int:
	var here := p - Dunes.AT
	for i in TOPS.size():
		if Vector2(here.x - X, here.z - TOPS[i][0]).length() < WIDE + 0.2 and absf(here.y - TOPS[i][1]) < 0.15:
			return i + 1
	return 0


func splash(at: Vector3) -> void:
	main.ears.crash("plunge", at, 2.0)
	main.toys.sparkle(at, Color(0.85, 0.93, 1.0), 60, 0.7, 1.0)


func hear(raw: Dictionary) -> void:
	var at: Vector3 = main.stones.vector(raw.get("at"))
	if at.is_finite() and near(at) and Dunes.over_there(main.player.global_position):
		splash(at)


func _physics_process(delta: float) -> void:
	var player: Player = main.player
	if not Dunes.over_there(player.global_position) or main.dunes.moving:
		player.leap = 0.0
		return
	if not built and main.dunes.map:
		build()
	gate(player)
	var here := player.global_position - Dunes.AT
	player.leap = LEAP if springy(player.global_position) else 0.0
	if player.grounded:
		best = maxi(best, on_pole(player.global_position))
	if sinking > 0.0:
		sinking -= delta
		player.velocity = Vector3(player.velocity.x * 0.9, -1.1, player.velocity.z * 0.9)
		if sinking <= 0.0:
			player.velocity = Vector3.ZERO
			player.trail.clear()
			player.place(Dunes.AT + LEDGE, 0.0)
			dry = true
			splash(Dunes.AT + LEDGE - Vector3(0, 0.6, 0.6))
			main.hud.announce("Back on the jetty. You reached pole %d of %d." % [best, TOPS.size()])
			best = 0
		return
	if here.y > 0.3:
		dry = true
	elif dry and near(player.global_position) and here.y < -0.15:
		dry = false
		var at := player.global_position * Vector3(1, 0, 1) + Vector3(0, 0.1, 0)
		splash(at)
		main.stones.news.append({"k": "splash", "at": main.stones.cut(at)})
	if here.y < -0.3 and near(player.global_position) and here.z < TOPS[SHALLOW - 1][0] - 1.0:
		sinking = UNDER
