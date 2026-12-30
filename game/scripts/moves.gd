class_name Moves
extends RefCounted

const FILE := "res://world/moves.bin"
const MORE := "res://world/mixamo.bin"
const GAITS := ["idle", "walk", "jog", "run"]
const DOWN := 1.2
const STAY := 2.2
const STATES := {"air": "fall", "sit": "sit", "inspect": "kneel", "climb": "ladder", "kick": ""}
const ARM := ["UpperArmL", "ForeArmL", "HandL"]
const UPPER := ["Torso", "Head", "UpperArmL", "UpperArmR", "ForeArmL", "ForeArmR", "HandL", "HandR"]
const LONG := 1.35
const CLIMB := 0.6
const LEGS := ["ThighL", "ThighR"]
const FADE := 7.0

static var all := {}

var clips := {}
var step := 0.0
var clock := 0.0
var now := ""
var weights := {}
var times := {}
var hip := 0.09
var stride_of := "walk"
var gesture := ""
var gesture_at := 0.0
var gesture_from := 0.0
var gesture_pace := 1.0
var whole := false
var holds := {}
var cuts := 0
var legs := 1.0
var was := ""
var fallen := 0.0


static func open() -> void:
	if all.is_empty() and FileAccess.file_exists(FILE):
		all = FileAccess.open_compressed(FILE, FileAccess.READ, FileAccess.COMPRESSION_ZSTD).get_var()
		if FileAccess.file_exists(MORE):
			var more: Dictionary = FileAccess.open_compressed(MORE, FileAccess.READ, FileAccess.COMPRESSION_ZSTD).get_var()
			for body: String in more:
				all[body].merge(more[body], true)


func _init(woman: bool) -> void:
	open()
	clips = all.get("f" if woman else "m", {})
	hip = 0.098 if woman else 0.09
	stride_of = "stroll" if woman and clips.has("stroll") else "walk"


static func pick(clip: Dictionary, time: float, parts: Dictionary, share: float) -> Vector3:
	var count: int = clip.off.size()
	var at := (fposmod(time, clip.length) if clip.loop else clampf(time, 0.0, clip.length)) / float(clip.length) * (count - 1)
	var i := mini(int(at), count - 2)
	var t := at - i
	for part: String in clip.parts:
		var turn: Quaternion = clip.parts[part][i].slerp(clip.parts[part][i + 1], t)
		parts[part] = parts[part].slerp(turn, share) if parts.has(part) else turn
	return clip.off[i].lerp(clip.off[i + 1], t)


func gait(speed: float) -> Dictionary:
	if speed < 0.12:
		return {"idle": 1.0}
	var moving := clampf(speed / 0.8, 0.0, 1.0)
	var fast := pow(clampf((speed - 1.6) / 3.6, 0.0, 1.0), 1.2)
	var sprint := clampf((speed - 5.4) / 2.1, 0.0, 1.0)
	return {"idle": 1.0 - moving, stride_of: moving * (1.0 - fast), "jog": moving * fast * (1.0 - sprint), "run": moving * fast * sprint}


func do(called: String, pace := 1.0, with_legs := false, from := 0.0) -> void:
	if clips.has(called):
		cuts += 1
		gesture = called
		gesture_at = from
		gesture_from = from
		gesture_pace = pace
		whole = with_legs


func keep(wanted: Array, delta: float) -> void:
	for called: String in wanted:
		if not holds.has(called):
			holds[called] = 0.0
			times[called] = 0.0
	for called: String in holds.keys():
		holds[called] = move_toward(holds[called], 1.0 if called in wanted else 0.0, delta * 4.5)
		if holds[called] <= 0.0:
			holds.erase(called)


func play(state: String, speed: float, delta: float, rise := 0.0) -> Array:
	var goal := {}
	var called_for: String = STATES.get(state, state)
	if clips.has(called_for) and called_for not in GAITS:
		goal[called_for] = 1.0
	else:
		goal = gait(speed)
	fallen = fallen + delta if state == "air" else fallen
	if state != "air" and was == "air":
		if fallen > 0.45 and speed < 3.4:
			do("land", 1.7, speed < 0.6)
		fallen = 0.0
	was = state
	if state != now:
		now = state
		if state == "kick":
			do("kick", 1.0, true)
		for called: String in goal:
			if called not in GAITS and called != stride_of and weights.get(called, 0.0) < 0.01:
				times[called] = 0.0
	var ease := 1.0 - exp(-delta * FADE * (1.8 if state == "air" else 1.0))
	for called: String in goal:
		if not weights.has(called):
			weights[called] = 0.0 if weights else 1.0
	var total := 0.0
	for called: String in weights.keys():
		weights[called] = lerpf(weights[called], goal.get(called, 0.0), ease)
		if weights[called] < 0.004 and not goal.has(called):
			weights.erase(called)
		else:
			total += weights[called]
	var stretch := lerpf(1.0, LONG, clampf((speed - 0.9) / 1.4, 0.0, 1.0))
	var stride := 0.0
	var moving := 0.0
	for called: String in [stride_of, "jog", "run"]:
		var w: float = weights.get(called, 0.0)
		stride += w * clips[called].pace * clips[called].length * (stretch if called == stride_of else 1.0) * legs
		moving += w
	if moving > 0.01:
		step = fposmod(step + delta * maxf(speed, 0.3) / (stride / moving), 1.0)
	var parts := {}
	var off := Vector3.ZERO
	var so_far := 0.0
	for called: String in weights:
		var w: float = weights[called] / total
		if w <= 0.0:
			continue
		var clip: Dictionary = clips[called]
		times[called] = times.get(called, 0.0) + (delta if called != "ladder" else delta * rise * clip.length / CLIMB)
		var stepping: bool = called in [stride_of, "jog", "run"]
		var time: float = (step + clip.step) * clip.length if stepping else times[called]
		if called == "kneel" and time > DOWN:
			time = DOWN + pingpong(time - DOWN, STAY)
		so_far += w
		if called == stride_of and stretch > 1.0:
			var mine := {}
			var lift := pick(clip, time, mine, 1.0)
			for part: String in LEGS:
				mine[part] = Quaternion.IDENTITY.slerp(mine[part], stretch).normalized()
			for part: String in mine:
				parts[part] = parts[part].slerp(mine[part], w / so_far) if parts.has(part) else mine[part]
			off += lift * w
		else:
			off += pick(clip, time, parts, w / so_far) * w
	for called: String in holds:
		if clips.has(called):
			times[called] = times.get(called, 0.0) + delta
			lay(clips[called], times[called], parts, smoothstep(0.0, 1.0, holds[called]), ARM if called == "wave" else UPPER)
	if gesture:
		gesture_at += delta * gesture_pace
		var clip: Dictionary = clips[gesture]
		var left: float = (clip.length - gesture_at) / gesture_pace
		var share := smoothstep(0.0, 0.12, (gesture_at - gesture_from) / gesture_pace) * smoothstep(0.0, 0.22, left)
		if whole:
			off = off.lerp(lay(clip, gesture_at, parts, share, clip.parts.keys()), share)
		else:
			lay(clip, gesture_at, parts, share, UPPER)
		if left <= 0.0:
			gesture = ""
	var standing: float = weights.get("idle", 0.0) + weights.get(stride_of, 0.0) + weights.get("kneel", 0.0) + weights.get("dance", 0.0)
	if state not in ["air", "sit", "climb", "mantle", "swim", "float", "lounge"]:
		var sole := lowest(parts, off)
		off.y -= sole * (1.0 if sole < 0.0 else clampf(standing / total, 0.0, 1.0))
	return [parts, off]


static func lay(clip: Dictionary, time: float, parts: Dictionary, share: float, which: Array) -> Vector3:
	var mine := {}
	var off := pick(clip, time, mine, 1.0)
	for part: String in which:
		if mine.has(part) and parts.has(part):
			parts[part] = parts[part].slerp(mine[part], share)
	return off


func lowest(parts: Dictionary, off: Vector3) -> float:
	var out := INF
	var pelvis: Quaternion = parts["Pelvis"]
	for side: float in [1.0, -1.0]:
		var letter := "L" if side > 0.0 else "R"
		var thigh: Quaternion = pelvis * parts["Thigh" + letter]
		var shin: Quaternion = thigh * parts["Shin" + letter]
		var foot: Quaternion = shin * parts["Foot" + letter]
		var knee: float = 0.94 + off.y + (pelvis * Vector3(hip * side, -0.05, 0)).y + (thigh * Vector3(0, -0.42, 0)).y
		var ankle: float = knee + (shin * Vector3(0, -0.40, 0)).y
		out = minf(out, knee - 0.06)
		out = minf(out, minf(ankle + (foot * Vector3(0, -0.07, 0.16)).y, ankle + (foot * Vector3(0, -0.07, -0.06)).y))
	return out
