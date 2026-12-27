class_name Jogger
extends Node3D

const EVERY := 240.0
const PACE := 3.4
const FROM := -62.0
const TO := 102.0
const LANE := 18.9
const ASIDE := 0.95
const JIGGLE := 3.0
const SEEN := 80.0
const HEAR := 12.0
const HELLO := ["Morning!", "Lovely day for it!", "Mind the glass!", "Third lap!", "Watch out for the pigeons!"]
const PASSING := ["On your left!", "Coming through!", "Excuse me!"]

var main: Node3D
var form: Body
var mouth: Node3D
var along := -1.0
var run := 0
var side := 0.0
var said := false
var pushed := false
var forced := -1.0


func _ready() -> void:
	Voice.pin("jogger", 5)


static func at_time(now: float) -> Array:
	var turn := int(floor(now / EVERY))
	var x := fmod(now, EVERY) * PACE
	return [turn, x if x <= TO - FROM else -1.0]


func _process(delta: float) -> void:
	var now: Array = at_time(Time.get_unix_time_from_system())
	if forced >= 0.0:
		forced += delta * PACE
		now = [0, forced if forced <= TO - FROM else -1.0]
	if now[1] < 0.0 or Dunes.over_there(main.player.global_position):
		leave()
		return
	if not form:
		arrive()
	if now[0] != run:
		run = now[0]
		said = false
		pushed = false
	along = now[1]
	var east := run % 2 == 0
	var x := FROM + along if east else TO - along
	var close := nearest(Vector3(x, 0, LANE), 1.0 if east else -1.0)
	side = lerpf(side, close, 1.0 - exp(-delta * 4.0))
	var place := Vector3(x, form.position.y, LANE + 0.18 * sin(along * 0.35) + side)
	var hit: Dictionary = main.player.cast(Vector3(place.x, 1.3, place.z), Vector3(place.x, -1.5, place.z))
	if not hit.is_empty():
		place.y = lerpf(form.position.y, hit.position.y, 1.0 - exp(-delta * 14.0)) if absf(form.position.y - hit.position.y) < 1.0 else hit.position.y
	form.position = place
	form.rotation.y = PI / 2.0 if east else -PI / 2.0
	var eye := get_viewport().get_camera_3d()
	form.visible = eye != null and eye.global_position.distance_to(place) < SEEN
	if not form.visible:
		return
	form.animate("ground", PACE, delta)
	main.ears.walk(form, delta)
	var here: Vector3 = main.player.global_position
	if not said and here.distance_to(place) < 6.0:
		said = true
		say(HELLO[run % HELLO.size()])


func nearest(at: Vector3, way: float) -> float:
	for body: Node3D in main.folk.bodies():
		var to := body.global_position - at
		if absf(to.y) < 1.5 and to.x * way > -0.6 and to.x * way < 4.0 and absf(to.z) < 0.8:
			if not pushed:
				pushed = true
				said = true
				say(PASSING[run % PASSING.size()])
			return -ASIDE if to.z > 0.0 else ASIDE
	for option: float in [0.0, ASIDE, -ASIDE, 2.0 * ASIDE]:
		if clear(at.x, way, option):
			return option
	return 0.0


func clear(x: float, way: float, option: float) -> bool:
	for z: float in [-0.25, 0.25]:
		var line := Vector3(0, 0.9, LANE + option + z)
		if not main.player.cast(line + Vector3(x - way * 0.7, 0, 0), line + Vector3(x + way * 4.0, 0, 0)).is_empty():
			return false
	return true


func arrive() -> void:
	form = Body.new(Color("ffd9c4"), true)
	form.jiggle.strength = JIGGLE
	add_child(form)
	mouth = Node3D.new()
	form.add_child(mouth)


func leave() -> void:
	if form:
		form.queue_free()
		form = null
	along = -1.0


func say(text: String) -> void:
	Speech.of(mouth, "jogger").say(text)
	if main.player.global_position.distance_to(form.global_position) < HEAR:
		main.hud.add_line("Jogger", text)


func greeted(by: Vector3, mine: bool) -> void:
	if not form or not form.visible or by.distance_to(form.global_position) > 20.0:
		return
	form.waving = 2.4
	if mine:
		main.feats.mark("jogger", "waved")
		if by.distance_to(form.global_position) < HEAR:
			say("Good morning!")
