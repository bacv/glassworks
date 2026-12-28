extends Node

const LIMIT := 0.46
const ORDER := ["ground:0", "ground:2.6", "ground:4.8", "air:4.8", "ground:4.8", "ground:0", "sit:0", "ground:0", "climb:0", "ground:0", "mantle:0", "ground:2.6", "kick:0", "ground:0", "dance:0", "ground:2.6", "paint:0", "ground:0", "inspect:0", "ground:0", "lounge:0", "ground:0", "wave:0", "ground:0", "throw:0", "ground:0", "throw:0", "slash:0", "ground:0"]

var main: Node3D


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var failed := 0
	for woman: bool in [false, true]:
		var body := Body.new({"woman": woman})
		add_child(body)
		var worst := {}
		var before := {}
		for text: String in ORDER:
			var called := text.get_slice(":", 0)
			var speed := text.get_slice(":", 1).to_float()
			if called == "wave":
				body.waving = 0.8
			elif called in ["throw", "slash"]:
				body.gesture(called, 1.0)
			for i in 36:
				body.animate(called if called not in ["wave", "throw", "slash"] else "ground", speed, 1.0 / 60.0)
				for part: String in body.parts:
					var now: Quaternion = body.parts[part].quaternion
					if before.has(part):
						var turn: float = before[part].angle_to(now)
						if turn > worst.get(text, [0.0])[0]:
							worst[text] = [turn, part, i]
					before[part] = now
		for text: String in worst:
			var bad: bool = worst[text][0] > LIMIT
			failed += 1 if bad else 0
			print("%s  %s %s turns at most %.2f in one frame (%s, frame %d)" % ["FAIL" if bad else "PASS", "woman" if woman else "man", text, worst[text][0], worst[text][1], worst[text][2]])
		body.queue_free()
	print("BLEND OK" if failed == 0 else "BLEND FAILED %d" % failed)
	get_tree().quit(0 if failed == 0 else 1)
