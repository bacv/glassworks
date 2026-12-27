extends Node

var main: Node3D
var answer := ""


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	Mouth.wake(main)
	await get_tree().process_frame
	var path := ProjectSettings.globalize_path("user://fetched.wav")
	DirAccess.remove_absolute(path)
	var begun := Time.get_ticks_msec()
	while Time.get_ticks_msec() - begun < 400000 and not (is_instance_valid(Mouth.one) and Mouth.one.state == "ready"):
		await get_tree().process_frame
	print("FETCH state ", Mouth.one.state, " after ", Time.get_ticks_msec() - begun, " ms")
	Mouth.one.ask(3, "Hello, this is Glassworks speaking.", path, func(fine: bool) -> void:
		answer = "OK" if fine and FileAccess.open(path, FileAccess.READ).get_length() > 20000 else "FAILED")
	while answer == "" and Time.get_ticks_msec() - begun < 460000:
		await get_tree().process_frame
	print("FETCH ", answer if answer else "FAILED")
	get_tree().quit(0 if answer == "OK" else 1)
