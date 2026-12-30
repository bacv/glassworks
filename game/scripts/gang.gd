extends "res://scripts/dig.gd"

const OTHER := "bbbbbbbb0000"
const O := "bbbbbbbb"


class Wire extends Link:
	var sent: Array = []

	func _ready() -> void:
		set_process(false)

	func send(message: Dictionary) -> void:
		sent.append(message)


var wire: Wire
var place := Vector3(4.0, 0.1, 2.0)
var told: Array = []


func _physics_process(_delta: float) -> void:
	if wire:
		main.crew.hear({"id": OTHER, "name": "Bruno", "path": [[place.x, place.y, place.z, 0.0, 0, 0.0]]})
		for one: Dictionary in main.stones.news:
			if one.k == "party":
				told.append(one)
		main.stones.news = main.stones.news.filter(func(one: Dictionary) -> bool: return one.k != "party")


func says(message: Dictionary) -> void:
	message.k = "party"
	main.stones.hear(message, OTHER)


func hop(count: int) -> void:
	var player: Player = main.player
	for i in count:
		var z: float = Poles.TOPS[i][0]
		var goal := Dunes.AT + Vector3(Poles.X, 0, z)
		var way := goal - player.global_position
		player.yaw = atan2(-way.x, -way.z)
		if i == 0:
			player.wish = Vector2(0, -1)
			player.want_run = true
			for k in 200:
				await get_tree().physics_frame
				if player.global_position.z < Dunes.AT.z - 86.0:
					break
		player.wish = Vector2(0, -1)
		player.want_jump = true
		await get_tree().physics_frame
		player.want_jump = false
		for k in 80:
			await get_tree().physics_frame
			var left := player.global_position.z - goal.z
			player.wish = Vector2(0, -1) if left > 0.12 else Vector2.ZERO
			if left < 0.12:
				player.velocity.x *= 0.7
				player.velocity.z *= 0.7
			if player.grounded and k > 10:
				break
		player.wish = Vector2.ZERO
		await ticks(12)


func poles() -> void:
	var player: Player = main.player
	main.dunes.open()
	main.dunes.arrive(true, Dunes.AT + Vector3(Poles.X, 1.5, -80.0), 0.0)
	player.driven = true
	await ticks(20)
	await hop(9)
	check("hops over all nine poles", main.poles.best == 9 and main.poles.on_pole(player.global_position) == 9, [main.poles.best, player.global_position - Dunes.AT])
	player.place(Dunes.AT + Vector3(Poles.X + 1.5, 1.4, -104.0), 0.0)
	await ticks(30)
	check("falls into the sea", player.global_position.y < 0.2, player.global_position.y)
	await ticks(110)
	check("comes back on the jetty", player.global_position.distance_to(Dunes.AT + Poles.LEDGE) < 0.4 and player.grounded, player.global_position - Dunes.AT)
	player.place(Dunes.AT + Vector3(Poles.X + 1.5, 1.4, -92.0), 0.0)
	await ticks(150)
	check("wades where the sea is shallow", player.global_position.z - Dunes.AT.z < -91.0, player.global_position - Dunes.AT)
	main.dunes.arrive(false, Vector3(7.5, 0.1, 0.4), 0.0)
	player.driven = false
	await ticks(20)


func voices() -> void:
	var talk: Talk = main.talk
	talk.driven = true
	talk.open(true)
	wire.sent = []
	var sound := PackedVector2Array()
	for i in 48000:
		sound.append(Vector2.ONE * (0.4 * sin(TAU * 220.0 * i / 48000.0) + 0.2 * sin(TAU * 900.0 * i / 48000.0)))
	var began := Time.get_ticks_usec()
	talk.take(sound, 48000.0)
	var cost := (Time.get_ticks_usec() - began) / 1000.0
	var frames := wire.sent.filter(func(one: Dictionary) -> bool: return one.t == "voice")
	check("a second of speech is sent in small packets", frames.size() == 16 and frames.all(func(one: Dictionary) -> bool: return one.data.length() < 900), [frames.size(), frames[0].data.length(), "%.1f ms" % cost])
	var error := 0.0
	var power := 0.0
	var n := 0
	for f in range(2, frames.size()):
		var back := Talk.unpack(Marshalls.base64_to_raw(frames[f].data))
		for i in back.size():
			var t := float(f * Talk.FRAME + i) / Talk.RATE
			var best := INF
			for shift: float in [0.0, 0.5, 1.0]:
				var s := t + shift * 0.75 / 12000.0
				best = minf(best, absf(back[i].x - (0.4 * sin(TAU * 220.0 * s) + 0.2 * sin(TAU * 900.0 * s))))
			error += best * best
			power += 0.1
			n += 1
	check("and sounds the same on the other side", 10.0 * log(power / error) / log(10.0) > 18.0, "%.1f dB" % (10.0 * log(power / error) / log(10.0)))
	for one: Dictionary in frames.slice(0, 6):
		talk.hear({"id": OTHER, "n": one.n, "data": one.data})
	await ticks(4)
	check("a player nearby is heard", talk.speakers.has(OTHER) and talk.speakers[OTHER].player.playing and talk.talking(OTHER), talk.speakers.keys())
	talk.hear({"id": OTHER, "n": "x", "data": 4})
	talk.hear({"id": OTHER, "n": 99, "data": "AAAA"})
	talk.open(false)
	await ticks(90)
	check("and stops", not talk.speakers[OTHER].player.playing, "")
	main.stones.news = []
	talk.call_out(0)
	talk.call_out(1)
	check("one call at a time", main.stones.news.filter(func(one: Dictionary) -> bool: return one.k == "call").size() == 1, main.stones.news)
	var before: int = main.crew.people[OTHER].body.find_children("*", "AudioStreamPlayer3D", true, false).size()
	main.stones.hear({"k": "call", "n": 1, "w": true}, OTHER)
	check("the calls of others are heard", main.crew.people[OTHER].body.find_children("*", "AudioStreamPlayer3D", true, false).size() == before + 1, before)


func race() -> void:
	var party: Party = main.party
	var player: Player = main.player
	player.place(Vector3(7.5, 0.1, 0.4), 0.0)
	await ticks(10)
	party.start("race")
	check("a race waits at the place of the player", party.game().phase == "gather" and party.ring.position.distance_to(player.global_position) < 0.2 or not party.ring.visible, party.ring.position)
	says({"do": "join", "g": party.mine, "r": "run"})
	check("others join", party.game().who.has(O), party.game().who.keys())
	says({"do": "move", "g": party.mine, "at": [6.0, 0.05, -1.0]})
	main.settings.values.parkour = true
	await ticks(2)
	check("before the round everybody moves as they like", player.park.on, "")
	check("and may move the start", party.game().at.distance_to(Vector3(6, 0.05, -1)) < 0.01, party.game().at)
	player.place(Vector3(11.0, 0.1, 3.0), 0.0)
	party.go()
	await ticks(20)
	check("everyone stands at the start and waits", party.game().phase == "count" and player.global_position.distance_to(Vector3(6, 0.05, -1)) < 2.4 and party.still(), player.global_position)
	await ticks(330)
	check("in the round one rule counts for all", not player.park.on, "")
	check("the clock runs after five seconds", party.game().phase == "run" and not party.still() and party.banner.visible, party.big.text)
	await ticks(120)
	main.bell.ring(true)
	says({"do": "rang", "g": party.mine, "s": 1.25})
	await ticks(90)
	check("the faster one wins", party.game().phase == "over" and "Bruno" in party.game().win, party.game().win)
	await ticks(60 * 16)
	check("afterwards the own setting is back", player.park.on, "")
	main.settings.values.parkour = false
	await ticks(2)
	check("the race is cleared away", party.mine.is_empty() and party.seen.is_empty() and not party.banner.visible, party.seen)


func hide() -> void:
	var party: Party = main.party
	var player: Player = main.player
	party.quick = 0.05
	party.start("hide")
	party.go()
	check("nobody hides alone", party.game().phase == "gather", party.game().phase)
	says({"do": "join", "g": party.mine, "r": "seek"})
	party.go()
	await ticks(10)
	check("hiders run, seekers wait", party.game().phase == "hide" and party.role() == "hide" and not party.still(), party.role())
	check("players in the game are off the map", party.hidden(OTHER) and not main.crew.people[OTHER].tag.visible and main.hud.mesh.data.get("nodes", [1]).is_empty(), main.hud.mesh.data)
	player.place(Vector3(9.0, 0.1, 3.0), 0.0)
	await ticks(400)
	check("then hiders cannot move", party.game().phase == "seek" and party.still() and player.held, party.game().phase)
	var spot := player.global_position
	player.place(spot + Vector3(2, 0, 0), 0.0)
	await ticks(5)
	check("not even by a push", player.global_position.distance_to(spot) < 0.3, player.global_position)
	says({"do": "found", "g": party.mine, "w": party.me()})
	await ticks(5)
	check("found: the seekers win", party.game().phase == "over" and "found everybody" in party.game().win and not party.still(), party.game().win)
	party.leave()
	party.seen.clear()
	told.clear()
	var state := {"do": "state", "g": "zz1", "m": "hide", "h": O, "p": "gather", "l": 800.0, "at": [4, 0, 2], "w": [[O, "hide", 0]], "x": ""}
	says(state)
	party.join("zz1", "seek")
	await ticks(3)
	check("asks to join the game of another", told.any(func(one: Dictionary) -> bool: return one.do == "join" and one.g == "zz1" and one.r == "seek"), told.size())
	state.w = [[O, "hide", 0], [party.me(), "seek", 0]]
	says(state)
	state.p = "hide"
	state.f = 1
	state.l = 5.0
	says(state)
	await ticks(5)
	check("the leader may allow parkour for all", player.park.on, "")
	check("the seeker waits in the dark", party.curtain.visible and party.still(), party.phase)
	state.p = "seek"
	state.l = 200.0
	says(state)
	player.place(place + Vector3(1.4, 0, 0), 0.0)
	await ticks(20)
	main.use.look()
	check("finds a hider close by", main.use.now.get("text", "") == "Found you!" and not party.curtain.visible, main.use.now)
	told.clear()
	main.use.use()
	await ticks(3)
	check("and tells the leader", told.any(func(one: Dictionary) -> bool: return one.do == "found" and one.w == O), told)
	for i in 8:
		await ticks(60)
	check("takes over when the leader is silent", party.game().get("host", "") == party.me(), party.game())
	party.leave()
	await ticks(5)
	says({"do": "state", "g": 5, "p": []})
	says({"do": "state", "g": "a", "m": "race", "h": O, "p": "gather", "l": "x", "at": [0, 0, 0], "w": [[1, 2, 3]]})
	check("nonsense is ignored", not party.seen.has("a") and party.mine.is_empty(), party.seen.keys())
	party.open(true)
	await ticks(3)
	check("the panel offers both games", party.rows.get_children().filter(func(one: Node) -> bool: return one is Button).size() >= 3, "")
	party.open(false)


func run() -> void:
	main.me = "aaaaaaaa1111"
	main.hud.called.text = "Ada"
	wire = Wire.new(0)
	main.add_child(wire)
	main.link = wire
	await ticks(30)
	main.open_menu(false)
	await voices()
	await race()
	await hide()
	await poles()
	print("GANG %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)
