class_name Hunt
extends Node3D

const WorldGen := preload("res://scripts/gen/world_gen.gd")
const Hints := preload("res://scripts/gen/hints.gd")
const Catalog := preload("res://scripts/gen/catalog.gd")
const INKS := [Color(0.92, 0.90, 0.84), Color(0.96, 0.62, 0.66), Color(0.40, 0.80, 0.82), Color(0.94, 0.76, 0.20)]

signal asked(item: Dictionary)
signal told(thing: Dictionary)
signal worked(item: Dictionary)
signal judged(item: Dictionary, treasure: bool)
signal learned(text: String)

var world: Dictionary
var things: Array[Dictionary] = []
var by_id := {}
var by_hash := {}
var shares := {}
var results := {}
var read := {}
var active := ""
var spots: Dictionary = {}
var plan: Dictionary = {}


func _ready() -> void:
	world = WorldGen.generate(WorldGen.DEFAULT_SEED)
	for item: Dictionary in world.items:
		add_item(item)
	if FileAccess.file_exists("res://world/spots.json"):
		spots = JSON.parse_string(FileAccess.get_file_as_string("res://world/spots.json"))
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://hunt.json"))
	var envelope: Dictionary = JSON.parse_string(file.announcement)
	var announced: Dictionary = JSON.parse_string(envelope.b)
	if announced.seed != WorldGen.digest(world):
		push_error("this hunt belongs to another world")
	plan = Riddles.make(announced)
	for i in world.spots.size():
		var id: String = world.spots[i].id
		add_spot(world.spots[i], plan.spots[id].text if plan.spots.has(id) else Riddles.scribble(announced.hints[i], id))


func add_item(item: Dictionary) -> void:
	var a: Array = WorldGen.footprint(item)
	var low := Vector3(a[0], item.pos[1], a[1]) / 10.0
	var high := Vector3(a[2], item.pos[1] + item.size[1], a[3]) / 10.0
	var thing := {
		"id": item.id, "type": "item", "low": low, "high": high, "hash": item.hash,
		"name": "%s %s" % [String(item.colour).capitalize(), Catalog.KINDS[item.kind].noun],
		"text": "%s. A chalk %s is drawn on it." % [String(Catalog.KINDS[item.kind].riddle).capitalize().left(1) + String(Catalog.KINDS[item.kind].riddle).substr(1), item.mark],
		"room": world.rooms[item.room].name, "chalk": item.mark,
	}
	things.append(thing)
	by_id[item.id] = thing
	by_hash[item.hash] = thing


func add_spot(spot: Dictionary, text: String) -> void:
	var outdoor: bool = world.rooms[spot.room].outdoor
	var lead: Dictionary = plan.spots.get(spot.id, {})
	var at := WorldGen.metres(spot.pos)
	var turn: float = spot.yaw * PI / 2.0
	var holder := Node3D.new()
	var shown := Vector2(1.5, 0.85)
	holder.rotation.y = turn
	add_child(holder)
	if outdoor:
		holder.position = at
		board(holder, Vector3(0, 0.40, 0), Vector3(0.10, 0.80, 0.10), Color(0.30, 0.22, 0.14))
		board(holder, Vector3(0, 1.25, 0), Vector3(1.5, 0.85, 0.05), Color(0.46, 0.36, 0.24))
		write(holder, text, Vector3(0, 1.25, 0.034), 1.35, 0.0028, Color(0.88, 0.86, 0.78))
	else:
		var kept: Array = spots.get(spot.id, [at.x, at.y, at.z, spot.yaw, 0])
		at = Vector3(kept[0], kept[1], kept[2])
		holder.rotation.y = kept[3] * PI / 2.0
		holder.position = at
		if lead.has("ink"):
			var tone: Color = {"white": Color(0.93, 0.92, 0.86), "yellow": Color(0.92, 0.68, 0.06), "red": Color(0.66, 0.05, 0.04), "black": Color(0.03, 0.03, 0.03)}[lead.ink]
			var drawn := write(holder, text, Vector3(0, 0, 0.006), 2.0, 0.021, tone, Hand.SPRAY)
			shown = drawn + Vector2(0.34, 0.24)
			patch(holder, drawn + Vector2(0.34, 0.24), Color(0.09, 0.13, 0.12) if lead.ink in ["white", "yellow"] else Color(0.74, 0.70, 0.60), float(hash(spot.id) % 97 + 1))
		elif spot.kind == "note" or kept[4] > 0:
			shown = Vector2(0.46, 0.34)
			board(holder, Vector3.ZERO, Vector3(0.46, 0.34, 0.006), Color(0.82, 0.76, 0.60))
			write(holder, text, Vector3(0, 0, 0.005), 0.41, 0.00135, Color(0.07, 0.07, 0.16))
		else:
			var big: bool = spot.kind == "graffiti"
			var pick: int = hash(spot.id) % INKS.size()
			holder.rotation.z = (hash(spot.id) % 100 - 50) * 0.0008
			shown = write(holder, text, Vector3(0, 0, 0.006), 2.0 if big else 1.4, 0.0054 if big else 0.0040, INKS[pick], Hand.SPRAY)
	var middle := at + (Vector3(0, 1.2, 0) if outdoor else Vector3.ZERO)
	var thing := {"id": spot.id, "type": "hint", "low": middle - Vector3(0.5, 0.4, 0.5), "high": middle + Vector3(0.5, 0.4, 0.5),
		"name": {"note": "Pinned note", "graffiti": "Graffiti", "tag": "Scrawl"}[spot.kind], "text": lead.get("reads", text), "room": world.rooms[spot.room].name}
	thing.pick = sheet(middle, holder.basis.z, shown)
	if not outdoor:
		thing.out = holder.basis.z.round()
	things.append(thing)
	by_id[spot.id] = thing


func add_paper(id: String, called: String, text: String, at: Vector3, out: Vector3, room: String) -> void:
	var thing := {"id": id, "type": "hint", "low": at - Vector3(0.35, 0.25, 0.35), "high": at + Vector3(0.35, 0.25, 0.35), "name": called, "text": text, "room": room, "out": out, "pick": sheet(at, out, Vector2(0.44, 0.34))}
	things.append(thing)
	by_id[id] = thing


static func sheet(middle: Vector3, out: Vector3, size: Vector2) -> AABB:
	var side := out.cross(Vector3.UP).normalized().abs()
	var half := side * size.x / 2.0 + Vector3(0, size.y / 2.0, 0) + out.normalized().abs() * 0.03
	return AABB(middle - half, half * 2.0)


func patch(to: Node3D, size: Vector2, colour: Color, seed: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = QuadMesh.new()
	node.scale = Vector3(size.x, size.y, 1.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = paint(colour)
	node.material_override.set_shader_parameter("ragged", seed)
	to.add_child(node)


func paint(colour: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/actor.gdshader")
	material.set_shader_parameter("tint", colour)
	return material


func board(to: Node3D, at: Vector3, size: Vector3, colour: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = at
	node.material_override = paint(colour)
	to.add_child(node)


func write(to: Node3D, text: String, at: Vector3, width: float, pixel: float, colour: Color, style := Hand.PEN) -> Vector2:
	return Hand.put(to, text, at, width, pixel * 23.0, style, colour, hash(text))[1]


func inspect(thing: Dictionary) -> void:
	if thing.type == "hint":
		if not read.has(thing.id):
			read[thing.id] = true
			learned.emit(thing.text)
			told.emit(thing)
	elif not results.has(thing.id):
		asked.emit(thing)


func progress(id: String) -> float:
	return 1.0 if results.has(id) else shares.get(id, 0.0)


const TREASURES := 13


static func prize_of(message: Dictionary) -> int:
	var n: Variant = message.get("prize")
	return int(n) if (n is float or n is int) and int(n) > 0 else TREASURES


static func title(prize: int) -> String:
	return "the treasure of the five locks" if prize == TREASURES else "treasure no. %d" % prize


func score() -> String:
	return "%d of %d treasures" % [results.values().count("treasure"), TREASURES]


func hear(message: Dictionary) -> void:
	match message.get("t"):
		"welcome":
			for one: Dictionary in message.done:
				if by_hash.has(one.item):
					results[by_hash[one.item].id] = "treasure" if one.state == "prize" else String(one.state)
		"work":
			if by_hash.has(message.item):
				active = by_hash[message.item].id
				shares[active] = float(message.share) / 100.0
		"done":
			if by_hash.has(message.item):
				var thing: Dictionary = by_hash[message.item]
				results[thing.id] = String(message.state)
				active = ""
				worked.emit(thing)
		"sent":
			if by_hash.has(message.item):
				results[by_hash[message.item].id] = "sent"
		"unsent":
			if by_hash.has(message.item):
				results[by_hash[message.item].id] = "worked"
		"verdict":
			if message.get("item") is String and by_hash.has(message.item):
				var thing: Dictionary = by_hash[message.item]
				results[thing.id] = "treasure" if message.found else "empty"
				judged.emit(thing, bool(message.found))
