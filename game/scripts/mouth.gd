class_name Mouth
extends Node

static var patience := 20.0
const SLOW := 4.0
const TRIES := 2
const CRASHES := 4
const PAUSE := 60.0

static var one: Mouth
const INDEX := "res://world/voice.json"
const HOME := "https://github.com/bacv/glassworks/releases/download/voices/"

var state := "asleep"
var folder := ""
var parcel := {}
var model := ""
var pid := -1
var closing := false
var pipe: FileAccess
var thread: Thread
var waiting := {}
var files := {}
var orders := {}
var crashes := 0
var missed := 0
var again := 0.0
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
	return is_instance_valid(one) and one.state in ["asleep", "loading", "ready", "restarting"]


func give_up(why: String) -> void:
	state = why
	again = PAUSE
	orders.clear()
	for id: int in waiting.keys():
		answer(id, false)


func _ready() -> void:
	folder = OS.get_environment("GLASSWORKS_MOUTH")
	model = OS.get_environment("GLASSWORKS_VOICE")
	if model.is_empty():
		model = folder
	if folder.is_empty() or not FileAccess.file_exists(folder.path_join("mouth")):
		parcel = JSON.parse_string(FileAccess.get_file_as_string(INDEX)).get(system(), {})
		if parcel.is_empty():
			give_up("missing")
			return
		folder = ProjectSettings.globalize_path("user://voice").path_join(String(parcel.sha256).left(12))
		model = folder
		if not FileAccess.file_exists(folder.path_join("mouth")):
			fetch()
			return
	start()


static func system() -> String:
	return "%s-%s" % [{"macOS": "darwin", "Linux": "linux"}.get(OS.get_name(), "other"), {"x86_64": "amd64"}.get(Engine.get_architecture_name(), Engine.get_architecture_name())]


func say(text: String) -> void:
	print("VOICE ", text)
	var main := get_tree().root.get_node_or_null("Main")
	if main and main.get("hud"):
		main.hud.add_line("", text)


func fetch() -> void:
	give_up("waiting")
	if not allowed():
		return
	state = "fetching"
	say("Fetching the voices, once: %d MB." % (int(parcel.size) / 1000000))
	var home := ProjectSettings.globalize_path("user://voice")
	DirAccess.make_dir_recursive_absolute(home)
	var path := home.path_join("voice.part")
	var request := HTTPRequest.new()
	request.use_threads = true
	request.download_file = path
	request.download_chunk_size = 1 << 20
	add_child(request)
	if request.request(HOME + String(parcel.file)) != OK:
		request.queue_free()
		give_up("waiting")
		return
	var got: Array = await request.request_completed
	request.queue_free()
	if got[0] != HTTPRequest.RESULT_SUCCESS or got[1] != 200:
		say("The voices could not be fetched. The game tries again later.")
		DirAccess.remove_absolute(path)
		give_up("waiting")
		again = PAUSE * 5.0
		return
	if thread and thread.is_started():
		thread.wait_to_finish()
	thread = Thread.new()
	thread.start(unpack.bind(path))


func unpack(path: String) -> void:
	var fine := FileAccess.get_sha256(path) == String(parcel.sha256)
	var fresh := folder + ".new"
	var zip := ZIPReader.new()
	if fine and zip.open(path) == OK:
		DirAccess.make_dir_recursive_absolute(fresh)
		for called in zip.get_files():
			if called != called.get_file():
				continue
			var file := FileAccess.open(fresh.path_join(called), FileAccess.WRITE)
			fine = fine and file != null and file.store_buffer(zip.read_file(called))
			if file:
				file.close()
		zip.close()
		FileAccess.set_unix_permissions(fresh.path_join("mouth"), 0x1ed)
		fine = fine and DirAccess.rename_absolute(fresh, folder) == OK
	DirAccess.remove_absolute(path)
	unpacked.call_deferred(fine)


func unpacked(fine: bool) -> void:
	if closing:
		return
	if fine:
		say("The voices are ready.")
		start()
	else:
		say("The voices arrived damaged. The game tries again later.")
		give_up("waiting")
		again = PAUSE * 5.0


func allowed() -> bool:
	var main := get_tree().root.get_node_or_null("Main")
	if not main:
		return false
	return main.argument("run") in ["", "fetch", "whispers"] and (main.settings == null or main.settings.values.speech)


func start() -> void:
	if thread and thread.is_started():
		thread.wait_to_finish()
	state = "loading"
	slow = 0
	missed = 0
	thread = Thread.new()
	thread.start(work)


func _process(delta: float) -> void:
	if again <= 0.0 or state in ["missing", "ready", "loading", "fetching"]:
		return
	again -= delta
	if again <= 0.0:
		if state == "slow":
			state = "ready"
			slow = 2
		elif state == "waiting":
			fetch()
		else:
			start()


func work() -> void:
	if not Phonemes.read(model.path_join("lexicon.txt")):
		ended.call_deferred()
		return
	var threads := clampi(OS.get_processor_count() / 2, 1, 4)
	var made := OS.execute_with_pipe(folder.path_join("mouth"), [model, str(threads)])
	if made.is_empty():
		ended.call_deferred()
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
	ended.call_deferred()


func ended() -> void:
	if closing:
		return
	pid = -1
	crashes += 1
	print("The natural voice stopped, time %d." % crashes)
	if crashes > CRASHES:
		give_up("broken")
		return
	state = "restarting"
	again = 0.5 * crashes


func done(line: String) -> void:
	var words := line.split(" ", false)
	match words[0]:
		"ready":
			state = "ready"
			for id: int in orders.keys():
				send(id)
		"made", "failed":
			if words.size() < 4:
				return
			took = float(words[2])
			crashes = 0
			missed = 0
			var length := float(words[3])
			spoken += 1
			slow = slow + 1 if spoken > 1 and took > SLOW and took > length * 2.0 else 0
			var id := int(words[1])
			orders.erase(id)
			answer(id, words[0] == "made")
			DirAccess.remove_absolute(files.get(id, ""))
			files.erase(id)
			if slow >= 3 and state == "ready":
				print("The natural voice is too slow here: %.1f s for %.1f s of speech." % [took, length])
				state = "slow"
				again = PAUSE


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
	orders[id] = {"voice": voice, "text": text, "path": path, "tries": 0}
	if state == "ready":
		send(id)
	(Engine.get_main_loop() as SceneTree).create_timer(patience).timeout.connect(late.bind(id))


func late(id: int) -> void:
	if not waiting.has(id):
		return
	orders.erase(id)
	answer(id, false)
	missed += 1
	if missed >= 2 and state == "ready" and pid > 0:
		print("The natural voice does not answer. Starting it again.")
		missed = 0
		OS.kill(pid)


func send(id: int) -> void:
	var order: Dictionary = orders.get(id, {})
	var sounds := Phonemes.of(order.text) if order and order.tries < TRIES else ""
	if sounds.is_empty():
		orders.erase(id)
		files.erase(id)
		answer.call_deferred(id, false)
		return
	order.tries += 1
	pipe.store_string("%d\t%d\t%s\t%s\n" % [id, order.voice, order.path, sounds])
	pipe.flush()


func _exit_tree() -> void:
	closing = true
	if pid > 0:
		OS.kill(pid)
	if thread and thread.is_started():
		thread.wait_to_finish()
	for id: int in files:
		DirAccess.remove_absolute(files[id])
