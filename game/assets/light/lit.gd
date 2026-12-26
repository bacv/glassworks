extends RefCounted

const ONE := preload("res://assets/light/lit.gdshader")
const BOTH := preload("res://assets/light/lit_both.gdshader")
const OLD := ["sun_dir", "sun_colour", "sky_colour", "ground_sun", "ground_ind", "ground_rect", "sun_volume", "volume_origin", "volume_size", "volume_tiles", "volume_inset"]


static func material(map: Node, colour := Color.WHITE, texture: Texture2D = null, both_sides := false) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = BOTH if both_sides else ONE
	paint(made, colour, texture)
	light(made, map)
	return made


static func paint(made: ShaderMaterial, colour: Color, texture: Texture2D = null) -> void:
	var shade := colour.srgb_to_linear()
	made.set_shader_parameter("tint", Vector3(shade.r, shade.g, shade.b))
	made.set_shader_parameter("albedo_map", texture)


static func light(made: ShaderMaterial, map: Node) -> void:
	var found := light_of(map)
	for name: String in found:
		made.set_shader_parameter(name, found[name])


static func light_of(map: Node) -> Dictionary:
	if map == null:
		return {}
	if map.has_meta("light"):
		return map.get_meta("light")
	var found := {}
	for node: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count() if node.mesh else 0:
			var one := node.get_active_material(i) as ShaderMaterial
			if one and one.get_shader_parameter("ground_sun") != null:
				for name: String in OLD:
					found[name] = one.get_shader_parameter(name)
				found["ground_on"] = 1.0
				map.set_meta("light", found)
				return found
	if map.has_meta("daylight"):
		var day: Dictionary = map.get_meta("daylight")
		var sky: Color = (day.sky * 0.7 + day.horizon * 0.3) * day.ambient
		found["sky_colour"] = Vector3(sky.r, sky.g, sky.b)
	map.set_meta("light", found)
	return found
