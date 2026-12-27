class_name Feats
extends Node

const PAUSE := 1.0
const CREDIT := 0.9

var main: Node3D
var waiting := {}
var marked := {}
var mine_until := 0.0
var clock := 0.0
var metres := {}
var since := 0.0
var earned: Array[String] = []


func count(stat: String, n := 1) -> void:
	waiting[stat] = int(waiting.get(stat, 0)) + n


func measure(stat: String, length: float) -> void:
	metres[stat] = float(metres.get(stat, 0.0)) + length
	if metres[stat] >= 1.0:
		count(stat, int(metres[stat]))
		metres[stat] = fmod(metres[stat], 1.0)


func mark(stat: String, what: String) -> void:
	if not marked.has(stat + what):
		marked[stat + what] = [stat, what, false]


func broke() -> void:
	mine_until = clock + CREDIT


func glass() -> void:
	if clock < mine_until:
		count("glass")


func _process(delta: float) -> void:
	since += delta
	clock += delta
	if since < PAUSE or not main.link or not main.link.greeted:
		return
	since = 0.0
	for stat: String in waiting:
		main.link.send({"t": "count", "stat": stat, "n": waiting[stat]})
	waiting.clear()
	for one: Array in marked.values():
		if not one[2]:
			one[2] = true
			main.link.send({"t": "mark", "stat": one[0], "what": one[1]})


func hear(message: Dictionary) -> void:
	var called := String(message.get("name", ""))
	earned.append(String(message.get("id", "")))
	main.ears.once("feat", -7.0)
	main.hud.announce("%s: %s" % [called, message.get("text", "")])
	main.hud.add_line("", "Achievement: %s. %s." % [called, message.get("text", "")])
	main.remember("Your teammate earned the achievement \"%s\": %s." % [called, message.get("text", "")])
	main.stones.news.append({"k": "feat", "name": called})


func tell(who: String, raw: Dictionary) -> void:
	if raw.get("name") is String and raw.name.length() <= 40:
		main.hud.add_line("", "%s earned: %s" % [who, raw.name])
