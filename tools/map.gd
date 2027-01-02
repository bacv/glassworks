extends SceneTree

const SIZE := Vector2i(3200, 2000)
const SCALE := 17.0
const MIDDLE := Vector2(25.5, -38.5)
const FINE := 2
const AWAY := 400.0
const WALL := 1.1
const SKIN := 0.5
const PLAN := Rect2(-46.0, -90.0, 156.0, 120.0)
const DOTS := 10.0
const CUTS := {"sheet_hall": [3.7, 9.9], "great_hall": [7.7, 15.5]}
const LOWER := {"sheet_hall": 2.2, "great_hall": 7.7}
const CUT := 5.4
const ROOF := 0.9
const TOWER := [Vector3(-34.6, 0.0, -48.4), Vector3(-28.8, 0.0, -43.0)]
const ABOVE := 16.0
const SAME := 6
const SILL := 1.1
const HEAD := "
global uniform sampler2D map_plan : filter_nearest, repeat_disable;
global uniform float map_cut;
global uniform float map_top;
global uniform float map_sill;
global uniform float map_lift;
global uniform vec4 map_site;

vec3 map_grade(vec3 c, vec3 p, bool open) {
	float light = dot(c, vec3(0.3, 0.6, 0.1));
	float green = clamp((c.g - max(c.r, c.b)) / max(c.g, 0.0001) * 3.0, 0.0, 1.0);
	c = mix(c, light * vec3(1.06, 1.0, 0.62), green * 0.62);
	c = mix(vec3(light), c, 0.88);
	float beyond = max(max(map_site.x - p.x, p.x - map_site.z), max(map_site.y - p.z, p.z - map_site.w));
	c *= mix(1.0, 0.03, smoothstep(-6.0, 26.0, beyond));
	return open ? c * (1.0 + map_lift / (1.0 + 9.0 * light)) : c;
}
"
const START := "
	vec3 map_p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 map_seen = textureLod(map_plan, (map_p.xz - vec2(-46.0, -90.0)) / vec2(156.0, 120.0), 0.0).rg;
	bool map_open = map_p.y < map_top && map_seen.g > 0.5;
	if (map_seen.r > 0.2 && map_p.y > (map_seen.r > 0.7 ? map_cut : map_sill)) {
		discard;
	}
"

var main: Node3D
var view: SubViewport
var camera: Camera3D
var shaders := {}
var materials := {}


func _initialize() -> void:
	run.call_deferred()


func argument(key: String, fallback := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return fallback


func frames(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw


func run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	root.disable_3d = true
	RenderingServer.global_shader_parameter_set("time_of_play", 0.0)
	settle()
	open_view()
	print("renderer %s" % RenderingServer.get_video_adapter_name())
	await frames(2)
	var out := argument("out")
	DirAccess.make_dir_recursive_absolute(out)
	var whole := await shoot(Rect2i(Vector2i.ZERO, SIZE))
	var off := apart()
	print("formula and camera at most %.4f px apart" % off)
	if off >= 0.5:
		quit(1)
		return
	whole.save_jpg(out.path_join("map.jpg"), 0.92)
	var opened := []
	for one in buildings():
		for i in one.cuts.size():
			open(one, LOWER[one.name] if i + 1 < one.cuts.size() else one.cuts[i])
			var area := around(one)
			var image := await shoot(area)
			var file: String = one.name + ("_low" if i + 1 < one.cuts.size() else "") + ".png"
			if argument("sheet"):
				image.save_png(argument("sheet").path_join(file))
			image = changes(whole.get_region(area), image)
			var used := image.get_used_rect()
			image.get_region(used).save_png(out.path_join(file))
			for box: Array in one.boxes:
				var low: float = one.cuts[i - 1] if i else box[0].y
				var high: float = one.cuts[i] if i + 1 < one.cuts.size() else box[1].y
				opened.append({"file": file, "x": area.position.x + used.position.x, "y": area.position.y + used.position.y, "low": numbers(Vector3(box[0].x, low, box[0].z)), "high": numbers(Vector3(box[1].x, high, box[1].z))})
			print("%s %s" % [file, used.size])
	var map := {"w": SIZE.x, "h": SIZE.y, "s": SCALE, "cx": MIDDLE.x, "cz": MIDDLE.y, "file": "map.jpg", "opened": opened}
	var file := FileAccess.open(out.path_join("map.js"), FileAccess.WRITE)
	file.store_string(".pragma library\n\nvar map = %s;\n" % JSON.stringify(map, "  ", false))
	file.close()
	quit()


func settle() -> void:
	for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	for one: Node3D in [main.player, main.folk, main.birds, main.look.motes, main.look.haze, main.drones, main.guests]:
		one.visible = false
	main.look.sun.shadow_enabled = false
	var air: Environment = main.look.environment
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color.BLACK
	air.glow_enabled = false
	air.tonemap_exposure = 1.0
	RenderingServer.global_shader_parameter_add("map_plan", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RG8)))
	RenderingServer.global_shader_parameter_add("map_site", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(-38.0, -91.3, 108.4, 32.0))
	RenderingServer.global_shader_parameter_add("map_lift", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 4.0)
	RenderingServer.global_shader_parameter_add("map_cut", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	RenderingServer.global_shader_parameter_add("map_top", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	RenderingServer.global_shader_parameter_add("map_sill", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, SILL)
	for node: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		node.visibility_range_end = 0.0
		node.visibility_range_begin = 0.0
		treat(node)


func open_view() -> void:
	view = SubViewport.new()
	view.size = SIZE * FINE
	view.world_3d = root.world_3d
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 1.0
	camera.far = AWAY * 2.0
	view.add_child(camera)
	camera.make_current()


func shoot(area: Rect2i) -> Image:
	var middle := Vector3(MIDDLE.x, 0.0, MIDDLE.y)
	camera.look_at_from_position(middle + Vector3.ONE.normalized() * AWAY, middle)
	var off := (Vector2(area.get_center()) - SIZE / 2.0) / SCALE
	camera.position += camera.basis.x * off.x - camera.basis.y * off.y
	camera.size = area.size.y / SCALE
	view.size = area.size * FINE
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await frames(2)
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.resize(area.size.x, area.size.y, Image.INTERPOLATE_BILINEAR)
	return image


static func pixel(p: Vector3) -> Vector2:
	var x := p.x - MIDDLE.x
	var z := p.z - MIDDLE.y
	return SIZE / 2.0 + SCALE * Vector2((x - z) / sqrt(2.0), (x + z) / sqrt(6.0) - p.y * sqrt(2.0 / 3.0))


static func numbers(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]


func apart() -> float:
	var most := 0.0
	for x: float in [-34.0, 7.5, 40.0, 96.0]:
		for z: float in [-77.0, -20.0, 18.0]:
			for y: float in [-0.5, 3.5, 11.0, 27.5]:
				var p := Vector3(x, y, z)
				most = maxf(most, pixel(p).distance_to(camera.unproject_position(p) / FINE))
	return most


func around(one: Dictionary) -> Rect2i:
	var area := Rect2(pixel(one.low), Vector2.ZERO)
	for box: Array in one.boxes:
		for i in 8:
			area = area.expand(pixel(AABB(box[0], box[1] - box[0] + Vector3(0, ABOVE, 0)).get_endpoint(i)))
	var from := Vector2i((area.grow(20.0).position / 2.0).floor()) * 2
	var to := Vector2i((area.grow(20.0).end / 2.0).ceil()) * 2
	return Rect2i(from, to - from).intersection(Rect2i(Vector2i.ZERO, SIZE))


func changes(before: Image, after: Image) -> Image:
	var a := before.get_data()
	var b := after.get_data()
	var mask := Image.create(before.get_width(), before.get_height(), false, Image.FORMAT_L8)
	var seen := mask.get_data()
	for i in seen.size():
		if absi(a[i * 3] - b[i * 3]) + absi(a[i * 3 + 1] - b[i * 3 + 1]) + absi(a[i * 3 + 2] - b[i * 3 + 2]) > SAME:
			seen[i] = 255
	var out := PackedByteArray()
	out.resize(seen.size() * 4)
	for i in seen.size():
		if seen[i]:
			out[i * 4] = b[i * 3]
			out[i * 4 + 1] = b[i * 3 + 1]
			out[i * 4 + 2] = b[i * 3 + 2]
			out[i * 4 + 3] = 255
	return Image.create_from_data(before.get_width(), before.get_height(), false, Image.FORMAT_RGBA8, out)


func treat(node: GeometryInstance3D) -> void:
	node.material_override = treated(node.material_override)
	node.material_overlay = treated(node.material_overlay)
	var mesh: Mesh = node.mesh if node is MeshInstance3D else node.multimesh.mesh if node is MultiMeshInstance3D and node.multimesh else null
	if mesh == null:
		return
	for i in mesh.get_surface_count():
		if node is MeshInstance3D and node.get_surface_override_material(i):
			node.set_surface_override_material(i, treated(node.get_surface_override_material(i)))
		elif mesh.surface_get_material(i):
			mesh.surface_set_material(i, treated(mesh.surface_get_material(i)))


func treated(from: Material) -> Material:
	if from == null or from in materials.values():
		return from
	if not materials.has(from):
		var code: String = from.shader.code if from is ShaderMaterial else plain(from)
		var made := ShaderMaterial.new()
		if not shaders.has(code):
			shaders[code] = changed(code)
		made.shader = shaders[code]
		made.render_priority = from.render_priority
		for one: Dictionary in made.shader.get_shader_uniform_list():
			made.set_shader_parameter(one.name, from.get_shader_parameter(one.name) if from is ShaderMaterial else from.get(one.name))
		materials[from] = made
	return materials[from]


func plain(from: BaseMaterial3D) -> String:
	var modes: String = ["cull_back", "cull_front", "cull_disabled"][from.cull_mode]
	if from.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		modes += ", unshaded"
	if from.blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
		modes += ", blend_add"
	var code := "shader_type spatial;\nrender_mode %s;\nuniform vec4 albedo_color : source_color;\nuniform vec4 emission : source_color;\nuniform float emission_energy_multiplier;\nuniform sampler2D albedo_texture : source_color, hint_default_white;\nvoid fragment() {\n\tvec4 c = albedo_color * texture(albedo_texture, UV)%s;\n\tALBEDO = c.rgb;\n" % [modes, " * COLOR" if from.vertex_color_use_as_albedo else ""]
	if from.emission_enabled:
		code += "\tEMISSION = emission.rgb * emission_energy_multiplier;\n"
	if from.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]:
		code += "\tif (c.a < 0.5) {\n\t\tdiscard;\n\t}\n"
	elif from.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		code += "\tALPHA = c.a;\n"
	return code + "}\n"


func changed(code: String) -> Shader:
	code = code.replace("#include \"light", "#include \"res://shaders/light")
	var at := code.find("void fragment()")
	if at >= 0:
		var from := code.find("{", at) + 1
		var deep := 1
		var end := from
		while deep > 0:
			deep += {"{": 1, "}": -1}.get(code[end], 0)
			end += 1
		var last := "\n\tALBEDO = map_grade(ALBEDO, map_p, map_open);\n"
		if code.contains("EMISSION"):
			last += "\tEMISSION = map_grade(EMISSION, map_p, map_open);\n"
		code = code.substr(0, at) + HEAD + code.substr(at, from - at) + START + code.substr(from, end - 1 - from) + last + code.substr(end - 1)
	var shader := Shader.new()
	shader.code = code
	return shader


func buildings() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for room: Dictionary in main.hunt.world.rooms:
		if not room.outdoor:
			add(all, room.type, Vector3(room.rect[0] / 10.0, -0.5, room.rect[1] / 10.0), Vector3(room.rect[2] / 10.0, room.height / 10.0, room.rect[3] / 10.0))
	for place: Dictionary in main.places:
		if not "oof" in place.name:
			add(all, place.name.to_lower().replace(" ", "_"), Vector3(place.low[0], place.low[1], place.low[2]), Vector3(place.high[0], place.high[1], place.high[2]))
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.boxes[0][0].x + a.boxes[0][0].z < b.boxes[0][0].x + b.boxes[0][0].z)
	return all


func add(all: Array[Dictionary], called: String, low: Vector3, high: Vector3) -> void:
	for one in all:
		if one.name == called:
			one.boxes.append([low, high])
			return
	all.append({"name": called, "low": low, "boxes": [[low, high]], "cuts": CUTS.get(called, [minf(high.y - ROOF, CUT)])})


func block(plan: Image, low: Vector3, high: Vector3, colour: Color) -> void:
	var from := Vector2i(((Vector2(low.x, low.z) - PLAN.position) * DOTS).round())
	var to := Vector2i(((Vector2(high.x, high.z) - PLAN.position) * DOTS).round())
	if to.x > from.x and to.y > from.y:
		plan.fill_rect(Rect2i(from, to - from), colour)


func open(one: Dictionary, cut: float) -> void:
	var plan := Image.create(int(PLAN.size.x * DOTS), int(PLAN.size.y * DOTS), false, Image.FORMAT_RG8)
	var skin := Vector3.ONE * SKIN
	var wall := Vector3.ONE * WALL
	for box: Array in one.boxes:
		block(plan, box[0], box[1] + wall, Color(0.5, 0.0, 0.0))
	for box: Array in one.boxes:
		block(plan, box[0] - skin, Vector3(box[0].x + SKIN, 0.0, box[1].z), Color(0.0, 1.0, 0.0))
		block(plan, box[0] - skin, Vector3(box[1].x, 0.0, box[0].z + SKIN), Color(0.0, 1.0, 0.0))
	for box: Array in one.boxes:
		block(plan, box[0] + skin, box[1] - skin, Color(1.0, 1.0, 0.0))
	for box: Array in one.boxes:
		for other: Array in one.boxes:
			if box != other:
				var low: Vector3 = (box[0] - wall).max(other[0] - wall)
				var high: Vector3 = (box[1] + wall).min(other[1] + wall)
				block(plan, low + wall + Vector3(SKIN, 0.0, -WALL), high - wall + Vector3(-SKIN, 0.0, WALL), Color(1.0, 1.0, 0.0))
	for other in buildings():
		if other.name != one.name:
			for box: Array in other.boxes:
				block(plan, box[0] + skin * 0.6, box[1], Color(0.0, 0.0, 0.0))
	block(plan, TOWER[0], TOWER[1], Color(0.0, 0.0, 0.0))
	RenderingServer.global_shader_parameter_set("map_plan", ImageTexture.create_from_image(plan))
	RenderingServer.global_shader_parameter_set("map_cut", cut)
	RenderingServer.global_shader_parameter_set("map_top", one.boxes[0][1].y)
