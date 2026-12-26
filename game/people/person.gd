extends Node3D

const FOLDER := "res://people/"
const TOPS := ["shirt", "shirt_rolled", "vest", "jacket"]
const LEGS := ["trousers", "shorts"]
const FEET := ["shoes", "boots"]
const KEPT := 48
const LOW := 1.6
const HIGH := 1.8
const SPRING := 260.0
const DAMP := 20.0
const SWING := 0.025
const CLOTH := ["#34343a", "#3b3f4a", "#4a5238", "#6b6252", "#5a3a2e", "#2f3d4f", "#7a6a4a", "#40332c", "#55606a", "#6e4b3a"]
const LIGHT := ["#c9c3b4", "#e2dccd", "#b9a98c", "#9fb0b8", "#c7b29a", "#8a3b32", "#7d8c6a", "#a8734e"]

static var data := {}
static var looks := {}
static var tints := {}
static var tailored := {}

var skeleton: Skeleton3D
var look := {}
var covers := []
var torso := -1
var chest := -1
var anchor := Vector3.ZERO
var point := Vector3.ZERO
var last := Vector3.ZERO
var speed := Vector3.ZERO


static func info() -> Dictionary:
	if data.is_empty():
		data = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "people.json"))
		var known: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "looks.json"))
		looks = known.looks
		tints = known.tints
	return data


static func named(id: String) -> Dictionary:
	info()
	return looks.get(id, {})


static func of_tint(tint: Color, id := "") -> Dictionary:
	info()
	var known: String = tints.get(tint.to_html(false), "")
	return looks[known] if id == "" and looks.has(known) else some("%s %s" % [tint.to_html(false), id], tint)


static func some(id: String, tint := Color.TRANSPARENT, kind := "") -> Dictionary:
	info()
	if looks.has(id):
		return looks[id]
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(id)
	var faces: Array = data.faces.keys().filter(func(name: String) -> bool: return kind == "" or not kind in data.bodies or data.faces[name].body == kind)
	var face: String = faces[dice.randi() % faces.size()]
	var body: String = data.faces[face].body
	var hairs := ["HairShort", "HairShort", "HairFull", ""] if body == "m" else ["HairBun", "HairFull", "HairFull", "HairShort"]
	var top: String = ["shirt", "shirt_rolled", "tee", "jacket", "vest"][dice.randi() % 5]
	var upper := Color(LIGHT[dice.randi() % LIGHT.size()]) if tint.a == 0.0 else tint
	var clothes := [[["trousers", "trousers", "shorts", "skirt"][dice.randi() % (4 if body == "f" else 3)], CLOTH[dice.randi() % CLOTH.size()]]]
	if top in ["jacket", "vest"]:
		clothes.append([["shirt", "tee"][dice.randi() % 2], LIGHT[dice.randi() % LIGHT.size()]])
	clothes.append([top, "#" + upper.to_html(false)])
	clothes.append([["shoes", "boots"][dice.randi() % 2], ["#15110e", "#231a14", "#3a2a1c"][dice.randi() % 3]])
	if dice.randf() < 0.4:
		clothes.append(["belt", "#2a1d14"])
	return {"body": body, "face": face, "hair": hairs[dice.randi() % hairs.size()] if data.faces[face].hair != "" else "", "build": {"heavy": dice.randf_range(-0.4, 0.9), "broad": dice.randf_range(-0.3, 0.8), "height": dice.randf_range(0.95, 1.04)}, "clothes": clothes}


static func make(wanted: Dictionary) -> Node3D:
	var person := new()
	person.dress(wanted)
	return person


static func picture(path: String) -> Image:
	var found: Image = (load(FOLDER + path) as Texture2D).get_image()
	if found.is_compressed():
		found.decompress()
	found.convert(Image.FORMAT_RGBA8)
	return found


static func shaped(mesh: Mesh, build: Dictionary) -> ArrayMesh:
	var heavy := float(build.get("heavy", 0.0)) * float(data.heavy)
	var broad := float(build.get("broad", 0.0)) * float(data.broad)
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if arrays[Mesh.ARRAY_TEX_UV2] != null and (heavy != 0.0 or broad != 0.0):
			var amounts: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
			for i in points.size():
				points[i] += normals[i] * (amounts[i].x * heavy) + Vector3(signf(points[i].x) * (1.0 - amounts[i].y) * broad, 0, 0)
			arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_TEX_UV2] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		var first := mesh.surface_get_material(s)
		out.surface_set_name(s, first.resource_name if first else "")
	return out


static func canvas(key: String, skin: Color, clothes: Array) -> ImageTexture:
	var size := int(data.size)
	var whole := Rect2i(0, 0, size, size)
	var made := Image.create(size, size, false, Image.FORMAT_RGBA8)
	made.fill(skin)
	var worn := {}
	for piece: Array in clothes:
		if not piece[0] in data.bodies[key].clothes:
			continue
		var flat := Image.create(size, size, false, Image.FORMAT_RGBA8)
		flat.fill(Color(piece[1]))
		made.blit_rect_mask(flat, picture("masks/%s_%s.png" % [key, piece[0]]), whole, Vector2i.ZERO)
		worn[piece[0]] = true
	for group: Array in [["top", TOPS], ["legs", LEGS], ["feet", FEET]]:
		if group[1].any(func(name: String) -> bool: return worn.has(name)):
			made.blend_rect(picture("masks/%s_lines_%s.png" % [key, group[0]]), whole, Vector2i.ZERO)
	made.blend_rect(picture("masks/%s_shade.png" % key), whole, Vector2i.ZERO)
	made.generate_mipmaps()
	return ImageTexture.create_from_image(made)


func dress(wanted: Dictionary) -> void:
	info()
	look = wanted
	var key: String = look.get("body", "m")
	var scene: Node3D = load(FOLDER + "body_%s.glb" % key).instantiate()
	add_child(scene)
	skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	torso = skeleton.find_bone("Chest")
	chest = skeleton.find_bone("Bust")
	if chest >= 0:
		anchor = skeleton.get_bone_rest(chest).origin
	set_process(chest >= 0)
	var build: Dictionary = look.get("build", {})
	var tall := float(data.bodies[key].tall)
	scale = Vector3.ONE * clampf(float(build.get("height", 1.0)), LOW / tall, HIGH / tall)
	var face: Dictionary = data.faces.get(look.get("face", ""), {})
	var skin := Color(look.get("skin", face.get("skin", "#c08a70")))
	var strands := Color(look.get("hair_colour", face.get("hair", "#3a2a20") if face.get("hair", "") != "" else "#3a2a20"))
	var order := str([key, build, skin, look.get("clothes", [])])
	if not tailored.has(order):
		if tailored.size() >= KEPT:
			tailored.clear()
		tailored[order] = {"canvas": canvas(key, skin, look.get("clothes", []))}
	var kit: Dictionary = tailored[order]
	var worn := {}
	for piece: Array in look.get("clothes", []):
		worn[piece[0]] = Color(piece[1])
	var wanted_parts := {"Body": true, String(look.get("hair", "")): true, "Shoes": worn.has("shoes") or worn.has("boots"), "Apron": worn.has("apron")}
	for node: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if not wanted_parts.get(String(node.name), false):
			node.free()
			continue
		if not kit.has(node.name):
			kit[node.name] = shaped(node.mesh, build)
		node.mesh = kit[node.name]
		for s in node.mesh.get_surface_count():
			match node.mesh.surface_get_name(s):
				"body":
					covers.append([node, s, kit.canvas, Color.WHITE, false])
				"head":
					covers.append([node, s, load(FOLDER + "faces/%s.png" % look.face) if face else null, Color.WHITE if face else skin, false])
				"shoes":
					covers.append([node, s, null, worn.get("boots", worn.get("shoes", Color.BLACK)), false])
				"apron":
					covers.append([node, s, null, worn.get("apron", Color.WHITE), true])
				_:
					covers.append([node, s, null, strands, true])
	light(null)


func light(_map: Node = null) -> void:
	for cover: Array in covers:
		var made := ShaderMaterial.new()
		made.shader = load("res://shaders/actor_both.gdshader" if cover[4] else "res://shaders/actor.gdshader")
		made.set_shader_parameter("tint", cover[3])
		if cover[2]:
			made.set_shader_parameter("albedo_map", cover[2])
			made.set_shader_parameter("textured", 1.0)
		cover[0].set_surface_override_material(cover[1], made)
		cover[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _process(delta: float) -> void:
	if chest < 0 or delta <= 0.0:
		return
	var frame := skeleton.global_transform * skeleton.get_bone_global_pose(torso)
	var now := frame * anchor
	if now.distance_to(last) > 0.3:
		point = now
		last = now
		speed = Vector3.ZERO
	var pace := (now - last) / delta
	last = now
	var steps := maxi(1, ceili(delta / 0.008))
	for i in steps:
		var step := delta / steps
		speed += ((now - point) * SPRING - (speed - pace) * DAMP) * step
		point += speed * step
	var off := (frame.basis.inverse() * (point - now)).limit_length(SWING * 3.0)
	point = now + frame.basis * off
	skeleton.set_bone_pose_position(chest, anchor + off / (1.0 + off.length() / SWING))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for cover: Array in covers:
			if is_instance_valid(cover[0]):
				cover[0].set_surface_override_material(cover[1], null)
