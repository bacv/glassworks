extends SceneTree

const RATE := 30.0
const ANKLE := 0.07
const CHAIN := {
	"Pelvis": ["", "Hips"], "Torso": ["Hips", "Chest"], "Head": ["Chest", "Head"],
	"UpperArm": ["Chest", "UpperArm"], "ForeArm": ["UpperArm", "LowerArm"], "Hand": ["LowerArm", "Hand"],
	"Thigh": ["Hips", "UpperLeg"], "Shin": ["UpperLeg", "LowerLeg"], "Foot": ["LowerLeg", "Foot"],
}
const TIPS := {"UpperArm": "LowerArm", "LowerArm": "Hand", "UpperLeg": "LowerLeg", "LowerLeg": "Foot"}
const SWAY := {"walk": 1.7, "stroll": 1.7, "jog": 1.35, "idle": 1.3}
const STANDS := ["stroll", "crouch", "arms", "reach", "push", "sword", "slash_b", "nod", "shake", "lamp", "hit", "idle", "walk", "jog", "run", "land", "pick_up", "throw", "drink", "talk", "carry", "spray", "wave", "kick", "dance", "slash"]
const KEEP := ["idle", "walk", "stroll", "jog", "run", "fall", "land", "sit", "chat", "talk", "kneel", "dance", "ladder", "mantle", "kick", "wave", "throw", "reach", "sword", "slash", "slash_b"]
const MIRROR := ["wave"]
const HIP := {"m": 0.09, "f": 0.098}

var up := {}
var rests := {}
var align := {}


func _init() -> void:
	var out := {}
	for body: String in ["m", "f"]:
		var scene: Node = load("res://assets/people/body_%s.glb" % body).instantiate()
		var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		for i in skeleton.get_bone_count():
			var parent := skeleton.get_bone_parent(i)
			up[skeleton.get_bone_name(i)] = skeleton.get_bone_name(parent) if parent >= 0 else ""
			rests[skeleton.get_bone_name(i)] = skeleton.get_bone_global_rest(i).origin
		for side: String in ["Left", "Right"]:
			for part: String in TIPS:
				align[side + part] = Quaternion(Vector3.DOWN, (rests[side + TIPS[part]] - rests[side + part]).normalized())
		scene.free()
		var library: AnimationLibrary = load("res://assets/anim/%s.res" % body)
		out[body] = {}
		for called in library.get_animation_list():
			if String(called) not in KEEP or (OS.get_cmdline_user_args().size() > 1 and not library.get_animation(called).get_meta("mixamo", false)):
				continue
			out[body][String(called)] = convert_clip(library.get_animation(called), String(called), body)
	var file := FileAccess.open_compressed(OS.get_cmdline_user_args()[0], FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	file.store_var(out)
	file.close()
	print("MOVES ", out.m.keys())
	quit()


func convert_clip(clip: Animation, called: String, body: String) -> Dictionary:
	var tracks := {}
	var hips := -1
	for i in clip.get_track_count():
		if clip.track_get_type(i) == Animation.TYPE_POSITION_3D:
			hips = i
		else:
			tracks[String(clip.track_get_path(i)).get_slice(":", 1)] = i
	var count := maxi(2, roundi(clip.length * RATE) + 1)
	var parts := {}
	var offs := PackedVector3Array()
	var lowest := INF
	var face := Quaternion.IDENTITY
	for i in count:
		var time := minf(clip.length * i / (count - 1), clip.length)
		var world := {}
		for bone: String in up:
			var turn: Quaternion = clip.rotation_track_interpolate(tracks[bone], time) if tracks.has(bone) else Quaternion.IDENTITY
			world[bone] = (world[up[bone]] if up[bone] else face) * turn
		if i == 0 and called == "ladder":
			var ahead: Vector3 = world.Hips * Vector3.BACK
			face = Quaternion(Vector3.UP, -atan2(ahead.x, ahead.z))
			print("TURN %s %.2f" % [called, rad_to_deg(face.get_angle())])
			for bone: String in world:
				world[bone] = face * world[bone]
		if body == "f" and SWAY.has(called):
			world.Hips = Quaternion.IDENTITY.slerp(world.Hips, SWAY[called]).normalized()
		var aimed := {}
		for bone: String in world:
			aimed[bone] = world[bone] * align.get(bone, Quaternion.IDENTITY)
		for part: String in CHAIN:
			var sided: bool = part not in ["Pelvis", "Torso", "Head"]
			for side: String in (["Left", "Right"] if sided else [""]):
				var above: String = CHAIN[part][0]
				var name := part + side.left(1)
				if not parts.has(name):
					parts[name] = []
				var from: Quaternion = Quaternion.IDENTITY
				if above:
					from = aimed[above if above in ["Hips", "Chest"] else side + above]
				parts[name].append((from.inverse() * aimed[side + CHAIN[part][1]]).normalized())
		var off: Vector3 = face * (clip.position_track_interpolate(hips, time) - rests.Hips) * 0.94 / rests.Hips.y
		offs.append(off)
		for side: String in ["Left", "Right"]:
			var x: float = HIP[body] * (1.0 if side == "Left" else -1.0)
			var ankle: Vector3 = Vector3(0, 0.94, 0) + off + aimed.Hips * Vector3(x, -0.05, 0) + aimed[side + "UpperLeg"] * Vector3(0, -0.42, 0) + aimed[side + "LowerLeg"] * Vector3(0, -0.40, 0)
			var sole := minf((ankle + world[side + "Foot"] * Vector3(0, -0.07, 0.15)).y, (ankle + world[side + "Foot"] * Vector3(0, -0.07, -0.05)).y)
			lowest = minf(lowest, sole)
	if called == "kick":
		parts.ThighR = parts.ThighR.map(func(q: Quaternion) -> Quaternion: return Quaternion.IDENTITY.slerp(q, 1.3).normalized())
	if called in MIRROR:
		var other := {}
		for part: String in parts:
			var twin := part.trim_suffix("L") + "R" if part.ends_with("L") else (part.trim_suffix("R") + "L" if part.ends_with("R") else part)
			other[twin] = parts[part].map(func(q: Quaternion) -> Quaternion: return Quaternion(q.x, -q.y, -q.z, q.w))
		parts = other
	var middle := Vector3.ZERO
	for off in offs:
		middle += off / count
	for i in count:
		offs[i] -= Vector3(middle.x, lowest if called in STANDS else (middle.y + 0.40 if called in ["sit", "chat"] else middle.y), middle.z)
	print("MOVE %s %s %d frames, lifted %.3f" % [body, called, count, -lowest])
	return {"length": clip.length, "loop": clip.loop_mode != Animation.LOOP_NONE, "pace": clip.get_meta("pace", 0.0), "step": clip.get_meta("step", 0.0), "off": offs, "parts": parts}
