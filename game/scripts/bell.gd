class_name Bell
extends Node3D

const AT := Vector3(-31.7, 29.8, -46.0)
const WIDE := 0.8
const TALL := 0.95
const NEAR := 2.0
const PAUSE := 1.2

var main: Node3D
var voice: AudioStreamPlayer3D
var rung := 0
var rest := 0.0


func _ready() -> void:
	voice = AudioStreamPlayer3D.new()
	voice.stream = load("res://sounds/bell.ogg")
	voice.unit_size = 34.0
	voice.max_distance = 260.0
	voice.max_db = 2.0
	voice.position = AT
	voice.max_polyphony = 3
	add_child(voice)
	main.use.extra.append(offer)


static func struck(at: Vector3) -> bool:
	return absf(at.y - AT.y) < TALL and Vector2(at.x - AT.x, at.z - AT.z).length() < WIDE


func offer() -> Dictionary:
	var here: Vector3 = main.player.global_position
	if here.y > 26.5 and Vector2(here.x - AT.x, here.z - AT.z).length() < NEAR:
		return {"text": "Ring the bell", "do": pull}
	return {}


func pull() -> void:
	ring(true)
	main.stones.news.append({"k": "bell"})


func ring(mine: bool) -> void:
	if mine:
		main.party.bell()
	if rest > 0.0:
		return
	rest = PAUSE
	rung += 1
	voice.pitch_scale = randf_range(0.99, 1.01)
	voice.play()
	main.birds.scare(AT * Vector3(1, 0, 1), 90.0, mine)
	if mine:
		main.feats.count("bell")


func _process(delta: float) -> void:
	rest -= delta
