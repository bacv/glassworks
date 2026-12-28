class_name Wardrobe
extends Node3D

const ALL := [
	{"id": "pack", "name": "backpack", "slot": "back", "at": Vector3(75.8, 1.5, -22.3), "out": Vector3(-1, 0, 0)},
	{"id": "helmet", "name": "hard hat", "slot": "head", "at": Vector3(29.3, 2.39, -63.1), "out": Vector3(0, 0, 1)},
	{"id": "goggles", "name": "goggles", "slot": "face", "at": Vector3(30.5, 1.5, -63.5), "out": Vector3(1, 0, 0)},
	{"id": "vest", "name": "safety vest", "slot": "body", "at": Vector3(49.0, 1.5, -13.0), "out": Vector3(-1, 0, 0)},
	{"id": "scarf", "name": "red scarf", "slot": "neck", "at": Vector3(47.7, 1.5, -27.84), "out": Vector3(0, 0, 1)},
	{"id": "overalls", "name": "blue overalls", "slot": "body", "at": Vector3(21.8, 1.5, -62.6), "out": Vector3(0, 0, 1)},
	{"id": "beanie", "name": "wool hat", "slot": "head", "at": Vector3(79.6, 1.59, 14.6), "out": Vector3(0, 0, -1)},
	{"id": "mask", "name": "dust mask", "slot": "face", "at": Vector3(24.1, 1.5, -35.5), "out": Vector3(1, 0, 0)},
	{"id": "belt", "name": "tool belt", "slot": "waist", "at": Vector3(88.8, 1.5, -36.7), "out": Vector3(0, 0, 1)},
	{"id": "boots", "name": "yellow boots", "slot": "feet", "at": Vector3(-15.1, 1.59, -76.6), "out": Vector3(0, 0, 1)},
]
const EVERY := 1023
const PACKED := 12

var main: Node3D
var shown: Array[Node3D] = []


func _ready() -> void:
	set_out.call_deferred()


func set_out() -> void:
	for i in ALL.size():
		var one: Dictionary = ALL[i]
		var peg := Node3D.new()
		add_child(peg)
		peg.position = one.at
		peg.rotation.y = atan2(one.out.x, one.out.z)
		Toys.box(peg, Vector3(0, 0.05, 0.012), Vector3(0.34, 0.09, 0.024), main.toys.paint(Color(0.22, 0.14, 0.08)))
		Toys.tube(peg, Vector3(0, 0.05, 0.06), 0.012, 0.09, main.toys.paint(Color(0.5, 0.5, 0.48))).rotation.x = PI / 2.0
		var hung := Node3D.new()
		peg.add_child(hung)
		hang(hung, one.id)
		shown.append(hung)
		main.toys.spot(one.at + one.out * 0.15, func() -> String: return ("Hang up the %s" if on(i) else "Put on the %s") % one.name, change.bind(i))
	refresh()


func on(i: int) -> bool:
	return main.settings.values.worn & (1 << i) != 0


func found(i: int) -> bool:
	return main.settings.values.found & (1 << i) != 0


func change(i: int) -> void:
	var worn: int = main.settings.values.worn
	if on(i):
		worn &= ~(1 << i)
	else:
		for k in ALL.size():
			if ALL[k].slot == ALL[i].slot:
				worn &= ~(1 << k)
		worn |= 1 << i
		if not found(i):
			main.settings.put("found", int(main.settings.values.found) | 1 << i)
			main.hud.announce("Found: %s. Change clothes in the menu, whenever you like" % ALL[i].name)
	main.ears.at("pick", main.player.global_position, -4.0)
	main.settings.put("worn", worn)
	refresh()


func refresh() -> void:
	for i in shown.size():
		shown[i].visible = not on(i)


func room() -> int:
	return PACKED if on(0) else Stones.HOLD


static func has(worn: int, id: String) -> bool:
	for i in ALL.size():
		if ALL[i].id == id:
			return worn & (1 << i) != 0
	return false


static func adapt(look: Dictionary, worn: int) -> Dictionary:
	if worn == 0:
		return look
	var out := look.duplicate(true)
	out.clothes = worn
	if has(worn, "helmet") or has(worn, "beanie"):
		out.wears = out.wears.map(func(one: String) -> String: return "Hair" if one == "Cap_Hair" else one)
	return out


func fit(body: Body, worn: int) -> void:
	var parts: Dictionary = body.parts
	var material: ShaderMaterial = body.figure.material
	material.set_shader_parameter("hat", float(has(worn, "helmet") or has(worn, "beanie")))
	material.set_shader_parameter("vest", float(has(worn, "vest")))
	material.set_shader_parameter("overalls", float(has(worn, "overalls")))
	if has(worn, "boots"):
		material.set_shader_parameter("leather", Color("d9a514"))
	for id: String in ["pack", "helmet", "goggles", "scarf", "beanie", "mask", "belt"]:
		if has(worn, id):
			make(parts, id, body.figure.bones.get_node_or_null("PonyTail") != null)


func ink(code: String) -> ShaderMaterial:
	return main.toys.paint(Color(code))


func make(parts: Dictionary, id: String, woman := false) -> void:
	var head: Node3D = parts.Head
	var torso: Node3D = parts.Torso
	match id:
		"pack":
			var cloth := ink("56603a")
			var strap := ink("3a2a1c")
			Toys.box(torso, Vector3(0, 0.25, -0.175), Vector3(0.29, 0.36, 0.15), cloth)
			Toys.box(torso, Vector3(0, 0.44, -0.180), Vector3(0.31, 0.06, 0.17), ink("48512f"))
			Toys.box(torso, Vector3(0, 0.18, -0.265), Vector3(0.20, 0.16, 0.05), ink("48512f"))
			Toys.tube(torso, Vector3(0, 0.50, -0.175), 0.055, 0.34, ink("8a3b22")).rotation.z = PI / 2.0
			for x: float in [-0.105, 0.105]:
				Toys.box(torso, Vector3(x, 0.28, 0.128 if woman else 0.115), Vector3(0.035, 0.24, 0.012), strap)
				Toys.box(torso, Vector3(x, 0.405, -0.01), Vector3(0.035, 0.014, 0.23), strap)
		"helmet":
			Toys.ball(head, Vector3(0, 0.150, -0.012), Vector3(0.265, 0.235, 0.300), ink("e8b80f"))
			Toys.tube(head, Vector3(0, 0.142, 0.012), 0.150, 0.012, ink("d3a60c"), 0.146).scale = Vector3(0.95, 1.0, 1.12)
			Toys.box(head, Vector3(0, 0.262, -0.012), Vector3(0.035, 0.018, 0.17), ink("d3a60c"))
		"beanie":
			Toys.ball(head, Vector3(0, 0.150, -0.012), Vector3(0.250, 0.250, 0.280), ink("2f5a66"))
			Toys.tube(head, Vector3(0, 0.150, -0.012), 0.127, 0.050, ink("26454e")).scale = Vector3(1.0, 1.0, 1.12)
			Toys.ball(head, Vector3(0, 0.285, -0.012), Vector3.ONE * 0.060, ink("d8d2c0"))
		"goggles":
			for x: float in [-0.036, 0.036]:
				var rim := Toys.tube(head, Vector3(x, 0.083, 0.122), 0.034, 0.030, ink("1b1b1d"))
				rim.rotation.x = PI / 2.0
				Toys.tube(head, Vector3(x, 0.083, 0.139), 0.026, 0.004, main.toys.glow(Color(0.35, 0.75, 0.62), 0.35)).rotation.x = PI / 2.0
			for x: float in [-0.098, 0.098]:
				Toys.box(head, Vector3(x, 0.083, 0.03), Vector3(0.008, 0.024, 0.16), ink("4a2f1d"))
		"mask":
			Toys.ball(head, Vector3(0, 0.022, 0.108), Vector3(0.105, 0.090, 0.075), ink("c9ccc6"))
			for x: float in [-0.045, 0.045]:
				var can := Toys.tube(head, Vector3(x, 0.008, 0.125), 0.024, 0.035, ink("9c3340"))
				can.rotation = Vector3(PI / 2.0, 0, 0.0)
		"scarf":
			for i in 10:
				var a := TAU * i / 10.0
				Toys.ball(torso, Vector3(sin(a) * 0.082, 0.435 + 0.008 * sin(a * 3.0), -0.012 + cos(a) * 0.080), Vector3(0.085, 0.062, 0.085), ink("a8281f" if i % 2 else "98221b"))
			Toys.box(torso, Vector3(0.045, 0.315, 0.128 if woman else 0.118), Vector3(0.065, 0.22, 0.018), ink("a8281f"))
			Toys.box(torso, Vector3(0.045, 0.225, 0.129 if woman else 0.119), Vector3(0.066, 0.02, 0.019), ink("e4d9c0"))
		"belt":
			var hips: Node3D = parts.Pelvis
			Toys.tube(hips, Vector3(0, 0.055, 0.0), 0.150, 0.045, ink("4a2f1d")).scale = Vector3(1.12, 1.0, 0.88)
			Toys.box(hips, Vector3(0, 0.055, 0.134), Vector3(0.05, 0.045, 0.012), ink("b9a05a"))
			Toys.box(hips, Vector3(0.165, -0.02, 0.02), Vector3(0.045, 0.13, 0.11), ink("5d3c24"))
			Toys.box(hips, Vector3(-0.168, -0.01, 0.02), Vector3(0.03, 0.05, 0.06), ink("5d3c24"))
			Toys.tube(hips, Vector3(-0.176, -0.07, 0.02), 0.011, 0.22, ink("8b5a2b"))
			Toys.box(hips, Vector3(-0.176, 0.045, 0.02), Vector3(0.028, 0.030, 0.10), ink("8b9096"))


func hang(to: Node3D, id: String) -> void:
	var inside := Node3D.new()
	to.add_child(inside)
	match id:
		"vest", "overalls":
			var tone := ink("e8641b" if id == "vest" else "2d4d86")
			Toys.box(inside, Vector3(0, -0.24, 0.07), Vector3(0.36, 0.46, 0.05), tone)
			if id == "vest":
				for y: float in [-0.20, -0.34]:
					Toys.box(inside, Vector3(0, y, 0.097), Vector3(0.362, 0.045, 0.004), ink("e6e8d8"))
			else:
				for x: float in [-0.09, 0.09]:
					Toys.box(inside, Vector3(x, -0.66, 0.07), Vector3(0.16, 0.46, 0.05), tone)
				Toys.box(inside, Vector3(0, -0.14, 0.098), Vector3(0.14, 0.11, 0.004), ink("24406f"))
		"boots":
			for x: float in [-0.08, 0.08]:
				Toys.box(inside, Vector3(x, -0.17, 0.09), Vector3(0.10, 0.32, 0.12), ink("d9a514"))
				Toys.box(inside, Vector3(x, -0.29, 0.15), Vector3(0.10, 0.09, 0.22), ink("d9a514"))
				Toys.box(inside, Vector3(x, -0.345, 0.14), Vector3(0.11, 0.025, 0.25), ink("2a2a2c"))
		_:
			make({"Head": inside, "Torso": inside, "Pelvis": inside}, id)
			inside.position = {"pack": Vector3(0, -0.52, 0.11), "helmet": Vector3(0, -0.16, 0.17), "beanie": Vector3(0, -0.20, 0.17), "goggles": Vector3(0, -0.14, 0.02), "mask": Vector3(0, -0.12, 0.0), "scarf": Vector3(0, -0.47, 0.13), "belt": Vector3(0, -0.14, 0.17)}[id]
			if id == "pack":
				inside.rotation.y = PI
