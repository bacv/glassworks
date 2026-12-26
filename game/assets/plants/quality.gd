extends RefCounted

const LEVELS := {
	"low": {"scale": 0.6, "smooth": false, "grass": 0.35, "reach": 26.0, "near": 12.0, "mid": 22.0, "small": 22.0, "shafts": false, "rays": 8},
	"medium": {"scale": 0.77, "smooth": true, "grass": 0.65, "reach": 40.0, "near": 26.0, "mid": 28.0, "small": 35.0, "shafts": true, "rays": 12},
	"high": {"scale": 1.0, "smooth": true, "grass": 1.0, "reach": 55.0, "near": 45.0, "mid": 38.0, "small": 50.0, "shafts": true, "rays": 16},
}


static func apply(tree: SceneTree, level: String) -> void:
	var one: Dictionary = LEVELS[level]
	var view := tree.root
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = one.scale
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if one.smooth else Viewport.SCREEN_SPACE_AA_DISABLED
	for node in tree.get_nodes_in_group("grass"):
		node.set_density(one.grass)
		node.set_reach(one.reach)
	for node: GeometryInstance3D in tree.get_nodes_in_group("plant_near"):
		node.visibility_range_end = one.near
	for node: GeometryInstance3D in tree.get_nodes_in_group("plant_far"):
		node.visibility_range_begin = one.near
	for node: GeometryInstance3D in tree.get_nodes_in_group("plant_mid"):
		node.visibility_range_begin = one.near
		node.visibility_range_end = maxf(one.mid, one.near)
	for node in tree.get_nodes_in_group("forest"):
		node.set_mid(one.mid, one.near)
	for node: GeometryInstance3D in tree.get_nodes_in_group("plant_small"):
		node.visibility_range_end = one.small
	for node: Node3D in tree.get_nodes_in_group("shafts"):
		node.visible = one.shafts
	for node: MeshInstance3D in tree.get_nodes_in_group("rays"):
		node.mesh.surface_get_material(0).set_shader_parameter("steps", one.rays)
