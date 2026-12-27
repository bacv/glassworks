class_name Shapes
extends RefCounted

const FILE := "res://world/shapes.bin"

const GRID := {Mesh.ARRAY_VERTEX: 8192.0, Mesh.ARRAY_NORMAL: 128.0, Mesh.ARRAY_COLOR: 256.0, Mesh.ARRAY_TEX_UV: 4096.0, Mesh.ARRAY_TEX_UV2: 32768.0}

static var kept := {}
static var ready := false
static var baking := false


static func open() -> void:
	if ready:
		return
	ready = true
	if baking or not FileAccess.file_exists(FILE):
		return
	var file := FileAccess.open_compressed(FILE, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file:
		kept = file.get_var()
		for part: String in kept.faces:
			var packed: Array = kept.faces[part]
			var corners: PackedVector3Array = packed[0]
			var order: PackedInt32Array = packed[1]
			var out := PackedVector3Array()
			out.resize(order.size())
			for i in order.size():
				out[i] = corners[order[i]]
			kept.faces[part] = out


static func close() -> void:
	kept = {}
	ready = false


static func arrays(node: MeshInstance3D, surface: int) -> Array:
	var stored: Dictionary = kept.get("arrays", {})
	var key := "%s/%d" % [node.name, surface]
	if stored.has(key):
		return stored[key].duplicate()
	var out := node.mesh.surface_get_arrays(surface)
	if baking:
		if not kept.has("arrays"):
			kept.arrays = {}
		if not kept.arrays.has(key):
			var slim := out.duplicate(true)
			slim[Mesh.ARRAY_TANGENT] = null
			for kind: int in GRID:
				if slim[kind] != null:
					slim[kind] = rounded(slim[kind], GRID[kind])
			kept.arrays[key] = slim
	return out


static func rounded(all: Variant, grid: float) -> Variant:
	for i in all.size():
		if all is PackedColorArray:
			var c: Color = all[i]
			all[i] = Color(roundf(c.r * grid) / grid, roundf(c.g * grid) / grid, roundf(c.b * grid) / grid, roundf(c.a * grid) / grid)
		else:
			all[i] = (all[i] * grid).round() / grid
	return all


static func collide(node: MeshInstance3D) -> void:
	var stored: Dictionary = kept.get("faces", {})
	if not stored.has(String(node.name)):
		node.create_trimesh_collision()
		return
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(stored[String(node.name)])
	var holder := CollisionShape3D.new()
	holder.shape = shape
	var body := StaticBody3D.new()
	body.name = "%s_col" % node.name
	body.add_child(holder)
	node.add_child(body)


static func renew(node: MeshInstance3D, made: ArrayMesh) -> void:
	if not baking and kept.get("faces", {}).has(String(node.name)):
		return
	for shape: CollisionShape3D in node.find_children("*", "CollisionShape3D", true, false):
		shape.shape = made.create_trimesh_shape()


static func bake(look: Look) -> int:
	kept.faces = {}
	for node: MeshInstance3D in look.solids:
		var where := {}
		var corners := PackedVector3Array()
		var order := PackedInt32Array()
		for p in rounded(node.mesh.get_faces(), GRID[Mesh.ARRAY_VERTEX]):
			if not where.has(p):
				where[p] = corners.size()
				corners.append(p)
			order.append(where[p])
		kept.faces[String(node.name)] = [corners, order]
	kept.source = FileAccess.get_md5("res://world/world.glb")
	var file := FileAccess.open_compressed(FILE, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	file.store_var(kept)
	file.close()
	return kept.arrays.size()
