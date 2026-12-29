import json
import math
import random
import sys
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
way = json.loads(Path(sys.argv[1]).read_text())
spots = {}
for key, list_ in way.items():
    name, height = key.split("|")
    if name not in spots or len(list_) > len(spots[name]):
        spots[name] = list_
R = "Roof of the "
G, S, F, K = R + "Great Hall", R + "Sheet Hall", R + "Furnace Hall", R + "Kiln Shed"
NEED = {
    "cables": [S] * 7,
    "vanes": [F, K, R + "Showroom", R + "Canteen", R + "Batch House"],
    "barrels": [R + "Boiler Room"] * 4,
    "semaphore": [S, K],
    "morse": [R + "Locker Room", R + "Annealing Gallery"],
    "rounds": [R + "Engraving Studio", R + "Canteen", R + "Annealing Gallery", F, G],
    "roosters": [F] * 3,
    "meters": [R + "Foreman's Office", R + "Showroom", R + "Boiler Room", R + "Batch House", R + "Engraving Studio"],
    "balance": [R + "Batch House"],
    "names": [K] * 5,
    "sundial": ["Roof terrace"],
    "lantern": [F],
}
rng = random.Random(41)
taken = []
plan = {}


def room(p, grid):
    return sum((round(p[0] + dx * 0.5, 2), round(p[2] + dz * 0.5, 2)) in grid for dx in (-1, 0, 1) for dz in (-1, 0, 1, 2))


def runs(start, floor, ends):
    cells = {(round(p[0] * 2), round(p[2] * 2)): p for p in floor}
    a = (round(start[0] * 2), round(start[2] * 2))
    back = {a: None}
    queue = deque([a])
    while queue:
        c = queue.popleft()
        steps = [(1, 0), (0, 1), (-1, 0), (0, -1)]
        for d in steps:
            n = (c[0] + d[0], c[1] + d[1])
            if n in cells and n not in back and abs(cells[n][1] - cells[c][1]) < 0.06:
                back[n] = c
                queue.append(n)
    out = []
    for e in ends:
        c = (round(e[0] * 2), round(e[2] * 2))
        if c not in back:
            return None
        line = []
        while c is not None:
            line.append(c)
            c = back[c]
        line = line[::-1]
        keep = [line[0]] + [b for x, b, y in zip(line, line[1:], line[2:]) if (b[0] - x[0], b[1] - x[1]) != (y[0] - b[0], y[1] - b[1])] + [line[-1]]
        out.append([cells[k] for k in keep])
    return out


def pick(floor, near=None, apart=3.0, among=(), full=12):
    grid = {(round(p[0], 2), round(p[2], 2)) for p in floor}
    best = [p for p in floor if room(p, grid) >= full]
    rng.shuffle(best)
    for p in best:
        if any(math.dist(p, q) < (2.6 if full == 12 else 1.8) for q in taken if q not in among):
            continue
        if any(math.dist(p, q) < apart for q in among):
            continue
        if near and math.dist(p, near) > 4.0:
            continue
        return p
    raise SystemExit("no room left")


for id_, rooms in NEED.items():
    for go in range(400):
        mark = len(taken)
        got = []
        try:
            for name in rooms:
                together = id_ == "barrels"
                p = pick(spots[name], got[0] if together and got else None, 1.1 if together else (7.0 if id_ in ("cables", "roosters") else 4.0), [q for q in got], 12 if go < 200 else 10)
                got.append(p)
                taken.append(p)
        except SystemExit:
            del taken[mark:]
            continue
        if id_ == "cables":
            lines = runs(got[0], spots[S], got[1:])
            if lines is None or max(sum(math.dist(a, b) for a, b in zip(l, l[1:])) for l in lines) > 45:
                del taken[mark:]
                continue
            plan["cable_runs"] = lines
        plan[id_] = got
        break
    else:
        raise SystemExit(f"no plan for {id_}")
(ROOT / "game/world/roofs.json").write_text(json.dumps(plan) + "\n")
print({k: [[round(v, 1) for v in p] for p in ps] for k, ps in plan.items() if k != "cable_runs"})
print("cables", [round(sum(math.dist(a, b) for a, b in zip(l, l[1:]))) for l in plan["cable_runs"]])
