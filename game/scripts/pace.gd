extends Node

const SETTLE := 20
const MEASURE := 45

var main: Node3D
var rid: RID


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	rid = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	print("PACE %s, %s, window %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), DisplayServer.window_get_size()])
	var player: Player = main.player
	player.driven = true
	var spots: Array = []
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/factory.json"))
	for nook: Dictionary in data.nooks:
		for turn in 4:
			spots.append([nook.name, turn, Vector3(nook.pos[0], nook.pos[1] + 0.1, nook.pos[2])])
	var every := maxi(1, int(main.argument("every", "1")))
	var levels: PackedStringArray = main.argument("levels", "0,1").split(",")
	for i in 120:
		await get_tree().process_frame
	if main.argument("try"):
		main.quality.automatic = false
		main.quality.apply(int(levels[0]))
		for called: String in main.argument("try").split(","):
			await compare(called)
		get_tree().quit()
		return
	for level in levels:
		main.quality.automatic = false
		main.quality.apply(int(level))
		var rows: Array = []
		for i in range(0, spots.size(), every):
			var spot: Array = spots[i]
			player.state = "ground"
			player.velocity = Vector3.ZERO
			player.place(spot[2], spot[1] * TAU / 4.0)
			for k in SETTLE:
				await get_tree().process_frame
			var took: Array[float] = []
			var card := 0.0
			var draw := 0.0
			var work := 0.0
			for k in MEASURE:
				var begun := Time.get_ticks_usec()
				await get_tree().process_frame
				took.append((Time.get_ticks_usec() - begun) / 1000.0)
				card += RenderingServer.viewport_get_measured_render_time_gpu(rid) / MEASURE
				draw += (RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()) / MEASURE
				work += (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0 / MEASURE
			took.sort()
			if main.argument("snap"):
				for lit: String in main.argument("snap").split(","):
					player.lamp.visible = lit == "lamp"
					for k in 4:
						await RenderingServer.frame_post_draw
					var picture := get_viewport().get_texture().get_image()
					picture.resize(960, 540)
					picture.save_png("user://%s-%03d.png" % [lit, i])
				player.lamp.visible = false
			rows.append([took[MEASURE / 2], "%s/%d" % [spot[0], spot[1]], took[int(MEASURE * 0.95)], card, draw, work, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		rows.sort()
		var half: float = rows[rows.size() / 2][0]
		var tenth: float = rows[int(rows.size() * 0.9)][0]
		print("PACE level %s: %d views, median %.1f ms (%.0f fps), slowest tenth over %.1f ms (%.0f fps), under 30 fps %d, under 60 fps %d" % [level, rows.size(), half, 1000.0 / half, tenth, 1000.0 / tenth, rows.filter(func(r: Array) -> bool: return r[0] > 33.4).size(), rows.filter(func(r: Array) -> bool: return r[0] > 16.7).size()])
		rows.reverse()
		for r: Array in rows.slice(0, 14) + rows.slice(rows.size() / 2, rows.size() / 2 + 2):
			print("  %5.1f ms %-22s 95 %% %5.1f, card %5.1f, drawing %4.1f, game %4.1f, %d draws, %d k triangles" % r)
	get_tree().quit()


func measure() -> Array:
	for k in SETTLE:
		await get_tree().process_frame
	var took: Array[float] = []
	for k in MEASURE * 2:
		var begun := Time.get_ticks_usec()
		await get_tree().process_frame
		took.append((Time.get_ticks_usec() - begun) / 1000.0)
	took.sort()
	return [took[MEASURE], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]


func compare(called: String) -> void:
	var player: Player = main.player
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/factory.json"))
	for nook: Dictionary in data.nooks:
		if nook.name == called.get_slice("/", 0):
			player.state = "ground"
			player.velocity = Vector3.ZERO
			player.place(Vector3(nook.pos[0], nook.pos[1] + 0.1, nook.pos[2]), int(called.get_slice("/", 1)) * TAU / 4.0)
	var view := get_viewport()
	var air: Environment = main.look.environment
	var plain: Array = await measure()
	plain = await measure()
	print("TRY %s: %.1f ms, %d draws" % [called, plain[0], plain[1]])
	var tries := {
		"no HUD": [func() -> void: main.hud.visible = false, func() -> void: main.hud.visible = true],
		"no 3D": [func() -> void: view.disable_3d = true, func() -> void: view.disable_3d = false],
		"scale 0.25": [func() -> void: view.scaling_3d_scale = 0.25, func() -> void: view.scaling_3d_scale = main.quality.now.size],
		"scale 1.0": [func() -> void: view.scaling_3d_scale = 1.0, func() -> void: view.scaling_3d_scale = main.quality.now.size],
		"linear tones": [func() -> void: air.tonemap_mode = Environment.TONE_MAPPER_LINEAR, func() -> void: main.quality.put(main.quality.now)],
		"filmic": [func() -> void: air.tonemap_mode = Environment.TONE_MAPPER_FILMIC, func() -> void: main.quality.put(main.quality.now)],
		"aces": [func() -> void: air.tonemap_mode = Environment.TONE_MAPPER_ACES, func() -> void: main.quality.put(main.quality.now)],
		"reinhard": [func() -> void: air.tonemap_mode = Environment.TONE_MAPPER_REINHARDT, func() -> void: main.quality.put(main.quality.now)],
		"lamp on": [func() -> void: player.lamp.visible = true, func() -> void: player.lamp.visible = false],
		"blank": [func() -> void: blank(true), func() -> void: blank(false)],
		"no sky": [func() -> void: air.background_mode = Environment.BG_COLOR, func() -> void: air.background_mode = Environment.BG_SKY],
		"no sun": [func() -> void: main.look.sun.visible = false, func() -> void: main.look.sun.visible = true],
		"no woods": [func() -> void: main.look.woods.visible = false, func() -> void: main.look.woods.visible = true],
		"no folk": [func() -> void: main.folk.visible = false, func() -> void: main.folk.visible = true],
		"no toys": [func() -> void: main.toys.visible = false, func() -> void: main.toys.visible = true],
		"no lamps": [func() -> void: lamps(false), func() -> void: lamps(true)],
		"flat paint": [func() -> void: coat(flat()), func() -> void: coat(null)],
		"bare paint": [func() -> void: coat(bare()), func() -> void: coat(null)],
		"solid: flat pixel": [func() -> void: recode("solid", "shader_type spatial; render_mode unshaded, cull_disabled;\n#include \"res://shaders/light.gdshaderinc\"\nuniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap; uniform sampler2D sun_map : source_color, repeat_disable, filter_linear; uniform sampler2D indirect_map : repeat_disable, filter_linear; uniform float indoors = 0.0; global uniform vec3 sun_color; varying vec3 tone; varying vec3 place; varying vec3 side; void vertex() { place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; side = normalize(MODEL_NORMAL_MATRIX * NORMAL); tone = COLOR.rgb; } void fragment() { ALBEDO = tone * 0.2 + place * 0.001 + side * 0.01; }"), func() -> void: recode("solid", "")],
		"solid: flat all": [func() -> void: recode("solid", "shader_type spatial; render_mode unshaded, cull_disabled;\n#include \"res://shaders/light.gdshaderinc\"\nuniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap; uniform sampler2D sun_map : source_color, repeat_disable, filter_linear; uniform sampler2D indirect_map : repeat_disable, filter_linear; uniform float indoors = 0.0; global uniform vec3 sun_color; void fragment() { ALBEDO = vec3(0.3); }"), func() -> void: recode("solid", "")],
		"solid: one texture": [func() -> void: recode("solid", "shader_type spatial; render_mode unshaded, cull_disabled;\n#include \"res://shaders/light.gdshaderinc\"\nuniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap; uniform sampler2D sun_map : source_color, repeat_disable, filter_linear; uniform sampler2D indirect_map : repeat_disable, filter_linear; uniform float indoors = 0.0; global uniform vec3 sun_color; void fragment() { ALBEDO = texture(albedo_map, UV).rgb; }"), func() -> void: recode("solid", "")],
		"solid: three textures": [func() -> void: recode("solid", "shader_type spatial; render_mode unshaded, cull_disabled;\n#include \"res://shaders/light.gdshaderinc\"\nuniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap; uniform sampler2D sun_map : source_color, repeat_disable, filter_linear; uniform sampler2D indirect_map : repeat_disable, filter_linear; uniform float indoors = 0.0; global uniform vec3 sun_color; void fragment() { ALBEDO = texture(albedo_map, UV).rgb * (texture(sun_map, UV2).rrr + texture(indirect_map, UV2).rgb); }"), func() -> void: recode("solid", "")],
		"solid: no lamp": [func() -> void: recode("solid", "shader_type spatial; render_mode unshaded, cull_disabled;\n#include \"res://shaders/light.gdshaderinc\"\nuniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap; uniform sampler2D sun_map : source_color, repeat_disable, filter_linear; uniform sampler2D indirect_map : repeat_disable, filter_linear; uniform float indoors = 0.0; global uniform vec3 sun_color; varying vec3 tone; void vertex() { tone = COLOR.rgb * 1.4; } void fragment() { ALBEDO = shown(seen(texture(albedo_map, UV).rgb) * tone * (lifted(texture(indirect_map, UV2).rgb) + sun_color * seen(texture(sun_map, UV2).rrr).r)); }"), func() -> void: recode("solid", "")],
		"nothing seen": [func() -> void: player.camera.cull_mask = 0, func() -> void: player.camera.cull_mask = 0xfffff],
	}
	if main.argument("each"):
		await each(plain[0])
		return
	for name: String in tries:
		if main.argument("only") and not name in main.argument("only").split(","):
			continue
		tries[name][0].call()
		var now: Array = await measure()
		tries[name][1].call()
		print("  %-13s %5.1f ms (%+.1f), %d draws" % [name, now[0], now[0] - plain[0], now[1]])


func lamps(on: bool) -> void:
	for node: Light3D in main.find_children("*", "Light3D", true, false):
		node.layers = 1 if on else 0
		node.light_cull_mask = 0xfffff if on else 0
		if not on:
			node.set_meta("lit", node.visible)
			node.visible = false
		elif node.get_meta("lit", false):
			node.visible = true


func flat() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode unshaded, cull_disabled; void fragment() { ALBEDO = vec3(0.4); }"
	var made := ShaderMaterial.new()
	made.shader = shader
	return made


func bare() -> ShaderMaterial:
	var made := flat()
	made.shader.code = "shader_type spatial; render_mode unshaded, skip_vertex_transform, cull_disabled; void vertex() { POSITION = vec4(0.0, 0.0, 2.0, 1.0); } void fragment() { ALBEDO = vec3(0.4); }"
	return made


func coat(material: Material) -> void:
	for node: GeometryInstance3D in main.find_children("*", "GeometryInstance3D", true, false):
		if material:
			if not node.has_meta("own"):
				node.set_meta("own", node.material_override)
			node.material_override = material
		else:
			node.material_override = node.get_meta("own")
			node.remove_meta("own")


var codes := {}


func recode(called: String, code: String) -> void:
	var shader: Shader = load("res://shaders/plain/%s.gdshader" % called)
	if not codes.has(called):
		codes[called] = shader.code
	shader.code = code if code else codes[called]


func each(plain: float) -> void:
	var users := {}
	for node: GeometryInstance3D in main.find_children("*", "GeometryInstance3D", true, false):
		var all: Array = [node.material_override, node.material_overlay]
		var mesh: Mesh = node.mesh if node is MeshInstance3D else (node.multimesh.mesh if node is MultiMeshInstance3D and node.multimesh else null)
		if mesh:
			for i in mesh.get_surface_count():
				all.append(node.get_surface_override_material(i) if node is MeshInstance3D else null)
				all.append(mesh.surface_get_material(i))
		for material: Material in all:
			if material is ShaderMaterial and material.shader:
				users[material.shader] = users.get(material.shader, 0) + 1
			elif material:
				users["standard"] = users.get("standard", 0) + 1
	var rows: Array = []
	for shader: Variant in users:
		if not shader is Shader:
			continue
		var own: String = shader.code
		if not own.contains("shader_type spatial"):
			continue
		shader.code = "shader_type spatial; render_mode unshaded; void fragment() { ALBEDO = vec3(0.3); }"
		var flat_time: Array = await measure()
		shader.code = "shader_type spatial; render_mode unshaded, skip_vertex_transform; void vertex() { POSITION = vec4(0.0, 0.0, 2.0, 1.0); } void fragment() { ALBEDO = vec3(0.3); }"
		var gone: Array = await measure()
		shader.code = own
		rows.append([plain - gone[0], plain - flat_time[0], shader.resource_path.trim_prefix("res://shaders/") if shader.resource_path else own.left(60).replace("\n", " "), users[shader]])
	rows.sort()
	rows.reverse()
	for row: Array in rows.slice(0, 12):
		print("  without %5.1f ms, flat %5.1f ms: %s, %d users" % row)
	print("  standard materials: %d" % users.get("standard", 0))


func blank(on: bool) -> void:
	main.player.camera.cull_mask = 0 if on else 0xfffff
	main.look.environment.background_mode = Environment.BG_COLOR if on else Environment.BG_SKY
	if on:
		main.look.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	else:
		main.quality.put(main.quality.now)
