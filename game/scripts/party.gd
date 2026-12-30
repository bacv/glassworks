class_name Party
extends Node3D

const TALL := 580.0
const COUNT := 5.0
const RUN := 600.0
const HIDE := 120.0
const SEEK := 300.0
const OVER := 14.0
const GATHER := 900.0
const SILENT := 6.0
const GONE := 12.0
const RING := 3.0
const MOST := 16
const TOUCH := 2.3
const NAMES := {"race": "Race to the bell", "hide": "Hide and seek"}
const PHASES := ["gather", "count", "run", "hide", "seek", "over"]

var roll: ScrollContainer
var main: Node3D
var seen := {}
var mine := ""
var wish := {}
var since := 0.0
var asked := 0.0
var clock := 0.0
var phase := ""
var anchor := Vector3.INF
var started := 0.0
var rang := false
var results := {}
var judge_in := 0.0
var curtain: ColorRect
var veil: Label
var banner: PanelContainer
var big: Label
var small: Label
var panel: PanelContainer
var rows: VBoxContainer
var ring: Node3D
var drawn := ""
var beat := 0
var quick := 1.0


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	curtain = ColorRect.new()
	curtain.color = Color(0.015, 0.018, 0.02, 0.985)
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.visible = false
	layer.add_child(curtain)
	veil = main.hud.label(26, Hud.PALE, curtain)
	veil.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	veil.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner = PanelContainer.new()
	var case := Lcd.box(Lcd.GLASS, 5, Lcd.CASE)
	case.set_content_margin_all(9)
	case.content_margin_left = 18
	case.content_margin_right = 18
	banner.add_theme_stylebox_override("panel", case)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.hud.add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 74)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	banner.visible = false
	var column: VBoxContainer = main.hud.column(banner, 0)
	big = main.hud.label(33, Lcd.INK, column)
	small = main.hud.label(15, Lcd.INK, column)
	panel = PanelContainer.new()
	panel.theme = Hud.radio()
	panel.custom_minimum_size = Vector2(640, 0)
	main.hud.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.visible = false
	var edge := Hud.scroller(panel)
	roll = edge.get_parent()
	rows = main.hud.column(edge, 9)
	ring = Node3D.new()
	ring.visible = false
	add_child(ring)
	var hoop := TorusMesh.new()
	hoop.inner_radius = RING - 0.06
	hoop.outer_radius = RING + 0.04
	Toys.shape(ring, Vector3(0, 0.05, 0), hoop, main.toys.glow(Color(1.0, 0.72, 0.25), 2.0))
	Toys.tube(ring, Vector3(0, 9.0, 0), 0.05, 18.0, main.toys.glow(Color(1.0, 0.72, 0.25, 0.4), 1.4))
	main.use.modes.append(offer)


static func short(id: String) -> String:
	return id.left(8)


func me() -> String:
	return short(main.me) if main.me else "me"


func game() -> Dictionary:
	return seen.get(mine, {})


func role() -> String:
	return game().get("who", {}).get(me(), {}).get("role", "")


func out() -> bool:
	return bool(game().get("who", {}).get(me(), {}).get("out", false))


func person(id: String) -> Dictionary:
	for key: String in main.crew.people:
		if short(key) == id and not key.ends_with("+"):
			return main.crew.people[key]
	return {}


func called(id: String) -> String:
	if id == me():
		return main.hud.called.text if main.hud.called.text else "You"
	return String(person(id).get("name", "Somebody")).left(24)


func many(one: Dictionary, as_role: String) -> int:
	return one.who.values().filter(func(each: Dictionary) -> bool: return each.role == as_role and not each.out).size()


func still() -> bool:
	if mine.is_empty() or out():
		return false
	match game().get("phase", ""):
		"count":
			return true
		"hide":
			return role() == "seek"
		"seek":
			return role() == "hide" and anchor.is_finite()
	return false


func hidden(full: String) -> bool:
	var id := short(full)
	for one: Dictionary in seen.values():
		if one.phase in ["hide", "seek"] and one.who.has(id) and not one.who[id].out:
			return true
	return false


func start(mode: String) -> void:
	leave()
	var id := "%s%d" % [me().left(4), Time.get_ticks_msec() % 100000]
	seen[id] = {"mode": mode, "host": me(), "phase": "gather", "left": GATHER, "at": main.player.global_position, "who": {me(): {"role": "run" if mode == "race" else "hide", "out": false}}, "win": "", "age": 0.0, "fast": 0}
	mine = id
	spread(id)


func join(id: String, as_role: String) -> void:
	if mine != id:
		leave()
	wish = {"g": id, "role": as_role}
	asked = 0.0
	ask()


func ask() -> void:
	send({"do": "join", "g": wish.g, "r": wish.role})


func leave() -> void:
	wish = {}
	if mine.is_empty():
		return
	var one := game()
	var id := mine
	if one and one.host == me():
		one.who.erase(me())
		if one.who.is_empty():
			end(one, "")
			one.left = 0.0
		else:
			one.host = one.who.keys()[0]
			settle(one)
		spread(id)
	else:
		send({"do": "leave", "g": id})
	mine = ""
	calm()


func send(message: Dictionary) -> void:
	message.k = "party"
	main.stones.news.append(message)


func spread(id: String) -> void:
	var one: Dictionary = seen.get(id, {})
	if one.is_empty():
		return
	var who: Array = []
	for each: String in one.who:
		who.append([each, one.who[each].role, int(one.who[each].out)])
	since = 0.0
	send({"do": "state", "g": id, "m": one.mode, "h": one.host, "p": one.phase, "l": snappedf(one.left, 0.1), "at": main.stones.cut(one.at), "w": who, "x": one.win, "f": one.fast})


func go() -> void:
	var one := game()
	if one.is_empty() or one.host != me() or one.phase != "gather":
		return
	if one.mode == "race":
		enter(one, "count", COUNT)
	else:
		var ids: Array = one.who.keys()
		if ids.size() < 2:
			main.hud.announce("Hide and seek needs two players.")
			return
		if many(one, "seek") == 0:
			one.who[ids.pick_random()].role = "seek"
		elif many(one, "hide") == 0:
			one.who[ids.pick_random()].role = "hide"
		enter(one, "hide", HIDE * quick)
	spread(mine)


func enter(one: Dictionary, to: String, seconds: float) -> void:
	one.phase = to
	one.left = seconds


func hear(raw: Dictionary, from: String) -> void:
	var id: Variant = raw.get("g")
	if not id is String or id.is_empty() or id.length() > 16:
		return
	var who := short(from)
	if raw.get("do") == "state":
		take(id, raw, who)
		return
	var one: Dictionary = seen.get(id, {})
	if one.is_empty() or one.host != me():
		return
	match raw.get("do"):
		"join":
			if one.phase == "gather" and one.who.size() < MOST:
				one.who[who] = {"role": "run" if one.mode == "race" else ("seek" if raw.get("r") == "seek" else "hide"), "out": false}
				spread(id)
		"leave":
			drop(one, who)
			spread(id)
		"move":
			var at: Vector3 = main.stones.vector(raw.get("at"))
			if one.phase == "gather" and one.who.has(who) and at.is_finite() and at.length() < 1000.0:
				one.at = at
				spread(id)
		"rang":
			if one.who.has(who) and (raw.get("s") is float or raw.get("s") is int):
				finish(one, who, float(raw.s))
		"found":
			var found: Variant = raw.get("w")
			if one.phase == "seek" and found is String and one.who.has(found) and one.who.has(who) and one.who[who].role == "seek":
				one.who[found].out = true
				settle(one)
				spread(id)


func drop(one: Dictionary, who: String) -> void:
	if one.who.has(who):
		if one.phase == "gather":
			one.who.erase(who)
		else:
			one.who[who].out = true
		settle(one)


func take(id: String, raw: Dictionary, from: String) -> void:
	var at: Vector3 = main.stones.vector(raw.get("at"))
	var list: Variant = raw.get("w")
	var old: Dictionary = seen.get(id, {})
	if not at.is_finite() or not list is Array or list.size() > MOST or not raw.get("h") is String:
		return
	if not raw.get("m") in NAMES or not raw.get("p") in PHASES or not (raw.get("l") is float or raw.get("l") is int):
		return
	if old.is_empty() and seen.size() > 12 or old and from != old.host and not old.who.has(from):
		return
	if old and old.host == me() and from > me():
		return
	var who := {}
	for each: Variant in list:
		if each is Array and each.size() == 3 and each[0] is String and each[1] in ["run", "hide", "seek"]:
			who[each[0]] = {"role": each[1], "out": int(each[2]) == 1}
	seen[id] = {"mode": raw.m, "host": raw.h, "phase": raw.p, "left": clampf(float(raw.l), 0.0, GATHER), "at": at, "who": who, "win": String(raw.get("x", "")).left(120), "age": 0.0, "fast": int(raw.f) if raw.get("f") is float or raw.get("f") is int else -1}
	if wish.get("g", "") == id and who.has(me()):
		mine = id
		wish = {}
	if mine == id and not who.has(me()):
		mine = ""
		calm()
	if old.is_empty() and raw.p == "gather" and mine.is_empty():
		var what: String = "a race to the bell from the %s" % main.place_at(at + Vector3(0, 0.5, 0)) if raw.m == "race" else "hide and seek"
		main.hud.announce("%s wants to play %s. Press M to join." % [called(from), what])
		main.ears.once("coin", -6.0)


func settle(one: Dictionary) -> void:
	if one.phase in ["gather", "over"]:
		return
	if one.mode == "race":
		if many(one, "run") == 0:
			end(one, "Nobody rang the bell.")
	elif many(one, "hide") == 0:
		end(one, "The seekers found everybody.")
	elif many(one, "seek") == 0:
		end(one, "No seeker is left. The hiders win.")


func end(one: Dictionary, text: String) -> void:
	one.win = text
	enter(one, "over", OVER)


func finish(one: Dictionary, who: String, seconds: float) -> void:
	if one.phase != "run" or one.who[who].out or results.has(who):
		return
	if results.is_empty():
		judge_in = 1.0
	results[who] = seconds


func bell() -> void:
	var one := game()
	if one.get("phase", "") != "run" or phase != "run" or rang or out():
		return
	rang = true
	var seconds := snappedf(clock - started, 0.01)
	if one.host == me():
		finish(one, me(), seconds)
	else:
		send({"do": "rang", "g": mine, "s": seconds})


func quarry() -> String:
	var one := game()
	if one.get("phase", "") != "seek" or role() != "seek" or out():
		return ""
	var here: Vector3 = main.player.global_position
	var best := ""
	var least := TOUCH
	for id: String in one.who:
		var body: Node3D = person(id).get("body")
		if one.who[id].role != "hide" or one.who[id].out or body == null:
			continue
		var away := body.global_position.distance_to(here)
		var clear := [0.4, 1.0, 1.5].any(func(up: float) -> bool: return main.player.cast(here + Vector3(0, 1.4, 0), body.global_position + Vector3(0, up, 0)).is_empty())
		if away < least and clear:
			least = away
			best = id
	return best


func offer() -> Dictionary:
	var id := quarry()
	return {"text": "Found you!", "do": catch.bind(id)} if id else {}


func catch(id: String) -> void:
	var one := game()
	main.ears.once("found", -4.0)
	main.hud.announce("You found %s." % called(id))
	if one.host == me():
		one.who[id].out = true
		settle(one)
		spread(mine)
	else:
		send({"do": "found", "g": mine, "w": id})


func calm() -> void:
	phase = ""
	anchor = Vector3.INF
	curtain.visible = false
	banner.visible = false
	ring.visible = false


func slot(one: Dictionary) -> Vector3:
	var ids: Array = one.who.keys()
	ids.sort()
	var angle: float = TAU * ids.find(me()) / maxi(1, ids.size())
	for far: float in [1.6, 1.0, 0.5, 0.0]:
		var p: Vector3 = one.at + Vector3(cos(angle), 0, sin(angle)) * far
		var hit: Dictionary = main.player.cast(p + Vector3(0, 1.2, 0), p - Vector3(0, 0.8, 0))
		if hit and absf(hit.position.y - one.at.y) < 0.5 and main.frames.fits(hit.position + Vector3(0, 0.06, 0)):
			return hit.position + Vector3(0, 0.05, 0)
	return one.at + Vector3(0, 0.05, 0)


func set_free() -> void:
	var player: Player = main.player
	if player.piloting:
		main.drones.stop()
	if main.under.cave.seat >= 0:
		main.under.cave.leave()
	for machine: Arcade in [main.under.arcade, main.under.cycles]:
		if machine.playing:
			machine.stop()
	if player.inspecting:
		main.inspect(false)


func line_up(one: Dictionary) -> void:
	set_free()
	var player: Player = main.player
	player.stand_up()
	player.state = "ground"
	player.velocity = Vector3.ZERO
	rang = false
	results = {}
	beat = 0
	var there := Dunes.over_there(one.at)
	if there != Dunes.over_there(player.global_position):
		if there:
			main.dunes.open()
		main.dunes.arrive(there, one.at)
	var goal := slot(one)
	var way: Vector3 = Bell.AT - goal
	player.place(goal, atan2(-way.x, -way.z))


func changed(one: Dictionary) -> void:
	phase = one.phase
	match phase:
		"count":
			line_up(one)
		"run":
			started = clock
			main.ears.once("horn", -3.0)
			main.hud.announce("Go! The first to ring the bell over the Great Hall wins.")
		"hide":
			anchor = Vector3.INF
			main.ears.once("horn", -8.0)
			if role() == "seek":
				set_free()
			else:
				main.hud.announce("Hide! You have two minutes. After that you cannot move.")
		"seek":
			main.ears.once("horn", -3.0)
			if role() == "seek":
				main.hud.announce("Find them. Go close and press E.")
			elif Dunes.over_there(main.player.global_position):
				main.hud.announce("The dunes are outside the game. You lose this one.")
				give_up()
			elif not out():
				set_free()
				main.hud.announce("Stay still. You are off the map, and your name is hidden.")
		"over":
			main.ears.once("answer", -3.0)
			main.hud.announce(one.win)
			main.hud.add_line("", one.win)
			main.remember("%s ended: %s" % [NAMES[one.mode], one.win])


func give_up() -> void:
	var one := game()
	one.who[me()].out = true
	if one.host == me():
		settle(one)
		spread(mine)
	else:
		send({"do": "leave", "g": mine})


func lead(one: Dictionary, delta: float) -> void:
	since += delta
	judge_in -= delta
	if one.phase == "run" and results and judge_in <= 0.0:
		var best: String = results.keys().reduce(func(a: String, b: String) -> String: return a if results[a] <= results[b] else b)
		end(one, "%s rang the bell first, after %.1f seconds." % [called(best), results[best]])
		results = {}
		spread(mine)
	if one.left <= 0.0 and one.phase in ["count", "run", "hide", "seek"]:
		match one.phase:
			"count":
				enter(one, "run", RUN)
			"hide":
				enter(one, "seek", SEEK * quick)
			"run":
				end(one, "Nobody rang the bell in time.")
			"seek":
				var free: Array = one.who.keys().filter(func(id: String) -> bool: return one.who[id].role == "hide" and not one.who[id].out)
				end(one, "%s stayed hidden. The hiders win." % " and ".join(free.map(called)))
		spread(mine)
	for id: String in one.who.keys():
		var each: Dictionary = one.who[id]
		each.lost = 0.0 if id == me() or person(id) else each.get("lost", 0.0) + delta
		if each.lost > GONE and not each.out:
			drop(one, id)
			spread(mine)
	if since > 1.0:
		spread(mine)


func inherit(one: Dictionary) -> void:
	var heirs: Array = one.who.keys().filter(func(id: String) -> bool: return id != one.host and (id == me() or person(id)))
	heirs.sort()
	if heirs and heirs[0] == me():
		var before: String = one.host
		one.host = me()
		drop(one, before)
		spread(mine)


func _physics_process(delta: float) -> void:
	clock += delta
	for id: String in seen.keys():
		var each: Dictionary = seen[id]
		each.age = 0.0 if each.host == me() else each.age + delta
		each.left = maxf(0.0, each.left - delta)
		if each.left <= 0.0 and each.phase in ["over", "gather"] or each.age > SILENT * 2.0:
			seen.erase(id)
			if mine == id:
				mine = ""
				calm()
	if wish:
		asked += delta
		if not seen.has(wish.g) or asked > 6.0:
			wish = {}
		elif fmod(asked, 1.0) < delta:
			ask()
	var one := game()
	if one and one.age > SILENT:
		inherit(one)
	if one and one.host == me():
		lead(one, delta)
	if one and one.phase != phase:
		changed(one)
	show_start()
	one = game()
	rules(one)
	if one.is_empty():
		return
	if one.phase == "seek" and role() == "hide" and not out():
		freeze()
	if one.phase == "count" and ceili(one.left) != beat:
		beat = ceili(one.left)
		main.ears.once("tick", -4.0)
	draw(one)


func rules(one: Dictionary) -> void:
	var wanted: bool = main.settings.values.parkour
	if one and one.phase in ["count", "run", "hide", "seek"] and not out() and one.fast >= 0:
		wanted = one.fast == 1
	if main.player.park.on != wanted:
		main.player.park.on = wanted
		main.player.park.reset()


func freeze() -> void:
	var player: Player = main.player
	if not anchor.is_finite():
		if player.grounded or player.state in ["ladder", "sit"]:
			anchor = player.global_position
	elif player.state != "sit" and player.global_position.distance_to(anchor) > 0.8:
		player.velocity = Vector3.ZERO
		player.place(anchor, player.yaw)


func show_start() -> void:
	var at := Vector3.INF
	var one := game()
	if one.is_empty():
		for each: Dictionary in seen.values():
			if each.mode == "race" and each.phase == "gather":
				at = each.at
	elif one.mode == "race" and one.phase in ["gather", "count"]:
		at = one.at
	ring.visible = at.is_finite()
	if ring.visible:
		ring.position = at


static func time(seconds: float) -> String:
	return "%02d:%02d" % [ceili(seconds) / 60, ceili(seconds) % 60]


func draw(one: Dictionary) -> void:
	var here: Vector3 = main.player.global_position
	var words := ["", ""]
	match one.phase:
		"gather":
			var more: String = "START %d M AWAY" % roundi(here.distance_to(one.at)) if one.mode == "race" else "%d SEEK" % many(one, "seek")
			words = [NAMES[one.mode].to_upper(), "%d PLAYERS     %s     M  OPEN" % [one.who.size(), more]]
		"count":
			words = [str(ceili(one.left)), "GET READY"]
		"run":
			var gone := clock - started
			words = ["%02d:%04.1f" % [int(gone) / 60, fmod(gone, 60.0)], "BELL %d M AWAY     %d M UP" % [roundi(Dunes.flat(here, Bell.AT)), maxi(0, roundi(Bell.AT.y - here.y - 1.6))]]
		"hide":
			words = [time(one.left), "WAIT" if role() == "seek" else "HIDE"]
		"seek":
			words = [time(one.left), "%d STILL HIDDEN" % many(one, "hide")]
			if role() == "hide" and not out():
				words[1] = "DO NOT MOVE     " + words[1] + "     M  LEAVE AND LOSE"
		"over":
			words = ["GAME OVER", one.win.to_upper()]
	banner.visible = not main.hud.busy()
	big.text = words[0]
	small.text = words[1]
	curtain.visible = one.phase == "hide" and role() == "seek" and not out()
	if curtain.visible:
		veil.text = "You seek.\n\nThe others are hiding.\n%s" % time(one.left)


func open(on: bool) -> void:
	main.player.zooming = false
	panel.visible = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	drawn = ""


func _process(_delta: float) -> void:
	for id: String in main.crew.people:
		main.crew.people[id].tag.visible = not hidden(id.trim_suffix("+"))
	if not panel.visible:
		return
	var now := mine + str(wish)
	for id: String in seen:
		now += id + seen[id].phase + seen[id].host
		for each: String in seen[id].who:
			now += called(each) + seen[id].who[each].role + str(seen[id].who[each].out)
	if now != drawn:
		drawn = now
		fill()
	var tall := minf(rows.get_combined_minimum_size().y, TALL)
	if not is_equal_approx(roll.custom_minimum_size.y, tall):
		roll.custom_minimum_size.y = tall
		panel.reset_size()
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)


func fill() -> void:
	for old in rows.get_children():
		rows.remove_child(old)
		old.queue_free()
	var top: Label = main.hud.label(24, Hud.PALE, rows)
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top.text = "GAMES WITH OTHERS"
	if game():
		fill_own(game())
	else:
		fill_all()
	main.hud.press("Close", open.bind(false), rows)


func fill_own(one: Dictionary) -> void:
	var hud: Hud = main.hud
	hud.says("%s: %s" % [NAMES[one.mode].to_upper(), {"gather": "waiting for players", "over": one.win}.get(one.phase, "running")], rows, Hud.AMBER)
	for id: String in one.who:
		var each: Dictionary = one.who[id]
		hud.says(called(id) + {"seek": "   seeks", "hide": "   hides", "run": ""}[each.role] + ("   out" if each.out else "") + ("   (leads)" if id == one.host else ""), rows)
	if one.phase == "gather":
		if one.host == me():
			hud.press("Parkour for everybody: %s" % ("on" if one.fast == 1 else "off"), swap_rules, rows)
		elif one.fast >= 0:
			hud.says("Parkour is %s for everybody in this game." % ("on" if one.fast == 1 else "off"), rows)
		if one.mode == "race":
			hud.press("Move the start to where I stand", move_start, rows)
		else:
			hud.press("I want to hide" if role() == "seek" else "I want to seek", swap, rows)
		if one.host == me():
			hud.press("Start", begin, rows, true).custom_minimum_size = Vector2(0, 38)
		else:
			hud.says("%s starts the game." % called(one.host), rows)
	hud.press("Leave" if one.phase in ["gather", "over"] else "Leave and lose", quit, rows)


func fill_all() -> void:
	var hud: Hud = main.hud
	for id: String in seen:
		var each: Dictionary = seen[id]
		if each.phase != "gather":
			hud.says("%s is running, led by %s." % [NAMES[each.mode], called(each.host)], rows)
			continue
		hud.says("%s, led by %s, %d in" % [NAMES[each.mode].to_upper(), called(each.host), each.who.size()], rows, Hud.AMBER)
		for as_role: String in (["run"] if each.mode == "race" else ["hide", "seek"]):
			hud.press({"run": "Join the race", "hide": "Join and hide", "seek": "Join and seek"}[as_role], enlist.bind(id, as_role), rows, true).custom_minimum_size = Vector2(0, 38)
	hud.says("The first to ring the bell over the Great Hall wins. The start can be anywhere, and everyone who joined may move it.", rows)
	hud.press("New race to the bell, starting here", found_game.bind("race"), rows)
	hud.says("Hiders get two minutes to hide while the seekers wait in the dark. Then the hiders cannot move for five minutes.", rows)
	hud.press("New hide and seek", found_game.bind("hide"), rows)


func enlist(id: String, as_role: String) -> void:
	open(false)
	join(id, as_role)


func found_game(mode: String) -> void:
	open(false)
	start(mode)


func begin() -> void:
	open(false)
	go()


func quit() -> void:
	open(false)
	leave()


func move_start() -> void:
	var one := game()
	open(false)
	if one.is_empty():
		return
	one.at = main.player.global_position
	if one.host == me():
		spread(mine)
	else:
		send({"do": "move", "g": mine, "at": main.stones.cut(one.at)})


func swap_rules() -> void:
	var one := game()
	if one.is_empty() or one.host != me():
		return
	one.fast = 0 if one.fast == 1 else 1
	spread(mine)


func swap() -> void:
	var one := game()
	var other := "hide" if role() == "seek" else "seek"
	if one.host == me():
		one.who[me()].role = other
		spread(mine)
	else:
		send({"do": "join", "g": mine, "r": other})
