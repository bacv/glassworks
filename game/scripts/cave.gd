class_name Cave
extends Node3D

const CORNERS := [Vector3(15.5, 0, 11.5), Vector3(38.5, 0, 11.5), Vector3(38.5, 0, 27.8), Vector3(15.5, 0, 27.8)]
const BEND := 1.5
const FAST := 7.5
const PUMP := 1.1
const SEATS := [Vector3(0, 0.24, 0.0), Vector3(0, 0.24, -0.66), Vector3(0, 0.24, -1.26)]
const TONES := [Color(0.45, 0.65, 1.0), Color(0.4, 1.0, 0.85), Color(0.75, 0.55, 1.0), Color(1.0, 0.6, 0.85), Color(1.0, 0.85, 0.5)]
const PITCH := [0.5, 0.749, 1.0, 1.122, 1.26]
const TUNE := [3, 4, 2, 0, 1]
const CRYSTALS := [Vector3(20.0, 0, 30.6), Vector3(22.6, 0, 31.0), Vector3(25.2, 0, 31.2), Vector3(27.8, 0, 31.0), Vector3(30.4, 0, 30.6)]

var main: Node3D
var map: Node3D
var line: Curve3D
var cart: Node3D
var lantern: OmniLight3D
var along := 8.0
var pace := 0.0
var riders := {}
var seat := -1
var pumped := 0.0
var knocked := 0.0
var rumble: AudioStreamPlayer3D
var shapes: Array[Node3D] = []
var lights: Array[OmniLight3D] = []
var skins: Array[StandardMaterial3D] = []
var struck: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var played: Array[int] = []
var party := 0.0
var laps := 0.0
var time := 0.0


func _ready() -> void:
	lay_line()
	build_cart()
	grow()
	map.main.use.extra.push_front(offer)


func lay_line() -> void:
	line = Curve3D.new()
	line.bake_interval = 0.1
	for i in 5:
		var at: Vector3 = CORNERS[i % 4]
		var back: Vector3 = (CORNERS[(i + 3) % 4] - at).normalized()
		var on: Vector3 = (CORNERS[(i + 1) % 4] - at).normalized()
		if i == 0:
			line.add_point(at + on * BEND, Vector3.ZERO, Vector3.ZERO)
		elif i < 4:
			line.add_point(at + back * BEND, Vector3.ZERO, -back * BEND * 0.55)
			line.add_point(at + on * BEND, -on * BEND * 0.55, Vector3.ZERO)
		else:
			line.add_point(at + back * BEND, Vector3.ZERO, -back * BEND * 0.55)
			line.add_point(at + on * BEND, -on * BEND * 0.55, Vector3.ZERO)
	var long := line.get_baked_length()
	var wood := BoxMesh.new()
	wood.size = Vector3(1.15, 0.06, 0.16)
	var iron := BoxMesh.new()
	iron.size = Vector3(0.05, 0.08, 0.34)
	var ties := MultiMesh.new()
	ties.transform_format = MultiMesh.TRANSFORM_3D
	ties.mesh = wood
	ties.instance_count = int(long / 0.6)
	for i in ties.instance_count:
		ties.set_instance_transform(i, frame(i * long / ties.instance_count).translated_local(Vector3(0, 0.02, 0)))
	var rails := MultiMesh.new()
	rails.transform_format = MultiMesh.TRANSFORM_3D
	rails.mesh = iron
	rails.instance_count = int(long / 0.3) * 2
	for i in rails.instance_count:
		rails.set_instance_transform(i, frame((i / 2) * 2.0 * long / rails.instance_count).translated_local(Vector3(-0.36 if i % 2 else 0.36, 0.085, 0)))
	for one: Array in [[ties, Color(0.27, 0.20, 0.14)], [rails, Color(0.36, 0.31, 0.28)]]:
		var node := MultiMeshInstance3D.new()
		node.multimesh = one[0]
		node.material_override = map.main.toys.paint(one[1])
		add_child(node)


func frame(s: float) -> Transform3D:
	var long := line.get_baked_length()
	var at := line.sample_baked(fposmod(s, long))
	var ahead := line.sample_baked(fposmod(s + 0.15, long)) - line.sample_baked(fposmod(s - 0.15, long))
	return Transform3D(Basis(Vector3.UP, atan2(ahead.x, ahead.z)), at)


func build_cart() -> void:
	var toys: Toys = map.main.toys
	cart = Node3D.new()
	add_child(cart)
	var iron: Material = toys.paint(Color(0.34, 0.20, 0.13))
	var dark: Material = toys.paint(Color(0.14, 0.13, 0.13))
	Toys.box(cart, Vector3(0, 0.3, -0.4), Vector3(0.86, 0.06, 2.2), iron)
	for x: float in [-0.43, 0.43]:
		Toys.box(cart, Vector3(x, 0.55, -0.4), Vector3(0.05, 0.5, 2.2), iron)
		for z: float in [0.3, -1.1]:
			var wheel := Toys.tube(cart, Vector3(x * 0.86, 0.2, z), 0.17, 0.06, dark)
			wheel.rotation.z = PI / 2.0
	Toys.box(cart, Vector3(0, 0.55, -1.5), Vector3(0.9, 0.5, 0.05), iron)
	Toys.box(cart, Vector3(0, 0.5, 0.7), Vector3(0.9, 0.4, 0.05), iron)
	for z: float in [-0.12, -0.78, -1.36]:
		Toys.box(cart, Vector3(0, 0.62, z), Vector3(0.8, 0.05, 0.22), toys.paint(Color(0.36, 0.26, 0.17)))
	Toys.box(cart, Vector3(0, 0.8, 0.74), Vector3(0.12, 0.2, 0.12), toys.glow(Color(1.0, 0.8, 0.45), 1.8))
	lantern = Toys.lamp(cart, Vector3(0, 0.95, 1.0), Color(1.0, 0.78, 0.45), 1.6, 7.0)
	rumble = toys.sound(cart, "cart", Vector3(0, 0.3, 0), 5.0, 32.0, true)
	cart.transform = frame(along)
	toys.spot(cart, func() -> String: return "Climb into the mine cart" if seat < 0 and free_seat() >= 0 else "", board, 2.1)


func free_seat() -> int:
	for i in SEATS.size():
		if map.main.mate and map.main.mate.riding and i == (2 if seat != 2 else 1):
			continue
		if i != seat and not riders.values().has(i):
			return i
	return -1


func board() -> void:
	var player: Player = map.main.player
	var place := free_seat()
	if place < 0 or player.state != "ground" or not player.grounded:
		return
	map.main.rods.drop()
	player.sit(player.global_position, player.body.rotation.y)
	if player.state != "sit":
		return
	seat = place
	player.strapped = true
	map.main.stones.news.append({"k": "seat", "n": seat})
	map.main.feats.mark("toys", "cart")
	map.main.lessons.did("cart")


func leave() -> void:
	var player: Player = map.main.player
	if seat < 0:
		return
	seat = -1
	player.strapped = false
	var side := cart.global_basis.x
	for way: Vector3 in [side, -side, -cart.global_basis.z * 2.0]:
		player.stood = cart.global_position + way * 1.0 + Vector3(0, 0.12, 0)
		if player.cast(cart.global_position + Vector3(0, 0.8, 0), player.stood + way * 0.35 + Vector3(0, 0.8, 0)).is_empty():
			break
	player.stand_up()
	map.main.stones.news.append({"k": "seat", "n": -1})


func offer() -> Dictionary:
	return {"text": "Get off", "do": leave} if seat >= 0 else {}


func tell() -> void:
	map.main.stones.news.append({"k": "cart", "s": snappedf(along, 0.01), "v": snappedf(pace, 0.01)})


func pump(way: float) -> void:
	if pumped > 0.0:
		return
	pumped = 0.36
	pace = clampf(pace + PUMP, 0.0, FAST) if way > 0.0 else maxf(0.0, pace - PUMP * 1.6)
	map.main.ears.at("metal%d" % randi_range(0, 3), cart.global_position + Vector3(0, 0.5, 0), -9.0)
	tell()


func hear(raw: Dictionary, who: String) -> void:
	match raw.get("k"):
		"cart":
			var s: Variant = raw.get("s")
			var v: Variant = raw.get("v")
			if (s is float or s is int) and (v is float or v is int) and is_finite(s) and is_finite(v):
				var long := line.get_baked_length()
				var gap := wrapf(float(s) - along, -long / 2.0, long / 2.0)
				along = fposmod(float(s), long) if absf(gap) > 4.0 else along + gap * 0.5
				pace = clampf(v, 0.0, FAST)
		"seat":
			var n: Variant = raw.get("n")
			if (n is float or n is int) and is_finite(n):
				riders.erase(who)
				if n >= 0 and n < SEATS.size():
					riders[who] = int(n)
					if int(n) == seat and who < map.main.me:
						leave()
		"chime":
			var i: Variant = raw.get("n")
			if (i is float or i is int) and i >= 0 and i < CRYSTALS.size():
				ring(int(i))


func history() -> Array:
	var out: Array = []
	if absf(along - 8.0) > 0.5 or pace > 0.0:
		out.append({"k": "cart", "s": snappedf(along, 0.01), "v": snappedf(pace, 0.01)})
	if seat >= 0:
		out.append({"k": "seat", "n": seat})
	return out


func grow() -> void:
	var toys: Toys = map.main.toys
	var random := RandomNumberGenerator.new()
	random.seed = 1977
	for tone: Color in TONES:
		var skin := StandardMaterial3D.new()
		skin.albedo_color = Color(tone, 0.75)
		skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		skin.roughness = 0.08
		skin.metallic_specular = 0.9
		skin.emission_enabled = true
		skin.emission = tone
		skin.emission_energy_multiplier = 0.5
		skins.append(skin)
	for i in CRYSTALS.size():
		var node := Node3D.new()
		node.position = CRYSTALS[i]
		add_child(node)
		var tall := 2.5 - i * 0.32
		spike(node, Vector3.ZERO, tall, 0.26, Vector3.ZERO, skins[i])
		for k in 4:
			var a := k * 1.7 + i
			spike(node, Vector3(cos(a) * 0.28, 0, sin(a) * 0.28), tall * random.randf_range(0.25, 0.5), 0.13, Vector3(sin(a) * 0.45, 0, -cos(a) * 0.45), skins[i])
		var light := Toys.lamp(node, Vector3(0, 1.4, -0.9), TONES[i], 0.9, 5.5)
		lights.append(light)
		Toys.words(node, str(i + 1), Vector3(0, 0.55, -0.52), 0.006, Color(1.6, 1.6, 1.6)).rotation.y = PI
		shapes.append(node)
		var post := Toys.solid(node, Vector3(0, 0.9, 0), Vector3(0.6, 1.8, 0.6))
		post.name = "crystal"
		toys.shared(node.global_position + Vector3(0, 1.1, 0), "Strike crystal %d" % (i + 1), strike.bind(i), 2.3)
	for i in 44:
		var on_wall := i % 3
		var at := Vector3(random.randf_range(17.6, 36.4), 0, random.randf_range(29.4, 31.7))
		if on_wall == 1:
			at = Vector3(random.randf_range(18.0, 36.0), 0, random.randf_range(24.15, 25.4))
		elif on_wall == 2:
			at = Vector3(random.randf_range(14.4, 39.6), 5.5, random.randf_range(24.4, 31.6))
		if CRYSTALS.any(func(p: Vector3) -> bool: return Vector2(p.x - at.x, p.z - at.z).length() < 1.1) and at.y < 1.0:
			continue
		var lean := Vector3(random.randf_range(-0.4, 0.4), 0, random.randf_range(-0.4, 0.4))
		if at.y > 1.0:
			lean.x += PI
		spike(self, at, random.randf_range(0.3, 1.1 if at.y < 1.0 else 1.7), random.randf_range(0.06, 0.16), lean, skins[random.randi() % skins.size()])
	Toys.lamp(self, Vector3(18.0, 3.6, 26.4), Color(0.5, 0.65, 1.0), 3.0, 10.0)
	Toys.lamp(self, Vector3(35.0, 3.6, 26.4), Color(0.85, 0.55, 1.0), 3.0, 10.0)
	Toys.lamp(self, Vector3(26.5, 4.2, 25.6), Color(0.45, 1.0, 0.9), 2.4, 10.0)
	map.scrawl(Vector3(26.5, 1.7, 24.03), 0.0, "we played  4 5 3 1 2\nand something answered", Color(0.95, 0.95, 0.9, 0.8), 0.0055)


func spike(to: Node3D, at: Vector3, tall: float, wide: float, lean: Vector3, skin: Material) -> void:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation = lean
	to.add_child(holder)
	var mesh := CylinderMesh.new()
	mesh.top_radius = wide * 0.8
	mesh.bottom_radius = wide
	mesh.height = tall * 0.78
	mesh.radial_segments = 6
	mesh.rings = 1
	Toys.shape(holder, Vector3(0, tall * 0.39, 0), mesh, skin)
	var tip := CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = wide * 0.8
	tip.height = tall * 0.22
	tip.radial_segments = 6
	tip.rings = 1
	Toys.shape(holder, Vector3(0, tall * 0.89, 0), tip, skin)


func strike(i: int) -> void:
	map.main.stones.news.append({"k": "chime", "n": i})
	ring(i)


func ring(i: int) -> void:
	struck[i] = 1.0
	var player: AudioStreamPlayer3D = map.main.toys.sound(self, "crystal", CRYSTALS[i] + Vector3(0, 1.2, 0), 8.0, 45.0)
	player.pitch_scale = PITCH[i]
	player.finished.connect(player.queue_free)
	player.play()
	played.append(i)
	if played.size() > TUNE.size():
		played.pop_front()
	if played == Array(TUNE, TYPE_INT, "", null) and party <= 0.0:
		answer()


func answer() -> void:
	party = 9.0
	played.clear()
	await get_tree().create_timer(1.3).timeout
	var deep: AudioStreamPlayer3D = map.main.toys.sound(self, "answer", Vector3(26.5, 3.0, 28.0), 12.0, 70.0)
	deep.finished.connect(deep.queue_free)
	deep.play()
	if Under.below(map.main.player.global_position):
		map.main.hud.announce("Something answered.")
		map.main.feats.mark("eggs", "tune")


func _physics_process(delta: float) -> void:
	var player: Player = map.main.player
	pumped -= delta
	knocked -= delta
	if seat >= 0 and not player.driven and absf(player.wish.y) > 0.3:
		pump(-player.wish.y)
	pace = maxf(0.0, pace - delta * (0.22 + pace * 0.05))
	along = fposmod(along + pace * delta, line.get_baked_length())
	if seat >= 0:
		laps += pace * delta
		if laps > line.get_baked_length():
			laps = 0.0
			map.main.feats.count("laps")
	if pace > 2.2 and seat < 0 and knocked <= 0.0 and player.state == "ground":
		var away := player.global_position - to_global(frame(along + 0.6).origin)
		if absf(away.y) < 1.0 and Vector2(away.x, away.z).length() < 0.85:
			knocked = 1.5
			var ahead := global_basis * frame(along).basis.z
			var side := ahead.cross(Vector3.UP) * (1.0 if ahead.cross(Vector3.UP).dot(away) > 0.0 else -1.0)
			player.velocity = side * 4.5 + ahead * pace * 0.6 + Vector3(0, 4.6, 0)
			player.grounded = false
			player.coyote = 1.0
			map.main.ears.crash("ball", player.global_position, 0.0)
			map.main.hud.announce("Mind the cart!")


func _process(delta: float) -> void:
	time += delta
	cart.transform = frame(along)
	if not map.map.visible:
		if rumble.playing:
			rumble.stop()
		return
	cart.position.y += 0.012 * sin(along * 9.0) * minf(1.0, pace / 3.0)
	cart.rotation.z = 0.015 * sin(along * 5.3) * minf(1.0, pace / 3.0)
	if pace > 0.3 != rumble.playing:
		rumble.playing = pace > 0.3
	rumble.pitch_scale = clampf(0.55 + pace * 0.11, 0.55, 1.5)
	rumble.volume_db = clampf(linear_to_db(pace / 6.0), -24.0, 2.0)
	var player: Player = map.main.player
	if seat >= 0:
		player.global_position = cart.to_global(SEATS[seat])
		var turn := cart.global_rotation.y
		player.yaw += wrapf(turn - player.body.rotation.y, -PI, PI)
		player.body.rotation.y = turn
	for who: String in riders.keys():
		if not map.main.crew.people.has(who):
			riders.erase(who)
			continue
		var body: Body = map.main.crew.people[who].body
		body.global_position = cart.to_global(SEATS[riders[who]])
		body.rotation.y = cart.global_rotation.y
	party = maxf(0.0, party - delta)
	for i in shapes.size():
		struck[i] = maxf(0.0, struck[i] - delta * 0.7)
		var show := struck[i]
		if party > 0.0 and party < 7.6:
			show = 0.5 + 0.5 * sin(time * 7.0 + i * 1.3)
		skins[i].emission_energy_multiplier = 0.5 + 0.12 * sin(time * 0.8 + i) + show * 2.6
		lights[i].light_energy = 0.9 + show * 3.2
