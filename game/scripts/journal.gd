class_name Journal
extends VBoxContainer

const Hints := preload("res://scripts/gen/hints.gd")
const Catalog := preload("res://scripts/gen/catalog.gd")
const WIDE := 640.0
const TALL := 430.0
const PAGES := ["Leads", "Suspects", "Scribbles", "Claims", "Lamps"]
const RUST := Color(0.52, 0.17, 0.06)

var main: Node3D
var hud: Hud
var page := 0
var tabs: Array[Button] = []
var roll: ScrollContainer
var body: VBoxContainer
var claims: VBoxContainer


func build(own: Hud) -> void:
	hud = own
	add_theme_constant_override("separation", 12)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	for i in PAGES.size():
		var tab := button(PAGES[i], turn_to.bind(i), row)
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.append(tab)
	roll = ScrollContainer.new()
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roll.custom_minimum_size = Vector2(WIDE + 16.0, TALL)
	add_child(roll)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	roll.add_child(body)
	claims = VBoxContainer.new()
	claims.add_theme_constant_override("separation", 4)
	claims.custom_minimum_size = Vector2(WIDE, TALL)
	claims.visible = false
	add_child(claims)


func button(text: String, do: Callable, to: Node) -> Button:
	var node := Button.new()
	node.text = text
	node.add_theme_font_size_override("font_size", 14)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(3)
		style.content_margin_left = 10
		style.content_margin_right = 10
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		style.bg_color = {"normal": Color(0.30, 0.24, 0.17), "hover": Color(0.42, 0.32, 0.20), "pressed": RUST, "hover_pressed": RUST, "disabled": Color(0.30, 0.24, 0.17, 0.3), "focus": Color(0, 0, 0, 0)}[state]
		node.add_theme_stylebox_override(state, style)
	node.add_theme_color_override("font_color", Hud.PALE)
	node.focus_mode = Control.FOCUS_NONE
	node.pressed.connect(do)
	to.add_child(node)
	return node


func line(text: String, size := 16, colour := Hud.INK, to: Node = body) -> Label:
	var node := hud.label(size, colour, to)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.custom_minimum_size = Vector2(WIDE, 0)
	node.text = text
	return node


func turn_to(to: int) -> void:
	page = to
	roll.scroll_vertical = 0
	show_page()


func show_page() -> void:
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(i == page)
	roll.visible = page != 3
	claims.visible = page == 3
	for old in body.get_children():
		body.remove_child(old)
		old.queue_free()
	match page:
		0: leads()
		1: accused()
		2: scribbles()
		4: lamps()


func gap(tall := 8.0) -> void:
	var node := Control.new()
	node.custom_minimum_size = Vector2(0, tall)
	body.add_child(node)


func leads() -> void:
	var locks: Locks = main.locks
	var hidden := 0
	line("Five locks each keep one true clue about one treasure. The notes on the walls tell how to open them.", 14, Color(Hud.INK, 0.75))
	for id: String in Riddles.ALL:
		if not locks.heard_of(id):
			hidden += 1
			continue
		gap(4)
		var one: Dictionary = Riddles.CASES[id]
		var notes: Array = locks.notes_of(id)
		var left: int = locks.unread(id).size()
		var state := "clue found" if locks.has_clue(id) else ("open: read the paper" if locks.is_open(id) else "%d of %d notes read" % [notes.size() - left, notes.size()])
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(WIDE, 0)
		body.add_child(row)
		var head := hud.label(20, Hud.INK, row)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.text = one.name
		var side := hud.label(14, Color(Hud.INK, 0.75), row)
		side.text = ("%s, " % one.place if locks.found(id) else "") + state
		if locks.has_clue(id):
			for i in locks.plan.clues[id].size():
				line(Riddles.plain(locks.plan.clues[id][i]), 18, RUST)
				line(Riddles.MEANS[locks.plan.sorts[id][i]], 13, Color(Hud.INK, 0.65))
			continue
		for spot: String in notes:
			if main.hunt.read.has(spot):
				line("“%s”  %s" % [main.hunt.by_id[spot].text, main.hunt.by_id[spot].room], 15)
		for text in locks.hints(id):
			line("Hint: " + text, 14, RUST)
		var tools := HBoxContainer.new()
		tools.add_theme_constant_override("separation", 8)
		body.add_child(tools)
		if locks.found(id):
			button("Stop following" if locks.goal.get("case", "") == id else "Follow on the compass", func() -> void:
				locks.follow(id)
				show_page(), tools)
		var step := int(locks.asked.get(id, 0))
		if step < 3 and not locks.is_open(id):
			button(["Where is it?", "Give me a hint", "Tell me the answer"][step], func() -> void:
				locks.hint(id)
				show_page(), tools)
	if hidden:
		gap()
		line("%s not heard of yet. Unread notes glint when you come near." % ("One lock" if hidden == 1 else "%d locks" % hidden), 14, Color(Hud.INK, 0.75))


func choices() -> Array:
	var rooms: Array = [["Any room", null]]
	for room: Dictionary in main.hunt.world.rooms:
		rooms.append([room.name, {"on": "room", "value": room.type}])
	var kinds: Array = [["Any kind", null]]
	for kind: String in Catalog.KINDS:
		kinds.append([String(Catalog.KINDS[kind].noun).capitalize(), {"on": "kind", "value": kind}])
	var colours: Array = [["Any colour", null]]
	for colour: String in Catalog.COLOURS:
		colours.append([colour.capitalize(), {"on": "colour", "value": colour}])
	var marks: Array = [["Any chalk mark", null]]
	for mark: String in Catalog.MARKS:
		marks.append(["Chalk " + mark, {"on": "mark", "value": mark}])
	return [["room", rooms], ["kind", kinds], ["colour", colours], ["mark", marks],
		["south", [["North or south", null], ["North half", {"on": "south", "value": 0}], ["South half", {"on": "south", "value": 1}]]],
		["east", [["West or east", null], ["West half", {"on": "east", "value": 0}], ["East half", {"on": "east", "value": 1}]]]]


func fitting() -> Array:
	var clues: Array = []
	for one: Array in choices():
		var pick := int(main.locks.suspects.get(one[0], 0))
		if pick > 0 and pick < one[1].size():
			clues.append(one[1][pick][1])
	return Hints.candidates(main.hunt.world, clues)


func accused() -> void:
	var locks: Locks = main.locks
	line("Choose what you make of the clues. The notebook only counts. It does not know whether you are right.", 14, Color(Hud.INK, 0.75))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	body.add_child(grid)
	for one: Array in choices():
		var pick := OptionButton.new()
		pick.custom_minimum_size = Vector2(WIDE / 2.0 - 5.0, 0)
		for choice: Array in one[1]:
			pick.add_item(choice[0])
		pick.select(clampi(int(locks.suspects.get(one[0], 0)), 0, one[1].size() - 1))
		pick.item_selected.connect(func(index: int) -> void:
			locks.suspects[one[0]] = index
			locks.keep()
			show_page.call_deferred())
		grid.add_child(pick)
	var fit := fitting()
	gap(4)
	line("Nothing fits. One of these must be wrong." if fit.is_empty() else ("One thing fits." if fit.size() == 1 else "%d things fit." % fit.size()), 20, RUST if fit.size() < 13 else Hud.INK)
	if fit.size() > 12:
		line("With twelve or fewer they are listed here.", 14, Color(Hud.INK, 0.75))
		return
	for id: String in fit:
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(WIDE, 0)
		body.add_child(row)
		var text := hud.label(16, Hud.INK, row)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var thing: Dictionary = main.hunt.by_id[id]
		text.text = "%s, %s, chalk %s%s" % [thing.name, thing.room, thing.chalk, main.mark(thing)]
		button("Show me", func() -> void:
			locks.follow_thing(id)
			main.open_notebook(false), row)


func scribbles() -> void:
	var many := 0
	for id: String in main.hunt.read:
		if main.hunt.by_id.has(id) and main.hunt.by_id[id].type == "hint" and not id.begins_with("lock.") and String(main.locks.plan.spots.get(id, {}).get("case", "")).is_empty():
			many += 1
			line("“%s”  %s" % [main.hunt.by_id[id].text, main.hunt.by_id[id].room], 15)
	if many == 0:
		line("Nothing yet.", 15)


func lamps() -> void:
	var quests: Quests = main.quests
	line("%d of 36 lamps burn on the board in the Furnace Hall. Each puzzle lights one." % quests.solved.size(), 14, Color(Hud.INK, 0.75))
	line("You have found %s." % main.hunt.score(), 16)
	line("Every three puzzles tell you about one treasure. Find that thing and claim it.", 14, Color(Hud.INK, 0.75))
	for n in Quests.GROUPS.size():
		var clues: Array = Quests.GROUPS[n].filter(func(id: String) -> bool: return quests.done(id)).map(func(id: String) -> String: return quests.clue(id).get_slice(": ", 1))
		if clues:
			gap(4)
			line("Treasure no. %d: %d of 3 clues" % [n + 1, clues.size()], 18, RUST)
			line(" ".join(clues), 15)
	gap(4)
	line("Power to the stack", 20, RUST)
	line("Storage, Delivery and Blockchain have no power. Bring it into the yard, follow the three cables and mend them, then wire up the three boxes.", 14, Color(Hud.INK, 0.75))
	for text: String in main.power.told():
		line("“%s”" % text, 15)
	var hidden: PackedStringArray = []
	for id: String in Quests.ALL:
		var one: Dictionary = Quests.ALL[id]
		if not quests.known.has(id):
			var room: String = main.place_at(Scraps.ALL[id][0][0])
			if room not in hidden:
				hidden.append(room)
			continue
		gap(4)
		line("%s%s" % [one.name, "  (solved)" if quests.done(id) else ""], 20, RUST if quests.done(id) else Hud.INK)
		var said := quests.told(id)
		var left: int = Scraps.ALL[id].size() - String.num_int64(int(quests.known[id]), 2).count("1")
		if said:
			line("“%s”" % said, 15)
		if left and not quests.done(id):
			line("%s of the writing about it %s still somewhere near." % ["One part" if left == 1 else "%d parts" % left, "is" if left == 1 else "are"], 13, Color(Hud.INK, 0.6))
		if quests.done(id):
			continue
		if quests.asked.has(id):
			line("Hint: " + one.hint, 14, RUST)
		else:
			var row := HBoxContainer.new()
			body.add_child(row)
			button("Give me a hint", func() -> void:
				quests.asked[id] = 1
				quests.keep()
				show_page(), row)
	if hidden.size():
		gap()
		line("Scraps nobody has read yet, among others in: %s." % ", ".join(hidden), 14, Color(Hud.INK, 0.75))
