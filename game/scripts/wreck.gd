class_name Wreck
extends Node3D

const REACH := 1.9
const SEAT := 0.45
const FALL := 0.55
const HARD := 6.0

var main: Node3D
var chairs := {}
var broken := {}
var falling: Array[Dictionary] = []


func _ready() -> void:
	for item: Dictionary in main.hunt.world.items:
		if item.kind == "chair":
			var thing: Dictionary = main.hunt.by_id[item.id]
			var middle: Vector3 = (thing.low + thing.high) / 2.0
			chairs[item.id] = {"thing": thing, "box": AABB(thing.low, thing.high - thing.low), "seat": Vector3(middle.x, thing.low.y, middle.z), "yaw": 0.0, "pieces": []}
	for node: MeshInstance3D in main.look.find_children("*", "MeshInstance3D", true, false):
		if main.look.slots.has(String(node.name)):
			cut(node)
	for id: String in chairs:
		settle_seat(chairs[id])


func cut(node: MeshInstance3D) -> void:
	var part := String(node.name)
	var kinds: Array = main.look.slots[part].materials
	var whole: AABB = node.global_transform * node.get_aabb()
	var here: Array = chairs.keys().filter(func(id: String) -> bool: return whole.intersects(chairs[id].box))
	if here.is_empty() or not kinds.any(func(kind: String) -> bool: return kind in ["timber", "marks"]):
		return
	var made := ArrayMesh.new()
	var changed := false
	for surface in node.mesh.get_surface_count():
		var arrays: Array = node.mesh.surface_get_arrays(surface)
		if kinds[surface] in ["timber", "marks"] and take(node, surface, arrays, here):
			changed = true
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if not changed:
		return
	var worn: Array = range(node.mesh.get_surface_count()).map(func(i: int) -> Material: return node.get_surface_override_material(i))
	node.mesh = made
	for i in worn.size():
		node.set_surface_override_material(i, worn[i])
	if main.look.faces.has(part):
		var ends: PackedInt32Array = []
		var total := 0
		for i in made.get_surface_count():
			total += made.surface_get_array_index_len(i) / 3
			ends.append(total)
		main.look.faces[part] = ends
		for shape: CollisionShape3D in node.find_children("*", "CollisionShape3D", true, false):
			shape.shape = made.create_trimesh_shape()


func take(node: MeshInstance3D, surface: int, arrays: Array, here: Array) -> bool:
	var place: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var owner := {}
	for id: String in here:
		var box: AABB = (node.global_transform.affine_inverse() * chairs[id].box).grow(0.11)
		for i in place.size():
			if box.has_point(place[i]):
				owner[i] = id
	if owner.is_empty():
		return false
	var left := PackedInt32Array()
	var taken := {}
	var foreign := {}
	for t in range(0, index.size(), 3):
		var id: String = owner.get(index[t], "")
		if id and owner.get(index[t + 1], "") == id and owner.get(index[t + 2], "") == id:
			if not taken.has(id):
				taken[id] = PackedInt32Array()
			taken[id].append_array([index[t], index[t + 1], index[t + 2]])
		else:
			left.append_array([index[t], index[t + 1], index[t + 2]])
			for i in 3:
				if owner.has(index[t + i]):
					foreign[place[index[t + i]].snappedf(0.0005)] = true
	var found := false
	for id: String in taken:
		for group: PackedInt32Array in boards(taken[id], place):
			if Array(group).any(func(i: int) -> bool: return foreign.has(place[i].snappedf(0.0005))):
				left.append_array(group)
			else:
				found = true
				chairs[id].pieces.append(piece(node, surface, arrays, group))
	arrays[Mesh.ARRAY_INDEX] = left if left else PackedInt32Array([0, 0, 0])
	return found


func boards(index: PackedInt32Array, place: PackedVector3Array) -> Array:
	var root := {}
	var spot := {}
	for i in index:
		var key := place[i].snappedf(0.0005)
		if not spot.has(key):
			spot[key] = i
		root[i] = spot[key]
	var top := func(i: int) -> int:
		while root[i] != i:
			i = root[i]
		return i
	for t in range(0, index.size(), 3):
		var a: int = top.call(index[t])
		root[top.call(index[t + 1])] = a
		root[top.call(index[t + 2])] = a
	var groups := {}
	for t in range(0, index.size(), 3):
		var a: int = top.call(index[t])
		if not groups.has(a):
			groups[a] = PackedInt32Array()
		groups[a].append_array([index[t], index[t + 1], index[t + 2]])
	return groups.values()


func piece(node: MeshInstance3D, surface: int, arrays: Array, index: PackedInt32Array) -> Dictionary:
	var used := {}
	for i in index:
		used[i] = used.size() if not used.has(i) else used[i]
	var order := PackedInt32Array(used.keys())
	var place: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var box := AABB(place[order[0]], Vector3.ZERO)
	for i in order:
		box = box.expand(place[i])
	var middle := box.get_center()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
		if arrays[kind] == null:
			continue
		var kept: Variant = arrays[kind].duplicate()
		kept.resize(order.size())
		for i in order.size():
			kept[i] = arrays[kind][order[i]] - middle if kind == Mesh.ARRAY_VERTEX else arrays[kind][order[i]]
		out[kind] = kept
	var turned := PackedInt32Array()
	for i in index:
		turned.append(used[i])
	out[Mesh.ARRAY_INDEX] = turned
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	var show := MeshInstance3D.new()
	show.mesh = mesh
	show.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	show.material_override = node.get_surface_override_material(surface)
	show.position = node.global_transform * middle
	add_child(show)
	var mark: bool = main.look.slots[String(node.name)].materials[surface] == "marks"
	if not mark:
		show.create_trimesh_collision()
	return {"node": show, "size": box.size, "mark": mark}


func settle_seat(chair: Dictionary) -> void:
	var legs: Array = chair.pieces.filter(func(one: Dictionary) -> bool: return not one.mark)
	if legs:
		var box := AABB(legs[0].node.position, Vector3.ZERO)
		for one: Dictionary in legs:
			box = box.merge(AABB(one.node.position - one.size / 2.0, one.size))
		chair.box = box
		chair.seat = Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var back := Vector3.ZERO
	var most := 0.0
	for one: Dictionary in chair.pieces:
		if not one.mark and one.node.position.y > chair.box.position.y + SEAT + 0.12 and one.size.x * one.size.y * one.size.z > most:
			most = one.size.x * one.size.y * one.size.z
			back = one.node.position - chair.seat
	chair.yaw = atan2(-back.x, -back.z)


func of_body(node: Node) -> String:
	for id: String in chairs:
		for one: Dictionary in chairs[id].pieces:
			if one.node == node.get_parent():
				return id
	return ""


func aimed() -> String:
	var eye: Camera3D = main.player.camera
	var way := -eye.global_basis.z
	var best := ""
	var near := INF
	for id: String in chairs:
		var chair: Dictionary = chairs[id]
		if broken.has(id) or Vector2(chair.seat.x - main.player.global_position.x, chair.seat.z - main.player.global_position.z).length() > REACH or absf(chair.seat.y - main.player.global_position.y) > 1.2:
			continue
		var hit: Variant = chair.box.grow(0.08).intersects_ray(eye.global_position, way)
		var to: Vector3 = chair.seat + Vector3(0, SEAT, 0) - eye.global_position
		if (hit != null or way.angle_to(to) < 0.3) and to.length() < near:
			near = to.length()
			best = id
	return best


func vacant(id: String) -> bool:
	if not chairs.has(id) or broken.has(id):
		return false
	for one: Dictionary in main.crew.people.values():
		if one.body.global_position.distance_to(chairs[id].seat) < 0.35:
			return false
	return true


func smash(id: String, push: Vector3, mine: bool, loud := true) -> void:
	if not chairs.has(id) or broken.has(id):
		return
	broken[id] = true
	var chair: Dictionary = chairs[id]
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(id)
	push.y = 0.0
	push = push.normalized() if push.length() > 0.1 else Vector3.ZERO
	for one: Dictionary in chair.pieces:
		if one.mark:
			one.node.visible = false
			continue
		for body: Node in one.node.get_children():
			body.queue_free()
		var size: Vector3 = one.size
		var long := size.max_axis_index()
		var flat := size.min_axis_index()
		var from := Basis(axis(long), axis(flat).cross(axis(long)), axis(flat)).transposed()
		var turn := dice.randf() * TAU
		var to := Basis(Vector3(cos(turn), 0, sin(turn)), Vector3.UP.cross(Vector3(cos(turn), 0, sin(turn))), Vector3.UP)
		var off := Vector3(dice.randf_range(-0.34, 0.34), 0, dice.randf_range(-0.34, 0.34)) + push * dice.randf_range(0.0, 0.25)
		var end: Vector3 = chair.seat + off
		var wall: Dictionary = main.player.cast(chair.seat + Vector3(0, 0.3, 0), end + push * 0.1 + Vector3(0, 0.3, 0))
		if not wall.is_empty():
			end = chair.seat + off * 0.3
		end.y = chair.box.position.y + size[flat] / 2.0 + 0.004 + dice.randf() * 0.03
		falling.append({"node": one.node, "from": one.node.transform, "to": Transform3D(to * from, end), "time": 0.0, "lift": dice.randf_range(0.10, 0.45)})
	if not loud:
		fall(FALL)
	chair.thing.name = "Broken " + String(chair.thing.name).to_lower()
	chair.thing.high.y = chair.thing.low.y + 0.3
	chair.thing.low -= Vector3(0.2, 0, 0.2)
	chair.thing.high += Vector3(0.2, 0, 0.2)
	if main.player.seat == id:
		main.player.stand_up()
	if loud:
		main.ears.knock("wood", chair.seat + Vector3(0, 0.4, 0), 14.0)
		for i in 3:
			get_tree().create_timer(0.12 + 0.13 * i).timeout.connect(func() -> void: main.ears.knock("wood", chair.seat + Vector3(0, 0.1, 0), 5.0 - i))
	if mine:
		main.feats.count("chairs")
		main.stones.news.append({"k": "wreck", "id": id, "at": main.stones.cut(push)})


func axis(which: int) -> Vector3:
	return [Vector3.RIGHT, Vector3.UP, Vector3.BACK][which]


func fall(delta: float) -> void:
	for one in falling.duplicate():
		one.time += delta
		var t := clampf(one.time / FALL, 0.0, 1.0)
		var a: Transform3D = one.from
		var b: Transform3D = one.to
		var place := a.origin.lerp(b.origin, t)
		place.y = lerpf(a.origin.y, b.origin.y, t * t) + one.lift * 4.0 * t * (1.0 - t) * 0.5
		one.node.transform = Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.orthonormalized().get_rotation_quaternion(), t)), place)
		if t >= 1.0:
			falling.erase(one)


func _physics_process(delta: float) -> void:
	fall(delta)


func hear(raw: Dictionary) -> void:
	var push: Vector3 = main.stones.vector(raw.get("at"))
	if raw.get("id") is String:
		smash(raw.id, push if push.is_finite() else Vector3.ZERO, false, not raw.get("old", false) is bool or not raw.get("old", false))
