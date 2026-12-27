class_name Animals
extends Node3D

const FILE := "user://animals.json"
const TONES := [Color(0.95, 0.62, 0.25), Color(0.45, 0.8, 1.0), Color(0.55, 0.95, 0.6), Color(1.0, 0.5, 0.65), Color(0.8, 0.65, 1.0), Color(0.95, 0.92, 0.7)]
const FAR := 60.0
const ALL := [
	{"name": "owl", "where": "woods", "at": Vector3(-83, 1, 0), "hint": "It watches the south-west corner of the woods."},
	{"name": "hare", "where": "woods", "at": Vector3(-89, 1, -78), "hint": "It ran west from the gap in the fence, as far as it could."},
	{"name": "bear", "where": "woods", "at": Vector3(-59, 1, -24), "hint": "It stands in the woods, west of the Sheet Hall."},
	{"name": "cat", "where": "factory", "at": Vector3(13.4, 11.7, -23.4), "hint": "It found a dry hut on a roof."},
	{"name": "swan", "where": "factory", "at": Vector3(-25.5, 11.7, -30.0), "hint": "It waits for a leak under the water tank."},
	{"name": "mouse", "where": "factory", "at": Vector3(3.0, 9.7, -8.4), "hint": "It hides behind a duct on the furnace roof."},
	{"name": "duck", "where": "factory", "at": Vector3(12.0, 1.6, 22.0), "hint": "It sits where the workers rested, close to the water."},
	{"name": "mole", "where": "tunnel", "at": Vector3(-594.6, 1.0, 1.55), "hint": "It is down here, behind the machine that asks for coins."},
	{"name": "bat", "where": "tunnel", "at": Vector3(-565.8, 1.0, 21.3), "hint": "It sleeps behind a wall that is not a wall."},
	{"name": "whale", "where": "dunes", "at": Vector3(649, 2.4, -85.6), "hint": "It lies at the end of the jetty."},
	{"name": "fox", "where": "dunes", "at": Vector3(736, 3.0, 8), "hint": "It took over the old bunker in the dunes."},
	{"name": "dragon", "where": "factory", "at": Vector3(-30.0, 28.0, -47.4), "hint": "It guards the bell."},
]

var main: Node3D
var nodes := {}
var found := {}
var shelf := {}
var sign: Label3D
var keeps := false


func _ready() -> void:
	keeps = not main.argument("run") and not main.argument("shots")
	if keeps and FileAccess.file_exists(FILE):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if saved is Array:
			for called: Variant in saved:
				if called is String:
					found[called] = true
	lay.call_deferred("woods")
	lay.call_deferred("factory")
	lay.call_deferred("tunnel")


func lay(where: String) -> void:
	for i in 3:
		await get_tree().physics_frame
	for i in ALL.size():
		var one: Dictionary = ALL[i]
		if one.where != where or nodes.has(one.name) or found.has(one.name):
			continue
		var hit: Dictionary = main.player.cast(one.at, one.at - Vector3(0, 4, 0))
		var node := figure(i)
		node.position = hit.position if not hit.is_empty() else one.at
		node.rotation.y = i * 1.3
		add_child(node)
		nodes[one.name] = node
		main.toys.spot(node, "Take the glass %s" % one.name, take.bind(i), 2.0)


func glass(tone: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(tone, 0.55)
	material.roughness = 0.05
	material.metallic_specular = 0.9
	material.emission_enabled = true
	material.emission = tone
	material.emission_energy_multiplier = 0.35
	material.rim_enabled = true
	material.rim = 1.0
	return material


func figure(i: int) -> Node3D:
	var node := Node3D.new()
	var skin := glass(TONES[i % TONES.size()])
	var eye: ShaderMaterial = main.toys.paint(Color(0.05, 0.05, 0.05))
	var parts: Array = {
		"owl": [[0, 0.09, 0, 0.12, 0.17, 0.11], [0, 0.2, 0.01, 0.11, 0.1, 0.1], [-0.035, 0.25, 0, 0.03, 0.05, 0.02], [0.035, 0.25, 0, 0.03, 0.05, 0.02], [-0.06, 0.09, 0, 0.03, 0.12, 0.08], [0.06, 0.09, 0, 0.03, 0.12, 0.08]],
		"hare": [[0, 0.06, -0.02, 0.1, 0.11, 0.17], [0, 0.14, 0.06, 0.07, 0.08, 0.09], [-0.02, 0.22, 0.04, 0.025, 0.12, 0.02], [0.02, 0.22, 0.04, 0.025, 0.12, 0.02], [0, 0.07, -0.11, 0.05, 0.05, 0.05]],
		"bear": [[0, 0.1, 0, 0.15, 0.18, 0.13], [0, 0.22, 0.01, 0.11, 0.1, 0.1], [-0.045, 0.27, 0, 0.04, 0.04, 0.03], [0.045, 0.27, 0, 0.04, 0.04, 0.03], [0, 0.21, 0.06, 0.05, 0.04, 0.05], [-0.05, 0.03, 0.05, 0.05, 0.05, 0.08], [0.05, 0.03, 0.05, 0.05, 0.05, 0.08]],
		"cat": [[0, 0.08, 0, 0.1, 0.15, 0.13], [0, 0.18, 0.04, 0.09, 0.08, 0.08], [-0.03, 0.23, 0.04, 0.025, 0.045, 0.02], [0.03, 0.23, 0.04, 0.025, 0.045, 0.02], [0.05, 0.1, -0.08, 0.025, 0.19, 0.025]],
		"swan": [[0, 0.05, 0, 0.12, 0.1, 0.2], [0, 0.13, 0.09, 0.035, 0.18, 0.035], [0, 0.22, 0.11, 0.04, 0.04, 0.08], [-0.05, 0.08, -0.03, 0.03, 0.1, 0.16], [0.05, 0.08, -0.03, 0.03, 0.1, 0.16]],
		"mouse": [[0, 0.045, 0, 0.08, 0.08, 0.13], [0, 0.06, 0.08, 0.05, 0.05, 0.06], [-0.03, 0.095, 0.06, 0.04, 0.04, 0.015], [0.03, 0.095, 0.06, 0.04, 0.04, 0.015], [0, 0.02, -0.12, 0.012, 0.012, 0.14]],
		"duck": [[0, 0.05, 0, 0.11, 0.1, 0.17], [0, 0.14, 0.06, 0.07, 0.07, 0.07], [0, 0.135, 0.11, 0.04, 0.015, 0.05], [0, 0.09, -0.09, 0.04, 0.05, 0.05]],
		"mole": [[0, 0.05, 0, 0.11, 0.1, 0.17], [0, 0.05, 0.09, 0.05, 0.04, 0.07], [-0.07, 0.02, 0.05, 0.06, 0.02, 0.05], [0.07, 0.02, 0.05, 0.06, 0.02, 0.05]],
		"bat": [[0, 0.08, 0, 0.07, 0.12, 0.06], [0, 0.16, 0.01, 0.06, 0.06, 0.06], [-0.1, 0.11, 0, 0.16, 0.1, 0.012], [0.1, 0.11, 0, 0.16, 0.1, 0.012], [-0.02, 0.2, 0, 0.02, 0.05, 0.015], [0.02, 0.2, 0, 0.02, 0.05, 0.015]],
		"whale": [[0, 0.07, 0, 0.15, 0.13, 0.26], [0, 0.09, -0.16, 0.04, 0.05, 0.12], [-0.04, 0.12, -0.21, 0.09, 0.02, 0.05], [0.04, 0.12, -0.21, 0.09, 0.02, 0.05], [0, 0.18, 0.04, 0.012, 0.08, 0.012]],
		"fox": [[0, 0.07, 0, 0.09, 0.12, 0.15], [0, 0.16, 0.06, 0.08, 0.07, 0.08], [0, 0.15, 0.12, 0.03, 0.03, 0.06], [-0.03, 0.21, 0.05, 0.025, 0.05, 0.015], [0.03, 0.21, 0.05, 0.025, 0.05, 0.015], [0, 0.06, -0.13, 0.06, 0.06, 0.16]],
		"dragon": [[0, 0.07, 0, 0.09, 0.12, 0.18], [0, 0.17, 0.08, 0.04, 0.14, 0.04], [0, 0.24, 0.11, 0.05, 0.045, 0.09], [-0.09, 0.17, -0.02, 0.15, 0.12, 0.012], [0.09, 0.17, -0.02, 0.15, 0.12, 0.012], [0, 0.04, -0.15, 0.03, 0.03, 0.18]],
	}[ALL[i].name]
	for p: Array in parts:
		Toys.ball(node, Vector3(p[0], p[1], p[2]), Vector3(p[3], p[4], p[5]), skin)
	var head: Array = parts[1]
	for side: float in [-1.0, 1.0]:
		Toys.ball(node, Vector3(side * head[3] * 0.26, head[1] + head[4] * 0.12, head[2] + head[5] * 0.44), Vector3.ONE * 0.012, eye)
	return node


func take(i: int) -> void:
	var called: String = ALL[i].name
	if found.has(called):
		return
	found[called] = true
	var node: Node3D = nodes.get(called)
	var at: Vector3 = node.global_position if node else main.player.global_position
	if node:
		node.queue_free()
		nodes.erase(called)
	main.ears.at("animal", at, -2.0)
	main.toys.sparkle(at, TONES[i % TONES.size()], 30, 0.5, 1.0)
	main.hud.announce("The glass %s. %d of %d animals found." % [called, found.size(), ALL.size()])
	main.hud.add_line("", "You found the glass %s. The rest: %d. The empty shelf for them is in the tunnel." % [called, ALL.size() - found.size()])
	main.remember("Your teammate found the glass %s, %d of %d hidden glass animals." % [called, found.size(), ALL.size()])
	main.feats.mark("animals", called)
	main.stones.news.append({"k": "animal", "n": i, "of": found.size()})
	show_shelf()
	if keeps:
		var out := FileAccess.open(FILE, FileAccess.WRITE)
		if out:
			out.store_string(JSON.stringify(found.keys()))


func hear(raw: Dictionary, who: String) -> void:
	var i: Variant = raw.get("n")
	var of: Variant = raw.get("of")
	if (i is float or i is int) and i >= 0 and i < ALL.size() and (of is float or of is int) and of >= 0 and of <= ALL.size() and main.crew.people.has(who):
		var text := "%s found the glass %s, %d of %d" % [main.crew.people[who].name, ALL[int(i)].name, int(of), ALL.size()]
		main.hud.add_line("", text)
		main.remember(text)


func set_out(places: Array[Vector3], to: Node3D, board: Label3D) -> void:
	sign = board
	for i in ALL.size():
		var node := figure(i)
		node.position = places[i]
		to.add_child(node)
		var name_plate := Toys.words(to, "", places[i] + Vector3(0, -0.075, 0.17), 0.0011, Color(0.95, 0.9, 0.75), 0.42)
		shelf[ALL[i].name] = [node, name_plate]
		main.toys.spot(places[i] + to.global_position + Vector3(0, 0.1, 0), about.bind(i), read.bind(i), 1.9)
	show_shelf()


func about(i: int) -> String:
	return "The glass %s" % ALL[i].name if found.has(ALL[i].name) else "An empty place: the glass %s" % ALL[i].name


func read(i: int) -> void:
	main.hud.announce("The glass %s. Yours." % ALL[i].name if found.has(ALL[i].name) else ALL[i].hint)


func show_shelf() -> void:
	for called: String in shelf:
		shelf[called][0].visible = found.has(called)
		shelf[called][1].text = called
		shelf[called][1].modulate.a = 1.0 if found.has(called) else 0.45
	if sign:
		sign.text = "%d of %d" % [found.size(), ALL.size()] if found.size() < ALL.size() else "The whole menagerie"
