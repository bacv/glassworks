extends Node3D

@export var tufts: Resource
@export var card: Mesh
@export var material: Material
@export var cell := 12.0
@export var reach := 50.0

var parts: Array[MultiMeshInstance3D] = []
var density := 1.0


func _ready() -> void:
	add_to_group("grass")
	var cells := {}
	var data: PackedFloat32Array = tufts.data
	for i in range(0, data.size(), 8):
		var key := Vector2i(floori(data[i] / cell), floori(data[i + 2] / cell))
		if not cells.has(key):
			cells[key] = PackedInt32Array()
		cells[key].append(i)
	for key: Vector2i in cells:
		var list: PackedInt32Array = cells[key]
		var centre := Vector3((key.x + 0.5) * cell, 0.0, (key.y + 0.5) * cell)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = card
		many.instance_count = list.size()
		for n in list.size():
			var i := list[n]
			var size := data[i + 4]
			var basis := Basis(Vector3.UP, data[i + 3]).scaled(Vector3(size, size, size))
			many.set_instance_transform(n, Transform3D(basis, Vector3(data[i], data[i + 1], data[i + 2]) - centre))
			many.set_instance_custom_data(n, Color(data[i + 5], data[i + 6], data[i + 7], size))
		var part := MultiMeshInstance3D.new()
		part.multimesh = many
		part.material_override = material
		part.position = centre
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.layers = 2
		part.extra_cull_margin = 0.5
		add_child(part)
		parts.append(part)
	set_density(density)
	set_reach(reach)


func set_density(share: float) -> void:
	density = share
	for part in parts:
		part.multimesh.visible_instance_count = int(part.multimesh.instance_count * share)


func set_reach(metres: float) -> void:
	reach = metres
	for part in parts:
		part.visibility_range_end = metres + cell
	if material is ShaderMaterial:
		material.set_shader_parameter("reach", metres)
