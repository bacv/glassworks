class_name Bottles
extends Node3D

const REACH := 1.9
const LARGEST := 0.42
const CELL := 1.0
const NEXT := 0.42
const MOST := 9
const LOOSE := 5000
const SPEED := 13.0

var main: Node3D
var all := {}
var groups: Array[Dictionary] = []
var cells := {}
var flying: Array[Dictionary] = []
var carried := {}
var missed := {}
var held := -1
var hand: MeshInstance3D
var near := -1
var material: ShaderMaterial
var stale := {}


func _ready() -> void:
	material = main.look.make_material("", "glass")
	var nodes: Array = main.look.find_children("*", "MeshInstance3D", true, false).filter(func(one: MeshInstance3D) -> bool: return main.look.slots.has(String(one.name)))
	nodes.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
	for node: MeshInstance3D in nodes:
		collect(node)
	for which in groups.size():
		rebuild(which)


func collect(node: MeshInstance3D) -> void:
	var part := String(node.name)
	var kinds: Array = main.look.slots[part].materials
	if not kinds.any(func(kind: String) -> bool: return kind == "glass" or kind == "steel" and part == "props"):
		return
	var made := ArrayMesh.new()
	var changed := false
	for surface in node.mesh.get_surface_count():
		var arrays: Array = Shapes.arrays(node, surface)
		if kinds[surface] == "glass" or kinds[surface] == "steel" and part == "props":
			changed = take_out(node, arrays, kinds[surface] == "glass") or changed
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
		Shapes.renew(node, made)


func take_out(node: MeshInstance3D, arrays: Array, pure: bool) -> bool:
	var place: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var root := PackedInt32Array()
	root.resize(place.size())
	var spot := {}
	for i in place.size():
		var key := place[i].snappedf(0.0005)
		if not spot.has(key):
			spot[key] = i
		root[i] = spot[key]
	for t in range(0, index.size(), 3):
		var a := index[t]
		while root[a] != a:
			root[a] = root[root[a]]
			a = root[a]
		for k in 2:
			var b := index[t + 1 + k]
			while root[b] != b:
				root[b] = root[root[b]]
				b = root[b]
			root[b] = a
	var sets := {}
	for t in range(0, index.size(), 3):
		var a := index[t]
		while root[a] != a:
			a = root[a]
		if not sets.has(a):
			sets[a] = PackedInt32Array()
		sets[a].append_array([index[t], index[t + 1], index[t + 2]])
	var group := {"arrays": arrays.duplicate(), "index": {}, "node": null, "at": node.global_transform}
	var left := PackedInt32Array()
	for a: int in sets:
		var tri: PackedInt32Array = sets[a]
		var box := AABB(place[tri[0]], Vector3.ZERO)
		for i in tri:
			box = box.expand(place[i])
		var size := box.size
		var tall: float = size[size.max_axis_index()]
		var thin: float = size[size.min_axis_index()]
		if tri.size() < 108 or tall < 0.12 or tall > 0.8 or thin < 0.05 or not pure and (tri.size() != 132 or tall > 0.42):
			left.append_array(tri)
			continue
		var id := all.size()
		group.index[id] = tri
		var world: AABB = node.global_transform * box
		all[id] = {"group": groups.size(), "tri": tri, "box": world, "state": "whole", "tall": tall, "tint": arrays[Mesh.ARRAY_COLOR][tri[0]] if arrays[Mesh.ARRAY_COLOR] else Color(0.3, 0.5, 0.4)}
		note(id)
	if group.index.is_empty():
		return false
	for kind in Mesh.ARRAY_MAX:
		if not kind in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
			group.arrays[kind] = null
	groups.append(group)
	arrays[Mesh.ARRAY_INDEX] = left if left else PackedInt32Array([0, 0, 0])
	return true


func cell(p: Vector3) -> Vector3i:
	return Vector3i((p / CELL).floor())


func note(id: int) -> void:
	var key := cell(all[id].box.get_center())
	if not cells.has(key):
		cells[key] = []
	cells[key].append(id)


func forget(id: int) -> void:
	var key := cell(all[id].box.get_center())
	if cells.has(key):
		cells[key].erase(id)


func around(p: Vector3, wide := 1) -> Array:
	var out: Array = []
	var here := cell(p)
	for x in range(-wide, wide + 1):
		for y in range(-wide, wide + 1):
			for z in range(-wide, wide + 1):
				out.append_array(cells.get(here + Vector3i(x, y, z), []))
	return out


func rebuild(which: int) -> void:
	var group: Dictionary = groups[which]
	if not group.node:
		group.node = MeshInstance3D.new()
		group.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.node.material_override = material
		group.node.transform = group.at
		add_child(group.node)
	var index := PackedInt32Array()
	for tri: PackedInt32Array in group.index.values():
		index.append_array(tri)
	if index.is_empty():
		group.node.mesh = null
		return
	var out: Array = group.arrays.duplicate()
	out[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	group.node.mesh = mesh


func corners(id: int) -> PackedVector3Array:
	var one: Dictionary = all[id]
	var out := PackedVector3Array()
	var group: Dictionary = groups[one.group]
	for i: int in one.tri:
		out.append(group.at * group.arrays[Mesh.ARRAY_VERTEX][i])
	return out


func single(id: int) -> ArrayMesh:
	var one: Dictionary = all[id]
	if one.has("mesh"):
		return one.mesh
	var group: Dictionary = groups[one.group]
	var place := corners(id)
	var box := AABB(place[0], Vector3.ZERO)
	for p in place:
		box = box.expand(p)
	var axis := box.size.max_axis_index()
	var middle := box.get_center()
	var low := 0.0
	var high := 0.0
	for p in place:
		var away := p - middle
		var along := away[axis]
		away[axis] = 0.0
		if along < 0.0:
			low = maxf(low, away.length())
		else:
			high = maxf(high, away.length())
	var up := Vector3.ZERO
	up[axis] = -1.0 if high > low + 0.005 else 1.0
	var side := Vector3.RIGHT if axis != 0 else Vector3.BACK
	var turn := Basis(side, up, side.cross(up)).transposed()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in one.tri.size():
		var i: int = one.tri[k]
		tool.set_color(group.arrays[Mesh.ARRAY_COLOR][i])
		tool.set_uv(group.arrays[Mesh.ARRAY_TEX_UV][i])
		tool.set_normal(turn * (group.at.basis * group.arrays[Mesh.ARRAY_NORMAL][i]))
		tool.add_vertex(turn * (place[k] - middle) + Vector3(0, box.size[axis] / 2.0, 0))
	one.mesh = tool.commit()
	return one.mesh


func add_loose(number: int, at: Vector3) -> void:
	var id := LOOSE + number
	if all.has(id):
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color([Color(0.16, 0.42, 0.24), Color(0.42, 0.26, 0.10), Color(0.5, 0.62, 0.56)][number % 3])
	var rings := [[0.0, 0.0], [0.040, 0.0], [0.042, 0.17], [0.017, 0.23], [0.017, 0.29], [0.0, 0.29]]
	for k in rings.size() - 1:
		for i in 10:
			var a := i * TAU / 10.0
			var b := (i + 1) * TAU / 10.0
			var p := func(ring: Array, turn: float) -> Vector3: return Vector3(cos(turn) * ring[0], ring[1], sin(turn) * ring[0])
			var four: Array = [p.call(rings[k], a), p.call(rings[k + 1], a), p.call(rings[k + 1], b), p.call(rings[k], b)]
			for v: Vector3 in [four[0], four[1], four[2], four[0], four[2], four[3]]:
				tool.set_normal(Vector3(v.x, 0.012 if k > 2 else 0.0, v.z).normalized() if Vector2(v.x, v.z).length() > 0.001 else (Vector3.DOWN if k == 0 else Vector3.UP))
				tool.set_uv(Vector2(a, v.y))
				tool.add_vertex(v)
	all[id] = {"group": -1, "tall": 0.29, "tint": [Color(0.16, 0.42, 0.24), Color(0.42, 0.26, 0.10), Color(0.5, 0.62, 0.56)][number % 3], "mesh": tool.commit(), "box": AABB(at, Vector3.ZERO), "state": "gone"}
	if not missed.has(id):
		stand(id, at)


func strike(from: Vector3, to: Vector3) -> Dictionary:
	var best := {}
	var least := INF
	var tried := {}
	var steps := int(ceilf(from.distance_to(to) / CELL)) + 1
	for step in steps + 1:
		var p := from.lerp(to, step / float(steps))
		if tried.has(cell(p)):
			continue
		tried[cell(p)] = true
		for id: int in around(p):
			var hit: Variant = all[id].box.grow(0.03).intersects_segment(from, to)
			if hit != null and from.distance_to(hit) < least:
				least = from.distance_to(hit)
				best = {"id": id, "at": hit}
	return best


func shatter(id: int, at: Vector3, push: Vector3, mine: bool) -> void:
	if mine:
		main.feats.broke()
		main.stones.news.append({"k": "bottle", "do": "hit", "id": id, "at": main.stones.cut(at), "speed": main.stones.cut(push)})
	if not all.has(id) or not all[id].state in ["whole", "set"]:
		return
	var middle: Vector3 = all[id].box.get_center()
	smash(id, push)
	var wait := 0.0
	var count := 0
	var others: Array = around(middle)
	others.sort()
	for other: int in others:
		var far: float = all[other].box.get_center().distance_to(middle)
		if other == id or far > NEXT or count >= MOST or absi(hash(id * 7919 + other)) % 100 > 95 - far * 130.0:
			continue
		count += 1
		wait += randf_range(0.02, 0.09)
		get_tree().create_timer(wait).timeout.connect(smash.bind(other, push * 0.35))


func smash(id: int, push: Vector3, loud := true) -> void:
	if not all.has(id):
		missed[id] = true
		return
	var one: Dictionary = all[id]
	if not one.state in ["whole", "set"]:
		return
	var points: PackedVector3Array = corners(id) if one.state == "whole" else loose_points(one)
	var tilt: float = one.box.size.y / one.tall
	remove(id)
	one.state = "broken"
	if one.group >= 0 and tilt > 0.9 and not one.has("moved"):
		stump(id)
	if loud:
		burst(points, push, one.tint, one.box.get_center(), one.tall)


func loose_points(one: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in one.mesh.get_faces():
		out.append(one.node.transform * p)
	return out


func burst(points: PackedVector3Array, push: Vector3, tint: Color, at: Vector3, tall: float) -> void:
	main.feats.glass()
	main.birds.scare(at, Birds.LOUD, false)
	main.glass.spray(points, push, tint, int(clampf(10 + tall * 40.0, 14, 36)), tall)
	main.ears.crash("bottle%d" % randi_range(0, 3), at, 3.0 + tall * 6.0)


func stump(id: int) -> void:
	var one: Dictionary = all[id]
	var group: Dictionary = groups[one.group]
	var arrays: Array = group.arrays
	var up: Vector3 = group.at.basis.inverse() * Vector3.UP
	var foot: Vector3 = group.at.affine_inverse() * Vector3(one.box.get_center().x, one.box.position.y, one.box.get_center().z)
	var wide: float = minf(one.box.size.x, one.box.size.z) / 2.0
	var dice := RandomNumberGenerator.new()
	dice.seed = id
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var place: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var tri := PackedInt32Array()
	var heights: Array = range(8).map(func(_i: int) -> float: return dice.randf_range(0.04, 0.34) * one.tall)
	for i in 8:
		var a := side.rotated(up, i * TAU / 8.0) * wide
		var b := side.rotated(up, (i + 1) * TAU / 8.0) * wide
		var base := place.size()
		for p: Vector3 in [foot, foot + a, foot + b, foot + a + up * heights[i], foot + b + up * heights[(i + 1) % 8] * dice.randf_range(0.5, 1.0)]:
			place.append(p)
			normals.append((a + b).normalized())
			uvs.append(Vector2(i, 0))
			colours.append(one.tint)
		for face: Array in [[1, 2, 4], [1, 4, 3], [0, 1, 2]]:
			tri.append_array([base + face[0], base + face[1], base + face[2], base + face[0], base + face[2], base + face[1]])
	arrays[Mesh.ARRAY_VERTEX] = place
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colours
	group.index[id] = tri
	stale[one.group] = true


func make_room(at: Vector3, wide: float) -> void:
	for id: int in around(at):
		var middle: Vector3 = all[id].box.get_center()
		if all[id].state == "whole" and Vector2(middle.x - at.x, middle.z - at.z).length() < wide and absf(middle.y - at.y) < 0.6:
			remove(id)
			all[id].cleared = true


func remove(id: int) -> void:
	var one: Dictionary = all[id]
	if one.state == "whole":
		if one.group >= 0:
			single(id)
			groups[one.group].index.erase(id)
			stale[one.group] = true
		forget(id)
	elif one.state == "set":
		one.node.queue_free()
		one.erase("node")
		forget(id)
	one.state = "gone"


func show_one(id: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = single(id)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func stand(id: int, at: Vector3) -> void:
	var one: Dictionary = all[id]
	remove(id)
	one.node = show_one(id)
	one.node.position = at
	add_child(one.node)
	one.box = AABB(at, Vector3.ZERO).merge(one.node.transform * one.node.mesh.get_aabb())
	one.state = "set"
	one.moved = true
	note(id)


func aimed() -> int:
	var eye: Camera3D = main.player.camera
	var chest: Vector3 = main.player.global_position + Vector3(0, 1.1, 0)
	var ahead := -eye.global_basis.z
	var best := -1
	var least := 0.09
	for id: int in around(chest + ahead * 0.6, 2):
		var one: Dictionary = all[id]
		if one.tall > LARGEST:
			continue
		var middle: Vector3 = one.box.get_center()
		if middle.distance_to(chest) > REACH:
			continue
		var angle := ahead.angle_to(middle - eye.global_position)
		if angle < least:
			least = angle
			best = id
	if best >= 0:
		var middle: Vector3 = all[best].box.get_center()
		var wall: Dictionary = main.player.cast(chest, middle)
		if not wall.is_empty() and wall.position.distance_to(middle) > 0.25:
			return -1
	return best


func take(id: int) -> void:
	if not all.has(id) or not all[id].state in ["whole", "set"]:
		return
	put_down()
	if main.paint.held >= 0:
		main.paint.hold(-1)
	remove(id)
	held = id
	hand = show_one(id)
	main.player.body.give(hand)
	hand.position += Vector3(0, 0.02, -0.06)
	main.ears.at("shard%d" % randi_range(0, 3), main.player.global_position + Vector3(0, 1, 0), -16.0)
	main.stones.news.append({"k": "bottle", "do": "take", "id": id})
	main.lessons.did("bottle")


func empty_hand() -> int:
	var id := held
	held = -1
	if hand:
		hand.queue_free()
		hand = null
	return id


func put_down() -> void:
	if held < 0:
		return
	var id := empty_hand()
	var eye: Camera3D = main.player.camera
	var ahead := -eye.global_basis.z
	var chest: Vector3 = main.player.global_position + Vector3(0, 1.1, 0)
	var spot: Vector3 = main.player.global_position + Vector3(ahead.x, 0, ahead.z).normalized() * 0.5
	var seen: Dictionary = main.player.cast(eye.global_position + ahead * main.player.reach, eye.global_position + ahead * (main.player.reach + 2.5))
	if not seen.is_empty() and seen.normal.y > 0.7 and seen.position.distance_to(chest) < 2.2:
		spot = seen.position
	else:
		var floor_hit: Dictionary = main.player.cast(spot + Vector3(0, 1.0, 0), spot - Vector3(0, 1.5, 0))
		spot = floor_hit.position if not floor_hit.is_empty() else main.player.global_position
	stand(id, spot)
	main.ears.at("shard%d" % randi_range(0, 3), spot, -14.0)
	main.stones.news.append({"k": "bottle", "do": "set", "id": id, "at": main.stones.cut(spot)})


func throw_held() -> void:
	var id := empty_hand()
	if id < 0:
		return
	main.feats.count("bottles")
	var camera: Camera3D = main.player.camera
	var ahead := -camera.global_basis.z
	var from: Vector3 = main.player.global_position + Vector3(0, 1.5, 0) + ahead * 0.35
	var goal: Vector3 = main.stones.goal_ahead(ahead)
	main.player.body.rotation.y = atan2(ahead.x, ahead.z)
	var way := goal - from
	var speed := way.normalized() * SPEED + Vector3(0, 4.9 * minf(way.length() / SPEED, 1.2), 0)
	main.player.body.gesture("throw", 1.6)
	launch(id, from, speed, true)


func launch(id: int, from: Vector3, speed: Vector3, mine: bool) -> void:
	var node := show_one(id)
	node.position = from
	add_child(node)
	flying.append({"id": id, "node": node, "at": from, "speed": speed, "mine": mine, "age": 0.0})
	main.ears.at("throw", from, -6.0)
	if mine:
		main.stones.news.append({"k": "bottle", "do": "throw", "id": id, "at": main.stones.cut(from), "speed": main.stones.cut(speed)})


func _physics_process(delta: float) -> void:
	near = aimed() if not main.player.inspecting and held < 0 and not main.player.state in ["mantle", "ladder", "hang", "vault"] else -1
	for one in flying.duplicate():
		one.age += delta
		one.speed.y -= 9.8 * delta
		var next: Vector3 = one.at + one.speed * delta
		var wall: Dictionary = main.player.cast(one.at, next)
		var end: Vector3 = wall.position if not wall.is_empty() else next
		var pane: Dictionary = main.glass.strike(one.at, end)
		var other := strike(one.at, end)
		if other and (pane.is_empty() or one.at.distance_to(other.at) < one.at.distance_to(pane.at)):
			shatter(other.id, other.at, one.speed, one.mine)
			crash(one, other.at)
		elif not pane.is_empty():
			if one.mine:
				main.feats.broke()
			main.glass.shatter(pane.id, pane.at, one.speed)
			if one.mine:
				main.stones.news.append({"k": "pane", "id": pane.id, "at": main.stones.cut(pane.at), "speed": main.stones.cut(one.speed)})
			crash(one, pane.at)
		elif not wall.is_empty():
			crash(one, wall.position + wall.normal * 0.05, wall.normal)
		elif one.age > 8.0:
			one.node.queue_free()
			flying.erase(one)
		else:
			one.at = next
			one.node.position = next
			one.node.rotate_object_local(Vector3.RIGHT, delta * 11.0)
	for which: int in stale:
		rebuild(which)
	stale.clear()


func crash(one: Dictionary, at: Vector3, normal := Vector3.ZERO) -> void:
	var points := PackedVector3Array()
	for p: Vector3 in one.node.mesh.get_faces():
		points.append(at + (one.node.transform.basis * p) * 0.7)
	var push: Vector3 = one.speed.bounce(normal) * 0.5 if normal else one.speed * 0.5
	if one.mine:
		main.feats.broke()
	burst(points, push, all[one.id].tint, at, all[one.id].tall)
	all[one.id].state = "broken"
	all[one.id].moved = true
	one.node.queue_free()
	flying.erase(one)


func hear(raw: Dictionary, from: String) -> void:
	if raw.get("do") == "lost":
		var list: Variant = raw.get("ids")
		if list is Array and list.size() <= 200:
			for id: Variant in list:
				if (id is float or id is int) and is_finite(id):
					if raw.get("how") == "gone" and all.has(int(id)):
						remove(int(id))
						all[int(id)].moved = true
					else:
						smash(int(id), Vector3.ZERO, false)
		return
	if not (raw.get("id") is float or raw.get("id") is int) or not is_finite(raw.id):
		return
	var id := int(raw.id)
	var at: Vector3 = main.stones.vector(raw.get("at", [0, 0, 0]))
	var speed: Vector3 = main.stones.vector(raw.get("speed", [0, 0, 0]))
	if not at.is_finite() or not speed.is_finite() or at.length() > 1000.0 or speed.length() > 40.0:
		return
	if not all.has(id):
		if id >= LOOSE and id < LOOSE + 50 and raw.get("do") in ["take", "hit", "throw"]:
			missed[id] = true
		return
	match raw.get("do"):
		"take":
			if id == held:
				empty_hand()
			remove(id)
			show_held(from, id)
		"set":
			show_held(from, -1)
			if all[id].state != "broken":
				stand(id, at)
		"throw":
			show_held(from, -1)
			if all[id].state == "broken" or flying.size() > 20:
				return
			if id == held:
				empty_hand()
			remove(id)
			launch(id, at, speed, false)
		"hit":
			if all[id].box.get_center().distance_to(at) < 3.0:
				shatter(id, at, speed, false)


func show_held(who: String, id: int) -> void:
	if is_instance_valid(carried.get(who)):
		carried[who].queue_free()
	carried.erase(who)
	if id >= 0 and main.crew.people.has(who):
		carried[who] = show_one(id)
		main.crew.people[who].body.give(carried[who])
		carried[who].position += Vector3(0, 0.02, -0.06)


func history() -> Array:
	var out: Array = []
	var lists := {"broken": [], "gone": []}
	for id: int in all:
		var one: Dictionary = all[id]
		if one.state in ["broken", "gone"] and id != held and not one.has("cleared"):
			lists["gone" if one.state == "gone" or one.has("moved") else "broken"].append(id)
		elif one.state == "set" and id < LOOSE:
			out.append({"k": "bottle", "do": "set", "id": id, "at": main.stones.cut(one.node.position), "old": true})
	for how: String in lists:
		for i in range(0, lists[how].size(), 60):
			out.append({"k": "bottle", "do": "lost", "how": how, "ids": lists[how].slice(i, i + 60), "old": true})
	if held >= 0:
		out.append({"k": "bottle", "do": "take", "id": held})
	return out
