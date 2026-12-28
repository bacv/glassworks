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
const KNOT := Vector3(0, 1.60, -0.125)
const LOOSE := ["sit", "air", "climb", "mantle", "lounge"]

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
var crown := Quaternion.IDENTITY
var ankle := 0.1
var trunk := Quaternion.IDENTITY
var seat := Quaternion.IDENTITY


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
	material.set_shader_parameter("ring", float("Moustache" in wears and "Beard" in wears))
	bones = load("res://people/woman.scn" if woman else "res://people/man.scn").instantiate()
	add_child(bones)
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
	for side: String in ["Left", "Right"]:
		for finger: String in FINGERS:
			for k in [1, 2, 3]:
				var called := "%sHand%s%d" % [side, finger, k]
				if at.has(called):
					var axis: Vector3 = rest[called].inverse() * Vector3(0, 0, -1.0 if side == "Left" else 1.0)
					bones.set_bone_pose_rotation(at[called], bones.get_bone_rest(at[called]).basis.get_rotation_quaternion() * Quaternion(axis.normalized(), 0.28 if finger != "Thumb" else 0.1))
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
