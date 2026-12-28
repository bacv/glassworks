class_name Scope
extends Control

const PIXEL := 3.0
const INK := Color(0.80, 1.0, 0.72, 0.92)
const DIM := Color(0.80, 1.0, 0.72, 0.34)
const BACK := Color(0.02, 0.05, 0.03, 0.62)
const WARN := Color(1.0, 0.42, 0.28, 0.95)
const FONT := 22

var data := {}


func tell(fresh: Dictionary) -> void:
	data = fresh
	queue_redraw()


func dot(x: float, y: float, wide: float, tall: float, ink := INK) -> void:
	var at := (Vector2(x, y) / PIXEL).round() * PIXEL
	draw_rect(Rect2(at + Vector2.ONE * PIXEL, Vector2(wide, tall) * PIXEL), BACK)
	draw_rect(Rect2(at, Vector2(wide, tall) * PIXEL), ink)


func word(x: float, y: float, text: String, ink := INK, side := -1, big := FONT) -> void:
	var wide := Lcd.words.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var at := (Vector2(x - (wide if side > 0 else (wide / 2.0 if side == 0 else 0.0)), y) / PIXEL).round() * PIXEL
	draw_string(Lcd.words, at + Vector2.ONE * PIXEL, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, BACK)
	draw_string(Lcd.words, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, ink)


func line(from: Vector2, to: Vector2, ink := INK) -> void:
	var count := int(from.distance_to(to) / PIXEL)
	for i in count + 1:
		var p := ((from.lerp(to, float(i) / maxi(1, count))) / PIXEL).round() * PIXEL
		draw_rect(Rect2(p, Vector2.ONE * PIXEL), ink)


func _draw() -> void:
	if data.is_empty():
		return
	var w := size.x
	var h := size.y
	var mid := size / 2.0
	var noise: float = clampf(0.55 - data.signal, 0.0, 0.55) * 1.6 + data.shaken * 0.6
	for i in int(noise * 160.0):
		draw_rect(Rect2((Vector2(randf() * w, randf() * h) / PIXEL).round() * PIXEL, Vector2(randi_range(3, 26), 1) * PIXEL), Color(0.8, 0.95, 0.8, randf_range(0.06, 0.34)))
	for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var corner := mid + k * Vector2(w * 0.5 - 42.0, h * 0.5 - 36.0)
		dot(corner.x - (0.0 if k.x < 0 else 13 * PIXEL), corner.y, 14, 1)
		dot(corner.x, corner.y - (0.0 if k.y < 0 else 13 * PIXEL), 1, 14)
	for k: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		dot(mid.x + k.x * 18.0 - (6.0 if k.x else 0.0), mid.y + k.y * 18.0 - (6.0 if k.y else 0.0), 5 if k.x else 1, 5 if k.y else 1)
	var level := Vector2.RIGHT.rotated(-data.roll)
	var drop := Vector2(0, clampf(data.pitch * 190.0, -150.0, 150.0))
	for side: float in [-1.0, 1.0]:
		line(mid + drop + level * side * 78.0, mid + drop + level * side * 150.0, DIM)
	word(60, 66, "REC" if fmod(data.time, 1.0) < 0.6 else "", WARN)
	word(112, 66, "%02d:%02d" % [int(data.time) / 60, int(data.time) % 60])
	word(60, h - 84, "ALT")
	word(60, h - 54, "%05.1f M" % maxf(0.0, data.up), INK if data.up > 0.6 else WARN, -1, 33)
	word(w - 60, h - 84, "SPD", INK, 1)
	word(w - 60, h - 54, "%04.1f M/S" % data.speed, INK if data.speed < 5.6 else WARN, 1, 33)
	word(w - 60, 66, "LINK", INK, 1)
	for i in 8:
		dot(w - 60 - (8 - i) * 15.0, 78, 4, 3 + i, INK if data.signal * 8.0 > i else DIM)
	var turn: float = data.home
	var way := Vector2(sin(-turn), -cos(turn))
	var at := Vector2(mid.x, 66)
	for i in 6:
		dot(at.x + way.x * i * 5.0, at.y + way.y * i * 5.0, 2, 2, INK if i < 5 else WARN)
	word(mid.x, 114, "HOME %d M" % roundi(data.away), INK, 0)
	for i in 21:
		var tall := (i - 10) * 14.0 + fmod(data.up * 14.0, 14.0)
		dot(34, mid.y + tall, 5 if i % 5 == 0 else 2, 1, DIM)
	if data.load:
		word(mid.x, h - 116, "[ %s ]" % String(data.load).to_upper(), INK, 0)
	if data.text:
		word(mid.x, mid.y + 66, "E  %s" % String(data.text).to_upper(), INK, 0)
	if data.signal < 0.3:
		word(mid.x, mid.y - 60, "WEAK SIGNAL", WARN if fmod(data.time, 0.6) < 0.35 else DIM, 0, 33)
