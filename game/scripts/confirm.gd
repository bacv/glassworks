class_name Confirm
extends RefCounted

const WIDE := 600.0
const SHOWN := 6

var hud: Hud
var panel: PanelContainer
var title: Label
var body: Label
var warning: Label
var yes: Button
var no: Button
var then := Callable()


func _init(to: Hud) -> void:
	hud = to
	panel = hud.sheet(Hud.PAPER)
	panel.z_index = 20
	var inside := hud.column(panel, 14)
	title = words(inside, 26, Hud.INK)
	body = words(inside, 17, Hud.INK)
	warning = words(inside, 17, Color(0.62, 0.10, 0.06))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	inside.add_child(row)
	no = Button.new()
	no.text = "No, do not pay"
	yes = Button.new()
	for one: Button in [no, yes]:
		one.custom_minimum_size = Vector2(230, 46)
		row.add_child(one)
	no.pressed.connect(answer.bind(false))
	yes.pressed.connect(answer.bind(true))


func words(to: Node, size: int, ink: Color) -> Label:
	var node := hud.label(size, ink, to)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.add_theme_font_override("font", hud.hand)
	node.add_theme_font_size_override("font_size", size)
	node.custom_minimum_size = Vector2(WIDE, 0)
	node.size.x = WIDE
	return node


func open() -> bool:
	return panel.visible


static func price(count: int, message: Dictionary) -> String:
	var most := count * int(message.get("limit", 0))
	var last := int(message.get("last")) if message.get("last") else 0
	var cost := "It will cost about %s" % grouped(last * count) if last else "It will cost gas"
	return "%s, and never more than %s. Your wallet has %s." % [cost, grouped(most), grouped(int(message.get("balance", 0)))]


static func grouped(number: int) -> String:
	var text := str(number)
	var at := text.length() - 3
	while at > 0:
		text = text.insert(at, " ")
		at -= 3
	return text


func ask(names: Array, message: Dictionary, treasures: int, things: int, after: Callable) -> void:
	then = after
	title.text = "Pay for %d claim%s?" % [names.size(), "" if names.size() == 1 else "s"]
	var listed := "\n".join(names.slice(0, SHOWN))
	if names.size() > SHOWN:
		listed += "\nand %d more" % (names.size() - SHOWN)
	body.text = "%s\n\n%s" % [listed, price(names.size(), message)]
	warning.text = "Only %d of the %d things here are treasures. A wrong claim costs just as much, and you do not get the money back. Solve the clues first." % [treasures, things]
	yes.text = "Yes, pay for %s" % ("it" if names.size() == 1 else "all %d" % names.size())
	panel.visible = true
	no.grab_focus()
	for turn in 3:
		panel.reset_size()
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		await panel.get_tree().process_frame


func answer(good: bool) -> void:
	if not panel.visible:
		return
	panel.visible = false
	var after := then
	then = Callable()
	after.call(good)
