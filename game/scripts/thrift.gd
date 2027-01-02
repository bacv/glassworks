class_name Thrift
extends Node

const SIDE := 16.0
const FEW := 400
const ASIDE := 2.0
const WHOLE := 400
const LEAST := 0.35
const SMALL := 1.6
const PIXELS := 250.0
const LEAST_FAR := 9.0
const CLEAR := ["panes", "glass"]
const PLAIN := "res://shaders/plain/"
const COPIED := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]

static var lamped := {}

var main: Node3D
var look: Look
var pieces: Array[MeshInstance3D] = []
var parts: Array[MeshInstance3D] = []
var swapped := {}
var blocker: OccluderInstance3D
var small := {}
var near := 1.0
var plainly := false
var lit := false


func _ready() -> void:
	look = main.look


func use(sparing: bool, plain: bool) -> void:
	if sparing and not blocker:
		block()
		for part: String in look.slots:
			var node: MeshInstance3D = look.find_child(part, true, false)
			if node and node.mesh and not part.ends_with("_glass"):
				cut(node)
	for node in parts:
		node.layers = 0 if sparing else 1
	for piece in pieces:
		piece.visible = sparing
	get_viewport().use_occlusion_culling = sparing
	if plain and swapped.is_empty():
		take_up(look.environment.sky.sky_material)
		for node: GeometryInstance3D in main.find_children("*", "GeometryInstance3D", true, false):
			gather(node)
	plainly = plain
	dress()


func dress() -> void:
	lit = main.player != null and main.player.lamp.visible
	for material: ShaderMaterial in swapped:
		var shader: Shader = swapped[material][0 if not plainly else (2 if lit else 1)]
		if material.shader != shader:
			material.shader = shader


func _process(_delta: float) -> void:
	if plainly and main.player and main.player.lamp.visible != lit:
		dress()


static func lamplit(shader: Shader) -> Shader:
	if not shader.code.contains("#ifdef LAMP"):
		return shader
	if not lamped.has(shader):
		var made := Shader.new()
		made.code = shader.code.replace("\n#include \"../", "\n#define LAMP\n#include \"res://shaders/")
		lamped[shader] = made
	return lamped[shader]


func thin(share: float) -> void:
	near = share
	if small.is_empty():
		return
	for id: int in small:
		var node: GeometryInstance3D = instance_from_id(id)
		if node:
			node.visibility_range_end = maxf(LEAST_FAR, small[id] * PIXELS * near)
			node.visibility_range_end_margin = node.visibility_range_end * 0.05


func find_small() -> void:
	var glows: Array = main.toys.glows.values()
	for node: MeshInstance3D in main.find_children("*", "MeshInstance3D", true, false):
		if node.visibility_range_end > 0.0 or not node.mesh or node.skin or pieces.has(node):
			continue
		var size := (node.global_basis * node.get_aabb().size).abs()
		var most := node.get_aabb().size * node.global_basis.get_scale()
		var long := maxf(size[size.max_axis_index()], maxf(most.x, maxf(most.y, most.z)))
		if long < SMALL:
			small[node.get_instance_id()] = long * (4.0 if node.material_override in glows else 1.0)
	thin(near)


func gather(node: GeometryInstance3D) -> void:
	var all: Array = [node.material_override]
	var mesh: Mesh = null
	if node is MeshInstance3D:
		mesh = node.mesh
	elif node is MultiMeshInstance3D and node.multimesh:
		mesh = node.multimesh.mesh
	if mesh:
		for i in mesh.get_surface_count():
			all.append(mesh.surface_get_material(i))
			if node is MeshInstance3D:
				all.append(node.get_surface_override_material(i))
	for material: Material in all:
		take_up(material)


func take_up(material: Material) -> void:
	if material is ShaderMaterial and material.shader and not swapped.has(material):
		var path: String = material.shader.resource_path
		var simple := PLAIN + path.get_file()
		if path.get_base_dir() == "res://shaders" and ResourceLoader.exists(simple):
			swapped[material] = [material.shader, load(simple), lamplit(load(simple))]


func block() -> void:
	var corners := PackedVector3Array()
	var order := PackedInt32Array()
	for node: MeshInstance3D in look.solids:
		var at := node.global_transform
		for i in node.mesh.get_surface_count():
			var kind: String = look.slots[String(node.name)].materials[i]
			if kind in CLEAR or kind in Look.LEAVES:
				continue
			var a := node.mesh.surface_get_arrays(i)
			var v: PackedVector3Array = at * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for t in range(0, idx.size(), 3):
				var p := v[idx[t]]
				var q := v[idx[t + 1]]
				var r := v[idx[t + 2]]
				if (q - p).cross(r - p).length() * 0.5 < LEAST:
					continue
				for corner: Vector3 in [p, q, r]:
					order.append(corners.size())
					corners.append(corner)
	var shape := ArrayOccluder3D.new()
	shape.set_arrays(corners, order)
	blocker = OccluderInstance3D.new()
	blocker.occluder = shape
	add_child(blocker)


func again(node: MeshInstance3D, surfaces: Array[int]) -> void:
	if not node in parts:
		return
	for piece in pieces.duplicate():
		if piece.get_parent() == node and piece.get_meta("surface") in surfaces:
			pieces.erase(piece)
			piece.queue_free()
	cut(node, surfaces)


func cut(node: MeshInstance3D, only: Array[int] = []) -> void:
	if not node in parts:
		parts.append(node)
	for i in node.mesh.get_surface_count():
		if only and not i in only:
			continue
		var a := node.mesh.surface_get_arrays(i)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var cells := {}
		if idx.size() / 3 <= WHOLE:
			cells[Vector3i.ZERO] = idx
		else:
			for t in range(0, idx.size(), 3):
				var cell := Vector3i(((v[idx[t]] + v[idx[t + 1]] + v[idx[t + 2]]) / 3.0 / SIDE).floor())
				if not cells.has(cell):
					cells[cell] = PackedInt32Array()
				cells[cell].append_array(idx.slice(t, t + 3))
			gather_crumbs(cells)
		for cell: Vector3i in cells:
			var piece := MeshInstance3D.new()
			piece.mesh = piece_of(a, cells[cell])
			piece.material_override = node.get_active_material(i)
			piece.cast_shadow = node.cast_shadow
			piece.set_meta("surface", i)
			piece.visible = get_viewport().use_occlusion_culling
			node.add_child(piece)
			pieces.append(piece)


func gather_crumbs(cells: Dictionary) -> void:
	var order := cells.keys()
	order.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return cells[a].size() < cells[b].size())
	for cell: Vector3i in order:
		if cells[cell].size() / 3 >= FEW:
			continue
		var best := Vector3i.MAX
		var least := 1000.0
		for other: Vector3i in cells:
			var far: float = Vector3(other - cell).length() + cells[other].size() * 0.00001
			if other != cell and far < least:
				least = far
				best = other
		if least < ASIDE:
			cells[best].append_array(cells[cell])
			cells.erase(cell)


func piece_of(a: Array, few: PackedInt32Array) -> ArrayMesh:
	var renamed := {}
	var order := PackedInt32Array()
	var from := PackedInt32Array()
	for one in few:
		if not renamed.has(one):
			renamed[one] = from.size()
			from.append(one)
		order.append(renamed[one])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for kind: int in COPIED:
		if a[kind] == null:
			continue
		var picked: Variant = a[kind].duplicate()
		picked.resize(from.size())
		for k in from.size():
			picked[k] = a[kind][from[k]]
		out[kind] = picked
	out[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh
