class_name Shapes
extends RefCounted

const FILE := "res://world/shapes.bin"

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
			kept.arrays[key] = out.duplicate(true)
	return out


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
		kept.faces[String(node.name)] = node.mesh.get_faces()
	kept.source = FileAccess.get_md5("res://world/world.glb")
	var file := FileAccess.open_compressed(FILE, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	file.store_var(kept)
	file.close()
	return kept.arrays.size()
