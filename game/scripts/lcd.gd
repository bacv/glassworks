class_name Lcd
extends Control

const GLASS := Color("a7b395")
const LIT := Color("b9d3a0")
const INK := Color("1a2118")
const CASE := Color("121517")
const RIM := Color("343a3c")
const GHOST := 0.07
const SMALL := 11

static var digits: Font
static var words: Font

var kind := "mesh"
var data := {}
var lit := 0.0
var wide := 10.0


static func open() -> void:
	if words:
		return
	digits = load("res://fonts/dseg7.ttf")
	words = load("res://fonts/departure.otf")
	words.fallbacks = [ThemeDB.fallback_font]


static func make(which: String, size_of: Vector2) -> Lcd:
	open()
	var node := Lcd.new()
	node.kind = which
	node.custom_minimum_size = size_of
	node.size = size_of
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


func tell(fresh: Dictionary) -> void:
	if fresh == data:
		return
	if data and fresh.get("bright") != data.get("bright"):
		lit = 1.0
	data = fresh
	if kind == "keys":
		wide = spread(false)
	queue_redraw()


func _process(delta: float) -> void:
	if lit > 0.0:
		lit = maxf(0.0, lit - delta * 0.7)
		queue_redraw()


func word(at: Vector2, text: String, big := SMALL, ink := INK) -> void:
	draw_string(words, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, ink)


func right(at: Vector2, text: String, big := SMALL, ink := INK) -> void:
	word(at - Vector2(words.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x, 0), text, big, ink)


func number(at: Vector2, value: int, places: int, big: int) -> float:
	var ghost := "8".repeat(places)
	var wide := digits.get_string_size(ghost, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	draw_string(digits, at, ghost, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(INK, GHOST))
	var text := str(mini(value, int(pow(10, places)) - 1))
	draw_string(digits, at + Vector2(wide - digits.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, INK)
	return at.x + wide


func bar(at: Vector2, wide: float, cells: int, share: float) -> void:
	var step := wide / cells
	for i in cells:
		draw_rect(Rect2(at + Vector2(i * step, 0), Vector2(step - 1.5, 6)), INK if share * cells > i + 0.001 else Color(INK, GHOST + 0.03))


func _draw() -> void:
	if kind == "keys":
		spread(true)
		return
	var all := Rect2(Vector2.ZERO, size)
	draw_style_box(box(CASE, 5, RIM), all)
	var glass := all.grow(-4)
	draw_style_box(box(GLASS.lerp(LIT, lit), 2, Color(0, 0, 0, 0.5)), glass)
	draw_rect(Rect2(glass.position + Vector2(1, 1), Vector2(glass.size.x - 2, 3)), Color(0, 0, 0, 0.13))
	call("face_" + kind)


static func box(colour: Color, round_by: int, rim := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(round_by)
	if rim.a > 0.0:
		style.set_border_width_all(1)
		style.border_color = rim
	return style


func spread(drawn: bool) -> float:
	var x := 0.0
	for part: String in String(data.get("text", "")).split("        ", false):
		var at := part.strip_edges().find("   ")
		var cap := part.strip_edges().left(at).to_upper() if at > 0 else ""
		var text := part.strip_edges().substr(at + 3 if at > 0 else 0).strip_edges()
		if cap:
			var broad := words.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 16.0
			if drawn:
				draw_style_box(box(CASE, 5, RIM), Rect2(x, 0, broad, 30))
				draw_style_box(box(GLASS, 3), Rect2(x + 3, 3, broad - 6, 22))
				word(Vector2(x + 8, 19), cap, 15)
			x += broad + 9.0
		if drawn:
			draw_string_outline(words, Vector2(x, 20), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, Color(0, 0, 0, 0.8))
			word(Vector2(x, 20), text, 16, Hud.PALE)
		x += words.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 30.0
	return maxf(10.0, x - 30.0)


func face_mesh() -> void:
	word(Vector2(10, 18), "MESH")
	var bars: int = data.get("bars", 0)
	for i in 4:
		draw_rect(Rect2(46 + i * 5, 17 - 3 * i, 3.5, 2 + 3 * i), INK if i < bars else Color(INK, GHOST + 0.03))
	right(Vector2(size.x - 10, 18), data.get("state", "OFF"))
	draw_line(Vector2(9, 24), Vector2(size.x - 9, 24), Color(INK, 0.5), 1.0)
	var middle := Vector2(44, 61)
	for far: float in [15.0, 30.0]:
		draw_arc(middle, far, 0, TAU, 28, Color(INK, 0.22), 1.0)
	for one: Vector2 in data.get("nodes", []):
		draw_dashed_line(middle, middle + one, Color(INK, 0.75), 1.0, 2.0)
		draw_rect(Rect2(middle + one - Vector2(2.5, 2.5), Vector2(5, 5)), INK)
	draw_colored_polygon(PackedVector2Array([middle + Vector2(0, -5), middle + Vector2(4, 4), middle + Vector2(-4, 4)]), INK)
	number(Vector2(92, 58), data.get("count", 1), 2, 24)
	word(Vector2(138, 58), "NODES")
	word(Vector2(92, 75), "%d DIRECT" % data.get("direct", 0))
	word(Vector2(92, 89), data.get("called", "NO NAME"))


func face_kit() -> void:
	word(Vector2(10, 18), "STONES")
	number(Vector2(10, 47), data.get("stones", 0), 3, 24)
	word(Vector2(84, 18), "CLUES")
	number(Vector2(84, 47), data.get("clues", 0), 1, 24)
	word(Vector2(108, 47), "/%d" % data.get("clues_of", 5))
	word(Vector2(136, 18), "NOTES")
	number(Vector2(136, 47), data.get("notes", 0), 2, 24)
	draw_line(Vector2(9, 55), Vector2(size.x - 9, 55), Color(INK, 0.5), 1.0)
	var name: String = data.get("job", "")
	word(Vector2(10, 69), (name.to_upper() if name else "WORKED %d/%d" % [data.get("done", 0), data.get("things", 0)]).left(25))
	bar(Vector2(10, 74), size.x - 20, 24, data.get("share", 0.0))


func face_way() -> void:
	var yaw: float = data.get("yaw", 0.0)
	var middle := size.x / 2.0
	var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	for step in 72:
		var off := wrapf(step * 5.0 - yaw, -180.0, 180.0)
		var x := middle + off * 2.0
		if absf(off) * 2.0 > middle - 16.0:
			continue
		var big := step % 9 == 0
		draw_rect(Rect2(roundf(x), 9, 1.5, 6 if big else 3), INK if big else Color(INK, 0.5))
		if big:
			var text: String = names[step * 5]
			word(Vector2(roundf(x - words.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL).x / 2.0), 27), text)
	draw_colored_polygon(PackedVector2Array([Vector2(middle - 4, 5), Vector2(middle + 4, 5), Vector2(middle, 10)]), INK)
	draw_line(Vector2(9, 32), Vector2(size.x - 9, 32), Color(INK, 0.5), 1.0)
	word(Vector2(10, 46), String(data.get("place", "")).to_upper().left(30))
	if data.get("unread", 0):
		right(Vector2(size.x - 10, 46), "%d UNREAD" % data.unread)


func face_can() -> void:
	var held: int = data.get("held", 0)
	word(Vector2(10, 18), "SPRAY")
	right(Vector2(size.x - 10, 18), Paint.NAMES[held].to_upper())
	for i in Paint.WHEEL.size():
		var one: int = Paint.WHEEL[i]
		var spot := Rect2(10 + i * 11.4, 25, 9.5, 15)
		draw_rect(spot, Paint.COLOURS[one])
		draw_rect(spot, Color(INK, 0.6), false, 1.0)
		if one == held:
			draw_colored_polygon(PackedVector2Array([Vector2(spot.position.x + 0.7, 48), Vector2(spot.position.x + 8.7, 48), Vector2(spot.position.x + 4.7, 42)]), INK)
	word(Vector2(10, 61), "RANGE")
	bar(Vector2(52, 54), size.x - 62, 16, data.get("range", 0.0))
