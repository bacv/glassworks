class_name Talk
extends Node3D

const RATE := 12000
const FRAME := 720
const STEPS := [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767]
const MOVES := [-1, -1, -1, -1, 2, 4, 6, 8]
const FAR := 45.0
const HELD := 2
const QUIET := 1.0
const CALLS := [["lips", "Whistle"], ["shout", "Shout"], ["laugh", "Laugh"], ["clap", "Clap"]]
const PAUSE := 0.8

var main: Node3D
var capture: AudioEffectCapture
var source: AudioStreamPlayer
var on := false
var driven := false
var pressed := 0.0
var left := PackedFloat32Array()
var phase := 0.0
var total := 0.0
var many := 0
var count := 0
var index := 0
var loud := 0.0
var speakers := {}
var last_call := 0.0
var called := {}
var warned := false


func _ready() -> void:
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, "Microphone")
	AudioServer.set_bus_mute(bus, true)
	capture = AudioEffectCapture.new()
	capture.buffer_length = 0.5
	AudioServer.add_bus_effect(bus, capture)
	source = AudioStreamPlayer.new()
	source.bus = "Microphone"
	add_child(source)


func open(wanted: bool) -> void:
	if on == wanted:
		return
	on = wanted
	left.clear()
	total = 0.0
	many = 0
	phase = 0.0
	if on:
		index = 0
		capture.clear_buffer()
		if not driven:
			if source.stream == null:
				source.stream = AudioStreamMicrophone.new()
			source.play()
		main.lessons.did("voice")
	else:
		source.stop()
		loud = 0.0


func _process(delta: float) -> void:
	last_call -= delta
	if not driven:
		pressed = pressed + delta if Input.is_action_pressed("voice") else 0.0
		open(pressed > (Paint.TAP / 1000.0 if main.paint.held >= 0 else 0.0) and not main.hud.busy() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	if on and not driven:
		take(capture.get_buffer(capture.get_frames_available()), AudioServer.get_mix_rate())
	main.hud.air.visible = on
	if on:
		main.hud.air.text = "ON AIR  " + "|".repeat(clampi(roundi(loud * 40.0), 1, 14))
	for id: String in speakers.keys():
		var one: Dictionary = speakers[id]
		if not is_instance_valid(one.player):
			speakers.erase(id)
			continue
		one.quiet += delta
		one.look -= delta
		if one.quiet > QUIET and one.player.playing:
			one.player.stop()
			one.waiting = []
			one.started = false
		if one.player.playing and one.look < 0.0:
			one.look = 0.25
			var behind := Ears.behind_wall(self, one.player.global_position)
			one.player.attenuation_filter_cutoff_hz = Voice.MUFFLED if behind else Voice.CLEAR
			one.player.volume_db = -4.0 if behind else 3.0
		flow(one)


func take(sound: PackedVector2Array, rate: float) -> void:
	var share := RATE / rate
	for one in sound:
		total += (one.x + one.y) * 0.5
		many += 1
		phase += share
		if phase >= 1.0:
			phase -= 1.0
			left.append(total / many)
			total = 0.0
			many = 0
	while left.size() >= FRAME:
		var frame := left.slice(0, FRAME)
		left = left.slice(FRAME)
		loud = 0.0
		for v in frame:
			loud = maxf(loud, absf(v))
		count += 1
		if main.link:
			main.link.send({"t": "voice", "n": count, "data": Marshalls.raw_to_base64(pack(frame))})


func pack(frame: PackedFloat32Array) -> PackedByteArray:
	var guess := int(clampf(frame[0], -1.0, 1.0) * 32767.0)
	var out := PackedByteArray()
	out.resize(4 + frame.size() / 2)
	out.encode_s16(0, guess)
	out[2] = index
	for i in frame.size():
		var step: int = STEPS[index]
		var gap := int(clampf(frame[i], -1.0, 1.0) * 32767.0) - guess
		var code := 0
		if gap < 0:
			code = 8
			gap = -gap
		var change := step >> 3
		if gap >= step:
			code |= 4
			gap -= step
			change += step
		if gap >= step >> 1:
			code |= 2
			gap -= step >> 1
			change += step >> 1
		if gap >= step >> 2:
			code |= 1
			change += step >> 2
		guess = clampi(guess - change if code & 8 else guess + change, -32768, 32767)
		index = clampi(index + MOVES[code & 7], 0, 88)
		out[4 + i / 2] |= code << (4 * (i % 2))
	return out


static func unpack(data: PackedByteArray) -> PackedVector2Array:
	var out := PackedVector2Array()
	if data.size() < 8 or data.size() > 700 or data[2] > 88:
		return out
	var guess := data.decode_s16(0)
	var at: int = data[2]
	out.resize((data.size() - 4) * 2)
	for i in out.size():
		var code := (data[4 + i / 2] >> (4 * (i % 2))) & 15
		var step: int = STEPS[at]
		var change := step >> 3
		if code & 4:
			change += step
		if code & 2:
			change += step >> 1
		if code & 1:
			change += step >> 2
		guess = clampi(guess - change if code & 8 else guess + change, -32768, 32767)
		at = clampi(at + MOVES[code & 7], 0, 88)
		out[i] = Vector2.ONE * (guess / 32768.0)
	return out


func hear(message: Dictionary) -> void:
	var id := String(message.get("id", ""))
	if not main.crew.people.has(id) or not message.get("data") is String or not (message.get("n") is float or message.get("n") is int):
		return
	var body: Node3D = main.crew.people[id].body
	if body.global_position.distance_to(main.player.global_position) > FAR:
		return
	if not speakers.has(id) or not is_instance_valid(speakers[id].player):
		var player := AudioStreamPlayer3D.new()
		player.stream = AudioStreamGenerator.new()
		player.stream.mix_rate = RATE
		player.stream.buffer_length = 0.4
		player.unit_size = 7.0
		player.max_distance = FAR
		player.max_db = 4.0
		player.position = Vector3(0, 1.6, 0)
		body.add_child(player)
		speakers[id] = {"player": player, "waiting": [], "n": 0, "quiet": 0.0, "look": 0.0, "started": false, "heard": 0}
	var one: Dictionary = speakers[id]
	var n := int(message.n)
	if n <= one.n and one.quiet < QUIET:
		return
	var sound := unpack(Marshalls.base64_to_raw(message.data))
	if sound.is_empty():
		return
	one.n = n
	one.quiet = 0.0
	one.heard += 1
	one.waiting.append(sound)
	while one.waiting.size() > 8:
		one.waiting.pop_front()
	flow(one)


func flow(one: Dictionary) -> void:
	if not one.started and one.waiting.size() < HELD:
		return
	if not one.started:
		one.started = true
		one.player.play()
	var back: AudioStreamGeneratorPlayback = one.player.get_stream_playback()
	while back and one.waiting and back.can_push_buffer(one.waiting[0].size()):
		back.push_buffer(one.waiting.pop_front())


func talking(id: String) -> bool:
	return speakers.has(id) and speakers[id].quiet < 0.4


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
		player.attenuation_filter_cutoff_hz = Voice.MUFFLED * 1.6
		player.volume_db = -4.0
	player.finished.connect(player.queue_free)
	player.play()
	if which == 1:
		body.waving = 1.2
