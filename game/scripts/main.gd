extends Node3D

const KEYS := {
	"forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE], "run": [KEY_SHIFT], "inspect": [KEY_E], "notebook": [KEY_TAB], "talk": [KEY_T, KEY_ENTER], "lamp": [KEY_F], "pick": [KEY_Q], "claim": [KEY_C], "low": [KEY_C], "wave": [KEY_G], "dance": [KEY_B],
	"colour": [KEY_V], "party": [KEY_M], "call0": [KEY_1], "call1": [KEY_2], "call2": [KEY_3], "call3": [KEY_4],
}

const STATES := {"worked": "worked, not claimed", "sent": "claim sent", "empty": "not a treasure", "treasure": "a treasure"}

var places: Array = []
var purse := ""
var wanted: Array = []
var look: Look
var hunt: Hunt
var link: Link
var player: Player
var hud: Hud
var grade: ShaderMaterial
var opened := {}
var crew: Crew
var wreck: Wreck
var paint: Paint
var use: Use
var replay: Replay
var folk: Folk
var feats: Feats
var birds: Birds
var bell: Bell
var toys: Toys
var locks: Locks
var rods: Rods
var animals: Animals
var under: Under
var play: Play
var fair: Fair
var explorer: Explorer
var loft: Loft
var beach: Beach
var stood := ""
var dunes: Dunes
var state := "offline"
var direct := 0
var served := false
var reveal: Reveal
var crowned := ""
var first_place := {}
var shown_treasures := {}
var settings: Settings
var quality: Quality
var thrift: Thrift
var units_in := 0.0
var frames: Frames
var drones: Drones
var tale: Tale
var quests: Quests
var power: Power
var makers: Makers
var guests: Guests
var talk: Talk
var poles: Poles
var party: Party
var graded: CanvasLayer
var wardrobe: Wardrobe
var ears: Ears
var glass: Glass
var bottles: Bottles
var stones: Stones
var mcp: Mcp
var me := "me"
var mate: Mate
var resume: Resume
var lessons: Lessons
var since_told := 0.0


func argument(key: String, fallback := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return fallback


func clock(stage: String) -> void:
	if argument("timing") or OS.has_environment("GLASSWORKS_TIMING"):
		print("GLASSWORKS %s %d ms" % [stage, Time.get_ticks_msec()])


func first_picture() -> void:
	await RenderingServer.frame_post_draw
	clock("picture")
	for i in 60:
		await get_tree().process_frame
	clock("sixty")


static func sweep(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for inner in DirAccess.get_directories_at(folder):
		sweep(folder.path_join(inner))
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


func _ready() -> void:
	clock("engine")
	Shapes.baking = argument("run") == "bake"
	places = JSON.parse_string(FileAccess.get_file_as_string("res://world/factory.json")).places
	bind_keys()
	DisplayServer.window_set_title("Glassworks")
	if argument("run") in ["jiggle", "stage"]:
		set_process(false)
		set_process_unhandled_input(false)
		add_child(load("res://scripts/%s.gd" % argument("run")).new())
		return
	settings = Settings.new(not argument("shots") and not argument("run"))
	sweep("user://voice")
	Look.mode = argument("look", "baked")
	look = Look.new()
	add_child(look)
	clock("look")
	look.woods = Woods.new(look.site)
	look.add_child(look.woods)
	clock("woods")
	hunt = Hunt.new()
	add_child(hunt)
	clock("hunt")
	hunt.asked.connect(on_asked)
	hunt.worked.connect(on_worked)
	hunt.judged.connect(on_judged)
	hunt.told.connect(func(thing: Dictionary) -> void:
		feats.mark("notes", thing.id)
		remember("Your team read %s in the %s: \"%s\"" % [thing.id, thing.room, thing.text]))
	player = Player.new()
	player.position = Vector3(7.5, 0.1, 0.4)
	player.yaw = 1.35
	player.items = hunt.things
	add_child(player)
	player.focused.connect(on_focus)
	player.park.did.connect(func(what: String, great: bool) -> void:
		hud.trick(what, great, player.park.flow, player.park.streak)
		ears.crash("flap%d" % (randi() % 2), player.global_position + Vector3(0, 0.8, 0), -6.0 if great else -13.0))
	add_grade()
	hud = Hud.new()
	hud.settings = settings
	add_child(hud)
	clock("hud")
	hud.resumed.connect(func() -> void:
		if settings.values.toured or argument("agent"):
			open_menu(false)
		else:
			tale.play())
	hud.guided.connect(func() -> void: tale.play())
	hud.freed.connect(func() -> void:
		player.rescue()
		open_menu(false))
	player.edge = look.edge()
	hud.claimed.connect(claim)
	hud.name_chosen.connect(func(called: String) -> void:
		if link:
			link.send({"t": "name", "name": called}))
	hud.said.connect(on_said)
	crew = Crew.new()
	add_child(crew)
	crew.joined.connect(func(who: String) -> void:
		hud.add_line("", "%s is in the factory" % who, false)
		remember("%s, another player, is in the factory now." % who))
	crew.departed.connect(func(who: String) -> void:
		hud.add_line("", "%s left" % who, false)
		remember("%s, another player, left." % who))
	if argument("port"):
		link = Link.new(argument("port").to_int())
		link.closed.connect(get_tree().quit)
		link.received.connect(on_message)
		add_child(link)
	feats = Feats.new()
	feats.main = self
	add_child(feats)
	quality = Quality.new()
	quality.main = self
	add_child(quality)
	ears = Ears.new()
	ears.main = self
	add_child(ears)
	glass = Glass.new()
	glass.main = self
	add_child(glass)
	clock("glass")
	stones = Stones.new()
	stones.main = self
	add_child(stones)
	crew.acted.connect(stones.hear)
	bottles = Bottles.new()
	bottles.main = self
	add_child(bottles)
	clock("bottles")
	wreck = Wreck.new()
	wreck.main = self
	add_child(wreck)
	clock("wreck")
	thrift = Thrift.new()
	thrift.main = self
	add_child(thrift)
	quality.put(quality.now)
	clock("thrift")
	paint = Paint.new()
	paint.main = self
	add_child(paint)
	replay = Replay.new()
	replay.main = self
	add_child(replay)
	use = Use.new()
	use.main = self
	add_child(use)
	frames = Frames.new()
	frames.main = self
	add_child(frames)
	beach = Beach.new()
	beach.main = self
	add_child(beach)
	folk = Folk.new()
	folk.main = self
	add_child(folk)
	bell = Bell.new()
	bell.main = self
	add_child(bell)
	birds = Birds.new()
	birds.main = self
	add_child(birds)
	dunes = Dunes.new()
	dunes.main = self
	add_child(dunes)
	toys = Toys.new()
	toys.main = self
	add_child(toys)
	var later := func() -> void:
		locks = Locks.new()
		locks.main = self
		add_child(locks)
		hud.journal.main = self
	drones = Drones.new()
	drones.main = self
	add_child(drones)
	talk = Talk.new()
	talk.main = self
	add_child(talk)
	poles = Poles.new()
	poles.main = self
	add_child(poles)
	party = Party.new()
	party.main = self
	add_child(party)
	quests = Quests.new()
	quests.main = self
	add_child(quests)
	power = Power.new()
	power.main = self
	add_child(power)
	makers = Makers.new()
	makers.main = self
	add_child(makers)
	guests = Guests.new()
	guests.main = self
	add_child(guests)
	wardrobe = Wardrobe.new()
	wardrobe.main = self
	add_child(wardrobe)
	hud.fill_clothes(wardrobe)
	rods = Rods.new()
	rods.main = self
	add_child(rods)
	animals = Animals.new()
	animals.main = self
	add_child(animals)
	under = Under.new()
	under.main = self
	add_child(under)
	clock("under")
	play = Play.new()
	play.main = self
	add_child(play)
	fair = Fair.new()
	fair.main = self
	add_child(fair)
	explorer = Explorer.new()
	explorer.main = self
	add_child(explorer)
	loft = Loft.new()
	loft.main = self
	add_child(loft)
	lessons = Lessons.new()
	lessons.main = self
	tale = Tale.new()
	tale.main = self
	add_child(tale)
	add_child(lessons)
	clock("lessons")
	thrift.find_small()
	clock("small")
	later.call()
	settings.changed.connect(on_setting)
	hud.tuned.connect(quality.change)
	settings.values.graphics = ["automatic", "minimal", "low", "medium", "high"].find(argument("quality", "high")) if argument("quality") or argument("shots") else settings.values.graphics
	settings.values.agent = settings.values.agent or argument("agent") != "" and argument("agent").get_slice(":", 1) in [argument("role"), argument("agent")]
	settings.values.woman = settings.values.woman or argument("body") == "woman"
	settings.values.ps1 = settings.values.ps1 or Look.mode == "ps1"
	settings.announce()
	if Shapes.baking:
		print("BAKED ", Shapes.bake(look))
		get_tree().quit()
		return
	Shapes.close()
	look.brought.clear()
	clock("ready")
	first_picture()
	var helper := "studio" if argument("shots") else argument("run")
	if helper in ["studio", "drill", "meet", "walk", "spots", "hands", "solve", "roam", "nav", "smash", "backs", "pay", "witness", "verdict", "tour", "edges", "terrain", "tight", "soak", "prompts", "climb", "ticks", "chatter", "delay", "escort", "acts", "voyage", "pair", "ware", "fun", "dig", "games", "carnival", "hush", "survey", "leaps", "watts", "locals", "limbs", "clothes", "blend", "clues", "holes", "pilot", "lamps", "gang", "scrolls", "aims", "told", "graffiti", "trailer", "footage", "pace", "comeback"]:
		if DisplayServer.get_name() == "headless":
			hush.call_deferred()
		var node: Node = load("res://scripts/%s.gd" % helper).new()
		node.main = self
		add_child(node)
	else:
		if link and (settings.values.toured or argument("agent")):
			resume = Resume.new()
			resume.main = self
			add_child(resume)
		open_menu(true)


func bind_keys() -> void:
	for action: String in KEYS:
		InputMap.add_action(action)
		for key: Key in KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)


func add_grade() -> void:
	var canvas := CanvasLayer.new()
	var rect := ColorRect.new()
	grade = ShaderMaterial.new()
	grade.shader = load("res://shaders/grade.gdshader")
	grade.set_shader_parameter("ps1", 1.0 if Look.mode == "ps1" else 0.0)
	rect.material = grade
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(rect)
	add_child(canvas)
	graded = canvas


func show_grade() -> void:
	graded.visible = not quality or quality.now.detail > 0 or grade.get_shader_parameter("ps1") > 0.5


func on_setting(key: String, value: Variant) -> void:
	match key:
		"graphics":
			quality.choose(value)
		"limit":
			quality.limit(value)
		"ps1":
			set_ps1(value)
		"agent":
			open_door(value)
		"woman", "worn":
			dress(player.body, me, settings.values.woman, settings.values.worn)
			replay.dress()
		"parkour":
			if party == null or party.mine.is_empty():
				player.park.on = value
				player.park.reset()
		"zoom":
			player.zooming = false
		"mouse":
			player.turning = value
		"volume":
			AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value, 0.0001)))
		"bubbles":
			Bubbles.stay = Bubbles.STAYS[clampi(value, 0, Bubbles.STAYS.size() - 1)]
		"fullscreen":
			if DisplayServer.get_name() != "headless" and not argument("shots") and not argument("run"):
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_MAXIMIZED)


func dress(body: Body, id: String, woman: bool, worn := 0) -> void:
	var look := Wardrobe.adapt(Figure.look(id, woman), worn)
	if look != body.get_meta("look", {}):
		body.set_meta("look", look)
		body.wear(look)
		wardrobe.fit(body, worn)


func open_door(on: bool) -> void:
	if on and mcp == null:
		var file := "user://agent.key"
		var key := FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else ""
		if key.length() < 32:
			key = Crypto.new().generate_random_bytes(20).hex_encode()
			var out := FileAccess.open(file, FileAccess.WRITE)
			out.store_string(key)
			out.close()
			FileAccess.set_unix_permissions(file, 0x180)
		mcp = Mcp.new(argument("agent", str(Mcp.PORT)).to_int(), key)
		mcp.main = self
		add_child(mcp)
		hud.agent_text.text = mcp.command()
	elif not on and mcp:
		mcp.queue_free()
		mcp = null
		if mate:
			mate.queue_free()
			mate = null
	hud.agent_row.visible = on


func remember(text: String) -> void:
	if mate:
		mate.note({"text": text})


func set_ps1(on: bool) -> void:
	grade.set_shader_parameter("ps1", 1.0 if on else 0.0)
	show_grade()
	RenderingServer.global_shader_parameter_set("ps1", 1.0 if on else 0.0)


func open_menu(on: bool) -> void:
	player.zooming = false
	hud.menu.visible = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func on_focus(thing: Dictionary) -> void:
	var item: bool = not thing.is_empty() and thing.type == "item"
	RenderingServer.global_shader_parameter_set("focus_low", thing.low - Vector3.ONE * 0.03 if item else Vector3.ONE * 9999.0)
	RenderingServer.global_shader_parameter_set("focus_high", thing.high + Vector3.ONE * 0.03 if item else Vector3.ONE * 9999.0)


func mark(thing: Dictionary) -> String:
	if hunt.results.has(thing.id):
		return "   (%s)" % STATES[hunt.results[thing.id]]
	if thing.type == "hint":
		return "   (read)" if hunt.read.has(thing.id) else "   (new)"
	return ""


func about(thing: Dictionary) -> String:
	return "%s%s" % [", chalk %s" % thing.chalk if thing.has("chalk") else "", mark(thing)]


func inspect(on: bool) -> void:
	player.inspecting = on
	hud.paper.visible = on
	if on:
		opened = player.target
		hunt.inspect(opened)
		power.looked_at(opened)
		lessons.did("read" if opened.type == "hint" else "inspect")
		hud.show_thing(opened, 0.0)


func on_asked(thing: Dictionary) -> void:
	if link:
		link.send({"t": "inspect", "item": thing.hash})


func on_worked(thing: Dictionary) -> void:
	hud.announce("%s: worked. Claim it if you think it is a treasure." % thing.name)
	remember("%s (%s) is worked. Whether it is a treasure shows only after your teammate sends a claim, which %s." % [thing.name, thing.id, "is free here" if state == "server only" else "costs gas"])


func on_judged(thing: Dictionary, treasure: bool) -> void:
	if treasure:
		show_treasure(thing, true)
		remember("%s (%s) IS A TREASURE. The claim is confirmed." % [thing.name, thing.id])
	else:
		remember("%s (%s) was claimed. It is not a treasure." % [thing.name, thing.id])


func claim(ids: Array) -> void:
	wanted = ids.filter(func(id: String) -> bool: return hunt.results.get(id, "") == "worked")
	if wanted.is_empty() or link == null:
		return
	if state != "server only":
		hud.announce("Asking your blockchain node.")
	link.send({"t": "wallet"})


func settle(message: Dictionary) -> void:
	if wanted.is_empty():
		return
	var why := missing(message)
	if why:
		wanted = []
		hud.announce(why)
		hud.add_line("", "Nothing was sent or paid. " + why)
		remember("Your teammate tried to claim, but could not. " + why)
		return
	if state == "server only" or message.has("error"):
		pay()
	elif not hud.confirm.open():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hud.confirm.ask(wanted.map(func(id: String) -> String: return "%s (%s)" % [hunt.by_id[id].name, room_name(id)]), message, Hunt.TREASURES, hunt.world.items.size(), confirmed)


func confirmed(good: bool) -> void:
	if not hud.notebook.visible and not hud.menu.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if good:
		pay()
		return
	wanted = []
	hud.announce("Nothing was sent or paid.")
	remember("Your teammate looked at the price of a claim and decided not to pay.")


static func missing(message: Dictionary) -> String:
	var error := String(message.get("error", ""))
	if error == "no blockchain module":
		return ""
	if error == "claims are off":
		return "Claims are switched off on this game server."
	if error == "no game server":
		return "Claims go to the game server, and there is no connection to it yet."
	if "syncing" in error:
		return "Your blockchain node is still catching up with the network. Try again a little later."
	if "no wallet" in error:
		return "Your blockchain node has no wallet yet. Claims are paid from it."
	if error:
		return "To claim, start the blockchain module in Logos Basecamp and try again."
	if int(message.get("balance", 0)) <= 0:
		return "Your wallet is empty. A claim needs a little money for gas."
	return ""


func pay() -> void:
	var ids := wanted.filter(func(id: String) -> bool: return hunt.results.get(id, "") == "worked")
	var hashes := ids.map(func(id: String) -> String: return hunt.by_id[id].hash)
	wanted = []
	if hashes.is_empty():
		return
	link.send({"t": "claim", "items": hashes})
	hud.announce(("Sending %d claim%s to the game server." if state == "server only" else "Paying for %d claim%s from your wallet.") % [hashes.size(), "" if hashes.size() == 1 else "s"])
	lessons.did("claim")
	remember("Your teammate sent %d claims: %s" % [hashes.size(), ", ".join(ids)])


func wallet_line(message: Dictionary) -> String:
	if message.has("error"):
		return missing(message) if missing(message) else "Claims are free here."
	var cost := "The last one cost %d" % int(message.last) if message.get("last") else "A claim costs a small fee"
	return "%s, never more than %d. Your wallet has %d." % [cost, int(message.limit), int(message.balance)]


func show_worked() -> void:
	var worked := []
	for id: String in hunt.results:
		worked.append({"id": id, "name": "%s, %s" % [hunt.by_id[id].name, room_name(id)], "state": hunt.results[id]})
	hud.list_claims(worked)


func open_notebook(on: bool) -> void:
	player.zooming = false
	hud.notebook.visible = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	if on:
		hud.journal.show_page()
		show_worked()
		hud.purse.text = purse
		if link:
			link.send({"t": "wallet"})
		lessons.did("notebook")


func room_name(id: String) -> String:
	for one: Dictionary in hunt.world.items:
		if one.id == id:
			return hunt.world.rooms[one.room].name
	return ""


func show_treasure(thing: Dictionary, fresh: bool) -> void:
	if shown_treasures.has(thing.id):
		return
	shown_treasures[thing.id] = true
	reveal = Reveal.new(thing, fresh)
	add_child(reveal)


func on_said(text: String) -> void:
	hud.add_line("You", text, true, me)
	Speech.of(player.body, me).say(text)
	lessons.did("talk")
	remember("Your teammate says: %s" % text)
	if link:
		link.send({"t": "chat", "text": text})


func on_message(message: Dictionary) -> void:
	match message.get("t"):
		"welcome":
			hunt.hear(message)
			me = String(message.get("me", me))
			dress(player.body, me, settings.values.woman, settings.values.worn)
			for id: String in hunt.results:
				if hunt.results[id] == "treasure":
					show_treasure(hunt.by_id[id], false)
			hud.called.text = message.name
			state = String(message.link)
			hud.free = state == "server only"
			hud.network.text = network()
			link.send({"t": "wallet"})
		"link":
			state = String(message.state)
			hud.network.text = network()
		"near":
			direct = int(message.get("n", 0))
			served = bool(message.get("server", false))
			hud.network.text = network()
		"place":
			if resume:
				resume.hear(message)
		"feat":
			feats.hear(message)
		"work", "done", "sent":
			hunt.hear(message)
			if message.t == "sent" and hud.notebook.visible:
				show_worked()
		"wallet":
			purse = wallet_line(message)
			hud.purse.text = purse
			settle(message)
		"paid", "landed", "final", "unsent", "waiting":
			hunt.hear(message)
			if hunt.by_hash.has(message.item):
				var what: String = hunt.by_hash[message.item].name
				var news: String = {
					"paid": "%s: claim posted, you paid %d." % [what, int(message.get("fee", 0))],
					"final": "%s: your claim is final on the chain." % what,
					"landed": "%s: your claim is in the chain. The answer follows." % what,
					"waiting": "%s: your claim waits and is tried again. %s" % [what, String(message.get("why", "")).left(120)],
					"unsent": "%s: claim not sent. %s" % [what, String(message.get("why", "")).left(120)],
				}[message.t]
				hud.add_line("", news)
				remember(news)
			link.send({"t": "wallet"})
		"verdict":
			hunt.hear(message)
			var prize := Hunt.prize_of(message)
			if message.found and (message.mine or int(message.place) < int(first_place.get(prize, 1 << 30))):
				first_place[prize] = mini(int(first_place.get(prize, 1 << 30)), int(message.place))
				var who: String = "You" if message.mine else String(message.who).left(24)
				crowned = "%s found %s%s" % [who, Hunt.title(prize), " first" if message.place == 1 else ", after %d other%s" % [int(message.place) - 1, "" if message.place == 2 else "s"]]
				hud.crown("You found a treasure" if message.mine else "A treasure was found", crowned + "." + ("\nYou have found %s." % hunt.score() if message.mine else ""))
				remember(crowned + ".")
			elif message.mine and not message.found:
				hud.add_line("", "Your claim was checked. It is not a treasure.")
		"chat":
			if message.get("old", false):
				return
			hud.add_line(String(message.get("who", "?")).left(24), String(message.get("text", "")).left(240), true, String(message.get("id", "")) + ("+" if String(message.get("who", "")).ends_with("(agent)") else ""))
			var one := crew.speaker(String(message.get("id", "")), String(message.get("who", "")))
			if not one.is_empty():
				Speech.of(one.body, String(message.id) + ("+" if one.name.ends_with("(agent)") else "")).say(String(message.get("text", "")))
			remember("%s, another player, says: %s" % [String(message.get("who", "?")).left(24), String(message.get("text", "")).left(240)])
		"peer":
			crew.hear(message)
		"trouble":
			hud.announce(String(message.text).left(200))
			hud.toast_left = 14.0
			hud.add_line("", String(message.text).left(200))
		"rules":
			hud.add_line("", "Claims are %s on this server." % ("free" if message.claims else "closed"), false)
			link.send({"t": "wallet"})
		"left":
			crew.leave(String(message.get("id", "")))
		"notice":
			hud.announce(String(message.get("text", "")).left(120))


func zoom(down: bool) -> void:
	var click: bool = settings.values.zoom == 1
	if not down:
		player.zooming = player.zooming and click
	elif not (hud.menu.visible or hud.entry.visible or hud.notebook.visible or party.panel.visible or player.inspecting or player.piloting):
		player.zooming = not (click and player.zooming)
		lessons.did("zoom")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		zoom(event.pressed)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		settings.put("fullscreen", not settings.values.fullscreen)
	elif hud.confirm.open():
		if event.is_action_pressed("ui_cancel"):
			hud.confirm.answer(false)
	elif event.is_action_pressed("ui_cancel"):
		if hud.entry.visible:
			hud.close_chat()
		elif hud.notebook.visible:
			open_notebook(false)
		elif party.panel.visible:
			party.open(false)
		elif player.inspecting:
			inspect(false)
		else:
			open_menu(not hud.menu.visible)
	elif hud.menu.visible or hud.entry.visible:
		return
	elif event.is_action_pressed("party") and not hud.notebook.visible:
		party.open(not party.panel.visible)
	elif party.panel.visible or party.still() and ["inspect", "pick", "dance"].any(func(what: String) -> bool: return event.is_action_pressed(what)):
		return
	elif ["call0", "call1", "call2", "call3"].any(func(what: String) -> bool: return event.is_action_pressed(what)):
		talk.call_out(["call0", "call1", "call2", "call3"].find_custom(func(what: String) -> bool: return event.is_action_pressed(what)))
	elif event.is_action_pressed("inspect"):
		if player.inspecting:
			inspect(false)
		else:
			use.use()
	elif player.inspecting and ["forward", "back", "left", "right"].any(func(way: String) -> bool: return event.is_action_pressed(way)):
		inspect(false)
	elif event.is_action_pressed("pick"):
		use.put_or_pick()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and (not event.pressed or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not player.inspecting):
		use.click(event.pressed)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		paint.shift(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif event is InputEventPanGesture:
		paint.slide(event.delta.y)
	elif event.is_action_pressed("colour"):
		paint.shift(-1 if Input.is_key_pressed(KEY_SHIFT) else 1)
	elif event.is_action_pressed("claim") and player.inspecting and opened.type == "item":
		claim([opened.id])
	elif event.is_action_pressed("wave"):
		wave()
	elif event.is_action_pressed("dance"):
		play.dance()
		lessons.did("dance")
	elif event.is_action_pressed("lamp"):
		player.lamp.visible = not player.lamp.visible
		lessons.did("lamp")
	elif event.is_action_pressed("notebook"):
		open_notebook(not hud.notebook.visible)
	elif event.is_action_pressed("talk"):
		hud.open_chat()
		get_viewport().set_input_as_handled()


func wave() -> void:
	if player.body.waving > 0.6:
		return
	player.body.waving = 2.0
	feats.count("waves")
	lessons.did("wave")
	stones.news.append({"k": "wave"})
	greet(player.global_position, true)


func greet(at: Vector3, mine: bool) -> void:
	explorer.greeted(at, mine)
	for one: Dictionary in folk.cast.values():
		if one.form.visible and one.form.global_position.distance_to(at) < 9.0:
			one.form.waving = 2.2


func network() -> String:
	var fast := "" if direct == 0 else ", fast connection to %d player%s" % [direct, "" if direct == 1 else "s"]
	return "Network: %s%s%s" % [state, ", on the game server" if served else "", fast]


func notes() -> String:
	var lines: PackedStringArray = []
	for id: String in hunt.read:
		if hunt.by_id.has(id):
			lines.append("%s\n     %s, %s" % [hunt.by_id[id].text, hunt.by_id[id].name, hunt.by_id[id].room])
	return "\n\n".join(lines) if lines else "Nothing yet. Look for notes, graffiti and scrawls on the walls."


func tell(delta: float) -> void:
	since_told += delta
	if not link or since_told < Link.STEP:
		return
	since_told = fmod(since_told, Link.STEP)
	var p := player.global_position
	var extra: Array = stones.news + (mate.share() if mate else [])
	stones.news = []
	link.tell([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(player.body.rotation.y, 0.01),
		Parkour.code(player.shown, maxi(0, Crew.STATES.find(player.shown))), Parkour.hint(player.shown, player.flat_speed())], extra, crew.get("feed"))


func _process(delta: float) -> void:
	tell(delta)
	var here := place_at(player.global_position)
	if here != stood:
		stood = here
		feats.mark("places", here)
	var waiting := locks.here_unread(here)
	hud.turn_compass(player.yaw, here, waiting)
	hud.lead.text = locks.lead()
	var camera := get_viewport().get_camera_3d()
	if camera:
		look.adapt(camera.global_position, delta)
	player.held = hud.busy() or dunes.moving or under.beaming or under.arcade.playing or under.cycles.playing or player.piloting or party.still() or tale.playing
	if player.held:
		paint.spraying = false
	units_in -= delta
	if units_in <= 0.0:
		units_in = 0.1
		show_units(Riddles.ALL.filter(locks.has_clue).size())
	hud.prompt.text = "" if player.inspecting else use.words()
	if player.inspecting and opened.type == "item":
		var share := hunt.progress(opened.id)
		hud.bar.value = share
		if share < 1.0:
			hud.verdict.text = "Working it on one core. You can walk away; it keeps going." if link else "Start the game from Basecamp to work items."
		else:
			hud.verdict.text = {
				"worked": "Worked. Nobody can see from this whether it hides a treasure. Press C to send a claim, if you think it does. " + purse,
				"sent": "Your claim is sent. The answer comes soon.",
				"empty": "Claimed. It is not a treasure.",
				"treasure": "This is a treasure, and you found it.",
			}[hunt.results.get(opened.id, "worked")]


func show_units(clues: int) -> void:
	hud.kit.tell({"stones": stones.pocket, "bright": stones.pocket, "clues": clues, "clues_of": Riddles.ALL.size(), "notes": hunt.world.spots.filter(func(spot: Dictionary) -> bool: return hunt.read.has(spot.id)).size(), "done": hunt.results.size(), "things": hunt.world.items.size(), "job": hunt.by_id[hunt.active].name if hunt.active else "", "share": snappedf(hunt.progress(hunt.active), 0.01) if hunt.active else hunt.results.size() / float(hunt.world.items.size())})
	var nodes := []
	for id: String in crew.people:
		var one: Dictionary = crew.people[id]
		if nodes.size() < 12 and not party.hidden(id.trim_suffix("+")) and is_instance_valid(one.get("body")):
			var to: Vector3 = one.body.global_position - player.global_position
			var flat := Vector2(to.x, to.z).rotated(player.yaw)
			nodes.append((flat.normalized() * minf(30.0, 5.0 + sqrt(flat.length()) * 3.2)).snappedf(1.0))
	var on: bool = link != null and state != "offline"
	hud.mesh.tell({"count": 1 + crew.people.size(), "bright": crew.people.size(), "direct": direct, "nodes": nodes, "bars": 4 if served else 3 if direct else 2 if on else 0, "state": "SERVER" if served else "DIRECT" if direct else "MESH" if on else "OFFLINE", "called": hud.called.text.to_upper().left(14) if hud.called.text else "NO NAME"})
	hud.can.visible = paint.held >= 0
	if paint.held >= 0:
		hud.can.tell({"held": paint.held, "bright": paint.held, "range": snappedf(paint.widths[-1] / Paint.WIDEST, 0.05) if paint.widths else 0.0})


func hush() -> void:
	ears.set_process(false)
	for sound: AudioStreamPlayer3D in find_children("*", "AudioStreamPlayer3D", true, false):
		sound.stop()


func halls() -> Array:
	var out: Array = hunt.world.rooms.filter(func(room: Dictionary) -> bool: return not room.outdoor)
	for place: Dictionary in places:
		if not "oof" in place.name:
			out.append({"name": place.name, "outdoor": false, "rect": [place.low[0] * 10, place.low[2] * 10, place.high[0] * 10, place.high[2] * 10]})
	return out


func place_at(p: Vector3) -> String:
	if Dunes.over_there(p):
		return dunes.place(p)
	if Under.below(p):
		return under.place_of(p)
	var yard := "Yard"
	for room: Dictionary in hunt.world.rooms:
		var r: Array = room.rect
		if p.x * 10 >= r[0] and p.x * 10 <= r[2] and p.z * 10 >= r[1] and p.z * 10 <= r[3]:
			if not room.outdoor:
				return room.name if p.y < room.height / 10.0 else "Roof of the %s" % room.name
	for place: Dictionary in places:
		var low := Vector3(place.low[0], place.low[1], place.low[2])
		if AABB(low, Vector3(place.high[0], place.high[1], place.high[2]) - low).has_point(p):
			return place.name
	if look.deep(p) > 0.05:
		return "forest"
	if p.distance_to(Vector3(12, 0, 22)) < 7.0:
		return "workers' resting place by the creek"
	if p.distance_to(Vector3(-30.5, 0, -84)) < 9.0:
		return "camp with the tent"
	return yard if p.z > 10.0 and p.z < 21.0 and p.x < 36.0 else "meadow round the factory"
