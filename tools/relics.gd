extends SceneTree

const SIDE := 512
const PICTURES := "res://relics/"


func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(PICTURES)
	for called in DirAccess.get_directories_at(from):
		var file := from.path_join(called).path_join(called + ".gltf")
		if not FileAccess.file_exists(file):
			continue
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
		var blobs: Array[PackedByteArray] = []
		for one: Dictionary in raw.buffers:
			blobs.append(FileAccess.get_file_as_bytes(from.path_join(called).path_join(one.uri)))
		var out := {}
		var total := 0
		for node: Dictionary in raw.nodes:
			if not node.has("mesh"):
				continue
			var mesh := ArrayMesh.new()
			for part: Dictionary in raw.meshes[int(node.mesh)].primitives:
				var arrays := []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = vectors(raw, blobs, int(part.attributes.POSITION))
				arrays[Mesh.ARRAY_NORMAL] = vectors(raw, blobs, int(part.attributes.NORMAL))
				arrays[Mesh.ARRAY_TEX_UV] = pairs(raw, blobs, int(part.attributes.TEXCOORD_0))
				var order := numbers(raw, blobs, int(part.indices))
				for i in range(0, order.size(), 3):
					var keep := order[i]
					order[i] = order[i + 1]
					order[i + 1] = keep
				arrays[Mesh.ARRAY_INDEX] = order
				total += order.size() / 3
				var tool := SurfaceTool.new()
				tool.create_from_arrays(arrays)
				mesh = tool.commit(mesh, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
				mesh.surface_set_name(mesh.get_surface_count() - 1, picture(raw, from.path_join(called), int(part.get("material", 0))))
			var at: Array = node.get("translation", [0, 0, 0])
			var turn: Array = node.get("rotation", [0, 0, 0, 1])
			var grown: Array = node.get("scale", [1, 1, 1])
			var basis := Basis(Quaternion(turn[0], turn[1], turn[2], turn[3])).scaled_local(Vector3(grown[0], grown[1], grown[2]))
			out[String(node.name).trim_prefix(called).trim_prefix("_")] = [Transform3D(basis, Vector3(at[0], at[1], at[2])), mesh]
		var box := Resource.new()
		box.set_meta("parts", out)
		ResourceSaver.save(box, PICTURES + called + ".res", ResourceSaver.FLAG_COMPRESS)
		print("%s: %d triangles, %s, %d KB" % [called, total, out.keys(), FileAccess.get_file_as_bytes(PICTURES + called + ".res").size() / 1024])
	for file in DirAccess.get_files_at(from.path_join("tex")):
		shrink(from.path_join("tex").path_join(file), file.get_basename())
	quit()


func picture(raw: Dictionary, from: String, which: int) -> String:
	var skin: Dictionary = raw.materials[which]
	var uri := ""
	if skin.get("pbrMetallicRoughness", {}).has("baseColorTexture"):
		uri = raw.images[int(raw.textures[int(skin.pbrMetallicRoughness.baseColorTexture.index)].source)].uri
	if uri.is_empty() or not FileAccess.file_exists(from.path_join(uri)):
		return ""
	var called := uri.get_file().get_basename().trim_suffix("_1k").trim_suffix("_diff")
	shrink(from.path_join(uri), called)
	return called


func shrink(file: String, called: String) -> void:
	if FileAccess.file_exists(PICTURES + called + ".webp"):
		return
	var image := Image.load_from_file(file)
	image.convert(Image.FORMAT_RGB8)
	image.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)
	image.save_webp(PICTURES + called + ".webp", true, 0.82)


func bytes(raw: Dictionary, blobs: Array[PackedByteArray], which: int, wide: int) -> Array:
	var way: Dictionary = raw.accessors[which]
	var view: Dictionary = raw.bufferViews[int(way.bufferView)]
	var start := int(view.get("byteOffset", 0)) + int(way.get("byteOffset", 0))
	return [blobs[int(view.buffer)], start, int(view.get("byteStride", wide)), int(way["count"]), int(way.componentType)]


func vectors(raw: Dictionary, blobs: Array[PackedByteArray], which: int) -> PackedVector3Array:
	var b := bytes(raw, blobs, which, 12)
	var out := PackedVector3Array()
	for i in b[3]:
		var at: int = b[1] + i * b[2]
		out.append(Vector3(b[0].decode_float(at), b[0].decode_float(at + 4), b[0].decode_float(at + 8)))
	return out


func pairs(raw: Dictionary, blobs: Array[PackedByteArray], which: int) -> PackedVector2Array:
	var b := bytes(raw, blobs, which, 8)
	var out := PackedVector2Array()
	for i in b[3]:
		var at: int = b[1] + i * b[2]
		out.append(Vector2(b[0].decode_float(at), b[0].decode_float(at + 4)))
	return out


func numbers(raw: Dictionary, blobs: Array[PackedByteArray], which: int) -> PackedInt32Array:
	var wide: int = {5121: 1, 5123: 2, 5125: 4}[int(raw.accessors[which].componentType)]
	var b := bytes(raw, blobs, which, wide)
	var out := PackedInt32Array()
	for i in b[3]:
		var at: int = b[1] + i * b[2]
		out.append(b[0].decode_u8(at) if wide == 1 else (b[0].decode_u16(at) if wide == 2 else b[0].decode_u32(at)))
	return out
