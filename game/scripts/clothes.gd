extends "res://scripts/dig.gd"


func run() -> void:
	await ticks(90)
	main.open_menu(false)
	var wardrobe: Wardrobe = main.wardrobe
	var player: Player = main.player
	for i in Wardrobe.ALL.size():
		var one: Dictionary = Wardrobe.ALL[i]
		var stand: Vector3 = one.at + one.out * 0.9
		var ground: Dictionary = player.cast(stand, stand - Vector3(0, 2.5, 0))
		check("%s: offered at its peg" % one.name, ground and await offered("Put on the " + one.name, one.at + one.out * 0.15, Vector3(stand.x, ground.position.y + 0.05, stand.z)), main.use.words())
		main.use.use()
		await ticks(3)
		check("%s: worn" % one.name, wardrobe.on(i) and wardrobe.found(i) and not wardrobe.shown[i].visible, main.settings.values.worn)
	check("one thing for each place on the body", wardrobe.on(1) == false and wardrobe.on(6) and not wardrobe.on(3) and wardrobe.on(5) and wardrobe.on(7) and not wardrobe.on(2), main.settings.values.worn)
	check("the backpack holds more stones", wardrobe.room() == 12, wardrobe.room())
	var worn: int = main.settings.values.worn
	check("the look travels", main.replay.look().c == worn, main.replay.look())
	main.crew.hear({"id": "anna", "name": "Anna", "path": [[9.0, 0.1, -2.0, 0, 0, 0]]})
	main.stones.hear({"k": "look", "w": true, "c": float(worn)}, "anna")
	var other: Body = main.crew.people.anna.body
	check("others see it", other.get_meta("look").get("clothes") == worn and other.parts.Torso.find_children("*", "MeshInstance3D", true, false).size() > 5, other.get_meta("look"))
	for bad: Variant in ["x", [1], INF, -5.0, 1e12]:
		main.stones.hear({"k": "look", "w": true, "c": bad}, "anna")
	check("nonsense does no harm", int(other.get_meta("look").get("clothes", 0)) <= Wardrobe.EVERY, other.get_meta("look").get("clothes", 0))
	main.stones.hear({"k": "look", "w": false}, "anna")
	check("without clothes again", not other.get_meta("look").has("clothes"), other.get_meta("look"))
	for i in Wardrobe.ALL.size():
		if wardrobe.on(i):
			wardrobe.change(i)
	check("all hung up, still yours", main.settings.values.worn == 0 and main.settings.values.found == Wardrobe.EVERY and wardrobe.shown.all(func(one: Node3D) -> bool: return one.visible), main.settings.values.found)
	print("CLOTHES OK" if failures == 0 else "CLOTHES FAILED %d" % failures)
	get_tree().quit(1 if failures else 0)
