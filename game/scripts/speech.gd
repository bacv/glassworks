class_name Speech
extends Node3D

const NAME := 2.02
const ABOVE := 0.15
const SIGHT := 34.0
const CHAT := 90
const SHORT := 10
const GLASS := ["5a2e1c", "1d3f5e", "5c4315", "4b2338", "1f4a44", "6b2a22", "33405a", "4a3a2c", "3a2f55", "3f4a22"]
const LONGEST := 240
const MOST := 6
const PACE := 14.0
const WAITING := 12

var notes: Array[Bubble] = []
var queue: Array[String] = []
var rest := 0.0
var tint := Color(0.06, 0.07, 0.06)
var ink := Color(1.0, 0.97, 0.88)
var side := 0.0
var swing := 0.0
var slide := INF
var span := INF
var ahead := false
var talking: bool:
	get:
		return not notes.is_empty()
var paper: PanelContainer:
	get:
		return notes[-1].paper if notes else null
var words: Label:
	get:
		return notes[-1].words if notes else null


class Bubble:
	var paper: PanelContainer
	var words: Label
	var text := ""
	var born := 0
	var left := 0.0
	var lift := INF
	var fade: Tween
	var full := 34.0
	var want := 0

	func grow(delta: float) -> void:
		var part := words.text if want < 0 else words.text.left(want)
		var goal := Speech.measure(part)
		var wide := words.custom_minimum_size.x
		wide = goal.x if goal.x - wide < 0.5 else lerpf(wide, goal.x, 1.0 - exp(-delta * 20.0))
		words.custom_minimum_size = Vector2(wide, goal.y)
		if wide >= goal.x - 0.5:
			words.visible_characters = want
			return
		var fits := part.length()
		while fits > 0 and Speech.measure(part.left(fits)).x > wide + 0.5:
			fits -= 1
		words.visible_characters = maxi(fits, words.visible_characters)


func crown(camera: Camera3D) -> Vector3:
	return global_position + Vector3(0, NAME, 0) + camera.global_basis.y * ABOVE


static func measure(text: String) -> Vector2:
	Lcd.open()
	var size := Lcd.words.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Bubbles.LETTER)
	return Vector2(ceilf(size.x) + 2.0, (text.count("\n") + 1) * (ceilf(Lcd.words.get_height(Bubbles.LETTER)) + 3.0))


static func broken(text: String) -> String:
	var lines: Array[String] = [""]
	for word in text.split(" ", false):
		while measure(word).x > Bubbles.WIDE:
			var fits := word.length() - 1
			while fits > 1 and measure(word.left(fits)).x > Bubbles.WIDE:
				fits -= 1
			lines.append(word.left(fits))
			word = word.substr(fits)
		var longer := word if lines[-1].is_empty() else lines[-1] + " " + word
		if measure(longer).x > Bubbles.WIDE:
			lines.append(word)
		else:
			lines[-1] = longer
	return "\n".join(lines.filter(func(one: String) -> bool: return not one.is_empty()))


static func of(body: Node3D, who: String) -> Speech:
	var found := body.get_node_or_null("Speech")
	if found:
		return found
	var made := Speech.new()
	made.name = "Speech"
	body.add_child(made)
	made.tint = shade(who)
	made.ink = pastel(who).lerp(Color(1.0, 0.97, 0.88), 0.55)
	return made


static func glaze(who: String) -> Color:
	var number := absi(hash(who))
	var tone := Color(GLASS[number % GLASS.size()])
	return tone.lightened(0.05 * (number / GLASS.size() % 3))


static func shade(who: String) -> Color:
	return glaze(who)


static func pastel(who: String) -> Color:
	var tone := glaze(who)
	return Color.from_hsv(tone.h, minf(tone.s * 0.46, 0.34), 0.90 + 0.08 * tone.v)


static func clean(text: String) -> String:
	var out := ""
	for letter in text.left(LONGEST):
		var code := letter.unicode_at(0)
		out += " " if code < 32 or code == 127 else letter
	while "  " in out:
		out = out.replace("  ", " ")
	return out.strip_edges()


func _ready() -> void:
	Bubbles.over(self).shown.append(self)


func _exit_tree() -> void:
	for one in notes:
		if is_instance_valid(one.paper):
			one.paper.queue_free()
	notes.clear()


func tell(text: String) -> void:
	for part in split(clean(text)):
		queue.append(part)
	while queue.size() > WAITING:
		queue.pop_front()
	flow(0.0)


func flow(delta: float) -> void:
	rest = maxf(0.0, rest - delta)
	if rest > 0.0 or queue.is_empty():
		return
	var part: String = queue.pop_front()
	say(part)
	rest = clampf(part.length() / PACE, 0.8, 12.0) + 0.3


static func split(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var part := ""
	for i in text.length():
		part += text[i]
		var last := i + 1 == text.length()
		var ends := text[i] in ".!?" and (last or text[i + 1] == " ")
		if last or ends and part.length() > SHORT or part.length() > CHAT * 0.6 and text[i] in ",;:" or part.length() > CHAT - 12 and text[i] == " ":
			if last and part.strip_edges().length() < SHORT and out:
				out[-1] += " " + part.strip_edges()
			elif part.strip_edges():
				out.append(part.strip_edges())
			part = ""
	return out


func say(text: String) -> void:
	text = clean(text)
	if text:
		type_out(pin_up(text))


func speaking() -> bool:
	return rest > 0.0 or not queue.is_empty()


func hush() -> void:
	queue.clear()
	rest = 0.0


func turn_to(way: float) -> void:
	if side == 0.0:
		swing = way
	side = way


func type_out(one: Bubble) -> void:
	reveal(0.0, one)
	one.fade = create_tween()
	one.fade.tween_method(reveal.bind(one), 0.0, 1.0, clampf(one.text.length() * 0.028, 0.25, 2.2))


func pin_up(text: String) -> Bubble:
	var one := Bubble.new()
	one.paper = Bubbles.card(tint)
	one.words = one.paper.get_child(0)
	one.text = text
	one.words.add_theme_color_override("font_color", ink)
	one.born = Bubbles.next()
	one.left = Bubbles.stay
	one.words.text = broken(text)
	one.full = measure(one.words.text).x
	one.words.custom_minimum_size = Vector2(4.0, measure("").y)
	one.words.visible_characters = 0
	one.paper.visible = false
	Bubbles.over(self).add_child(one.paper)
	notes.append(one)
	while notes.size() > MOST:
		notes.pop_front().paper.queue_free()
	return one


func reveal(share: float, one: Bubble) -> void:
	if not is_instance_valid(one.words):
		return
	var end := int(share * one.words.text.length())
	while end < one.words.text.length() and not one.words.text[end] in " \n":
		end += 1
	if end == one.words.text.length():
		end = -1
	one.want = -1 if end < 0 or share >= 1.0 else end


func _process(delta: float) -> void:
	flow(delta)
	for one: Bubble in notes.duplicate():
		one.grow(delta)
		if one.words.visible_characters < 0:
			one.left -= delta
		if one.left <= 0.0:
			notes.erase(one)
			one.paper.queue_free()
