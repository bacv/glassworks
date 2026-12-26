class_name Replay
extends Node

const PACE := 0.35
const QUIET := 6.0

var main: Node3D
var queue: Array = []
var heard := {}
var wait := -1.0
var since := 0.0


func _ready() -> void:
	main.crew.joined.connect(func(who: String) -> void:
		if not who.ends_with("(agent)"):
			wait = randf_range(2.0, 2.0 + QUIET)
			heard.clear())


func note(raw: Dictionary) -> void:
	if raw.get("old", false) is bool and raw.get("old", false):
		heard[name_of(raw)] = true


func name_of(raw: Dictionary) -> String:
	if raw.get("k") == "bottle":
		return "bottle %s" % JSON.stringify([raw.get("do"), raw.get("how"), raw.get("id"), raw.get("ids")])
	return "chair %s" % raw.get("id") if raw.get("k") == "wreck" else "paint %d" % (main.paint.key(raw) if main.paint.sound(raw) else 0)


func collect() -> void:
	queue.clear()
	if main.paint.held >= 0:
		queue.append({"k": "hold", "c": main.paint.held})
	for id: String in main.wreck.broken:
		queue.append({"k": "wreck", "id": id, "at": [0, 0, 0], "old": true})
	queue.append_array(main.bottles.history())
	var all: Array = main.paint.pieces.values()
	for i in range(all.size() - 1, -1, -1):
		queue.append(all[i].raw.merged({"old": true}))


func _process(delta: float) -> void:
	if wait > 0.0:
		wait -= delta
		if wait <= 0.0:
			collect()
	since += delta
	while queue and since > PACE:
		var raw: Dictionary = queue.pop_front()
		if raw.k != "hold" and raw.get("old", false) and heard.has(name_of(raw)):
			continue
		since = 0.0
		main.stones.news.append(raw)
