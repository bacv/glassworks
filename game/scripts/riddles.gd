class_name Riddles
extends RefCounted

const Rng := preload("res://scripts/gen/rng.gd")
const Hints := preload("res://scripts/gen/hints.gd")
const SIGN := "Treasure:"
const ALL := ["lamp", "levers", "glasses", "clock", "safe"]
const COOLING := ["white", "yellow", "red", "black"]
const SINGERS := ["Ida", "Karl", "Rosa", "Emil", "Olga"]
const NUMBERS := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen"]
const PARTS := ["", "a quarter of an hour", "half an hour", "three quarters of an hour"]
const CASES := {
	"lamp": {"name": "The blank wall", "place": "Warehouse", "at": Vector3(22.075, 1.98, -7.0), "yaw": 1, "what": "Somebody wrote on the west wall of the Warehouse with something that does not show."},
	"levers": {"name": "The batch levers", "place": "Batch House", "at": Vector3(24.1, 1.45, -45.35), "yaw": 1, "what": "Three levers and a wheel hang on the west wall of the Batch House. They want the right recipe."},
	"glasses": {"name": "The singing glasses", "place": "Cutting Shop", "at": Vector3(35.7, 1.45, -63.16), "yaw": 2, "what": "Five glasses with names stand on a shelf in the Cutting Shop. They want to be struck in the right order."},
	"clock": {"name": "The stopped clock", "place": "Canteen", "at": Vector3(51.6, 1.45, -27.84), "yaw": 0, "what": "A stopped clock hangs on the north wall of the Canteen. Its hands can be moved."},
	"safe": {"name": "The foreman's safe", "place": "Foreman's Office", "at": Vector3(80.68, 1.45, -33.785), "yaw": 2, "what": "A safe with four dials hangs in the Foreman's Office."},
}
const HOLDS := {"room": "safe", "kind": "clock", "colour": "glasses", "mark": "levers", "half": "lamp", "order": "lamp"}
const MEANS := {
	"room": "It names a room.", "kind": "It names a kind of thing.", "colour": "It names a colour.",
	"mark": "It names the chalk mark.", "half": "It names a half of the room.", "order": "It counts the last ones out.",
}
const SPARE := ["Listen: the pipes still tick.", "My lungs are full of Sunday.", "GONE FISHING, BACK NEVER", "PAY THE BLOWERS", "If the whistle blows twice, keep walking.", "Who left the yard gate to the foxes?", "Seven bottles on the sill, none of them ours."]


static func sort_of(clue: String) -> String:
	if clue.begins_with("Treasure: seek "):
		return "room"
	if clue.begins_with("Treasure: find "):
		return "kind"
	if clue.begins_with("Treasure: it wears "):
		return "colour"
	if " half of its room" in clue:
		return "half"
	return "order" if " alike there. " in clue else "mark"


static func plain(clue: String) -> String:
	var text := clue.trim_prefix(SIGN).strip_edges()
	return text.left(1).to_upper() + text.substr(1)


static func make(announced: Dictionary) -> Dictionary:
	var rng := Rng.new(String(announced.treasure), "locks")
	var out := {"key": String(announced.treasure), "clues": {}, "sorts": {}, "spots": {}}
	for id: String in ALL:
		out.clues[id] = []
		out.sorts[id] = []
	for text: String in announced.hints:
		if text.begins_with(SIGN):
			var sort := sort_of(text)
			out.clues[HOLDS[sort]].append(text)
			out.sorts[HOLDS[sort]].append(sort)
	out.digits = [rng.between(1, 9), rng.between(1, 9), rng.between(1, 9), rng.between(1, 9)]
	var soda := rng.between(2, 4)
	var lime := rng.between(1, 3)
	out.recipe = [soda * 2, soda, lime]
	out.song = rng.shuffled([0, 1, 2, 3, 4])
	var train := rng.between(6, 11)
	var part := rng.between(1, 3)
	out.time = [(train + 2) % 12, part]
	var who: Array = out.song.map(func(i: int) -> String: return SINGERS[i])
	var spots: Dictionary = out.spots
	spots["r00.s1"] = {"case": "", "text": "THE NIGHT SHIFT KNEW. Five locks, five truths: a wall, a recipe, a song, a clock, a safe."}
	spots["r03.s0"] = {"case": "lamp", "text": "He writes in milk now. By day you see nothing at all."}
	spots["r00.s2"] = {"case": "lamp", "text": "The west wall of the Warehouse is not as blank as it looks."}
	spots["r13.s0"] = {"case": "lamp", "text": "The sun will not show it. Bring your own lamp and hold it close."}
	spots["r05.s0"] = {"case": "levers", "text": "%s shovels to a pot. One more and it boils over." % NUMBERS[soda * 3 + lime].capitalize()}
	spots["r02.s0"] = {"case": "levers", "text": "To the new boy: always twice as much sand as soda. Then pull the wheel."}
	spots["r09.s0"] = {"case": "levers", "text": "Lime goes in last. %s of it and no more, or the glass turns to milk." % ("One shovel" if lime == 1 else NUMBERS[lime].capitalize() + " shovels")}
	spots["r07.s0"] = {"case": "glasses", "text": "Five of us, five glasses, each struck once. %s always began. %s had the last word." % [who[0], who[4]]}
	spots["r12.s1"] = {"case": "glasses", "text": "%s came in straight after %s." % [who[2], who[1]]}
	spots["r03.s1"] = {"case": "glasses", "text": "%s would not sing before %s was done." % [who[3], who[2]]}
	spots["r01.s0"] = {"case": "clock", "text": "The night train leaves at %s. The last good crates go with it." % NUMBERS[train]}
	spots["r04.s1"] = {"case": "clock", "text": "The big pot cracked two hours after the night train. We heard it sing."}
	spots["r11.s1"] = {"case": "clock", "text": "%s after the pot cracked, somebody stopped the clock." % (PARTS[part].left(1).to_upper() + PARTS[part].substr(1))}
	spots["r02.s1"] = {"case": "clock", "text": "Who keeps moving the hands? Set them back to when the clock was stopped, then pull the chain."}
	spots["r10.s1"] = {"case": "safe", "text": "If I forget it again: the safe opens the way glass cools. White, yellow, red, black. One number of each is painted on our walls."}
	var walls := ["r01.s1", "r08.s1", "r06.s0", "r12.s0"]
	for i in 4:
		spots[walls[i]] = {"case": "safe", "text": "%d" % out.digits[i], "ink": COOLING[i], "reads": "A big %d in %s paint." % [out.digits[i], COOLING[i]]}
	return out


static func scribble(text: String, id: String) -> String:
	return SPARE[hash(id) % SPARE.size()] if text.begins_with(SIGN) else text
