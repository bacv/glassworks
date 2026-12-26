extends MeshInstance3D

@export var hue := Color.WHITE


func _ready() -> void:
	var shade := hue.srgb_to_linear()
	set_instance_shader_parameter("hue", Vector3(shade.r, shade.g, shade.b))
