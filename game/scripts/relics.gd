class_name Relics

const HOME := "res://relics/"

static var boxes := {}
static var skins := {}


static func metal(colour: Color, wear := 0.5) -> ShaderMaterial:
	var key := [colour, wear]
	if not skins.has(key):
		var skin := ShaderMaterial.new()
		skin.shader = load("res://shaders/old.gdshader")
		skin.set_shader_parameter("tint", colour)
		skin.set_shader_parameter("wear", wear)
		skin.set_shader_parameter("rust_map", load(HOME + "rusty_metal_04.webp"))
		skins[key] = skin
	return skins[key]


static func plastic(colour: Color) -> ShaderMaterial:
	var key := ["plastic", colour]
	if not skins.has(key):
		var made: ShaderMaterial = metal(colour, 0.35).duplicate()
		made.set_shader_parameter("plastic", 1.0)
		skins[key] = made
	return skins[key]


static func wood(colour := Color("b99a74")) -> ShaderMaterial:
	var key := ["wood", colour]
	if not skins.has(key):
		var made: ShaderMaterial = metal(colour, 0.35).duplicate()
		made.set_shader_parameter("wood", 1.0)
		made.set_shader_parameter("grain", 0.8)
		made.set_shader_parameter("rust_map", load("res://textures/timber.png"))
		skins[key] = made
	return skins[key]


static func skin(picture: String, tint := Color.WHITE) -> ShaderMaterial:
	var key := [picture, tint]
	if not skins.has(key):
		var made := ShaderMaterial.new()
		made.shader = load("res://shaders/old.gdshader")
		made.set_shader_parameter("tint", tint)
		made.set_shader_parameter("textured", 1.0)
		made.set_shader_parameter("albedo_map", load(HOME + picture + ".webp"))
		made.set_shader_parameter("rust_map", load(HOME + "rusty_metal_04.webp"))
		skins[key] = made
	return skins[key]


static func parts(called: String) -> Dictionary:
	if not boxes.has(called):
		boxes[called] = load(HOME + called + ".res").get_meta("parts")
	return boxes[called]


static func put(to: Node3D, called: String, at := Vector3.ZERO, turn := Vector3.ZERO, size := 1.0, only: Array = [], tint := Color.WHITE) -> Node3D:
	var node := Node3D.new()
	node.position = at
	node.rotation = turn
	node.scale = Vector3.ONE * size
	to.add_child(node)
	var all := parts(called)
	for part: String in all:
		if only and part not in only:
			continue
		var form := MeshInstance3D.new()
		form.name = part if part else "whole"
		form.transform = all[part][0]
		form.mesh = all[part][1]
		form.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in form.mesh.get_surface_count():
			var picture: String = form.mesh.surface_get_name(i)
			form.set_surface_override_material(i, skin(picture, tint) if picture else metal(Color("3a3d3c"), 0.3))
		node.add_child(form)
	return node
