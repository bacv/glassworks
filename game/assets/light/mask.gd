extends Node

const LAYER := 2

var held: Array[DirectionalLight3D] = []


func _enter_tree() -> void:
	get_tree().node_added.connect(seen)
	for light in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		seen(light)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(seen)
	for light in held:
		if is_instance_valid(light):
			light.light_cull_mask |= LAYER
	held.clear()


func seen(node: Node) -> void:
	if node is DirectionalLight3D and node.light_cull_mask & LAYER:
		node.light_cull_mask &= ~LAYER
		held.append(node)
