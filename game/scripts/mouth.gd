class_name Mouth
extends Node

static var patience := 20.0
const SLOW := 4.0

static var one: Mouth

var state := "asleep"
var folder := ""
var pid := -1
var closing := false
var pipe: FileAccess
var thread: Thread
var waiting := {}
var files := {}
var held: Array[Array] = []
var number := 0
var slow := 0
var took := 0.0
var spoken := 0


static func wake(node: Node) -> void:
	if is_instance_valid(one):
		return
	one = Mouth.new()
	one.name = "Mouth"
	node.get_tree().root.add_child.call_deferred(one)


static func ready_to_speak() -> bool:
	return is_instance_valid(one) and one.state == "ready"


static func hopeful() -> bool:
	return is_instance_valid(one) and one.state in ["asleep", "loading", "ready"]


func give_up(why: String) -> void:
	state = why
	held.clear()
	for id: int in waiting.keys():
		answer(id, false)


func _ready() -> void:
	folder = OS.get_environment("GLASSWORKS_MOUTH")
	if folder.is_empty() or not FileAccess.file_exists(folder.path_join("mouth")):
		give_up("missing")
		return
	state = "loading"
	thread = Thread.new()
	thread.start(work)


func work() -> void:
	if not Phonemes.read(folder.path_join("lexicon.txt")):
		done.call_deferred("broken")
		return
	var threads := clampi(OS.get_processor_count() / 2, 1, 4)
	var made := OS.execute_with_pipe(folder.path_join("mouth"), [folder, str(threads)])
	if made.is_empty():
		done.call_deferred("broken")
		return
	pid = made.pid
	pipe = made.stdio
	if closing:
		OS.kill(pid)
		return
	while true:
		var line := pipe.get_line()
		if line.is_empty() and (pipe.eof_reached() or pipe.get_error() != OK):
			break
		if line:
			done.call_deferred(line)
	done.call_deferred("broken")


func done(line: String) -> void:
	var words := line.split(" ", false)
	match words[0]:
		"ready":
			state = "ready"
			for one_held in held:
				if waiting.has(one_held[0]):
					send.callv(one_held)
			held.clear()
		"broken":
			give_up("broken")
		"made", "failed":
			if words.size() < 4:
				return
			took = float(words[2])
			var length := float(words[3])
			spoken += 1
			slow = slow + 1 if spoken > 1 and took > SLOW and took > length * 2.0 else 0
			var id := int(words[1])
			answer(id, words[0] == "made")
			DirAccess.remove_absolute(files.get(id, ""))
			files.erase(id)
			if slow >= 3 and state == "ready":
				print("The natural voice is too slow here: %.1f s for %.1f s of speech." % [took, length])
				state = "slow"


func answer(id: int, fine: bool) -> void:
	if waiting.has(id):
		var call: Callable = waiting[id]
		waiting.erase(id)
		if call.is_valid():
			call.call(fine)


func ask(voice: int, text: String, path: String, call: Callable) -> void:
	number += 1
	var id := number
	waiting[id] = call
	files[id] = path
	if state == "ready":
		send(id, voice, text, path)
	else:
		held.append([id, voice, text, path])
	(Engine.get_main_loop() as SceneTree).create_timer(patience).timeout.connect(func() -> void: answer(id, false))


func send(id: int, voice: int, text: String, path: String) -> void:
	var sounds := Phonemes.of(text)
	if sounds.is_empty():
		files.erase(id)
		answer.call_deferred(id, false)
		return
	pipe.store_string("%d\t%d\t%s\t%s\n" % [id, voice, path, sounds])
	pipe.flush()


func _exit_tree() -> void:
	closing = true
	if pid > 0:
		OS.kill(pid)
	if thread and thread.is_started():
		thread.wait_to_finish()
	for id: int in files:
		DirAccess.remove_absolute(files[id])
