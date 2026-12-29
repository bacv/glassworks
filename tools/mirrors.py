import json
import math
import random
import sys
import time

data = json.load(open(sys.argv[1]))
posts, sight = data["posts"], data["sight"]
STEPS, CHAIN, ALL, WIDE = 16, 6, 8, 0.20
TURN = math.pi / STEPS
rng = random.Random(5)
N = len(posts)


def aim(a, b):
    return math.atan2(posts[b][1] - posts[a][1], posts[b][0] - posts[a][0])


def far(a, b):
    return math.dist(posts[a], posts[b])


def off(a, b):
    return abs((a - b + math.pi) % (2 * math.pi) - math.pi)


def hit(at, way, spots):
    best, least = None, 99.0
    for s in spots:
        if s == at:
            continue
        dx, dz = posts[s][0] - posts[at][0], posts[s][1] - posts[at][1]
        along = dx * math.cos(way) + dz * math.sin(way)
        if 0.3 < along < least and abs(dz * math.cos(way) - dx * math.sin(way)) < WIDE:
            best, least = s, along
    return best if best is not None and sight[at][best] == "1" else None


def layout():
    path = [rng.randrange(N)]
    while len(path) < CHAIN + 2:
        a = path[-1]
        options = []
        for b in rng.sample(range(N), 60):
            if sight[a][b] != "1" or not 2.5 < far(a, b) < 9.0 or any(far(b, c) < 1.8 for c in path):
                continue
            if len(path) > 1 and not 0.6 < off(aim(path[-2], a), aim(a, b)) < 2.5:
                continue
            options.append(b)
        if not options:
            return None
        path.append(rng.choice(options))
    lamp, chain, goal = path[0], path[1:-1], path[-1]
    decoys = []
    for b in rng.sample(range(N), 200):
        if len(decoys) < ALL - CHAIN and all(far(b, c) >= 1.8 for c in path + decoys):
            decoys.append(b)
    if len(decoys) < ALL - CHAIN:
        return None
    mirrors = chain + decoys
    spots = mirrors + [goal]
    base = {}
    answer = {}
    for i, m in enumerate(chain):
        before = path[i]
        after = path[i + 2]
        base[m] = ((aim(before, m) + aim(m, after)) / 2) % TURN
    for m in decoys:
        base[m] = rng.random() * TURN
    entry = aim(chain[-1], goal)
    first = aim(lamp, chain[0])
    if hit(lamp, first, spots) != chain[0]:
        return None
    wins, tries, dead = [], 0, 0

    def walk(at, way, fixed):
        nonlocal tries, dead
        tries += 1
        if tries > 60000:
            return
        for k in ([fixed[at]] if at in fixed else range(STEPS)):
            line = base[at] + k * TURN
            if abs(math.sin(way - line)) < 0.2:
                continue
            out = 2 * line - way
            to = hit(at, out, spots)
            if to is None:
                continue
            if to == goal:
                if off(out, entry) < 0.35:
                    wins.append({**fixed, at: k})
                else:
                    dead += 1
                continue
            if at in fixed and to in fixed:
                continue
            walk(to, out, {**fixed, at: k})

    walk(chain[0], first, {})
    if tries > 60000 or len(wins) != 1 or len(wins[0]) != CHAIN:
        return None
    reach = [sum(hit(m, a * TURN / 2, spots) is not None for a in range(2 * STEPS * 2)) for m in chain]
    return {"score": tries + 3 * dead, "routes": tries, "false_ends": dead, "lamp": posts[lamp], "goal": posts[goal], "entry": entry, "first": first,
            "mirrors": [[*posts[m], round(base[m], 5), wins[0].get(m, -1)] for m in mirrors], "reach": min(reach)}


best = None
end = time.time() + 100
seen = 0
while time.time() < end:
    one = layout()
    if one:
        seen += 1
        if best is None or one["score"] > best["score"]:
            best = one
print(seen, "layouts with one answer")
print(json.dumps(best))
