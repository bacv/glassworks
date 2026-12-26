extends Node3D

const Person := preload("res://people/person.gd")
const FADE := 0.18
const LANDING := 0.45
const ARMS := ["LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
const RIGHT := ["RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
const UPPER := ["Spine", "Chest", "Neck", "Head"]
const ONCE := {"pick_up": [0.2, 1.3], "throw": [0.35, 1.2]}

static var known := {}

var parts := {}
var rest := {}
var shown := {}
var faded := {}
var weights := {}
var layer := {}
var target := {}
var hips := Vector3.ZERO
var hips_shown := Vector3.ZERO
var hips_faded := Vector3.ZERO
var fade := 0.0
var clip := ""
var time := 0.0
var step := 0.0
var seated := 0.0
var aloft := 0.0
var going := 0.0
var still := 1.0
var landing := 0.0
var gesturing := ""
var gesture_time := 0.0
var phase := 0.0
var carrying := false
var sip := 0.0
var gesture := ""
var who := ""
var person: Node3D
var skeleton: Skeleton3D
var gaze := 0.0
var gesture_left := 0.0
var clips := {}


func _init(own_who: String) -> void:
	who = own_who


func _ready() -> void:
	person = Person.make(Person.some(who))
	add_child(person)
	skeleton = person.skeleton
	for bone in skeleton.get_bone_count():
		var part := skeleton.get_bone_name(bone)
		if part == "Bust":
			continue
		parts[part] = bone
		rest[part] = skeleton.get_bone_rest(bone).origin
		shown[part] = Quaternion.IDENTITY
		faded[part] = Quaternion.IDENTITY
		layer[part] = Quaternion.IDENTITY
		weights[part] = 0.0
	hips_shown = rest.Hips
	clips = library(person.look.get("body", "m"))
	step = randf()
	time = randf() * 2.0


static func library(kind: String) -> Dictionary:
	if known.has(kind):
		return known[kind]
	var found := {}
	var stored: AnimationLibrary = load("res://people/anim/%s.res" % kind)
	for name: String in stored.get_animation_list():
		var one := stored.get_animation(name)
		var tracks := {}
		var middle := -1
		for i in one.get_track_count():
			if one.track_get_type(i) == Animation.TYPE_POSITION_3D:
				middle = i
			else:
				tracks[String(one.track_get_path(i).get_concatenated_subnames())] = i
		found[name] = {"clip": one, "tracks": tracks, "hips": middle, "length": one.length, "loop": one.loop_mode != Animation.LOOP_NONE, "pace": one.get_meta("pace", 0.0), "step": one.get_meta("step", 0.0), "leave": one.get_meta("leave", 0.0)}
	known[kind] = found
	return found


func swing(part: String, x: float, z := 0.0, y := 0.0) -> void:
	target[part] = Quaternion.from_euler(Vector3(x, y, z))


func sample(name: String, at: float, amount := 1.0) -> void:
	var one: Dictionary = clips[name]
	at = fposmod(at, one.length) if one.loop else clampf(at, 0.0, one.length)
	var from: Animation = one.clip
	for part: String in one.tracks:
		var turn := from.rotation_track_interpolate(one.tracks[part], at)
		shown[part] = turn if amount >= 1.0 else shown[part].slerp(turn, amount)
	var middle := from.position_track_interpolate(one.hips, at)
	hips = middle if amount >= 1.0 else hips.lerp(middle, amount)


func stride(name: String) -> float:
	return clips[name].pace * clips[name].length


func at_step(name: String) -> float:
	return (step + clips[name].step) * clips[name].length


func move(speed: float, delta: float) -> void:
	speed /= person.scale.y
	going = lerpf(going, speed, 1.0 - exp(-delta * 10.0))
	var low := "walk"
	var high := "jog"
	if going > clips.jog.pace:
		low = "jog"
		high = "run"
	var mix := clampf((going - clips[low].pace) / maxf(clips[high].pace - clips[low].pace, 0.1), 0.0, 1.0)
	step = fposmod(step + delta * speed / lerpf(stride(low), stride(high), mix), 1.0)
	sample(low, at_step(low))
	if mix > 0.01:
		sample(high, at_step(high), mix)
	still = move_toward(still, 1.0 - smoothstep(0.1, 0.8, going), delta / FADE)
	if still > 0.01:
		sample("idle", time, still)


func climb() -> void:
	var k := sin(phase * 1.3)
	for part: String in parts:
		target[part] = Quaternion.IDENTITY
	swing("LeftUpperArm", -2.5 + k * 0.4, 0.1)
	swing("RightUpperArm", -2.5 - k * 0.4, -0.1)
	swing("LeftLowerArm", -0.5 - k * 0.3)
	swing("RightLowerArm", -0.5 + k * 0.3)
	swing("LeftUpperLeg", -0.9 - k * 0.5)
	swing("RightUpperLeg", -0.9 + k * 0.5)
	swing("LeftLowerLeg", 1.3 + k * 0.3)
	swing("RightLowerLeg", 1.3 - k * 0.3)
	swing("Head", -0.3)
	hips = rest.Hips


func choose(state: String, speed: float, delta: float) -> String:
	if state == "air":
		aloft += delta
		return "jump" if clip != "fall" and aloft < clips.jump.length - clips.jump.leave else "fall"
	landing = LANDING if aloft > 0.3 and state == "ground" and speed < 1.0 else landing - delta
	aloft = 0.0
	if state in ["ladder", "mantle", "sit"]:
		landing = 0.0
		return state
	if speed > 1.0:
		landing = 0.0
	if landing > 0.0:
		return "land"
	return "talk" if gesture == "talk" and speed < 0.1 else "move"


func animate(state: String, speed: float, delta: float) -> void:
	if not skeleton:
		return
	phase += delta * (2.0 + speed * 1.75)
	time += delta
	var now := choose(state, speed, delta)
	if now != clip:
		for part: String in parts:
			faded[part] = skeleton.get_bone_pose_rotation(parts[part])
		hips_faded = hips_shown
		fade = 1.0 if clip != "" else 0.0
		clip = now
		if now in ["land", "mantle", "jump"]:
			time = 0.0
	fade = move_toward(fade, 0.0, delta / FADE)
	target.clear()
	if now != "move":
		going = speed if now in ["jump", "fall"] else 0.0
	match now:
		"move":
			move(speed, delta)
		"ladder" when not clips.has("ladder"):
			climb()
		"ladder":
			sample("ladder", phase * 0.3)
		"jump":
			sample("jump", clips.jump.leave + time)
		"land":
			sample("land", 0.1 + time)
		_:
			sample(now, time)
	seated = move_toward(seated, 1.0 if now == "sit" else 0.0, delta / FADE)
	if now == "sit":
		hips = Vector3(0, 0.49 / person.scale.y, 0)
	overlay(delta)
	var eased := smoothstep(0.0, 1.0, fade)
	var blend := 1.0 - exp(-delta * 14.0)
	for part: String in parts:
		var turn: Quaternion = shown[part].slerp(faded[part], eased) if eased > 0.0 else shown[part]
		if target.has(part):
			layer[part] = layer[part].slerp(target[part], blend) if weights[part] > 0.01 else target[part]
		weights[part] = lerpf(weights[part], 1.0 if target.has(part) else 0.0, blend)
		if weights[part] > 0.01:
			turn = turn.slerp(layer[part], weights[part])
		skeleton.set_bone_pose_rotation(parts[part], turn)
	hips_shown = hips.lerp(hips_faded, eased)
	sip = lerpf(sip, 1.0 if gesture == "drink" else 0.0, blend)
	skeleton.set_bone_pose_position(parts.Hips, hips_shown)


func overlay(delta: float) -> void:
	gesture_time = gesture_time + delta if gesture == gesturing else 0.0
	gesturing = gesture
	if carrying:
		for part: String in ARMS:
			target[part] = Quaternion.IDENTITY
		swing("LeftUpperArm", -0.7, 0.05)
		swing("RightUpperArm", -0.7, -0.05)
		swing("LeftLowerArm", -0.9)
		swing("RightLowerArm", -0.9)
	if absf(gaze) > 0.02:
		swing("Neck", 0.0, 0.0, gaze * 0.45)
		swing("Head", 0.06 * sin(gesture_time * 5.0) if gesture == "talk" else 0.0, 0.0, gaze * 0.55)
	if gesture == "talk" and clip == "sit":
		swing("RightUpperArm", -0.75 + 0.12 * sin(gesture_time * 2.3), -0.12)
		swing("RightLowerArm", -1.15 + 0.35 * sin(gesture_time * 3.1))
	match gesture:
		"paint":
			for part: String in RIGHT:
				target[part] = Quaternion.IDENTITY
			swing("RightUpperArm", -1.4, -0.1)
			swing("RightLowerArm", -0.3)
		"drink":
			for part: String in RIGHT + UPPER:
				target[part] = Quaternion.IDENTITY
			swing("RightUpperArm", -0.8, -0.2, 0.9)
			swing("RightLowerArm", -2.3)
			swing("Head", -0.35)
		"pick_up", "throw":
			var one: Dictionary = clips[gesture]
			var at := minf(ONCE[gesture][0] + gesture_time * ONCE[gesture][1], one.length)
			for part: String in ARMS + UPPER:
				target[part] = one.clip.rotation_track_interpolate(one.tracks[part], at)
