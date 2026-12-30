class_name Hud
extends CanvasLayer

const LINES := 300
const TALL := 0.46
const PAPER := Color(0.82, 0.76, 0.62)
const INK := Color(0.13, 0.10, 0.08)
const PALE := Color(0.93, 0.91, 0.84)
const AMBER := Color(0.93, 0.56, 0.20)

signal guided
signal resumed
signal freed
signal claimed(ids: Array)
signal said(text: String)
signal name_chosen(called: String)
signal tuned(key: String, value: Variant)

var prompt: Label
var paper: PanelContainer
var title: Label
var writing: Label
var bar: ProgressBar
var verdict: Label
var banner: VBoxContainer
var agent_row: HBoxContainer
var agent_text: LineEdit
var corner: VBoxContainer
var mesh: Lcd
var air: Label
var mission: Label
var tricks: Label
var fade: Tween
var free := false:
	set(to):
		free = to
		tell_mission()
var renderer := -1
var rolls: Array[ScrollContainer] = []
var kit: Lcd
var can: Lcd
var keys: Lcd
var compass: Lcd
var shade: ColorRect
var pages: Control
var clothes: GridContainer
var tabs: Array[Button] = []
var toast: Label
var notebook: PanelContainer
var journal: Journal
var lead: Label
var menu: PanelContainer
var claims: VBoxContainer
var confirm: Confirm
var purse: Label
var settings: Settings
var dot: Panel
var controls := {}
var called: LineEdit
var network: Label
var log_box: VBoxContainer
var scroll: ScrollContainer
var later: Array[String] = []
var entry: LineEdit
var toast_left := 0.0
var hand: Font


func _ready() -> void:
	layer = 2
	Lcd.open()
	hand = load("res://fonts/courier.ttf")
	hand.fallbacks = [ThemeDB.fallback_font]
	prompt = label(20, PALE)
	prompt.visible = false
	keys = Lcd.make("keys", Vector2(10, 34))
	add_child(keys)
	corner = VBoxContainer.new()
	corner.add_theme_constant_override("separation", 6)
	corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(corner)
	mesh = Lcd.make("mesh", Vector2(200, 100))
	kit = Lcd.make("kit", Vector2(200, 88))
	can = Lcd.make("can", Vector2(200, 70))
	for one: Lcd in [mesh, kit, can]:
		corner.add_child(one)
	can.visible = false
	compass = Lcd.make("way", Vector2(320, 54))
	add_child(compass)
	compass.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 14)
	lead = label(16, Color(1.0, 0.84, 0.55))
	lead.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 78)
	lead.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	lead.add_theme_constant_override("outline_size", 5)
	dot = Panel.new()
	var round_one := StyleBoxFlat.new()
	round_one.bg_color = Color(PALE, 0.8)
	round_one.set_corner_radius_all(3)
	round_one.set_border_width_all(1)
	round_one.border_color = Color(0, 0, 0, 0.55)
	dot.add_theme_stylebox_override("panel", round_one)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.custom_minimum_size = Vector2(6, 6)
	add_child(dot)
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dot.visible = false
	toast = label(24, PALE)
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.custom_minimum_size = Vector2(860, 0)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 112)
	tricks = label(20, AMBER)
	tricks.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	tricks.add_theme_constant_override("outline_size", 5)
	tricks.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 120)
	tricks.modulate.a = 0.0
	air = label(18, AMBER)
	air.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 52)
	air.visible = false
	build_paper()
	build_notebook()
	confirm = Confirm.new(self)
	build_menu()
	build_chat()


func label(size: int, colour: Color, to: Node = self) -> Label:
	var node := Label.new()
	node.add_theme_font_override("font", hand if colour.to_rgba32() | 255 == INK.to_rgba32() else Lcd.words)
	node.add_theme_font_size_override("font_size", size if colour.to_rgba32() | 255 == INK.to_rgba32() else maxi(11, roundi(size * 0.9)))
	node.add_theme_color_override("font_color", colour)
	if colour == PALE:
		node.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		node.add_theme_constant_override("shadow_outline_size", 6)
		node.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		node.add_theme_constant_override("outline_size", 5)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.grow_horizontal = Control.GROW_DIRECTION_BOTH
	to.add_child(node)
	return node


func sheet(colour: Color) -> PanelContainer:
	var node := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_content_margin_all(34)
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = 26
	node.add_theme_stylebox_override("panel", style)
	node.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	node.grow_horizontal = Control.GROW_DIRECTION_BOTH
	node.grow_vertical = Control.GROW_DIRECTION_BOTH
	node.visible = false
	add_child(node)
	return node


func column(to: Node, gap: int) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	to.add_child(node)
	return node


func build_paper() -> void:
	paper = sheet(PAPER)
	paper.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 60)
	paper.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var inside := column(paper, 14)
	title = label(26, INK, inside)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	writing = label(19, INK, inside)
	writing.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	writing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	writing.custom_minimum_size = Vector2(380, 0)
	bar = ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.001
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(380, 10)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(INK, 0.18)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.55, 0.24, 0.10)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)
	inside.add_child(bar)
	verdict = label(15, INK, inside)
	verdict.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	verdict.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var leave := label(14, Color(INK, 0.7), inside)
	leave.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	leave.text = "E or walk on to close"


func build_notebook() -> void:
	notebook = sheet(PAPER)
	var inside := column(notebook, 16)
	var heading := label(28, INK, inside)
	heading.text = "Notebook"
	journal = Journal.new()
	inside.add_child(journal)
	journal.build(self)
	claims = column(journal.claims, 4)
	purse = label(14, Color(INK, 0.75), journal.claims)
	purse.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	purse.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	purse.custom_minimum_size = Vector2(560, 0)
	var sunlight := label(15, Color(INK, 0.7), inside)
	sunlight.text = "Late afternoon. The sun stands in the south-west."


func list_claims(worked: Array) -> void:
	for old in claims.get_children():
		old.queue_free()
	if worked.is_empty():
		var none := label(16, INK, claims)
		none.text = "Nothing worked yet. Press E at a thing, and your computer works on it."
		return
	var heading := label(20, INK, claims)
	heading.text = "Worked things"
	var about := label(14, Color(INK, 0.75), claims)
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(560, 0)
	about.text = "Choose what to claim: some, all or none. " + ("Claims are free here, and the game server checks them." if free else "Every claim costs gas, and only the channel shows whether you were right.")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, minf(30.0 * worked.size(), 210.0))
	claims.add_child(scroll)
	var rows := column(scroll, 2)
	var chosen := {}
	var send := Button.new()
	var count := func() -> void:
		send.text = "Send %d claim%s" % [chosen.size(), "" if chosen.size() == 1 else "s"]
		send.disabled = chosen.is_empty()
	for one: Dictionary in worked:
		if one.state != "worked":
			var line := label(16, INK, rows)
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			line.text = "%s: %s" % [one.name, {"sent": "claim sent", "empty": "not a treasure", "treasure": "A TREASURE"}[one.state]]
			continue
		var box := CheckBox.new()
		box.text = one.name
		for state: String in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
			box.add_theme_color_override(state, INK)
		box.toggled.connect(func(on: bool) -> void:
			if on:
				chosen[one.id] = true
			else:
				chosen.erase(one.id)
			count.call())
		rows.add_child(box)
	count.call()
	send.pressed.connect(func() -> void:
		claimed.emit(chosen.keys()))
	claims.add_child(send)


func build_menu() -> void:
	shade = ColorRect.new()
	shade.color = Color(0.015, 0.02, 0.02, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.visible = false
	add_child(shade)
	menu = PanelContainer.new()
	menu.theme = radio()
	menu.custom_minimum_size = Vector2(1000, 630)
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	menu.visible = false
	menu.visibility_changed.connect(func() -> void: shade.visible = menu.visible)
	add_child(menu)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 26)
	menu.add_child(halves)
	var left := column(halves, 6)
	left.custom_minimum_size = Vector2(250, 0)
	var logo := TextureRect.new()
	logo.texture = load("res://logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.custom_minimum_size = Vector2(290, 92)
	left.add_child(logo)
	var under := label(14, Color(AMBER, 0.9), left)
	under.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	under.text = "LOGOS MESH / FIELD UNIT 04"
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	left.add_child(gap)
	var start := press("Play", func() -> void: resumed.emit(), left, true)
	start.custom_minimum_size = Vector2(0, 54)
	start.add_theme_font_size_override("font_size", 22)
	press("How to play", func() -> void: guided.emit(), left)
	pages = Control.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for one: Array in [["Mission", page_mission], ["Clothes", page_clothes], ["Graphics", page_graphics], ["Sound", page_sound], ["Controls", page_controls], ["AI agent", page_agent], ["Credits", page_credits]]:
		var inside := VBoxContainer.new()
		inside.add_theme_constant_override("separation", 10)
		inside.set_anchors_preset(Control.PRESET_FULL_RECT)
		inside.visible = false
		pages.add_child(inside)
		var tab := press(one[0], show_page.bind(pages.get_child_count() - 1), left)
		tab.toggle_mode = true
		tabs.append(tab)
		var top := label(22, PALE, inside)
		top.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		top.text = one[0].to_upper()
		var rule := ColorRect.new()
		rule.color = Color(AMBER, 0.55)
		rule.custom_minimum_size = Vector2(0, 1)
		inside.add_child(rule)
		var body := column(scroller(inside), 10)
		one[1].call(body)
		rolls.append(inside.get_child(-1))
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(push)
	press("I am stuck", func() -> void: freed.emit(), left)
	press("Leave", func() -> void: get_tree().quit(), left)
	halves.add_child(pages)
	settings.changed.connect(show_setting)
	show_page(0)


func page_credits(body: Node) -> void:
	for one: Array in JSON.parse_string(FileAccess.get_file_as_string("res://world/credits.json")):
		for i in 2:
			var node := label([15, 12][i], [PALE, Color(PALE, 0.65)][i], body)
			node.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			node.text = one[i]


func show_page(index: int) -> void:
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(i == index)
		pages.get_child(i).visible = i == index
	rolls[index].scroll_vertical = 0


static func scroller(to: Node) -> MarginContainer:
	var roll := ScrollContainer.new()
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roll.follow_focus = true
	to.add_child(roll)
	var edge := MarginContainer.new()
	edge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edge.add_theme_constant_override("margin_right", 14)
	roll.add_child(edge)
	return edge


static func radio() -> Theme:
	Lcd.open()
	var look := Theme.new()
	look.default_font = Lcd.words
	look.default_font_size = 15
	var case := Lcd.box(Color(0.055, 0.065, 0.068, 0.97), 10, Color(0.24, 0.27, 0.28))
	case.set_content_margin_all(28)
	case.shadow_color = Color(0, 0, 0, 0.6)
	case.shadow_size = 30
	look.set_stylebox("panel", "PanelContainer", case)
	for kind: String in ["Button", "OptionButton"]:
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			var style := Lcd.box(Color(0.10, 0.12, 0.125), 3, Color(0.22, 0.25, 0.26))
			style.content_margin_left = 14
			style.content_margin_right = 14
			style.content_margin_top = 6 if kind == "OptionButton" else 9
			style.content_margin_bottom = 6 if kind == "OptionButton" else 9
			if state == "hover":
				style.bg_color = Color(0.17, 0.20, 0.21)
				style.border_color = AMBER
			elif "pressed" in state:
				style.bg_color = Lcd.GLASS
			elif state == "focus":
				style.draw_center = false
				style.border_color = AMBER
			look.set_stylebox(state, kind, style)
		look.set_color("font_color", kind, PALE)
		look.set_color("font_hover_color", kind, PALE)
		look.set_color("font_pressed_color", kind, Lcd.INK)
		look.set_color("font_hover_pressed_color", kind, Lcd.INK)
	var field := Lcd.box(Lcd.GLASS, 3, Color(0, 0, 0, 0.6))
	field.set_content_margin_all(9)
	for state: String in ["normal", "read_only", "focus"]:
		look.set_stylebox(state, "LineEdit", field)
	look.set_color("font_color", "LineEdit", Lcd.INK)
	look.set_color("font_uneditable_color", "LineEdit", Lcd.INK)
	look.set_color("font_placeholder_color", "LineEdit", Color(Lcd.INK, 0.5))
	look.set_color("caret_color", "LineEdit", Lcd.INK)
	var track := Lcd.box(Color(0.16, 0.19, 0.19), 2)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var filled := Lcd.box(Lcd.GLASS, 2)
	filled.content_margin_top = 4
	filled.content_margin_bottom = 4
	look.set_stylebox("slider", "HSlider", track)
	look.set_stylebox("grabber_area", "HSlider", filled)
	look.set_stylebox("grabber_area_highlight", "HSlider", filled)
	var groove := Lcd.box(Color(0.10, 0.12, 0.125), 2)
	groove.content_margin_left = 5
	groove.content_margin_right = 5
	look.set_stylebox("scroll", "VScrollBar", groove)
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		look.set_stylebox(state, "VScrollBar", Lcd.box(AMBER if state != "grabber" else Color(AMBER, 0.7), 2))
	var sheet_one := Lcd.box(Color(0.09, 0.105, 0.11), 3, Color(0.3, 0.33, 0.34))
	sheet_one.set_content_margin_all(8)
	look.set_stylebox("panel", "PopupMenu", sheet_one)
	look.set_stylebox("hover", "PopupMenu", Lcd.box(Color(0.25, 0.29, 0.27), 2))
	return look


func press(text: String, do: Callable, to: Node, first := false) -> Button:
	var node := Button.new()
	node.text = text
	node.alignment = HORIZONTAL_ALIGNMENT_LEFT
	node.pressed.connect(do)
	if first:
		for state: String in ["normal", "hover", "pressed", "focus"]:
			var style := Lcd.box({"normal": AMBER, "hover": AMBER.lightened(0.2), "pressed": AMBER.darkened(0.2), "focus": Color.TRANSPARENT}[state], 3, PALE if state == "focus" else Color.TRANSPARENT)
			style.content_margin_left = 16
			style.draw_center = state != "focus"
			node.add_theme_stylebox_override(state, style)
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			node.add_theme_color_override(state, Color(0.09, 0.05, 0.02))
	to.add_child(node)
	return node


func says(text: String, to: Node, colour := Color(PALE, 0.82)) -> Label:
	var node := label(16, colour, to)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.add_theme_constant_override("line_spacing", 6)
	node.text = text
	return node


func table(to: Node) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 5)
	to.add_child(grid)
	return grid


func tell_mission() -> void:
	if not mission:
		return
	var side := "Every three puzzles give you the clues to one treasure. A solved puzzle sets itself back, so everybody can solve all of them.\n\n"
	var cost := "Claims are free here, and the game server checks them." if free else "Every claim costs gas, and only then you learn whether you were right."
	mission.text = side + "Tab opens the notebook, with leads and hints. Inspect a thing, and your computer works on it. Then you may claim it. " + cost


func page_mission(to: Node) -> void:
	says("Thirteen things in this factory hide a treasure. Thirty-six puzzles lead to twelve of them, five locks to the thirteenth. Notes all over the place tell how they work.", to)
	mission = says("", to)
	tell_mission()
	says("YOUR NAME ON THE MESH", to, AMBER)
	called = LineEdit.new()
	called.placeholder_text = "Your name"
	called.max_length = 24
	called.text_submitted.connect(func(text: String) -> void: name_chosen.emit(text))
	called.focus_exited.connect(func() -> void: name_chosen.emit(called.text))
	to.add_child(called)
	says("LINK", to, AMBER)
	network = says("Playing alone. Start from Basecamp to play with others.", to)


func page_clothes(to: Node) -> void:
	says("Clothes hang on pegs around the factory. What you once put on stays yours, and you can change here. The others see what you wear.", to)
	clothes = table(to)


func fill_clothes(from: Wardrobe) -> void:
	for i in Wardrobe.ALL.size():
		var caption := says("", clothes)
		caption.custom_minimum_size = Vector2(230, 0)
		var node := OptionButton.new()
		node.add_item("Off")
		node.add_item("On")
		node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		node.item_selected.connect(func(index: int) -> void:
			if from.on(i) != (index == 1):
				from.change(i))
		clothes.add_child(node)
	var update := func() -> void:
		for i in Wardrobe.ALL.size():
			var one: Dictionary = Wardrobe.ALL[i]
			clothes.get_child(i * 2).text = one.name.capitalize() if from.found(i) else "? ? ?"
			clothes.get_child(i * 2 + 1).disabled = not from.found(i)
			clothes.get_child(i * 2 + 1).select(int(from.on(i)))
	settings.changed.connect(func(key: String, _value: Variant) -> void:
		if key in ["found", "worn"]:
			update.call())
	update.call()


func page_graphics(to: Node) -> void:
	var grid := table(to)
	setting(grid, "graphics", "Level", list("graphics", Quality.NAMES))
	setting(grid, "limit", "Frame limit", list("limit", Quality.LIMITS))
	setting(grid, "renderer", "Renderer", list("renderer", Quality.RENDERERS))
	var again := press("Restart with this renderer", restart, to, true)
	again.custom_minimum_size = Vector2(0, 38)
	again.visible = false
	settings.changed.connect(func(key: String, value: Variant) -> void:
		if key == "renderer":
			if renderer < 0:
				renderer = value
			again.visible = value != renderer)
	var rate := says("", to)
	var clock := Timer.new()
	clock.wait_time = 0.5
	clock.autostart = true
	clock.timeout.connect(func() -> void: rate.text = "%d frames per second, %s" % [Engine.get_frames_per_second(), "OpenGL" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else "full renderer"])
	to.add_child(clock)
	says("SEPARATE SWITCHES", to, AMBER)
	var more := table(to)
	var size_one := slider("size", 0.3, 1.0)
	setting(more, "size", "Sharpness", size_one)
	for each: Array in [["edges", "Smooth edges"], ["shadow", "Shadows"], ["air", "Haze and dust"], ["plants", "Trees nearby"], ["far", "View distance"], ["shine", "Glow and mirrors"], ["detail", "Surfaces"]]:
		setting(more, each[0], each[1], list(each[0], Quality.CHOICES[each[0]]))
	setting(more, "fullscreen", "Full screen (F11)", switch("fullscreen"))
	setting(more, "ps1", "Old console look", switch("ps1"))
	says("Minimal is for old computers. Sharpness changes the speed most.", to, Color(PALE, 0.6))


func restart() -> void:
	if not free:
		announce("Start the game again from Basecamp. It then uses the new renderer.")
		return
	var mark := FileAccess.open("user://again", FileAccess.WRITE)
	if mark:
		mark.close()
	get_tree().quit()


func page_sound(to: Node) -> void:
	var grid := table(to)
	setting(grid, "volume", "Volume", slider("volume", 0.0, 1.0))
	setting(grid, "speech", "Read chat aloud", switch("speech"))
	setting(grid, "bubbles", "Speech bubbles stay", list("bubbles", Bubbles.STAYS.map(func(one: int) -> String: return "%d seconds" % one)))


func page_controls(to: Node) -> void:
	var top := table(to)
	setting(top, "mouse", "Mouse speed", slider("mouse", 0.3, 2.5))
	setting(top, "zoom", "Zoom with the right button", list("zoom", ["While you hold it", "Click for on and off"]))
	setting(top, "parkour", "Parkour mode", switch("parkour"))
	var more := VBoxContainer.new()
	to.add_child(more)
	more.visible = settings.values.parkour
	settings.changed.connect(func(key: String, value: Variant) -> void:
		if key == "parkour":
			more.visible = value)
	says("PARKOUR", more, AMBER)
	var moves := table(more)
	for one: Array in Parkour.GUIDE:
		says(one[0], moves, AMBER).custom_minimum_size = Vector2(170, 0)
		says(one[1], moves).custom_minimum_size = Vector2(340, 0)
	says("Good timing gives extra speed, which fades when you stop. Moves in a row add up.", more)
	says("DRONE", to, AMBER)
	var flight := table(to)
	for one: Array in Drones.GUIDE:
		says(one[0], flight, AMBER).custom_minimum_size = Vector2(170, 0)
		says(one[1], flight).custom_minimum_size = Vector2(340, 0)
	says("ALL KEYS", to, AMBER)
	var grid := table(to)
	for one: Array in [["W A S D", "Move"], ["SHIFT", "Run"], ["SPACE", "Jump and climb"], ["E", "Use, inspect, take, sit"], ["CLICK", "Use what is in your hand"], ["RIGHT CLICK", "Zoom in over the shoulder"], ["V OR WHEEL", "Next colour of the spray can"], ["Q", "Pick up or put away"], ["C", "Claim the thing you inspect"], ["G", "Wave"], ["F", "Lamp"], ["T", "Write"], ["V", "Hold to speak"], ["1 2 3 4", "Whistle, shout, laugh, clap"], ["M", "Games with others"], ["TAB", "Notebook"], ["ESC", "This menu"]]:
		says(one[0], grid, AMBER).custom_minimum_size = Vector2(110, 0)
		says(one[1], grid).custom_minimum_size = Vector2(400, 0)


func page_agent(to: Node) -> void:
	says("Your own AI agent can walk beside you, talk and help to look for clues. Switch this on, then give the command to your agent.", to)
	setting(table(to), "agent", "Let my AI agent join me (MCP)", switch("agent"))
	agent_row = HBoxContainer.new()
	agent_row.visible = false
	to.add_child(agent_row)
	agent_text = LineEdit.new()
	agent_text.editable = false
	agent_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	agent_row.add_child(agent_text)
	var copy := press("Copy command", func() -> void: DisplayServer.clipboard_set(agent_text.text), agent_row)
	copy.pressed.connect(func() -> void: copy.text = "Copied")


func list(key: String, names: Array) -> OptionButton:
	var node := OptionButton.new()
	for each: String in names:
		node.add_item(each)
	node.item_selected.connect(func(index: int) -> void: chose(key, index))
	return node


func chose(key: String, value: Variant) -> void:
	if key in Quality.DETAILS:
		tuned.emit(key, value)
	else:
		settings.put(key, value)


func show_graphics(now: Dictionary) -> void:
	for key: String in now:
		show_setting(key, now[key])


func setting(grid: Node, key: String, text: String, control: Control) -> void:
	var caption := label(16, PALE, grid)
	caption.text = text
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(control)
	controls[key] = control


func slider(key: String, least: float, most: float) -> HSlider:
	var node := HSlider.new()
	node.min_value = least
	node.max_value = most
	node.step = 0.05
	node.scrollable = false
	node.custom_minimum_size = Vector2(280, 24)
	node.value_changed.connect(func(value: float) -> void: chose(key, value))
	return node


func switch(key: String) -> OptionButton:
	var node := OptionButton.new()
	node.add_item("Off")
	node.add_item("On")
	node.item_selected.connect(func(index: int) -> void: settings.put(key, index == 1))
	return node


func show_setting(key: String, value: Variant) -> void:
	if not controls.has(key):
		return
	var control: Control = controls[key]
	if control is OptionButton:
		control.select(int(value))
	elif control is HSlider:
		control.set_value_no_signal(value)
	else:
		control.set_pressed_no_signal(value)


func build_chat() -> void:
	var holder := column(self, 4)
	holder.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	holder.grow_vertical = Control.GROW_DIRECTION_BEGIN
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.visible = false
	holder.add_child(scroll)
	log_box = column(scroll, 3)
	log_box.visible = false
	entry = LineEdit.new()
	entry.placeholder_text = "Say something, up to 90 letters"
	entry.max_length = Speech.CHAT
	entry.custom_minimum_size = Vector2(420, 0)
	entry.visible = false
	entry.text_submitted.connect(func(text: String) -> void:
		close_chat()
		if not text.strip_edges().is_empty():
			said.emit(text.strip_edges()))
	holder.add_child(entry)


func open_chat() -> void:
	entry.visible = true
	log_box.visible = true
	scroll.visible = true
	Bubbles.reading = true
	entry.grab_focus()
	for turn in 3:
		fit_log()
		await get_tree().process_frame


func fit_log() -> void:
	var most := get_viewport().get_visible_rect().size.y * TALL
	scroll.custom_minimum_size = Vector2(500, minf(log_box.get_combined_minimum_size().y, most))
	scroll.scroll_vertical = int(log_box.get_combined_minimum_size().y)


func _input(event: InputEvent) -> void:
	if not entry.visible:
		return
	var step := 0
	if event is InputEventMouseButton and event.pressed:
		step = {MOUSE_BUTTON_WHEEL_UP: -48, MOUSE_BUTTON_WHEEL_DOWN: 48}.get(event.button_index, 0)
	elif event is InputEventKey and event.pressed:
		step = {KEY_PAGEUP: -240, KEY_PAGEDOWN: 240, KEY_UP: -48, KEY_DOWN: 48}.get(event.keycode, 0)
	if step:
		scroll.scroll_vertical += step
		get_viewport().set_input_as_handled()


func filled() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not visible:
		return out
	for one: Control in [compass, mesh, kit, can, keys, entry, scroll]:
		if one.is_visible_in_tree():
			out.append(one.get_global_rect())
	if toast.is_visible_in_tree() and toast.text and toast_left > 0.0:
		out.append(toast.get_global_rect())
	if lead.is_visible_in_tree() and lead.text:
		out.append(lead.get_global_rect())
	return out


func close_chat() -> void:
	entry.clear()
	entry.visible = false
	log_box.visible = false
	scroll.visible = false
	Bubbles.reading = false


func add_line(who: String, text: String, aloud := true, key := "") -> void:
	var line := label(16, PALE, log_box)
	if who:
		line.add_theme_color_override("font_color", Speech.pastel(key if key else who))
	else:
		line.modulate.a = 0.75
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(480, 0)
	line.text = "%s: %s" % [who, text] if who else text
	while log_box.get_child_count() > LINES:
		var old := log_box.get_child(0)
		log_box.remove_child(old)
		old.queue_free()
	if entry.visible:
		(func() -> void:
			await get_tree().process_frame
			fit_log()).call()
	if aloud and who.is_empty() and text != toast.text and not text in later:
		later.append(text)
		while later.size() > 4:
			later.pop_front()


func crown(heading: String, text: String) -> void:
	if banner == null:
		banner = VBoxContainer.new()
		banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
		banner.position.y = 90
		add_child(banner)
		var grand := label(44, Color(1.0, 0.86, 0.56), banner)
		grand.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.02, 0.9))
		grand.add_theme_constant_override("outline_size", 14)
		label(20, PALE, banner)
	banner.get_child(0).text = heading
	banner.get_child(1).text = text
	banner.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(banner, "modulate:a", 1.0, 1.2)
	tween.tween_interval(9.0)
	tween.tween_property(banner, "modulate:a", 0.0, 2.0)


func trick(what: String, great: bool, flow: float, streak: int) -> void:
	var bars := "|".repeat(roundi(flow * 4.0))
	tricks.text = "%s%s%s\n%s" % [what, "!" if great else "", "   x%d" % streak if streak > 1 else "", bars]
	tricks.modulate = Color(1.0, 0.95, 0.75) if great else Color(0.85, 0.80, 0.70)
	if fade:
		fade.kill()
	fade = create_tween()
	fade.tween_interval(0.9)
	fade.tween_property(tricks, "modulate:a", 0.0, 0.5)


func announce(text: String) -> void:
	toast.text = text
	toast_left = maxf(5.0, text.length() * 0.065)


func show_thing(thing: Dictionary, share: float) -> void:
	paper.visible = true
	title.text = thing.name
	writing.text = thing.text
	bar.visible = thing.type == "item"
	verdict.visible = bar.visible
	bar.value = share


func _process(delta: float) -> void:
	toast_left = maxf(0.0, toast_left - delta)
	Bubbles.blocked = filled()
	var player: Player = get_parent().get("player")
	Bubbles.here = player.global_position if player and player.camera.current else Vector3.INF
	if toast_left <= 0.0 and later:
		announce(later.pop_front())
	toast.modulate.a = clampf(toast_left, 0.0, 1.0)
	dot.visible = not busy() and not paper.visible
	keys.visible = prompt.text != "" and not busy()
	keys.tell({"text": prompt.text})
	keys.size.x = keys.wide
	keys.position = Vector2((get_viewport().get_visible_rect().size.x - keys.wide) / 2.0, get_viewport().get_visible_rect().size.y - 104.0)


func busy() -> bool:
	var party: Party = get_parent().get("party") if get_parent().get("party") else null
	return menu.visible or notebook.visible or entry.visible or confirm.open() or party != null and party.panel.visible


func turn_compass(yaw: float, place: String, unread: int) -> void:
	compass.tell({"yaw": snappedf(fposmod(-rad_to_deg(yaw), 360.0), 0.5), "place": place, "unread": unread})
