extends SceneTree

const WorldGen := preload("res://scripts/gen/world_gen.gd")
const Hints := preload("res://scripts/gen/hints.gd")
const COUNT := 12


func _init() -> void:
	var secret := OS.get_environment("PRIZE_SECRET")
	var main_item := OS.get_environment("MAIN_ITEM")
	if secret.length() < 32 or main_item.is_empty():
		printerr("PRIZE_SECRET of at least 32 characters and MAIN_ITEM are needed")
		quit(1)
		return
	var world := WorldGen.generate(WorldGen.DEFAULT_SEED)
	var out := []
	var rooms := {}
	var used := {}
	var n := 0
	while out.size() < COUNT and n < 2000:
		var one := "%s/%d" % [secret, n]
		n += 1
		var id := Hints.choose_treasure(world, one)
		var item := WorldGen.item_by_id(world, id)
		if item.hash == main_item or used.has(id) or rooms.has(item.room):
			continue
		used[id] = true
		rooms[item.room] = true
		var parts := {"where": [], "what": [], "which": []}
		for clue: Dictionary in Hints.build(world, id, one).clues:
			var group: String = {"room": "where", "east": "where", "south": "where", "kind": "what", "colour": "what"}.get(clue.on, "which")
			parts[group].append(String(clue.text).trim_prefix("Treasure: "))
		out.append({"hash": item.hash, "clues": ["where", "what", "which"].map(func(k: String) -> String: return " ".join(parts[k]))})
	if out.size() < COUNT:
		printerr("only %d prizes found" % out.size())
		quit(1)
		return
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(out))
	file.close()
	print("%d prizes in %d different rooms" % [out.size(), rooms.size()])
	quit()
