class_name Use
extends Node

const SEATS := [[Vector3(-33.95, 0.0, -80.21), Vector3(-32.1, 0.0, -80.6)]]
const NEAR := 1.8

var main: Node3D
var now := {}
var chair := ""
var extra: Array[Callable] = []
var modes: Array[Callable] = []
var aims: Array[Callable] = []
var known := []
var stood := []
var rim := INF
var answer := {}


func _ready() -> void:
	aims.append(can)
	aims.append(bottle)
	aims.append(stone)
	set_rival.call_deferred()


func set_rival() -> void:
	main.player.rival = func(sight: Sight) -> float: return best(sight).get("score", INF)


func best(sight: Sight, again := false) -> Dictionary:
	var key := [Engine.get_physics_frames(), sight.from, sight.aim, main.player.global_position, main.player.state]
	if not again or key != known:
		answer = search(sight)
		known = key
	return answer


func search(sight: Sight) -> Dictionary:
	var out := {}
	for one in aims:
		var found: Dictionary = one.call(sight)
		if found and found.score < out.get("score", INF):
			out = found
	return out


func can(sight: Sight) -> Dictionary:
	if main.player.state == "sit":
		return {}
	var which: int = main.paint.aimed(sight)
	if which < 0 or main.paint.cans[which].colour == main.paint.held:
		return {}
	return {"text": "Take the %s spray can" % Paint.NAMES[main.paint.cans[which].colour], "do": main.paint.take.bind(which), "score": main.paint.score}


func stone(sight: Sight) -> Dictionary:
	if main.player.state != "ground" or main.stones.pocket >= main.wardrobe.room():
		return {}
	var found: Dictionary = main.stones.aimed(sight)
	return {"text": "Pick up the stone", "do": func() -> void:
		main.stones.lift(found.one)
		main.lessons.did("pick"), "score": found.score} if found else {}


func bottle(sight: Sight) -> Dictionary:
	if main.player.state == "sit" or main.bottles.near < 0 or not main.bottles.all.has(main.bottles.near):
		return {}
	var box: AABB = main.bottles.all[main.bottles.near].box
	var score := sight.box(box.position, box.end)
	return {"text": "Pick up the %s" % called(), "do": main.bottles.take.bind(main.bottles.near), "glass": true, "score": score} if score < INF else {}


func _physics_process(_delta: float) -> void:
	look(true)


func look(again := false) -> void:
	var player: Player = main.player
	now = {}
	chair = ""
	if player.inspecting or player.piloting or player.state in ["mantle", "ladder", "through", "hang", "vault"]:
		return
	if player.state != "sit":
		chair = main.wreck.aimed()
	for one in modes:
		var found: Dictionary = one.call()
		if found:
			now = found
			return
	var thing: Dictionary = player.target
	var other := best(Sight.of(player), again)
	if other and (thing.is_empty() or other.score < player.target_score):
		now = other
		return
	if thing:
		if player.state != "sit" and main.wreck.vacant(thing.id):
			now = {"text": "Sit on the %s%s" % [String(thing.name).to_lower(), main.about(thing)], "do": sit_on.bind(thing.id)}
		else:
			now = {"text": "%s%s" % [thing.name, main.about(thing)], "do": main.inspect.bind(true)}
		return
	for one in extra:
		var found: Dictionary = one.call()
		if found:
			now = found
			return
	if player.state == "sit":
		now = {"text": "Stand up", "do": player.stand_up}
		return
	var seat := bench()
	if seat:
		now = {"text": "Sit down", "do": player.sit.bind(seat.at, seat.yaw)}
	elif player.grounded and player.wish.length() < 0.1 and player.velocity.length() < 0.3:
		var place := [player.global_position, player.body.rotation.y, Engine.get_physics_frames() / 15]
		if place != stood:
			stood = place
			rim = player.brink()
		var out := rim
		if out != INF:
			now = {"text": "Sit on the edge", "do": player.sit_on_brink}


func called() -> String:
	return "bottle" if main.bottles.all[main.bottles.near].tall < 0.36 else "big bottle"


func put_or_pick() -> void:
	if main.player.piloting:
		main.drones.stop()
	elif main.rods.held >= 0:
		main.rods.drop()
	elif main.bottles.held >= 0:
		main.bottles.put_down()
	elif main.paint.held >= 0:
		main.paint.hold(-1)
	elif main.bottles.near >= 0:
		main.bottles.take(main.bottles.near)
	else:
		pick()


func pick() -> void:
	main.stones.pick_up()
	main.lessons.did("pick")


func sit_on(id: String) -> void:
	var one: Dictionary = main.wreck.chairs[id]
	main.player.sit(one.seat + Vector3(sin(one.yaw), 0, cos(one.yaw)) * 0.04, one.yaw, id)
	main.lessons.did("sit")


func bench() -> Dictionary:
	var here: Vector3 = main.player.global_position
	for seat: Array in SEATS:
		var flat := Vector2(seat[0].x - here.x, seat[0].z - here.z)
		if flat.length() > NEAR or main.crew.people.values().any(func(one: Dictionary) -> bool: return Vector2(one.body.global_position.x - seat[0].x, one.body.global_position.z - seat[0].z).length() < 0.45):
			continue
		var to: Vector3 = seat[1] - seat[0]
		return {"at": Vector3(seat[0].x, -0.02, seat[0].z), "yaw": atan2(to.x, to.z)}
	for seat: Dictionary in main.dunes.seats:
		if seat.at.distance_to(here) < NEAR and not main.folk.sits(seat.at) and not main.crew.people.values().any(func(one: Dictionary) -> bool: return one.body.global_position.distance_to(seat.at) < 0.45):
			return seat
	return {}


func use() -> void:
	if main.player.piloting:
		main.drones.act()
		return
	for machine: Arcade in [main.under.arcade, main.under.cycles]:
		if machine.playing:
			machine.stop()
			return
	look()
	if now:
		if main.player.state == "ground" and not main.player.body.armed:
			main.player.body.gesture("reach", 2.2)
		now.do.call()


func click(down: bool) -> void:
	if not down:
		main.paint.spraying = false
	elif main.player.piloting or main.under.arcade.playing or main.under.cycles.playing:
		return
	elif main.rods.held >= 0:
		main.rods.swing()
	elif main.bottles.held >= 0:
		main.bottles.throw_held()
		main.lessons.did("throw")
	elif main.paint.held >= 0:
		main.paint.spraying = true
		main.lessons.did("paint")
	elif chair and main.player.state == "ground":
		main.player.kick()
		var ahead: Vector3 = -Basis(Vector3.UP, main.player.yaw).z
		main.player.body.rotation.y = atan2(ahead.x, ahead.z)
		get_tree().create_timer(0.16).timeout.connect(main.wreck.smash.bind(chair, ahead, true))
		main.lessons.did("break")
	else:
		main.stones.aim()
		main.lessons.did("throw")


func words() -> String:
	var out: PackedStringArray = []
	if main.player.piloting:
		return "W A S D   Fly        Space   Up        Shift   Down        Q   Let go"
	if main.under.cycles.playing:
		return "W A S D   Steer        Space   Race again        E   Leave"
	if main.under.arcade.playing:
		return "A and D   Move        Space   Serve        E   Leave"
	if now:
		out.append("E   " + now.text)
	if main.under.cave.seat >= 0:
		out.append("W   Pump")
		out.append("S   Brake")
	elif main.rods.held >= 0:
		out.append("Click   Swing")
		out.append("Q   Put the rod away")
	elif main.bottles.held >= 0:
		out.append("Click   Throw the bottle")
		out.append("Q   Put it down")
	elif main.paint.held >= 0:
		out.append("Hold click   Paint")
		out.append("V   %s" % Paint.NAMES[main.paint.held].capitalize())
		out.append("Q   Put the can away")
	elif main.bottles.near >= 0 and not now.has("glass"):
		out.append("Q   Take the %s" % called())
	elif chair:
		out.append("Click   Break the chair")
	return "        ".join(out)
