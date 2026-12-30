class_name Speech
extends Node3D

const HEAD := 1.62
const NAME := 2.02
const ABOVE := 0.15
const NEAR := 45.0
const SIGHT := 34.0
const CHAT := 90
const SHORT := 10
const GLASS := ["5a2e1c", "1d3f5e", "5c4315", "4b2338", "1f4a44", "6b2a22", "33405a", "4a3a2c", "3a2f55", "3f4a22"]
const LONGEST := 240
const MOST := 6

var voice: Voice
var notes: Array[Bubble] = []
var pending: Array[String] = []
var dots: Bubble
var tint := Color(0.06, 0.07, 0.06)
var ink := Color(1.0, 0.97, 0.88)
var shine := 0.0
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
	var begun := false
	var lift := INF
	var fade: Tween
	var full := 34.0
	var typed := false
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


class Dots:
	extends Control

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		for i in 3:
			var wave := sin(Time.get_ticks_msec() / 170.0 - i * 0.9)
			draw_rect(Rect2(5 + i * 10, 6 - roundf(maxf(wave, 0.0) * 4.0), 4, 4), Color(1.0, 0.97, 0.88, 0.55 + 0.4 * maxf(wave, 0.0)))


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
	made.voice.choose(who)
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


func _init() -> void:
	voice = Voice.new()
	voice.position = Vector3(0, HEAD, 0)
	voice.began.connect(show_words)
	ready.connect(func() -> void: Mouth.wake(self))
	add_child(voice)


func _ready() -> void:
	Bubbles.over(self).shown.append(self)


func _exit_tree() -> void:
	for one in all():
		if is_instance_valid(one.paper):
			one.paper.queue_free()
	notes.clear()


func tell(text: String) -> void:
	for part in split(clean(text)):
		say(part)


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
	if text.is_empty():
		return
	if Bubbles.reading or not Voice.on or not audible():
		type_out(pin_up(text))
	else:
		pending.append(text)
	voice.say(text, audible())


func speaking() -> bool:
	return voice.busy or not voice.queue.is_empty()


func hush() -> void:
	pending.clear()
	voice.queue.clear()
	shine = 0.0


func wait_dots() -> void:
	if pending.is_empty() or Bubbles.reading or not voice.busy and voice.queue.is_empty():
		pending.clear() if not voice.busy and voice.queue.is_empty() else null
		if dots:
			dots.paper.queue_free()
			dots = null
	elif dots == null:
		dots = Bubble.new()
		dots.paper = Bubbles.card(tint)
		dots.words = dots.paper.get_child(0)
		dots.words.custom_minimum_size = Vector2(34, 14)
		dots.words.add_child(Dots.new())
		dots.left = Bubbles.stay
		dots.born = Bubbles.next()
		dots.paper.visible = false
		Bubbles.over(self).add_child(dots.paper)


func all() -> Array[Bubble]:
	var out := notes.duplicate()
	if dots:
		out.append(dots)
	return out


func audible() -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and camera.global_position.distance_to(global_position) < NEAR


func turn_to(way: float) -> void:
	if side == 0.0:
		swing = way
	side = way


func type_out(one: Bubble) -> void:
	one.typed = true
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
	if dots:
		dots.born = Bubbles.next()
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


func show_words(text: String, seconds: float, from: float, to: float) -> void:
	if from <= 0.0 and text in pending:
		pending = pending.slice(pending.find(text) + 1)
	for one in notes:
		if one.text == text and not one.begun and from <= 0.0:
			one.begun = true
			return
	var one: Bubble = null
	if from > 0.0:
		for each in notes:
			if each.text == text:
				one = each
		if one == null or one.fade == null or one.typed:
			return
		one.fade.kill()
	else:
		one = pin_up(text)
		one.begun = true
	one.left = Bubbles.stay
	reveal(from, one)
	shine = 1.0
	one.fade = create_tween()
	one.fade.tween_method(reveal.bind(one), from, to, maxf(0.2, seconds * 0.92))
	if to >= 0.999:
		one.fade.tween_callback(func() -> void: shine = 0.0)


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
	wait_dots()
	for one: Bubble in notes.duplicate():
		one.grow(delta)
		if one.words.visible_characters < 0:
			one.left -= delta
		if one.left <= 0.0:
			notes.erase(one)
			one.paper.queue_free()
