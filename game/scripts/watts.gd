extends "res://scripts/lamps.gd"

var power: Power


func nodes_near(_at: Variant) -> bool:
	return true


func at_station(i: int, words: String) -> Callable:
	for one: Dictionary in main.toys.spots:
		var text: String = one.text if one.text is String else one.text.call()
		if words in text and main.toys.place(one).distance_to(Power.BOXES[i][0] + Vector3(0, 1.4, 0)) < 1.2:
			return one.do
	return func() -> void: print("     station %d does not say \"%s\"" % [i, words])


func wire(i: int, order: Array) -> void:
	for k in 3:
		var where: String = ["top", "middle", "bottom"][k]
		for again in 7:
			if power.value("w_%d_%d" % [i, k]) == order[k]:
				break
			power.change_wire("w_%d_%d" % [i, k])
		check("%s: a %s wire sits in the %s" % [Power.STATIONS[i], Power.WIRES[order[k] - 1], where], power.value("w_%d_%d" % [i, k]) == order[k], power.pocket)


func outside() -> void:
	any("Cut a long piece")
	any("Open the knife switch")
	any("Hook the cable")
	if power.value("main") == 1:
		any("Turn the main switch to line 2")
		any("Turn the main switch to off")
	any("Screw the cable")
	any("Close the knife switch")


func gather() -> void:
	for id: String in Power.SOURCES:
		power.strip(main.hunt.by_id[id])


func mend_all() -> void:
	for i in 3:
		for j in Power.CUTS[i].size():
			gather()
			power.mend(i, j)
	gather()
	gather()


func fits(order: Array, station: int, known: Array) -> bool:
	if order[2] == 3:
		return false
	match station:
		0:
			return order[2] == 5 and order[1] == 4 and not 3 in order and order[0] == known[1][2]
		1:
			return order[1] == 2 and order[0] in [1, 3] and order[2] in [1, 3] and order[0] != order[2]
	return order == [known[1][1], known[1][0], known[0][1]]


func run() -> void:
	power = main.power
	quests = main.quests
	await ticks(60)
	var before: int = main.feats.waiting.get("power", 0)
	var known := [[], [], []]
	for station: int in [1, 0, 2]:
		var good := []
		for a in range(1, 6):
			for b in range(1, 6):
				for c in range(1, 6):
					if a != b and b != c and a != c and fits([a, b, c], station, known):
						good.append([a, b, c])
		check("the papers leave one order for %s" % Power.STATIONS[station], good == [Power.RIGHT[station]], good)
		known[station] = Power.RIGHT[station]
	for i in Power.NOTES.size():
		var one: Array = Power.NOTES[i]
		check("paper %d can be read" % (i + 1), reachable(Power.paper(i)[0] + Vector3(sin(Power.paper(i)[1] * PI / 2.0), 0, cos(Power.paper(i)[1] * PI / 2.0)) * 0.1), one)
		power.read(i)
	check("the notebook keeps the papers", power.told().size() == Power.NOTES.size(), power.told().size())
	for at: Vector3 in [Power.INTAKE + Vector3(0, 1.4, 0.4), Power.TAP + Vector3(0, 2.0, 0.4), Power.DRUM + Vector3(0, 1.0, 0.7)] + range(3).map(func(i: int) -> Vector3: return Power.BOXES[i][0] + Basis(Vector3.UP, Power.BOXES[i][1] * PI / 2.0) * Vector3(0, 1.4, 0.4)):
		check("a station can be reached", reachable(at), at)
	for id: String in Power.SOURCES:
		check("%s stands in the factory" % id, main.hunt.by_id.has(id), main.hunt.by_id.get(id, {}).get("name"))
	power.pull(0)
	check("without power nothing runs", power.value("on_0") == 0, "")
	any("Cut a long piece")
	any("Hook the cable")
	check("a live line burns the cable", power.value("lead") == 0 and not power.cable, "")
	await outside()
	check("the cable is on, but the main is off", power.value("lead") == 2 and not power.live(), power.value("main"))
	any("Turn the main switch to line 1")
	check("line 1 is dead", not power.live(), "")
	any("Turn the main switch to line 2")
	check("line 2 brings power", power.live(), "")
	power.mend(0, 0)
	check("no wire, no repair", power.value("b_0_0") == 0, "")
	gather()
	check("wires come out of the things", power.pocket == [0, 3, 3, 3, 3, 2], power.pocket)
	for i in 3:
		check("the cable to %s has %d breaks" % [Power.STATIONS[i], Power.CUTS[i].size()], power.cuts[i].size() == Power.CUTS[i].size(), power.cuts[i])
		for at: Vector3 in power.cuts[i]:
			check("a break of %s can be reached" % Power.STATIONS[i], reachable(at + Vector3(0, 0.12, 0)), at)
	wire(1, Power.RIGHT[1])
	power.pull(1)
	check("a broken cable brings nothing", power.value("on_1") == 0 and power.live(), "")
	for k in 3:
		for again in 6:
			if power.value("w_1_%d" % k):
				power.pocket = [0, 0, 0, 0, 0, 0]
				power.change_wire("w_1_%d" % k)
	mend_all()
	check("mended cables are whole", range(3).all(func(i: int) -> bool: return power.whole(i)), "")
	wire(0, [2, 4, 5])
	power.pull(0)
	check("a wrong order trips the main", not power.live() and power.value("on_0") == 0 and power.value("w_0_0") == 0, "")
	check("and gives the wires back", power.pocket == [0, 3, 3, 3, 3, 3], power.pocket)
	any("Turn the main switch to line 1")
	any("Turn the main switch to line 2")
	for i: int in [1, 0, 2]:
		wire(i, Power.RIGHT[i])
		at_station(i, "Switch on").call()
		check("%s runs" % Power.STATIONS[i], power.value("on_%d" % i) == 1, "")
	check("the achievement counts", int(main.feats.waiting.get("power", 0)) == before + 1, main.feats.waiting)
	power.put_back()
	check("everything goes back", main.toys.all.keys().filter(func(key: String) -> bool: return key.begins_with("power_") and main.toys.all[key].value != main.toys.all[key].start).is_empty(), "")
	await outside()
	any("Turn the main switch to line 1")
	any("Turn the main switch to line 2")
	mend_all()
	for i: int in [1, 0, 2]:
		wire(i, Power.RIGHT[i])
		power.pull(i)
	check("the next player can do it too", power.resting > 0.0, "")
	power.put_back()
	await tricks()
	print("WATTS %s" % ("OK" if failures == 0 else "FAILED %d" % failures))
	get_tree().quit(1 if failures else 0)


func tricks() -> void:
	var drones: Drones = main.drones
	main.open_menu(false)
	await ticks(5)
	drones.driven = true
	drones.take(1)
	drones.stick = Vector3(0, 1, 0)
	await ticks(150)
	drones.stick = Vector3.ZERO
	await ticks(40)
	var had: int = main.feats.waiting.get("tricks", 0)
	for one: Array in [[Vector3(0, 0, -1), "Front flip"], [Vector3(0, 0, 1), "Back flip"], [Vector3(-1, 0, 0), "Roll left"], [Vector3(1, 0, 0), "Roll right"], [Vector3.ZERO, "Spin"]]:
		drones.flip(one[0])
		check("%s starts" % one[1], not drones.all[1].flip.is_empty(), "")
		var most := 0.0
		for i in 40:
			await get_tree().physics_frame
			most = maxf(most, drones.all[1].node.basis.y.angle_to(Vector3.UP))
		check("%s counts" % one[1], drones.last == one[1] and (most > 2.0) == (one[1] != "Spin"), [drones.last, most, drones.streak])
	check("five different tricks make a row", drones.streak == 5 and drones.flow > 1.5, [drones.streak, drones.flow])
	check("the drone still flies upright", drones.flown == 1 and drones.all[1].node.basis.y.angle_to(Vector3.UP) < 0.5, drones.flown)
	await ticks(360)
	check("the row ends after a pause", drones.streak == 0 and drones.flow < 0.1, drones.flow)
	drones.stop()
