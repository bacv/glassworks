class_name Talk
extends Node3D

const CALLS := [["lips", "Whistle"], ["shout", "Shout"], ["laugh", "Laugh"], ["clap", "Clap"]]
const PAUSE := 0.8
const MUFFLED := 1440.0

var main: Node3D
var last_call := 0.0
var called := {}


func _process(delta: float) -> void:
	last_call -= delta


func call_out(which: int) -> void:
	if last_call > 0.0 or which < 0 or which >= CALLS.size():
		return
	last_call = PAUSE
	utter(main.player.body, which, main.settings.values.woman)
	main.stones.news.append({"k": "call", "n": which, "w": main.settings.values.woman})
	main.lessons.did("call")
	if which < 2:
		main.birds.scare(main.player.global_position, 9.0, true)


func hear_call(raw: Dictionary, from: String) -> void:
	if not main.crew.people.has(from) or not (raw.get("n") is float or raw.get("n") is int):
		return
	var now := Time.get_ticks_msec()
	if now - int(called.get(from, -9999)) < 400:
		return
	called[from] = now
	utter(main.crew.people[from].body, clampi(int(raw.n), 0, CALLS.size() - 1), raw.get("w") is bool and raw.w)


func utter(body: Node3D, which: int, woman: bool) -> void:
	var sound: String = CALLS[which][0]
	if sound in ["shout", "laugh"]:
		sound += "_f" if woman else "_m"
	var player: AudioStreamPlayer3D = main.toys.sound(body, sound, Vector3(0, 1.6, 0), 8.0, 60.0)
	player.pitch_scale = randf_range(0.97, 1.03)
	if Ears.behind_wall(self, body.global_position + Vector3(0, 1.6, 0)):
		player.attenuation_filter_cutoff_hz = MUFFLED
		player.volume_db = -4.0
	player.finished.connect(player.queue_free)
	player.play()
	if which == 1:
		body.waving = 1.2
