class_name Dunes
extends Node3D

const Plants := preload("res://assets/plants/quality.gd")
const Lit := preload("res://assets/light/lit.gd")
const Ladders := preload("res://scripts/ladders.gd")
const MAP := "res://maps/dunes/map.tscn"
const AT := Vector3(700, 0, 0)
const SIDE := 400.0
const PATH := Vector3(-85.5, 0.0, -126.8)
const HOME := Vector3(-82.0, 0.0, -123.2)
const HOMEWARD := -2.9
const LANDING := AT + Vector3(-0.2, 2.7, 98.5)
const BACK := AT + Vector3(4.0, 2.65, 103.4)
const NEAR := 2.4
const TOP := 0.46
const PLACES := {
	"beach": Vector3(6, 0.5, -60), "hollow with the fire place": Vector3(31, 1.8, 8), "boathouse": Vector3(-27, 1.8, -50),
	"beacon": Vector3(-30, 14.8, -7), "jetty": Vector3(-51, 1, -88), "shelter in the pines": Vector3(-12, 2.7, 81),
	"bunker": Vector3(36, 1.9, 8), "crest of the dunes": Vector3(-9, 7, -12),
}

static var shifted := {}

var main: Node3D
var map: Node3D
var air: Environment
var sun: DirectionalLight3D
var seats: Array = []
var sea: AudioStreamPlayer3D
var curtain: ColorRect
var moving := false
var level := -1
var shades: Array[MeshInstance3D] = []
var shade: ShaderMaterial


static func over_there(p: Vector3) -> bool:
	return p.x > SIDE


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	curtain = ColorRect.new()
	curtain.color = Color(0.02, 0.025, 0.02)
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.modulate.a = 0.0
	curtain.visible = false
	layer.add_child(curtain)
	main.use.extra.append(offer)
	sign_post.call_deferred(Vector3(-87.0, 0, -127.6), 0.95, "To the dunes")


func sign_post(at: Vector3, turn: float, text: String) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var hit: Dictionary = main.player.cast(at + Vector3(0, 6, 0), at - Vector3(0, 6, 0))
	if not hit.is_empty():
		at.y = hit.position.y
	var post := Node3D.new()
	post.position = at
	post.rotation.y = turn
	add_child(post)
	main.hunt.board(post, Vector3(0, 0.75, -0.05), Vector3(0.09, 1.5, 0.09), Color(0.30, 0.22, 0.14))
	main.hunt.board(post, Vector3(0, 1.38, 0), Vector3(1.05, 0.30, 0.04), Color(0.46, 0.36, 0.24))
	main.hunt.write(post, text, Vector3(0, 1.38, 0.026), 1.0, 0.0038, Color(1.0, 0.98, 0.92))


func offer() -> Dictionary:
	if moving or main.player.state != "ground":
		return {}
	var here: Vector3 = main.player.global_position
	if over_there(here):
		return {"text": "Walk back to the factory", "do": travel.bind(false)} if flat(here, BACK) < NEAR else {}
	return {"text": "Walk to the dunes", "do": travel.bind(true)} if flat(here, PATH) < NEAR else {}


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func open() -> void:
	if map:
		return
	map = load(MAP).instantiate()
	map.get_node("pace").free()
	map.position = AT
	add_child(map)
	shift()
	var day: Dictionary = map.get_meta("daylight")
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-day.elevation, 180.0 - day.azimuth, 0)
	sun.light_color = day.colour
	sun.light_energy = day.energy
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 24.0
	sun.visible = false
	add_child(sun)
	air = Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = day.horizon
	air.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	air.tonemap_exposure = day.exposure
	sea = AudioStreamPlayer3D.new()
	sea.stream = load("res://sounds/sea.ogg")
	sea.stream.loop = true
	sea.unit_size = 22.0
	sea.max_distance = 170.0
	sea.volume_db = -5.0
	add_child(sea)
	var found := 0
	for mark: Node3D in map.get_node("marks").get_children():
		if mark.is_in_group("seat"):
			seats.append({"at": mark.global_position, "yaw": mark.global_rotation.y})
		elif mark.is_in_group("ladder"):
			ladder(mark)
		elif mark.is_in_group("fire") and "beach" in String(mark.name):
			var fire := Hearth.new(mark.global_position + Vector3(0, 0.15, 0), 0.9)
			add_child(fire)
			fire.get_child(1).color = Color(1.5, 0.42, 0.08, 0.8)
		elif mark.is_in_group("carry") and mark.get_meta("kind", "") == "bottle":
			mark.visible = false
			main.bottles.add_loose(found, mark.global_position)
			found += 1
		elif mark.is_in_group("carry") and mark.get_meta("kind", "") == "paint":
			mark.visible = false
			main.paint.set_down(mark.global_position)
	settle_folk()
	level_seats()
	main.animals.lay("dunes")
	sign_post(BACK + Vector3(1.9, 0, 0.4), PI - 0.17, "To the glassworks")


func settle_folk() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for one: Dictionary in main.folk.cast.values():
		if one.about.state == "lounge":
			var at: Vector3 = one.form.global_position
			var hit: Dictionary = main.player.cast(at + Vector3(0, 2, 0), at - Vector3(0, 2, 0))
			if not hit.is_empty():
				one.form.global_position.y = hit.position.y


func level_seats() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for seat: Dictionary in seats:
		var hit: Dictionary = main.player.cast(seat.at + Vector3(0, 0.95, 0), seat.at - Vector3(0, 0.2, 0))
		if not hit.is_empty() and hit.position.y > seat.at.y + 0.15:
			seat.at.y = hit.position.y - TOP
	for one: Dictionary in main.folk.cast.values():
		for seat: Dictionary in seats:
			if one.form.global_position.distance_to(seat.at) < 0.5:
				one.form.global_position.y = seat.at.y


func ladder(mark: Node3D) -> void:
	var out := mark.global_basis.z
	var foot := mark.global_position
	var top := foot.y + float(mark.get_meta("height", 3.0))
	var head := foot - out * 0.6
	var one := {"x": foot.x + out.x * 0.3, "z": foot.z + out.z * 0.3, "nx": out.x, "nz": out.z, "base": foot.y, "top": top, "ex": head.x, "ez": head.z, "deep": 0.3}
	if not Ladders.all().any(func(known: Dictionary) -> bool: return absf(known.x - one.x) < 0.1 and absf(known.z - one.z) < 0.1):
		Ladders.all().append(one)


func shift() -> void:
	for node in map.find_children("*", "", true, false) + [map]:
		var worn: Array = []
		if node is MeshInstance3D and node.mesh:
			for i in node.mesh.get_surface_count():
				worn.append(node.get_active_material(i))
		elif node is GeometryInstance3D:
			worn.append(node.material_override)
		if "material" in node:
			worn.append(node.material)
		for one: Variant in worn:
			if one is ShaderMaterial and not shifted.has(one):
				shifted[one] = true
				var rect: Variant = one.get_shader_parameter("ground_rect")
				if rect is Vector4:
					one.set_shader_parameter("ground_rect", rect + Vector4(AT.x, AT.z, 0, 0))
				for called: String in ["volume_origin", "air_origin"]:
					var from: Variant = one.get_shader_parameter(called)
					if from is Vector3:
						one.set_shader_parameter(called, from + AT)
	map.remove_meta("light")


func travel(there: bool) -> void:
	if moving:
		return
	moving = true
	main.player.held = true
	curtain.visible = true
	var fade := create_tween()
	fade.tween_property(curtain, "modulate:a", 1.0, 0.45)
	await fade.finished
	if there:
		open()
	arrive(there)
	for i in 3:
		await get_tree().physics_frame
	fade = create_tween()
	fade.tween_property(curtain, "modulate:a", 0.0, 0.8)
	moving = false
	await fade.finished
	if not moving:
		curtain.visible = false


func arrive(there: bool, at := Vector3.INF, yaw := INF) -> void:
	var player: Player = main.player
	player.trail.clear()
	player.velocity = Vector3.ZERO
	player.edge = Rect2(AT.x - 146.0, -126.0, 292.0, 240.0) if there else main.look.edge()
	player.home = LANDING if there else Vector3(7.5, 0.1, 0.4)
	dress(there)
	var spot := at if at.is_finite() else (LANDING if there else HOME)
	var hit := player.cast(spot + Vector3(0, 3, 0), spot - Vector3(0, 4, 0))
	if not hit.is_empty():
		spot.y = hit.position.y
	player.place(spot + Vector3(0, 0.06, 0), yaw if is_finite(yaw) else (0.17 if there else HOMEWARD))
	if main.mate and main.mate.follows and main.mate.whom.is_empty():
		if at.is_finite():
			main.mate.jump(at + Vector3(0.9, 0, 0.4))
		else:
			main.mate.cross(there)
	main.hud.announce("The dunes" if there else "The glassworks")
	if there:
		main.lessons.did("dunes")


func dress(there: bool) -> void:
	main.look.visible = not there
	main.look.sun.visible = not there
	main.hunt.visible = not there
	main.glass.visible = not there
	if main.under:
		main.under.dress(false)
	if map:
		map.visible = there
		sun.visible = there
	var camera: Camera3D = main.player.camera
	camera.environment = air if there else null
	camera.far = 620.0 if there else Quality.FAR[main.quality.now.far]
	level = -1


func place(p: Vector3) -> String:
	var here := p - AT
	for called: String in PLACES:
		if PLACES[called].distance_to(here) < (16.0 if called == "beach" else 7.0):
			return called
	return "beach" if here.z < -56.0 else ("pine wood" if here.z > 74.0 else "dunes")


func ground(part: String) -> String:
	if part in ["ground", "stepping"]:
		return "sand"
	return "wood" if part in ["boards", "jetty", "boathouse", "beacon", "shelter", "boat", "beach_fire", "camp"] else "stone"


func cast_shades() -> void:
	var bodies: Array = main.folk.bodies().filter(func(one: Node3D) -> bool: return one.global_position.distance_to(main.player.global_position) < 60.0)
	while shades.size() < bodies.size():
		var one := MeshInstance3D.new()
		one.mesh = PlaneMesh.new()
		one.mesh.size = Vector2(1.0, 1.0)
		if not shade:
			shade = ShaderMaterial.new()
			shade.shader = load("res://shaders/shade.gdshader")
		one.material_override = shade
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(one)
		shades.append(one)
	var away := sun.global_basis.z * Vector3(-1, 0, -1)
	away = away.normalized()
	for i in shades.size():
		shades[i].visible = i < bodies.size()
		if i >= bodies.size():
			continue
		var at: Vector3 = bodies[i].global_position
		var hit: Dictionary = main.player.cast(at + away * 0.45 + Vector3(0, 0.9, 0), at + away * 0.45 - Vector3(0, 3.0, 0))
		shades[i].visible = not hit.is_empty()
		if hit.is_empty():
			continue
		var up: Vector3 = hit.normal
		var along := (away - up * away.dot(up)).normalized()
		shades[i].global_transform = Transform3D(Basis(up.cross(along) * 0.95, up, along * 2.1), hit.position + up * 0.02)


func _process(_delta: float) -> void:
	if not map:
		return
	var there := over_there(main.player.global_position)
	if sea.playing != there:
		sea.playing = there
	if not there:
		return
	cast_shades()
	sea.global_position = Vector3(main.player.global_position.x, 0.0, minf(-84.0, main.player.global_position.z))
	if level != main.quality.level:
		level = main.quality.level
		Plants.apply(get_tree(), Plants.LEVELS.keys()[clampi(level - 1, 0, 2)])
		main.quality.put(main.quality.now)
