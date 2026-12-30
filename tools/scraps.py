import json
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PLACES = json.loads(Path(sys.argv[1]).read_text())
PARTS = json.loads(Path(sys.argv[2]).read_text()) if len(sys.argv) > 2 else {}
BAD = [(-16.5, 1.0, -9.5), (-16.5, 1.0, 9.5), (93.9, 1.5, -36.2)]
T, F, W, C = "tops", "floor", "walls", "chalk"
PLAN = {
    "drill": [("Annealing Gallery", T, "The drill in the Cutting Shop has rusted fast. I left my oil in the Gallery."), ("Cutting Shop", W, "Eight breakers on the wall, and the drill wants four: the second, the third, the fifth and the last. One too many and they all fall.")],
    "television": [("Packing Room", T, "The television in the Packing Room shows nothing but snow. Aerial A must point to four o'clock."), ("Cutting Shop", C, "Aerial B looks straight away from A. C stands three hours after B. Set all three before you switch it on.")],
    "alarm": [("Warehouse", W, "Six fire alarms in six rooms, and only the inspector knew their order."), ("Kiln Shed", F, "He began with the one he had not seen for the longest time.")],
    "tapes": [("Engraving Studio", F, "The night shift talked onto three cassettes. The player is here, the cassettes are not."), ("Showroom", F, "One lies where it is hottest, one where the moulds are fired, one among the finest pieces.")],
    "fuses": [("Batch House", F, "Three fuses are gone from the box in the Boiler Room. I saw them lying about."), ("Boiler Room", W, "Turn one fuse and its neighbours turn with it: cold, red, bright, and cold again. All nine must burn bright.")],
    "steam": [("Canteen", T, "The kettle in the Boiler Room sings at twelve."), ("Batch House", C, "Red feeds, blue bleeds, and none may stay shut. Sixteen quarter turns in all, and only then pull the whistle.")],
    "mirrors": [("Warehouse", W, "The night lamp in the Batch House still looks for the blue glass."), ("Batch House", W, "Eight mirrors on posts, and two of them are only there to fool you. The glass wears a hood: the light must come in from the open side.")],
    "scale": [("Annealing Gallery", T, "Three weighings on the scale in the Gallery. First a stone for each day we work, and none for Sunday."), ("Workshop", F, "Then one for each pipe in the Workshop, then one for each gong in the Warehouse. Ring the bell after every weighing.")],
    "organ": [("Annealing Gallery", C, "The foreman left his song on the tape in the Workshop."), ("Workshop", T, "Five pipes, eight notes. Strike them the way the tape plays.")],
    "roofs": [("Packing Annex", T, "The toolbox in the Annex wants three numbers. They are on the lids of the three great chimneys."), ("Sheet Hall", C, "The lowest first. Only birds read them.")],
    "magpie": [("Furnace Hall", T, "The magpie took the key to the brick chimney above the furnace."), ("Packing Annex", W, "The chest for that key waits on the terrace.")],
    "nest": [("Locker Room", T, "The egg in the Showroom is cold. Its nest sits on the chimney of the Sheet Hall."), ("Showroom", F, "It cannot walk, and the door is too far. Leave through the glass if you must.")],
    "switch": [("Great Hall", T, "The last man up the tower left the light switch on its tip."), ("Great Hall", C, "Nobody climbs there twice. Something light could.")],
    "hall": [("Great Hall", W, "Eight rings hang in the Great Hall for whoever flies."), ("Sheet Hall", F, "Fifty seconds from the first ring to the last. My wooden bird can do it.")],
    "sky": [("Warehouse", F, "Ten rings over the roofs, from the yard to the high chimneys and back."), ("Furnace Hall", W, "Seventy seconds. I start in the yard and never look down.")],
    "gongs": [("Warehouse", W, "Three gongs hang in the Warehouse. A stone wakes them."), ("Kiln Shed", T, "The smallest speaks first, then the largest, then the middle one. Then they go back the way they came.")],
    "tins": [("Sheet Hall", T, "Five tins between the Annex and the Sheet Hall. I shot them all before the kettle boiled."), ("Packing Annex", F, "One stone for each. Forty-five seconds from the first.")],
    "tiles": [("Sheet Hall", C, "Four rows of plates lie in the Sheet Hall. Walk the way of glass."), ("Furnace Hall", F, "Sand, fire, breath, cold. Then home by wind, smoke and ash. The plates never tell you when you are wrong.")],
    "rainbow": [("Sheet Hall", F, "Four colours stayed on the wall of the Sheet Hall and three ran away."), ("Packing Room", T, "Paint them back in the order of the rainbow. The cans are still good.")],
    "window": [("Canteen", T, "The foreman locks the doors. The night shift leaves the Canteen by the window with the red rag."), ("Locker Room", W, "Four panes and it gives. Mind your trousers.")],
    "sprint": [("Great Hall", F, "Three switches on three walls of the Great Hall. All must be down together."), ("Great Hall", W, "The first jumps back after twenty-five seconds. Run.")],
    "eyes": [("Kiln Shed", T, "Four old cameras sleep on the walls of the Kiln Shed. One hangs alone at the far west end."), ("Canteen", F, "Light wakes them, but not for long. Take your lamp.")],
    "photo": [("Packing Room", W, "The old photograph hangs in this room. He took it in the meadow, the year the fire went out."), ("Cutting Shop", T, "Stand where he stood and look where he looked.")],
    "blink": [("Furnace Hall", W, "The lamp on the furnace chimney still counts. Three numbers, then it rests."), ("Furnace Hall", T, "The grey box by the wall listens to those numbers, but I wired it the wrong way round.")],
    "vanes": [("Roof of the Furnace Hall", F, "The wind brake on the furnace roof holds four vanes on four other roofs."), ("Roof of the Canteen", F, "Wind means nothing here. Each vane must point from where it stands to the clock tower. Then let the brake go.")],
    "barrels": [("Roof of the Boiler Room", F, "Twelve buckets, seven, five. The pump wants the same water in the two big ones and none in the small."), ("Roof of the Batch House", F, "You never guess with a hose. Pour until one is full or the other is empty. Then open the tap.")],
    "semaphore": [("Roof of the Sheet Hall", F, "The tower answers to one word only: the place where the moulds are baked. Four letters."), ("Roof of the Showroom", F, "The chart of the arms stands on the roof of the Kiln Shed. It does not matter which arm is which.")],
    "morse": [("Roof of the Locker Room", F, "The key on this roof still has a line. Send them what glass is made of. Four letters."), ("Roof of the Annealing Gallery", F, "The board up here has the code. Round is short, a bar is long. Then the last button.")],
    "cables": [("Roof of the Sheet Hall", F, "Six cables leave the box on this roof, each in its own colour. Each one ends at a number."), ("Roof of the Sheet Hall", F, "They cross and they run side by side. Set all six numbers before you try the handle.")],
    "rounds": [("Roof of the Engraving Studio", F, "Five key boxes on five roofs. The watchman began on the lowest and finished on the highest."), ("Roof of the Canteen", F, "One turn in each box. One box out of order and he had to begin again.")],
    "roosters": [("Roof of the Furnace Hall", F, "Three tin roosters sit on this roof. A stone knocks them over."), ("Roof of the Furnace Hall", F, "They stand up again after forty seconds. I got all three with four stones.")],
    "meters": [("Roof of the Foreman's Office", F, "The clerk's box on this roof wants to know what was used this week: A, B, C and D."), ("Roof of the Showroom", F, "The meters stand on four roofs. Last week's number hangs under each one.")],
    "balance": [("Roof of the Batch House", F, "The beam must hang level with all six weights on it."), ("Roof of the Batch House", F, "None may stay on the shelf. Pull the pin only when you are sure.")],
    "names": [("Roof of the Kiln Shed", F, "Five names on five vents. Ruth knocked first and Karl knocked last."), ("Roof of the Kiln Shed", F, "Otto came between Ida and Emil, and Emil was later than Ida.")],
    "sundial": [("Roof terrace", F, "The painted shadow on this plate never moves. It should fall on ten, on the day and on the month of the first fire."), ("Roof terrace", F, "The first fire: a day before the twenty-fifth, in the third month. Set all three rings, then press the pointer down.")],
    "lantern": [("Roof of the Furnace Hall", F, "The storm lamp used to burn on the lid of the lowest of the three great chimneys, so the trains would see it."), ("Roof of the Furnace Hall", F, "Now it stands on a crate up here. No ladder goes where it belongs.")],
}

rng = random.Random(77)
NOTES = [tuple(p) for p in PARTS.pop("hints", [])]
taken = [tuple(p) for ps in PARTS.values() for p in ps]


def far(p, least):
    if any(sum((a - b) ** 2 for a, b in zip(p, q)) ** 0.5 < 2.4 for q in NOTES):
        return False
    return all(sum((a - b) ** 2 for a, b in zip(p, q)) ** 0.5 > least for q in taken)


out = {}
for key, bits in PLAN.items():
    rows = []
    for room, kind, text in bits:
        spots = list(PLACES[room]["walls" if kind == C else kind])
        if not spots:
            kind, spots = F, list(PLACES[room][F])
        if kind == T:
            spots = [spot for spot in spots if 0.6 < spot[1] < 1.65 and tuple(spot) not in BAD and not (abs(spot[2]) == 9.5 and spot[1] == 1.0)]
        rng.shuffle(spots)
        for least, spot in [(k, one) for k in (2.2, 1.5, 1.0) for one in spots]:
            wall = kind in (W, C)
            p = (spot[0], 1.45, spot[1]) if wall else tuple(spot)
            if far(p, least if kind != T else 0.8):
                taken.append(p)
                rows.append([p, spot[2] if wall else rng.randrange(4), kind, text])
                break
        else:
            raise SystemExit(f"no place for {key} in {room}")
    out[key] = rows

lines = ["class_name Scraps", "", "const ALL := {"]
for key, rows in out.items():
    lines.append(f'\t"{key}": [')
    for (x, y, z), turn, kind, text in rows:
        lines.append(f'\t\t[Vector3({x:.2f}, {y:.3f}, {z:.2f}), {turn}, "{kind}", {json.dumps(text)}],')
    lines.append("\t],")
lines += ["}", ""]
(ROOT / "game/scripts/scraps.gd").write_text("\n".join(lines))
print(sum(len(r) for r in out.values()), "scraps")
