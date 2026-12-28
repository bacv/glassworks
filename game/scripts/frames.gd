class_name Frames
extends Node

const LEAST := 4
const HALF := 0.075
const DEEP := 0.10
const ASIDE := 0.2
const NEAR := 1.5
const CHUNK := 60
const BARS := ["dark", "steel"]

var main: Node3D
var glass: Glass
var cut := {}
var links := {}
var holes := {}
var due := {}
var offered := {}


func _ready() -> void:
	glass = main.glass
	glass.gone.connect(func(id: int) -> void: due[id] = true)
	main.use.extra.append(offer)


func _physics_process(_delta: float) -> void:
	if due.is_empty():
		if links.size() < glass.parts.size() and Engine.get_physics_frames() % 40 == 0:
			linked(links.size())
		return
	var fresh := due.keys()
	due = {}
	var seen := {}
	for id: int in fresh:
		if seen.has(id):
			continue
		var group := cluster(id)
		for one: int in group:
			seen[one] = true
		if group.size() >= LEAST:
			open(group)


func edge_key(a: Vector3, b: Vector3) -> Array:
	var p := Vector3i((a * 50.0).round())
	var q := Vector3i((b * 50.0).round())
	return [p, q] if p < q else [q, p]


func corners(id: int) -> Array[Vector3]:
	var pane: Dictionary = glass.panes[id]
	var part: Dictionary = glass.parts[pane.part]
	var place: PackedVector3Array = part.arrays[Mesh.ARRAY_VERTEX]
	var out: Array[Vector3] = []
	for i in glass.around(pane.corners, place):
		out.append(part.node.global_transform * place[i])
	return out


func linked(which: int) -> Dictionary:
	if links.has(which):
		return links[which]
	var out := {}
	for id: int in glass.parts[which].own:
		var ring := corners(id)
		for k in ring.size():
			var key := edge_key(ring[k], ring[(k + 1) % ring.size()])
			if not out.has(key):
				out[key] = []
			out[key].append(id)
	links[which] = out
	return out


func cluster(id: int) -> Array[int]:
	var map := linked(glass.panes[id].part)
	var out: Array[int] = [id]
	var seen := {id: true}
	var at := 0
	while at < out.size():
		var ring := corners(out[at])
		at += 1
		for k in ring.size():
			for other: int in map[edge_key(ring[k], ring[(k + 1) % ring.size()])]:
				if not seen.has(other) and glass.broken.has(other) and absf(glass.panes[other].normal.dot(glass.panes[id].normal)) > 0.99:
					seen[other] = true
					out.append(other)
	return out


func clear(p: Vector3, n: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(p + n * 0.13, p - n * 0.13, 1 | Glass.LAYER)
	query.hit_back_faces = true
	return main.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func open(group: Array[int]) -> void:
	var boxes: Array[Dictionary] = []
	for id in group:
		var ring := corners(id)
		if ring.size() < 4:
			continue
		var n: Vector3 = glass.panes[id].normal
		var middle: Vector3 = glass.panes[id].middle
		for k in ring.size():
			var a := ring[k]
			var b := ring[(k + 1) % ring.size()]
			var key := edge_key(a, b)
			if cut.has(key):
				continue
			var along := (b - a).normalized()
			var out := along.cross(n).normalized()
			if out.dot((a + b) / 2.0 - middle) < 0.0:
				out = -out
			if not clear((a + b) / 2.0 + out * ASIDE, n):
				continue
			cut[key] = true
			boxes.append({"at": Transform3D(Basis(along, out, n), (a + b) / 2.0), "half": Vector3(a.distance_to(b) / 2.0 - 0.045, HALF, DEEP)})
		for k in ring.size():
			var along := (ring[(k + 1) % ring.size()] - ring[k]).normalized()
			var up := along.cross(n).normalized()
			var key := edge_key(ring[k], ring[k])
			if cut.has(key) or not [along + up, along - up, up - along, -up - along].all(func(way: Vector3) -> bool: return clear(ring[k] + way * ASIDE, n)):
				continue
			cut[key] = true
			boxes.append({"at": Transform3D(Basis(along, up, n), ring[k]), "half": Vector3(HALF, HALF, DEEP)})
	if group.size() >= LEAST and absf(glass.panes[group[0]].normal.y) < 0.3:
		for id in group:
			holes[id] = true
	if boxes.is_empty():
		return
	remove(boxes)
	glass.late[glass.panes[group[0]].part] = true
	if main.player:
		var at: Vector3 = boxes[0].at.origin
		if at.distance_to(main.player.global_position) < 60.0:
			main.ears.crash("hatch", at, 4.0)
			var points := PackedVector3Array()
			for one in boxes:
				points.append(one.at.origin)
			glass.spray(points, Vector3(0, -1.0, 0), Color(0.3, 0.3, 0.32), 24, 0.6)


func remove(boxes: Array[Dictionary]) -> void:
	var whole := AABB()
	for i in boxes.size():
		var one: AABB = boxes[i].at * AABB(-boxes[i].half, boxes[i].half * 2.0)
		whole = one if i == 0 else whole.merge(one)
	for node: MeshInstance3D in main.look.solids:
		if (node.global_transform * node.get_aabb()).intersects(whole):
			trim(node, boxes, node.global_transform.affine_inverse() * whole)


func trim(node: MeshInstance3D, boxes: Array[Dictionary], whole: AABB) -> void:
	var part := String(node.name)
	var made := ArrayMesh.new()
	var changed: Array[int] = []
	var all: Array = []
	var near: Array[Transform3D] = []
	for one in boxes:
		near.append(one.at.affine_inverse() * node.global_transform)
	for surface in node.mesh.get_surface_count():
		var arrays := node.mesh.surface_get_arrays(surface)
		all.append(arrays)
		if main.look.slots[part].materials[surface] not in BARS:
			continue
		var place: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		var pieces: Array = []
		for t in range(0, index.size(), 3):
			var a := place[index[t]]
			var b := place[index[t + 1]]
			var c := place[index[t + 2]]
			var low := a.min(b).min(c)
			var high := a.max(b).max(c)
			if low.x > whole.end.x or low.y > whole.end.y or low.z > whole.end.z or high.x < whole.position.x or high.y < whole.position.y or high.z < whole.position.z:
				kept.append(index[t])
				kept.append(index[t + 1])
				kept.append(index[t + 2])
				continue
			var left: Array = [[[index[t], index[t + 1], index[t + 2], 1.0, 0.0, 0.0, a], [index[t], index[t + 1], index[t + 2], 0.0, 1.0, 0.0, b], [index[t], index[t + 1], index[t + 2], 0.0, 0.0, 1.0, c]]]
			var touched := false
			for k in near.size():
				var next: Array = []
				for shape: Array in left:
					var got := outside(shape, near[k], boxes[k].half)
					touched = touched or got.size() != 1 or got[0] != shape
					next.append_array(got)
				left = next
			if touched:
				pieces.append_array(left)
			else:
				kept.append_array([index[t], index[t + 1], index[t + 2]])
		if kept.size() == index.size():
			continue
		for shape: Array in pieces:
			add(arrays, shape, kept)
		if kept.is_empty():
			kept.append_array([0, 0, 0])
		arrays[Mesh.ARRAY_INDEX] = kept
		changed.append(surface)
	if changed.is_empty():
		return
	var worn: Array = []
	var ends: PackedInt32Array = []
	var total := 0
	for surface in all.size():
		worn.append(node.get_surface_override_material(surface))
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all[surface])
		total += all[surface][Mesh.ARRAY_INDEX].size() / 3
		ends.append(total)
	node.mesh = made
	for i in worn.size():
		node.set_surface_override_material(i, worn[i])
	main.look.faces[part] = ends
	var faces := made.get_faces()
	for holder: CollisionShape3D in node.find_children("*", "CollisionShape3D", true, false):
		holder.shape.set_faces(faces)
	if main.thrift:
		main.thrift.again(node, changed)


func outside(shape: Array, near: Transform3D, half: Vector3) -> Array:
	var low := Vector3.INF
	var high := -Vector3.INF
	for corner: Array in shape:
		var p: Vector3 = near * corner[6]
		low = low.min(p)
		high = high.max(p)
	for axis in 3:
		if low[axis] >= half[axis] or high[axis] <= -half[axis]:
			return [shape]
	var out: Array = []
	var rest := shape
	for axis in 3:
		for side: float in [1.0, -1.0]:
			var inner: Array = []
			var outer: Array = []
			for k in rest.size():
				var a: Array = rest[k]
				var b: Array = rest[(k + 1) % rest.size()]
				var da: float = (near * (a[6] as Vector3))[axis] * side - half[axis]
				var db: float = (near * (b[6] as Vector3))[axis] * side - half[axis]
				(outer if da > 0.0 else inner).append(a)
				if da > 0.0 != (db > 0.0):
					var share := da / (da - db)
					var mid := [a[0], a[1], a[2], lerpf(a[3], b[3], share), lerpf(a[4], b[4], share), lerpf(a[5], b[5], share), (a[6] as Vector3).lerp(b[6], share)]
					inner.append(mid)
					outer.append(mid)
			if outer.size() > 2:
				out.append(outer)
			rest = inner
			if rest.size() < 3:
				return out
	return out


func add(arrays: Array, shape: Array, index: PackedInt32Array) -> void:
	var first: int = arrays[Mesh.ARRAY_VERTEX].size()
	for corner: Array in shape:
		for kind: int in Thrift.COPIED:
			if arrays[kind] == null:
				continue
			arrays[kind].append(arrays[kind][corner[0]] * corner[3] + arrays[kind][corner[1]] * corner[4] + arrays[kind][corner[2]] * corner[5])
		if arrays[Mesh.ARRAY_TANGENT] != null:
			for i in 4:
				arrays[Mesh.ARRAY_TANGENT].append(arrays[Mesh.ARRAY_TANGENT][corner[0] * 4 + i])
	for k in range(1, shape.size() - 1):
		index.append(first)
		index.append(first + k)
		index.append(first + k + 1)


func offer() -> Dictionary:
	var player: Player = main.player
	if player.state != "ground" or not player.grounded or holes.is_empty():
		return {}
	var way := path(player.global_position, -Basis(Vector3.UP, player.yaw).z)
	if way.is_empty():
		return {}
	return {"text": "Climb through the window", "do": player.pass_through.bind(way)}


func path(here: Vector3, ahead: Vector3) -> Array[Vector3]:
	var best := -1
	var least := NEAR
	var chest := here + Vector3(0, 1.1, 0)
	for id: int in holes:
		var middle: Vector3 = glass.panes[id].middle
		var flat := Vector2(middle.x - here.x, middle.z - here.z)
		if flat.length() > least or flat.length() < 0.1 or absf(middle.y - chest.y) > 1.8 or Vector2(ahead.x, ahead.z).dot(flat.normalized()) < 0.6:
			continue
		var score := flat.length() + absf(middle.y - chest.y) * 0.3
		if score < least:
			least = score
			best = id
	if best < 0:
		return []
	var pane: Dictionary = glass.panes[best]
	var n: Vector3 = pane.normal * signf(pane.normal.dot(here - pane.middle))
	n = Vector3(n.x, 0, n.z).normalized()
	var sill: float = pane.middle.y
	for p in corners(best):
		sill = minf(sill, p.y)
	var gap := Vector3(pane.middle.x, sill, pane.middle.z)
	var before := gap + n * 0.45
	if not main.player.cast(chest, Vector3(before.x, chest.y, before.z)).is_empty():
		return []
	for far: float in [0.6, 0.85, 1.1]:
		var beyond := gap - n * far + Vector3(0, 0.05, 0)
		var top := beyond + Vector3(0, 0.4, 0)
		if not main.player.cast(gap + Vector3(0, 0.45, 0), top).is_empty():
			return []
		var under: Dictionary = main.player.cast(top, top - Vector3(0, 2.6, 0))
		if not under.is_empty():
			beyond.y = under.position.y + 0.04
		else:
			beyond.y -= 0.6
		if fits(beyond):
			return [here, gap - Vector3(0, 0.05, 0), beyond]
	return []


func fits(spot: Vector3) -> bool:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.72 - Player.STEP
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = capsule
	room.transform = Transform3D(Basis(), spot + Vector3(0, Player.STEP + 0.02 + capsule.height / 2.0, 0))
	room.exclude = [main.player.get_rid()]
	return main.get_world_3d().direct_space_state.intersect_shape(room, 1).is_empty()


func history() -> Array:
	var out: Array = []
	var all := glass.broken.keys()
	for i in range(0, all.size(), CHUNK):
		out.append({"k": "panes", "n": i / CHUNK, "ids": all.slice(i, i + CHUNK), "old": true})
	return out


func hear(raw: Dictionary) -> void:
	var ids: Variant = raw.get("ids")
	if not ids is Array or ids.size() > CHUNK:
		return
	for id: Variant in ids:
		if (id is float or id is int) and is_finite(id):
			glass.smash(int(id), Vector3.ZERO, Vector3.ZERO, false)
