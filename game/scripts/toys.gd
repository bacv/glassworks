class_name Toys
extends Node3D

const AGAIN := 20
const ROOM := 4.0
const REACH := 2.3
const SIZE := 0.32
const LEAST := 0.06

var main: Node3D
var all := {}
var spots: Array[Dictionary] = []
var glows := {}
var paints := {}
var sparks: StandardMaterial3D
var aimed_at := {}

signal moved(id: String)
var around: Array[Dictionary] = []
var sorted_at := -1000
var sorted_of := -1
var sorted_from := Vector3.INF


func _ready() -> void:
	main.use.aims.append(offer)


func add(id: String, start: int, most: int, change: Callable) -> void:
	all[id] = {"value": start, "start": start, "most": most, "change": change, "fresh": false}


func value(id: String) -> int:
	return all[id].value


func put(id: String, to: int) -> void:
	var one: Dictionary = all[id]
	one.fresh = true
	one.value = clampi(to, 0, one.most)
	main.stones.news.append({"k": "toy", "id": id, "v": one.value})
	moved.emit(id)
	one.change.call(one.value, true)


func back(id: String) -> void:
	var one: Dictionary = all[id]
	one.fresh = false
	if one.value != one.start:
		one.value = one.start
		one.change.call(one.start, false)


func turn(id: String) -> void:
	put(id, (value(id) + 1) % (int(all[id].most) + 1))


func hear(raw: Dictionary) -> void:
	var id: Variant = raw.get("id")
	var to: Variant = raw.get("v")
	if not id is String or not all.has(id) or not (to is float or to is int) or not is_finite(to):
		return
	var one: Dictionary = all[id]
	var old: bool = raw.get("old") is bool and raw.old
	if old and one.fresh:
		return
	one.fresh = one.fresh or not old
	one.value = clampi(int(to), 0, one.most)
	moved.emit(id)
	one.change.call(one.value, not old)


func history() -> Array:
	var out: Array = []
	for id: String in all:
		if all[id].value != all[id].start:
			out.append({"k": "toy", "id": id, "v": all[id].value, "old": true})
	return out


func spot(at: Variant, text: Variant, do: Callable, reach := REACH) -> Dictionary:
	var one := {"at": at, "text": text, "do": do, "reach": reach, "shared": false}
	spots.append(one)
	return one


func girth(one: Dictionary, at: Vector3) -> float:
	if not one.has("size"):
		one.size = SIZE
		for other in spots:
			var there := place(other)
			if not is_same(one, other) and there.is_finite() and there.distance_to(at) > 0.02:
				one.size = clampf(there.distance_to(at) / 2.0, LEAST, one.size)
	return one.size


func shared(at: Variant, text: Variant, do: Callable, reach := REACH) -> void:
	spot(at, text, do, reach).shared = true


func near(p: Vector3, far: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for one in spots:
		var at := place(one)
		if one.shared and at.is_finite() and at.distance_to(p + Vector3(0, 1, 0)) < far:
			var text: String = one.text if one.text is String else one.text.call()
			if text:
				out.append({"text": text, "do": one.do, "at": at})
	return out


func place(one: Dictionary) -> Vector3:
	if one.at is Vector3:
		return one.at
	return one.at.global_position if is_instance_valid(one.at) else Vector3.INF


func close_by(chest: Vector3) -> Array[Dictionary]:
	var tick := Engine.get_physics_frames()
	if tick >= sorted_at + AGAIN or tick < sorted_at or sorted_of != spots.size() or chest.distance_to(sorted_from) > ROOM * 0.5:
		sorted_at = tick
		sorted_of = spots.size()
		sorted_from = chest
		around = spots.filter(func(one: Dictionary) -> bool: return not one.at is Vector3 or chest.distance_to(one.at) < one.reach + ROOM)
	return around


func offer(sight: Sight) -> Dictionary:
	aimed_at = {}
	var player: Player = main.player
	if player.state != "ground":
		return {}
	var chest := player.global_position + Vector3(0, 1.1, 0)
	var least := INF
	for one in close_by(chest):
		var at := place(one)
		if not at.is_finite() or chest.distance_to(at) > one.reach:
			continue
		var score := sight.ball(at, girth(one, at), Sight.LOOSE)
		if score < least:
			var text: String = one.text if one.text is String else one.text.call()
			if text:
				least = score
				aimed_at = {"text": text, "do": one.do, "score": score}
	return aimed_at


static func box(to: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return shape(to, at, mesh, material)


static func tube(to: Node3D, at: Vector3, radius: float, tall: float, material: Material, top := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0.0 else top
	mesh.height = tall
	mesh.radial_segments = 14
	mesh.rings = 1
	return shape(to, at, mesh, material)


static func ball(to: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 16
	mesh.rings = 9
	var node := shape(to, at, mesh, material)
	node.scale = size
	return node


static func shape(to: Node3D, at: Vector3, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(node)
	return node


static func solid(to: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var holder := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = size
	holder.shape = form
	body.add_child(holder)
	body.position = at
	to.add_child(body)
	return body


func paint(colour: Color) -> ShaderMaterial:
	if not paints.has(colour):
		paints[colour] = main.hunt.paint(colour)
	return paints[colour]


func glow(colour: Color, strength := 2.0) -> StandardMaterial3D:
	var key := [colour, strength]
	if not glows.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(colour.r * strength, colour.g * strength, colour.b * strength, colour.a)
		if colour.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		glows[key] = material
	return glows[key]


static func lit(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	return material


static func lamp(to: Node3D, at: Vector3, colour: Color, energy: float, far: float) -> OmniLight3D:
	var node := OmniLight3D.new()
	node.position = at
	node.light_color = colour
	node.light_energy = energy
	node.omni_range = far
	to.add_child(node)
	return node


static func words(to: Node3D, text: String, at: Vector3, pixel: float, colour: Color, wide := 0.0) -> Label3D:
	var node := Label3D.new()
	node.text = text
	node.position = at
	node.pixel_size = pixel
	node.font_size = 40
	node.outline_size = 0
	node.modulate = colour
	node.double_sided = false
	node.shaded = false
	if wide > 0.0:
		node.width = wide / pixel
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	to.add_child(node)
	return node


func sound(to: Node3D, called: String, at: Vector3, size: float, far: float, loop := false) -> AudioStreamPlayer3D:
	var node := AudioStreamPlayer3D.new()
	node.stream = load("res://sounds/%s.ogg" % called)
	if loop:
		node.stream.loop = true
	node.unit_size = size
	node.max_distance = far
	node.max_db = 2.0
	node.position = at
	to.add_child(node)
	return node


func spark() -> StandardMaterial3D:
	if sparks:
		return sparks
	sparks = StandardMaterial3D.new()
	sparks.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sparks.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sparks.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sparks.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sparks.vertex_color_use_as_albedo = true
	var ramp := Gradient.new()
	ramp.set_color(0, Color.WHITE)
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.25, Color(1, 1, 1, 0.75))
	var soft := GradientTexture2D.new()
	soft.gradient = ramp
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.width = 32
	soft.height = 32
	sparks.albedo_texture = soft
	return sparks


func sparkle(at: Vector3, colour: Color, count := 40, tall := 1.9, life := 1.4) -> void:
	var out := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.07
	out.mesh = quad
	out.material_override = spark()
	out.amount = count
	out.lifetime = life
	out.one_shot = true
	out.explosiveness = 0.35
	out.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	out.emission_box_extents = Vector3(0.28, tall / 2.0, 0.28)
	out.direction = Vector3.UP
	out.spread = 30.0
	out.gravity = Vector3.ZERO
	out.initial_velocity_min = 0.05
	out.initial_velocity_max = 0.4
	out.color = Color(colour.r * 1.8, colour.g * 1.8, colour.b * 1.8)
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0.0))
	fade.add_point(Vector2(0.3, 1.0))
	fade.add_point(Vector2(1, 0.0))
	out.scale_amount_curve = fade
	out.position = at + Vector3(0, tall / 2.0, 0)
	add_child(out)
	out.emitting = true
	get_tree().create_timer(life * 2.0).timeout.connect(out.queue_free)
