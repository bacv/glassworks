class_name Figure
extends Node3D

const FINGERS := ["Index", "Middle", "Thumb"]
const SOLE := [Vector3(0, 0, 0.15), Vector3(0, 0, -0.06)]
const SOFT := {
	"BustL": {"centre": Vector3(0.066, 1.255, 0.095), "radius": Vector3(0.105, 0.115, 0.13)},
	"BustR": {"centre": Vector3(-0.066, 1.255, 0.095), "radius": Vector3(0.105, 0.115, 0.13)},
	"RearL": {"centre": Vector3(0.086, 0.915, -0.098), "radius": Vector3(0.125, 0.14, 0.14)},
	"RearR": {"centre": Vector3(-0.086, 0.915, -0.098), "radius": Vector3(0.125, 0.14, 0.14)},
}
const NEAR := 18.0
const CUSHION := 0.085
const HOLD := 0.62
const GRIPS := {
	"LeftHand": [["LeftArm", "LeftForeArm", "LeftHand"], -0.2, 1.494],
	"RightFoot": [["RightUpLeg", "RightLeg", "RightFoot"], 0.86, 0.33],
	"RightHand": [["RightArm", "RightForeArm", "RightHand"], 0.3, 1.494],
	"LeftFoot": [["LeftUpLeg", "LeftLeg", "LeftFoot"], 0.36, 0.33],
}
const Ladders := preload("res://scripts/ladders.gd")

static var skip: Array[RID] = []

const KNOT := Vector3(0, 1.60, -0.125)
const LOOSE := ["sit", "air", "climb", "mantle", "lounge", "hang", "vault", "slide", "roll", "wall"]

const SHIRTS := ["7d3a33", "3c6468", "a39d90", "94733a", "47593f", "5a4a72", "3d4f78", "8a5a3c", "6d7f86", "5c2f3f"]
const TROUSERS := ["2c3444", "34382f", "33293a", "3b322a", "2f3a4a", "45433e"]
const HAIRS := ["3a2417", "120f0e", "4a3020", "6a4526", "1c1412", "7a6a58"]
const SKINS := ["b98a6c", "c4967a", "a87a5c", "7a5038", "9a6a4c", "5e3c2a"]
const STYLES := {
	false: [["Hair"], ["Hair", "BeardFull"], ["Cap_Hair"], ["Hair", "Moustache"], ["Hair", "Moustache", "Beard"], ["Cap_Hair", "BeardFull"]],
	true: [["PonyTail"], ["ShortHair_1"], ["ShortHair_2"], ["PonyTail"]],
}

var bones: Skeleton3D
var body: Body
var material := ShaderMaterial.new()
var at := {}
var up := {}
var rest := {}
var spot := {}
var align := {}
var firm := 1.0
var tailed := false
var stout := 0.0
var crown := Quaternion.IDENTITY
var limbs := {}
var lift := 0.0
var wanted_lift := 0.0
var looked := 0.0
var braced := ""
var ledge := {}
var sought := false
var ghosts := {}
var ghost_lift := 0.0
var left_over := 0.0
var sunk := 0.0
var ankle := 0.1
var trunk := Quaternion.IDENTITY
var seat := Quaternion.IDENTITY

var curled := false


static func look(id: String, woman := false) -> Dictionary:
	var pick := func(from: Array, what: String) -> Variant:
		return from[absi(hash(id + what)) % from.size()]
	return {"woman": woman, "wears": pick.call(STYLES[woman], "style"), "dyes": {
		"shirt": pick.call(SHIRTS, "shirt"), "trousers": pick.call(TROUSERS, "trousers"),
		"hair": pick.call(HAIRS, "hair"), "skin": pick.call(SKINS, "skin")}}


func _init(owner_body: Body, wanted: Dictionary) -> void:
	body = owner_body
	var woman: bool = wanted.get("woman", false)
	var wears: Array = wanted.get("wears", ["PonyTail"] if woman else ["Hair"])
	var dyes: Dictionary = wanted.get("dyes", {})
	tailed = "PonyTail" in wears
	stout = wanted.get("stout", 0.0)
	material.set_shader_parameter("stout", stout)
	material.set_shader_parameter("ring", float("Moustache" in wears and "Beard" in wears))
	bones = load("res://people/woman.scn" if woman else "res://people/man.scn").instantiate()
	add_child(bones)
	bones.scale = Vector3(1.0 + 0.19 * stout, 1.0, 1.0 + 0.13 * stout)
	material.shader = load("res://shaders/figure.gdshader")
	for called: String in dyes:
		material.set_shader_parameter(called, Color(dyes[called]))
	for node: MeshInstance3D in bones.get_children():
		node.visible = node.name == "Figure" or String(node.name) in wears
		node.material_override = material
		node.custom_aabb = AABB(Vector3(-1.2, -0.6, -1.2), Vector3(2.4, 3.2, 2.4))
	for i in bones.get_bone_count():
		var called := bones.get_bone_name(i)
		at[called] = i
		up[called] = bones.get_bone_name(bones.get_bone_parent(i)) if bones.get_bone_parent(i) >= 0 else ""
		rest[called] = bones.get_bone_global_rest(i).basis.get_rotation_quaternion()
		spot[called] = bones.get_bone_global_rest(i).origin
	for side: String in ["Left", "Right"]:
		for pair: Array in [["Arm", "ForeArm"], ["ForeArm", "Hand"], ["UpLeg", "Leg"], ["Leg", "Foot"]]:
			align[side + pair[0]] = Quaternion((spot[side + pair[1]] - spot[side + pair[0]]).normalized(), Vector3.DOWN)
		align[side + "Hand"] = align[side + "ForeArm"]
	ankle = spot.LeftFoot.y


func shake(jiggle: Springs) -> void:
	var moved: Array[Transform3D] = []
	var turned: Array[Transform3D] = []
	for called: String in SOFT:
		var basis := jiggle.shape(called).basis
		var middle: Vector3 = SOFT[called].centre
		moved.append(Transform3D(basis, middle + jiggle.springs[called].local - basis * middle))
		turned.append(Transform3D(Basis(trunk if called.begins_with("Bust") else seat), Vector3.ZERO))
	if tailed and jiggle.nodes.size() > 6:
		material.set_shader_parameter("tail", tail(jiggle))
		material.set_shader_parameter("head", Transform3D(Basis(crown), Vector3.ZERO))
		material.set_shader_parameter("tailed", 1.0)
	material.set_shader_parameter("moved", moved)
	material.set_shader_parameter("turned", turned)
	if not material.get_shader_parameter("blobs"):
		material.set_shader_parameter("centre", PackedVector3Array(SOFT.values().map(func(one: Dictionary) -> Vector3: return one.centre)))
		material.set_shader_parameter("radius", PackedVector3Array(SOFT.values().map(func(one: Dictionary) -> Vector3: return one.radius)))
		material.set_shader_parameter("blobs", SOFT.size())


func legs() -> float:
	return (spot.LeftUpLeg.distance_to(spot.LeftLeg) + spot.LeftLeg.distance_to(spot.LeftFoot)) / 0.82


func follow(state: String, delta: float) -> void:
	var turned := {}
	turned.Pelvis = body.parts.Pelvis.quaternion
	turned.Torso = turned.Pelvis * body.parts.Torso.quaternion
	turned.Head = turned.Torso * body.parts.Head.quaternion
	for side: String in ["L", "R"]:
		for chain: Array in [["Torso", "UpperArm", "ForeArm", "Hand"], ["Pelvis", "Thigh", "Shin", "Foot"]]:
			var above: Quaternion = turned[chain[0]]
			for i in range(1, 4):
				above = (above * body.parts[chain[i] + side].quaternion).normalized()
				turned[chain[i] + side] = above
	trunk = turned.Torso
	seat = turned.Pelvis
	if stout > 0.0:
		material.set_shader_parameter("trunk", Transform3D(Basis(turned.Pelvis.slerp(turned.Torso, 0.5)), Vector3.ZERO))
	crown = turned.Head
	var world := {}
	world.Hips = turned.Pelvis
	world.Spine = turned.Pelvis.slerp(turned.Torso, 0.35)
	world.Spine1 = turned.Pelvis.slerp(turned.Torso, 0.7)
	world.Spine2 = turned.Torso
	world.Neck = turned.Torso.slerp(turned.Head, 0.5)
	world.Head = turned.Head
	for side: String in ["Left", "Right"]:
		var letter := side.left(1)
		var arm: Quaternion = turned["UpperArm" + letter]
		var lifted: float = clampf((turned.Torso.inverse() * arm * Vector3.DOWN).y * 0.5 + 0.5, 0.0, 1.0)
		world[side + "Shoulder"] = turned.Torso * Quaternion(Vector3.BACK, (0.42 if side == "Left" else -0.42) * lifted * lifted)
		world[side + "Arm"] = arm * align[side + "Arm"]
		world[side + "ForeArm"] = turned["ForeArm" + letter] * align[side + "ForeArm"]
		world[side + "Hand"] = turned["Hand" + letter] * align[side + "Hand"]
		world[side + "UpLeg"] = turned["Thigh" + letter] * align[side + "UpLeg"]
		world[side + "Leg"] = turned["Shin" + letter] * align[side + "Leg"]
		world[side + "Foot"] = turned["Foot" + letter]
	var given := {}
	for called: String in world:
		given[called] = (world[called] * rest[called]).normalized()
		var over: Quaternion = given[up[called]] if up[called] else Quaternion.IDENTITY
		bones.set_bone_pose_rotation(at[called], (over.inverse() * given[called]).normalized())
	for side: String in ([] if curled else ["Left", "Right"]):
		for finger: String in FINGERS:
			for k in [1, 2, 3]:
				var called := "%sHand%s%d" % [side, finger, k]
				if at.has(called):
					var axis: Vector3 = rest[called].inverse() * Vector3(0, 0, -1.0 if side == "Left" else 1.0)
					bones.set_bone_pose_rotation(at[called], bones.get_bone_rest(at[called]).basis.get_rotation_quaternion() * Quaternion(axis.normalized(), 0.28 if finger != "Thumb" else 0.1))
	curled = true
	firm = move_toward(firm, 0.0 if state in LOOSE else 1.0, delta * 5.0)
	var pelvis: Vector3 = body.parts.Pelvis.position
	var hips: Vector3 = pelvis + turned.Pelvis * (spot.Hips - (spot.LeftUpLeg + spot.RightUpLeg) * 0.5 + Vector3(0, -0.05, 0))
	var mine := INF
	var theirs := INF
	for side: String in ["Left", "Right"]:
		var letter := side.left(1)
		var foot: Quaternion = turned["Foot" + letter]
		var bone: Vector3 = hips + turned.Pelvis * (spot[side + "UpLeg"] - spot.Hips)
		bone += turned["Thigh" + letter] * Vector3.DOWN * spot[side + "UpLeg"].distance_to(spot[side + "Leg"])
		bone += turned["Shin" + letter] * Vector3.DOWN * spot[side + "Leg"].distance_to(spot[side + "Foot"])
		var other: Vector3 = pelvis + turned.Pelvis * body.rest["Thigh" + letter]
		other += turned["Thigh" + letter] * body.rest["Shin" + letter] + turned["Shin" + letter] * body.rest["Foot" + letter]
		for point: Vector3 in SOLE:
			mine = minf(mine, (bone + foot * (point - Vector3(0, ankle, 0))).y)
			theirs = minf(theirs, (other + foot * (point - Vector3(0, 0.07, 0))).y)
	hips.y += (theirs - mine) * firm
	bones.set_bone_pose_position(0, hips)
	brace(state, delta)
	bones.set_bone_pose_scale(at.Head, body.parts.Head.scale)
	var chest: Transform3D = bones.get_bone_global_pose(at.Spine2)
	var low: Vector3 = chest.origin + turned.Torso * (Vector3(0, spot.Spine.y - 0.05, spot.Spine2.z) - spot.Spine2)
	settle("Torso", low, pelvis, turned.Pelvis)
	settle("Head", bones.get_bone_global_pose(at.Head).origin, low, turned.Torso)
	for side: String in ["Left", "Right"]:
		var letter := side.left(1)
		var shoulder: Vector3 = bones.get_bone_global_pose(at[side + "Arm"]).origin
		var elbow: Vector3 = bones.get_bone_global_pose(at[side + "ForeArm"]).origin
		settle("UpperArm" + letter, shoulder, low, turned.Torso)
		settle("ForeArm" + letter, elbow, shoulder, turned["UpperArm" + letter])
		settle("Hand" + letter, bones.get_bone_global_pose(at[side + "Hand"]).origin, elbow, turned["ForeArm" + letter])
		settle("Thigh" + letter, bones.get_bone_global_pose(at[side + "UpLeg"]).origin, pelvis, turned.Pelvis)


func brace(state: String, delta: float) -> void:
	if delta <= 0.0 or not body.is_inside_tree():
		return
	var eye := body.get_viewport().get_camera_3d()
	if eye and eye.global_position.distance_to(body.global_position) > NEAR:
		shed()
		return
	var manner := state if state in LOOSE else "ground"
	if manner != braced:
		braced = manner
		ghosts = {}
		for called: String in limbs:
			if GRIPS.has(called) and limbs[called].tip != Vector3.INF:
				ghosts[called] = limbs[called].tip
		ghost_lift = sunk
		left_over = 1.0
		shed()
	sunk = 0.0
	left_over = move_toward(left_over, 0.0, delta / 0.24)
	var share := smoothstep(0.0, 1.0, left_over)
	if share > 0.0:
		sink(ghost_lift * share)
		sunk = 0.0
	match manner:
		"climb":
			grip(delta)
		"sit", "lounge":
			perch(manner, delta)
			if body.tools:
				handle(delta)
			elif body.lap:
				hold_on(body.lap, body.talking <= 0.0, Vector3(0.085, 0.050 + 0.006 * sin(body.phase * 5.0), -0.105), Vector3(-0.15, -0.22, 1.0), delta)
		"hang":
			dangle(delta)
		"vault":
			lean_on(0.3, 1.45, ["LeftHand"], delta)
		"mantle":
			lean_on(0.35, 2.5, ["LeftHand", "RightHand"], delta)
		"ground":
			plant(delta)
			if body.tools:
				handle(delta)
			else:
				clutch(state == "pilot", delta)
	if share > 0.0:
		for called: String in ghosts:
			reach(GRIPS[called][0], ghosts[called], share)


func clutch(on: bool, delta: float) -> void:
	if body.gear.size() > 1:
		hold_on(body.gear[1], on, Vector3(0.128, -0.022, -0.070), Vector3(-0.30, 0.10, 1.0), delta)


func hold_on(thing: Node3D, on: bool, wrist: Vector3, fingers: Vector3, delta: float) -> void:
	if not on and not limbs.has("LeftHand"):
		return
	var box: Transform3D = bones.global_transform.affine_inverse() * thing.global_transform
	for called: String in ["LeftHand", "RightHand"]:
		var one := limb(called)
		var side := 1.0 if called.begins_with("Left") else -1.0
		one.share = move_toward(one.share, 1.0 if on else 0.0, delta * 5.0)
		if one.share <= 0.0:
			limbs.erase(called)
			continue
		var share := smoothstep(0.0, 1.0, one.share)
		reach(GRIPS[called][0], box * (wrist * Vector3(side, 1, 1)), share)
		fold(called, bones.global_basis * (box.basis * (fingers * Vector3(side, 1, 1))), share)
		one.tip = bones.get_bone_global_pose(at[called]).origin


func handle(delta: float) -> void:
	var back := bones.global_transform.affine_inverse()
	var on := body.glued or body.talking <= 0.0
	for i in 2:
		var called: String = ["LeftHand", "RightHand"][i]
		var one := limb(called)
		one.share = move_toward(one.share, 1.0 if on else 0.0, delta * 5.0)
		var share := smoothstep(0.0, 1.0, one.share)
		if share > 0.0:
			reach(GRIPS[called][0], back * body.tools[i].global_position, share)
			fold(called, body.tools[i].global_basis.z, share)
			one.tip = bones.get_bone_global_pose(at[called]).origin


func shed() -> void:
	ledge = {}
	sought = false
	limbs = {}
	lift = 0.0
	looked = 0.0


func ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, skip)
	return body.get_world_3d().direct_space_state.intersect_ray(query)


func sink(by: float) -> void:
	sunk += by
	bones.set_bone_pose_position(0, bones.get_bone_pose_position(0) + Vector3(0, by, 0))


func limb(called: String) -> Dictionary:
	if not limbs.has(called):
		limbs[called] = {"share": 0.0, "goal": Vector3.ZERO, "was": INF, "held": false, "off": 0.0, "tilt": Quaternion.IDENTITY, "tip": Vector3.INF}
	return limbs[called]


func reach(chain: Array, goal: Vector3, share: float) -> void:
	if share <= 0.001:
		return
	var top: Transform3D = bones.get_bone_global_pose(at[chain[0]])
	var mid: Transform3D = bones.get_bone_global_pose(at[chain[1]])
	var end: Transform3D = bones.get_bone_global_pose(at[chain[2]])
	var a := top.origin.distance_to(mid.origin)
	var b := mid.origin.distance_to(end.origin)
	var to := end.origin.lerp(goal, share)
	var way := to - top.origin
	var far := clampf(way.length(), absf(a - b) + 0.02, (a + b) * 0.998)
	way = way.normalized()
	var pole := mid.origin - top.origin
	pole -= way * pole.dot(way)
	if pole.length() < 0.004:
		pole = (Vector3.BACK if chain[2].ends_with("Foot") else Vector3.FORWARD + Vector3.DOWN)
		pole -= way * pole.dot(way)
	pole = pole.normalized()
	var along := (a * a - b * b + far * far) / (2.0 * far)
	var joint := top.origin + way * along + pole * sqrt(maxf(a * a - along * along, 0.0))
	var tip := top.origin + way * far
	var first := (Quaternion((mid.origin - top.origin).normalized(), (joint - top.origin).normalized()) * top.basis.get_rotation_quaternion()).normalized()
	var second := (Quaternion((end.origin - mid.origin).normalized(), (tip - joint).normalized()) * mid.basis.get_rotation_quaternion()).normalized()
	var above: Quaternion = bones.get_bone_global_pose(at[up[chain[0]]]).basis.get_rotation_quaternion()
	bones.set_bone_pose_rotation(at[chain[0]], (above.inverse() * first).normalized())
	bones.set_bone_pose_rotation(at[chain[1]], (first.inverse() * second).normalized())
	bones.set_bone_pose_rotation(at[chain[2]], (second.inverse() * end.basis.get_rotation_quaternion()).normalized())


func plant(delta: float) -> void:
	var space := bones.global_transform
	var least := 0.0
	for side: String in ["Left", "Right"]:
		var one := limb(side + "Foot")
		var foot: Vector3 = space * bones.get_bone_global_pose(at[side + "Foot"]).origin
		var base := body.global_position.y
		var hit := ray(Vector3(foot.x, base + 0.5, foot.z), Vector3(foot.x, base - 0.45, foot.z))
		var wanted := 0.0
		var tilt := Quaternion.IDENTITY
		if hit and hit.normal.y > 0.7:
			wanted = clampf(hit.position.y - base, -0.4, 0.4)
			tilt = Quaternion(Vector3.UP, (space.basis.orthonormalized().inverse() * hit.normal).normalized())
		var ease := 1.0 - exp(-delta * 13.0)
		one.off = lerpf(one.off, wanted, ease)
		one.tilt = one.tilt.slerp(tilt, ease)
		least = minf(least, one.off)
	sink(maxf(least, -0.32))
	for side: String in ["Left", "Right"]:
		var one: Dictionary = limbs[side + "Foot"]
		var gap: float = one.off - maxf(least, -0.32)
		if absf(gap) > 0.003:
			var foot: Vector3 = bones.get_bone_global_pose(at[side + "Foot"]).origin
			reach([side + "UpLeg", side + "Leg", side + "Foot"], foot + Vector3(0, gap, 0), 1.0)
		if one.tilt.get_angle() > 0.02:
			tip_foot(side, one.tilt)
		one.tip = bones.get_bone_global_pose(at[side + "Foot"]).origin


func tip_foot(side: String, tilt: Quaternion) -> void:
	var foot: Quaternion = bones.get_bone_global_pose(at[side + "Foot"]).basis.get_rotation_quaternion()
	var shin: Quaternion = bones.get_bone_global_pose(at[side + "Leg"]).basis.get_rotation_quaternion()
	bones.set_bone_pose_rotation(at[side + "Foot"], (shin.inverse() * tilt * foot).normalized())


func perch(manner: String, delta: float) -> void:
	var space := bones.global_transform
	looked -= delta
	if looked <= 0.0:
		var fresh := limbs.is_empty()
		looked = 0.2
		var middle: Vector3 = space * ((bones.get_bone_global_pose(at.LeftUpLeg).origin + bones.get_bone_global_pose(at.RightUpLeg).origin) * 0.5)
		var hit := ray(middle + Vector3(0, 0.4, 0), middle - Vector3(0, 0.5, 0))
		var by: float = hit.position.y + CUSHION - middle.y if hit else 0.0
		wanted_lift = by if absf(by) < 0.24 else 0.0
		if fresh:
			lift = wanted_lift
	lift = lerpf(lift, wanted_lift, 1.0 - exp(-delta * 10.0))
	sink(lift)
	if manner == "lounge":
		limb("LeftFoot")
		return
	for side: String in ["Left", "Right"]:
		var one := limb(side + "Foot")
		var foot: Vector3 = space * bones.get_bone_global_pose(at[side + "Foot"]).origin
		var hit := ray(foot + Vector3(0, 0.12, 0), foot - Vector3(0, ankle + 0.22, 0))
		one.share = move_toward(one.share, 1.0 if hit else 0.0, delta * 6.0)
		if hit:
			one.off = hit.position.y + ankle - foot.y
		reach([side + "UpLeg", side + "Leg", side + "Foot"], bones.get_bone_global_pose(at[side + "Foot"]).origin + Vector3(0, one.off, 0), one.share)
		one.tip = bones.get_bone_global_pose(at[side + "Foot"]).origin


func edge(least: float, most: float, far: float) -> Dictionary:
	var ahead := body.global_basis.z
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	return Parkour.lip(body.get_world_3d().direct_space_state, body.global_position, ahead, least, most, far, skip)


func dangle(delta: float) -> void:
	looked -= delta
	if looked <= 0.0 or ledge.is_empty():
		looked = 0.06
		var found := edge(1.6, 2.4, 0.9)
		if not found.is_empty():
			ledge = found
	if ledge.is_empty():
		return
	var back := bones.global_transform.affine_inverse()
	var left: Vector3 = Vector3.UP.cross(-ledge.out)
	var along: float = left.dot(body.global_position)
	for called: String in ["LeftHand", "RightHand"]:
		var one := limb(called)
		var side := 1.0 if called.begins_with("Left") else -1.0
		var spot_now := along + side * 0.20
		if one.was == INF or absf(spot_now - one.was) > 0.17:
			one.was = spot_now + signf(spot_now - one.was) * 0.12 if one.was != INF else spot_now
			one.off = 0.0
			one.held = true
		one.off = move_toward(one.off, 1.0, delta / 0.14)
		var goal: Vector3 = ledge.at + left * (one.was - left.dot(ledge.at)) + ledge.out * 0.02 + Vector3(0, 0.035, 0)
		one.goal = goal if one.goal == Vector3.ZERO else one.goal.lerp(goal, one.off)
		one.share = move_toward(one.share, 1.0, delta * 9.0)
		reach(GRIPS[called][0], back * (one.goal + Vector3(0, 0.07 * sin(PI * one.off) * float(one.off < 1.0), 0)), smoothstep(0.0, 1.0, one.share))
		fold(called, -ledge.out + Vector3.DOWN * 0.35, one.share)
		one.tip = bones.get_bone_global_pose(at[called]).origin
	for called: String in ["LeftFoot", "RightFoot"]:
		var one := limb(called)
		var side := 1.0 if called.begins_with("Left") else -1.0
		var high := 0.62 if side > 0.0 else 0.42
		var from: Vector3 = body.global_position + left * side * 0.12 + Vector3(0, high, 0)
		var hit := ray(from, from - ledge.out * 0.75)
		one.share = move_toward(one.share, 1.0 if hit else 0.0, delta * 5.0)
		if hit:
			one.goal = hit.position + ledge.out * 0.13
		reach(GRIPS[called][0], back * one.goal, smoothstep(0.0, 1.0, one.share))
		one.tip = bones.get_bone_global_pose(at[called]).origin


func fold(hand: String, wanted: Vector3, share: float) -> void:
	var finger := hand + "Middle1"
	if not at.has(finger):
		return
	var now: Quaternion = bones.get_bone_global_pose(at[hand]).basis.get_rotation_quaternion()
	var points: Vector3 = (now * (rest[hand].inverse() * (spot[finger] - spot[hand]))).normalized()
	var goal := (bones.global_basis.orthonormalized().inverse() * wanted).normalized()
	if points.dot(goal) < -0.98:
		return
	var turned := Quaternion.IDENTITY.slerp(Quaternion(points, goal), share) * now
	var above: Quaternion = bones.get_bone_global_pose(at[up[hand]]).basis.get_rotation_quaternion()
	bones.set_bone_pose_rotation(at[hand], (above.inverse() * turned).normalized())


func lean_on(least: float, most: float, hands: Array, delta: float) -> void:
	if not sought:
		sought = true
		ledge = edge(least, most, 1.6)
	if ledge.is_empty():
		return
	var back := bones.global_transform.affine_inverse()
	var left: Vector3 = Vector3.UP.cross(-ledge.out)
	for called: String in hands:
		var one := limb(called)
		var side := 1.0 if called.begins_with("Left") else -1.0
		if one.goal == Vector3.ZERO:
			one.goal = ledge.at + left * (left.dot(body.global_position - ledge.at) + side * (0.24 if hands.size() < 2 else 0.20)) - ledge.out * 0.16 + Vector3(0, 0.035, 0)
		var shoulder: Vector3 = bones.global_transform * bones.get_bone_global_pose(at[GRIPS[called][0][0]]).origin
		var near: float = shoulder.distance_to(one.goal)
		one.share = move_toward(one.share, 1.0 if near < 0.74 else 0.0, delta * 10.0)
		reach(GRIPS[called][0], back * one.goal, smoothstep(0.0, 1.0, one.share))
		fold(called, -ledge.out, one.share)
		one.tip = bones.get_bone_global_pose(at[called]).origin


func grip(delta: float) -> void:
	var ladder := Ladders.beside(body.global_position)
	if ladder.is_empty():
		return
	var space := bones.global_transform
	var back := space.affine_inverse()
	var out := Vector3(ladder.nx, 0, ladder.nz)
	var left := Vector3.UP.cross(-out)
	var plane := Vector3(ladder.x, 0, ladder.z) - out * float(ladder.get("deep", 0.4))
	var high: float = body.global_position.y - ladder.base
	var near := move_toward(limb("LeftHand").off, 1.0, delta * 5.0)
	limbs.LeftHand.off = near
	bones.set_bone_pose_position(0, bones.get_bone_pose_position(0) - space.basis.inverse() * out * 0.16 * smoothstep(0.0, 1.0, near))
	var most := floorf((ladder.top + 0.05 - ladder.base) / Ladders.RUNG) * Ladders.RUNG
	for called: String in GRIPS:
		var rule: Array = GRIPS[called]
		var hand: bool = called.ends_with("Hand")
		var over := 0.02 if hand else ankle - 0.045
		var limit := most + 0.9 if hand else most
		var p: float = high / Moves.CLIMB + rule[1]
		var n := floorf(p)
		var f := p - n
		var here := rung(n, rule, limit)
		var way := smoothstep(HOLD, 1.0, f)
		var tall := lerpf(here, rung(n + 1.0, rule, limit), way)
		var away := sin(way * PI) * (0.07 if hand else 0.10)
		var side := 1.0 if called.begins_with("Left") else -1.0
		var one := limb(called)
		one.held = f <= HOLD
		one.goal = plane + left * side * (lerpf(0.19, 0.29, smoothstep(most - 0.05, most + 0.25, tall)) if hand else 0.11) + out * ((0.045 if hand else 0.10) + away) + Vector3(0, ladder.base + tall + over, 0)
		one.share = move_toward(one.share, 1.0, delta * 5.0)
		reach(rule[0], back * one.goal, smoothstep(0.0, 1.0, one.share))
		one.tip = bones.get_bone_global_pose(at[called]).origin


func rung(n: float, rule: Array, most: float) -> float:
	var middle: float = (n + HOLD * 0.5 - rule[1]) * Moves.CLIMB + rule[2]
	return clampf(roundf(middle / Ladders.RUNG) * Ladders.RUNG, Ladders.RUNG, most)


func settle(part: String, where: Vector3, above: Vector3, turn: Quaternion) -> void:
	body.parts[part].position = turn.inverse() * (where - above)


func coat(other: Material) -> void:
	for node: MeshInstance3D in bones.get_children():
		node.material_override = other


func tail(jiggle: Springs) -> Transform3D:
	var inside: Transform3D = body.parts.Head.global_transform.affine_inverse()
	var from := (Springs.TAIL[6] - Springs.TAIL[0]).normalized()
	var to := (inside * jiggle.nodes[6] - inside * jiggle.nodes[0]).normalized()
	var turn := Quaternion.IDENTITY.slerp(Quaternion(from, to), 0.8) if from.dot(to) > -0.9 else Quaternion.IDENTITY
	return Transform3D(Basis(turn), KNOT - turn * KNOT)
