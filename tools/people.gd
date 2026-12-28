extends SceneTree

const TALL := {"Male": 1.80, "Female": 1.70}
const KINDS := {"Skin": 0, "Shirt": 1, "Material": 2, "Leather": 3, "Material.001": 4, "Material.002": 5, "Material.004": 6}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	for called: String in TALL:
		var document := FBXDocument.new()
		var state := FBXState.new()
		assert(document.append_from_file(args[0].path_join(called + ".fbx"), state) == OK)
		var scene := document.generate_scene(state)
		var old: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var meshes := scene.find_children("*", "MeshInstance3D", true, false)
		var low := INF
		var high := -INF
		for node: MeshInstance3D in meshes:
			if node.name == called:
				for surface in node.mesh.get_surface_count():
					for p: Vector3 in placed(node, old, surface)[0]:
						low = minf(low, p.y)
						high = maxf(high, p.y)
		var scale: float = TALL[called] / (high - low)
		var middle := old.get_bone_global_rest(old.find_bone("mixamorig_Hips")).origin
		var base := Vector3(middle.x, low, middle.z)
		var skeleton := Skeleton3D.new()
		skeleton.name = "Bones"
		for i in old.get_bone_count():
			skeleton.add_bone(old.get_bone_name(i).trim_prefix("mixamorig_"))
			var up := old.get_bone_parent(i)
			skeleton.set_bone_parent(i, up)
			var at := Transform3D(old.get_bone_global_rest(i).basis.orthonormalized(), (old.get_bone_global_rest(i).origin - base) * scale)
			at.origin = shaped(at.origin, called)
			skeleton.set_bone_rest(i, skeleton.get_bone_global_rest(up).affine_inverse() * at if up >= 0 else at)
		skeleton.reset_bone_poses()
		var skin := skeleton.create_skin_from_rest_transforms()
		for node: MeshInstance3D in meshes:
			var mesh := ArrayMesh.new()
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			var points := PackedVector3Array()
			var normals := PackedVector3Array()
			var kinds := PackedVector2Array()
			var flat := PackedVector2Array()
			var bones := PackedInt32Array()
			var weights := PackedFloat32Array()
			var order := PackedInt32Array()
			for surface in node.mesh.get_surface_count():
				var from := node.mesh.surface_get_arrays(surface)
				var moved := placed(node, old, surface)
				var start := points.size()
				var per: int = from[Mesh.ARRAY_WEIGHTS].size() / from[Mesh.ARRAY_VERTEX].size()
				var kind: int = KINDS[node.mesh.surface_get_material(surface).resource_name]
				for v in moved[0].size():
					var p := shaped((moved[0][v] - base) * scale, called)
					points.append(p)
					normals.append(moved[1][v])
					kinds.append(Vector2(kind, p.z))
					flat.append(Vector2(p.x, p.y))
					var best := []
					for w in per:
						best.append([from[Mesh.ARRAY_WEIGHTS][v * per + w], bone_of(node, old, from[Mesh.ARRAY_BONES][v * per + w])])
					best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
					var total: float = best[0][0] + best[1][0] + best[2][0] + best[3][0]
					for w in 4:
						weights.append(best[w][0] / total)
						bones.append(best[w][1])
				for index: int in from[Mesh.ARRAY_INDEX]:
					order.append(start + index)
			arrays[Mesh.ARRAY_VERTEX] = points
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_TEX_UV] = kinds
			arrays[Mesh.ARRAY_TEX_UV2] = flat
			arrays[Mesh.ARRAY_BONES] = bones
			arrays[Mesh.ARRAY_WEIGHTS] = weights
			arrays[Mesh.ARRAY_INDEX] = order
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var made := MeshInstance3D.new()
			made.name = "Figure" if node.name == called else String(node.name)
			made.mesh = mesh
			made.skin = skin
			skeleton.add_child(made)
			made.owner = skeleton
			made.skeleton = NodePath("..")
		var pack := PackedScene.new()
		assert(pack.pack(skeleton) == OK)
		var path := args[1].path_join({"Male": "man.scn", "Female": "woman.scn"}[called])
		assert(ResourceSaver.save(pack, path, ResourceSaver.FLAG_COMPRESS) == OK)
		print("PEOPLE %s scale %.4f hips %.3f parts %d" % [path.get_file(), scale, skeleton.get_bone_global_rest(0).origin.y, meshes.size()])
	quit()


func shaped(p: Vector3, called: String) -> Vector3:
	if called != "Female":
		return p
	var high := smoothstep(1.12, 1.28, p.y)
	p.x -= signf(p.x) * 0.022 * high * smoothstep(0.045, 0.15, absf(p.x))
	var wide := smoothstep(0.60, 0.86, p.y) * (1.0 - smoothstep(0.94, 1.09, p.y))
	p.x *= 1.0 + 0.17 * wide
	p.z *= 1.0 + (0.14 if p.z < 0.0 else 0.02) * wide
	return p


func bone_of(node: MeshInstance3D, skeleton: Skeleton3D, bind: int) -> int:
	var bone := node.skin.get_bind_bone(bind)
	return bone if bone >= 0 else skeleton.find_bone(node.skin.get_bind_name(bind))


func placed(node: MeshInstance3D, skeleton: Skeleton3D, surface: int) -> Array:
	var from := node.mesh.surface_get_arrays(surface)
	var per: int = from[Mesh.ARRAY_WEIGHTS].size() / from[Mesh.ARRAY_VERTEX].size()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for v in from[Mesh.ARRAY_VERTEX].size():
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		for w in per:
			var share: float = from[Mesh.ARRAY_WEIGHTS][v * per + w]
			if share > 0.0:
				var bind: int = from[Mesh.ARRAY_BONES][v * per + w]
				var at := skeleton.get_bone_global_rest(bone_of(node, skeleton, bind)) * node.skin.get_bind_pose(bind)
				p += at * from[Mesh.ARRAY_VERTEX][v] * share
				n += at.basis * from[Mesh.ARRAY_NORMAL][v] * share
		points.append(p)
		normals.append(n.normalized())
	return [points, normals]
