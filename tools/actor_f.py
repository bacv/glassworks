import json
import math
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SIZE = 1024
SKIN, TOP, PANTS, LEATHER, BOOT, HAIR, SCARF = (.80, .59, .47), (.74, .69, .58), (.37, .35, .26), (.33, .20, .12), (.27, .19, .14), (.36, .20, .12), (.60, .25, .15)
GLOVE, METAL = (.34, .27, .20), (.62, .55, .40)
TAIL = [(0, .212, -.098), (0, .222, -.140), (0, .185, -.180), (0, .120, -.196), (0, .045, -.200), (0, -.030, -.198), (0, -.105, -.192), (0, -.175, -.182)]
canvas = [None] * (SIZE * SIZE)
nodes, meshes = [], []


def mix(a, b, t):
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def ease(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def times(c, k):
    return tuple(v * k for v in c)


def smin(a, b, k):
    h = max(k - abs(a - b), 0.0) / k
    return min(a, b) - h * h * k * .25


def smax(a, b, k):
    return -smin(-a, -b, k)


def egg(p, c, r):
    q = [(a - b) / s for a, b, s in zip(p, c, r)]
    k = math.sqrt(sum(v * v for v in q))
    g = math.sqrt(sum((v / s) ** 2 for v, s in zip(q, r)))
    return k * (k - 1) / g if g > 1e-9 else -min(r)


def rod(p, a, b, ra, rb):
    d = [y - x for x, y in zip(a, b)]
    t = min(1.0, max(0.0, sum((v - x) * w for v, x, w in zip(p, a, d)) / sum(w * w for w in d)))
    return math.dist(p, [x + w * t for x, w in zip(a, d)]) - ra - (rb - ra) * t


def curve(keys, y):
    keys = sorted(keys)
    if y <= keys[0][0]:
        return keys[0][1:]
    if y >= keys[-1][0]:
        return keys[-1][1:]
    for i in range(len(keys) - 1):
        a, b = keys[i], keys[i + 1]
        if y <= b[0]:
            before, after = keys[max(i - 1, 0)], keys[min(i + 2, len(keys) - 1)]
            h = b[0] - a[0]
            t = (y - a[0]) / h
            out = []
            for k in range(1, len(a)):
                m = (b[k] - before[k]) / (b[0] - before[0]) * h
                n = (after[k] - a[k]) / (after[0] - a[0]) * h
                out.append((2 * t ** 3 - 3 * t * t + 1) * a[k] + (t ** 3 - 2 * t * t + t) * m + (3 * t * t - 2 * t ** 3) * b[k] + (t ** 3 - t * t) * n)
            return out


def shape(keys, sharp=2.25):
    def field(p):
        w, d, cz, cx = curve(keys, p[1])
        x, z = p[0] - cx, p[2] - cz
        r = math.hypot(x, z)
        if r < 1e-6:
            return -min(w, d)
        f = (abs(x / w) ** sharp + abs(z / d) ** sharp) ** (1 / sharp)
        return r - r / f
    return field


def rnd(i, j, k):
    v = math.sin(i * 127.1 + j * 311.7 + k * 74.7) * 43758.5453
    return v - math.floor(v)


def noise(x, y, z):
    i, j, k = math.floor(x), math.floor(y), math.floor(z)
    f, g, h = (t * t * (3 - 2 * t) for t in (x - i, y - j, z - k))
    a = [rnd(i + a, j + b, k + c) for c in (0, 1) for b in (0, 1) for a in (0, 1)]
    a = [a[n] + (a[n + 1] - a[n]) * f for n in (0, 2, 4, 6)]
    a = [a[n] + (a[n + 1] - a[n]) * g for n in (0, 2)]
    return a[0] + (a[1] - a[0]) * h


def around(n, dense=0.0):
    out = []
    for i in range(n + 1):
        t = math.tau * i / n
        out.append(t - dense * math.sin(t))
    return out


def wrap(field, ys, middle, turns, back=False, reach=.34, close=(True, True)):
    grid = []
    for y in ys:
        cx, cz = middle(y)
        row = []
        for a in turns:
            a += math.pi if back else 0.0
            dx, dz = math.sin(a), math.cos(a)
            r = reach
            for _ in range(90):
                d = field((cx + dx * r, y, cz + dz * r))
                if d < 2e-4 or r < .002:
                    break
                r -= d * .6
            r = max(r, .002)
            row.append((cx + dx * r, y, cz + dz * r))
        grid.append(row)
    for end, on in zip((0, -1), close):
        if on:
            m = [sum(p[k] for p in grid[end][:-1]) / (len(turns) - 1) for k in range(3)]
            y = m[1] + (m[1] - grid[1 if end == 0 else -2][0][1]) * .25
            row = [(m[0], y, m[2])] * len(turns)
            grid.insert(0, row) if end == 0 else grid.append(row)
    return grid


def loft(points, radii, n=12, flat=1.0):
    grid, marks = [], []
    steps = 3
    count = (len(points) - 1) * steps
    keys = [(i, *p, r) for i, (p, r) in enumerate(zip(points, radii))]
    for s in range(count + 1):
        t = s / steps
        x, y, z, r = curve(keys, t)
        a, b = curve(keys, max(t - .2, 0)), curve(keys, min(t + .2, len(points) - 1))
        d = [q - p for p, q in zip(a[:3], b[:3])]
        l = math.hypot(d[1], d[2])
        up = (0, -d[2] / l, d[1] / l)
        r = max(r, .002)
        grid.append([(x + math.sin(math.tau * i / n) * r * flat, y + up[1] * math.cos(math.tau * i / n) * r, z + up[2] * math.cos(math.tau * i / n) * r) for i in range(n + 1)])
        marks.append(t)
    return grid, marks


def paint(grid, rect, colour):
    x0, y0, x1, y1 = rect
    rows, cols = len(grid) - 1, len(grid[0]) - 1
    for py in range(y0, y1):
        v = min(max((py - y0 - 2.5) / (y1 - y0 - 6), 0), 1) * rows
        j = min(int(v), rows - 1)
        g = v - j
        for px in range(x0, x1):
            u = min(max((px - x0 - 2.5) / (x1 - x0 - 6), 0), 1) * cols
            i = min(int(u), cols - 1)
            f = u - i
            a, b, c, d = grid[j][i], grid[j][i + 1], grid[j + 1][i], grid[j + 1][i + 1]
            p = [(a[k] * (1 - f) + b[k] * f) * (1 - g) + (c[k] * (1 - f) + d[k] * f) * g for k in range(3)]
            canvas[py * SIZE + px] = colour(p, u / cols, v / rows)


def skin(grid, rect, tint=(1, 1, 1), marks=None, mirror=False):
    x0, y0, x1, y1 = rect
    rows, cols = len(grid) - 1, len(grid[0]) - 1
    total = [[[0.0, 0.0, 0.0] for _ in range(cols + 1)] for _ in range(rows + 1)]
    faces = []
    for j in range(rows):
        for i in range(cols):
            for tri in (((j, i), (j + 1, i), (j + 1, i + 1)), ((j, i), (j + 1, i + 1), (j, i + 1))):
                a, b, c = (grid[q][w] for q, w in tri)
                e, f = [q - w for q, w in zip(b, a)], [q - w for q, w in zip(c, a)]
                n = (e[1] * f[2] - e[2] * f[1], e[2] * f[0] - e[0] * f[2], e[0] * f[1] - e[1] * f[0])
                if sum(k * k for k in n) < 1e-18:
                    continue
                faces.append(tri)
                for q, w in tri:
                    for k in range(3):
                        total[q][w][k] += n[k]
    for j in range(rows + 1):
        first = [p + q for p, q in zip(total[j][0], total[j][cols])]
        total[j][0] = total[j][cols] = first
        if math.dist(grid[j][0], grid[j][cols // 2]) < 1e-9:
            whole = [sum(n[k] for n in total[j][1:]) for k in range(3)]
            total[j] = [whole] * (cols + 1)
    side = -1 if mirror else 1
    out = {"p": [], "n": [], "u": [], "w": [], "c": [], "f": []}
    for j in range(rows + 1):
        for i in range(cols + 1):
            p, n = grid[j][i], total[j][i]
            l = math.sqrt(sum(k * k for k in n)) or 1.0
            out["p"].append((p[0] * side, p[1], p[2]))
            out["n"].append((n[0] / l * side, n[1] / l, n[2] / l))
            out["u"].append(((x0 + 3 + (x1 - x0 - 6) * i / cols) / SIZE, (y0 + 3 + (y1 - y0 - 6) * j / rows) / SIZE))
            out["w"].append((marks[j] if marks else 0.0, 0.0))
            out["c"].append((*tint, 1.0))
    for tri in faces:
        a, b, c = (q * (cols + 1) + w for q, w in tri)
        out["f"] += (a, c, b) if mirror else (a, b, c)
    return out


def flip(grid):
    return grid[::-1]


def join(*parts):
    out = {k: [] for k in "pnuwcf"}
    for one in parts:
        o = len(out["p"])
        for k in "pnuwc":
            out[k] += one[k]
        out["f"] += [i + o for i in one["f"]]
    return out


def cut(geo, low, high, lift):
    out = {k: list(geo[k]) for k in geo}
    out["f"] = []
    for i in range(0, len(geo["f"]), 3):
        tri = geo["f"][i:i + 3]
        middle = sum(geo["p"][q][1] for q in tri) / 3
        if low <= middle <= high:
            out["f"] += tri
    used = sorted(set(out["f"]))
    where = {old: new for new, old in enumerate(used)}
    for k in "pnuwc":
        out[k] = [geo[k][q] for q in used]
    out["p"] = [(p[0], p[1] + lift, p[2]) for p in out["p"]]
    out["f"] = [where[q] for q in out["f"]]
    return out


def part(name, at, geo, parent=None):
    nodes.append({"name": name, "mesh": len(meshes), "translation": list(at)})
    meshes.append((name, geo))
    if parent is not None:
        nodes[parent].setdefault("children", []).append(len(nodes) - 1)
    return len(nodes) - 1


def span(a, b, n):
    return [a + (b - a) * i / n for i in range(n + 1)]


def fabric(c, p, seed, soil=.5):
    folds = noise(p[0] * 26 + seed, p[1] * 13, p[2] * 26) * .6 + noise(p[0] * 60, p[1] * 38 + seed, p[2] * 60) * .4
    dirt = noise(p[0] * 9 + seed, p[1] * 9, p[2] * 9 + seed) * .6 + noise(p[0] * 31, p[1] * 31, p[2] * 31 + seed) * .4
    weave = rnd(round(p[0] * 900), round(p[1] * 900), round(p[2] * 900) + seed)
    c = times(c, .84 + .26 * folds + .05 * (weave - .5))
    return mix(c, (c[0] * .66, c[1] * .58, c[2] * .47), ease(.50, .74, dirt) * soil)


def line(d, wide, soft=.0012):
    return 1 - ease(wide - soft, wide + soft, abs(d))


TORSO = [(-.10, .150, .108, 0, 0), (-.03, .134, .097, 0, 0), (.03, .126, .092, 0, 0), (.10, .135, .097, 0, 0), (.18, .145, .103, 0, 0), (.27, .150, .104, -.002, 0), (.33, .151, .098, -.006, 0), (.375, .146, .082, -.011, 0), (.400, .118, .068, -.014, 0), (.43, .070, .056, -.015, 0), (.47, .046, .046, -.014, 0)]
chest = shape(TORSO)


def torso_field(p):
    d = chest(p)
    one, two = (smin(egg(q, (.071, .226, .094), (.073, .073, .080)), egg(q, (.064, .285, .056), (.058, .070, .056)), .045) for q in (p, (-p[0], p[1], p[2])))
    return smin(d, smin(one, two, .028), .034)


def torso_paint(p, u, v):
    x, y, z = p
    q = abs(x)
    c = fabric(TOP, p, 3.0, .55)
    if z > 0:
        c = times(c, 1 - .42 * math.exp(-((y - (.158 + 1.6 * max(0, .05 - q) ** 1.5)) / .020) ** 2) * ease(.145, .10, q))
        c = times(c, 1 - .30 * math.exp(-(x / .014) ** 2) * ease(.15, .20, y) * ease(.32, .26, y))
        c = times(c, 1 + .10 * math.exp(-((q - .075) / .05) ** 2 - ((y - .262) / .035) ** 2))
        for k in range(4):
            c = times(c, 1 - .14 * line(y - .045 - k * .026 - .20 * (q - .06) ** 2 * (-1) ** k - .012 * math.sin(q * 60 + k * 2), .0022, .004) * ease(.03, .06, q))
    c = times(c, 1 - .30 * line(q - .1335 - .02 * math.sin(y * 7), .0011) * (1 if abs(z) < .05 else 0))
    c = times(c, 1 - .25 * ease(.345, .405, y))
    if y < .035:
        c = times(c, 1 - .25 * ease(.035, .0, y))
    way = .076 + .018 * ease(.05, .36, y) if z > 0 else .022 + .070 * ease(.18, .37, y)
    d = q - way
    c = times(c, 1 - .35 * line(d, .0185, .0035))
    strap = fabric(LEATHER, p, 9.0, .3)
    strap = mix(strap, times(strap, 1.7), line(abs(d) - .0095, .0009) * (1 if math.sin(y * 900) > -.2 else 0))
    c = mix(c, strap, line(d, .0135))
    if z > 0:
        c = mix(c, METAL, line(d, .0165) * line(y - .345, .010) * (1 - line(d, .0095) * line(y - .345, .005)))
    return c


def ring(field, ys, middle, grow, rect, n=36, back=False, dense=0.0):
    return wrap(lambda p: field(p) - grow, ys, middle, around(n, dense), back, close=(False, False))


def band(field, low, high, middle, grow, n=36, back=False):
    m = (low + high) / 2
    e = (high - low) * .18
    inner = wrap(lambda p: field(p) + .006, [low, high], middle, around(n), back, close=(False, False))
    outer = wrap(lambda p: field(p) - grow, [low + e * .4, low + e, m, high - e, high - e * .4], middle, around(n), back, close=(False, False))
    return [inner[0]] + outer + [inner[1]]


mid = lambda y: (0.0, curve(TORSO, y)[2])
A = (0, 0, 512, 512)
torso = flip(wrap(torso_field, span(-.08, .15, 8)[:-1] + span(.15, .31, 13)[:-1] + span(.31, .455, 9), mid, around(48, .42)))
paint(torso, A, torso_paint)

SCARFS = [(.352, .112, .083, .004, 0), (.372, .110, .086, .004, 0), (.396, .096, .080, .000, 0), (.420, .082, .072, -.004, 0), (.438, .066, .060, -.008, 0), (.446, .050, .048, -.010, 0)]
wound = shape(SCARFS, 2.0)


def scarf_field(p):
    a = math.atan2(p[0], p[2])
    d = wound(p) - .005 * math.sin(a * 3 + p[1] * 150) - .003 * math.sin(a * 5 - p[1] * 210)
    d = smin(d, rod(p, (.012, .385, .078), (.030, .338, .112), .020, .010), .015)
    return smin(d, rod(p, (.006, .385, .080), (-.014, .330, .112), .018, .009), .012)


B = (0, 896, 256, 1024)
scarf = flip(wrap(scarf_field, span(.330, .448, 13), lambda y: (0, .0), around(32, .3)))
paint(scarf, B, lambda p, u, v: times(fabric(SCARF, p, 21.0, .35), .74 + .42 * noise(math.atan2(p[0], p[2]) * 4 + p[1] * 60, p[1] * 90, 1.0)))

PELVIS = [(-.185, .060, .050, -.010, 0), (-.165, .138, .080, -.006, 0), (-.13, .188, .102, -.002, 0), (-.085, .204, .113, 0, 0), (-.04, .194, .114, 0, 0), (.01, .168, .108, 0, 0), (.055, .139, .101, 0, 0), (.095, .136, .100, 0, 0)]
hips = shape(PELVIS)


def pelvis_field(p):
    d = hips(p)
    one, two = (smin(egg(q, (.084, -.075, -.078), (.094, .089, .084)), egg(q, (.080, -.020, -.052), (.084, .074, .058)), .04) for q in (p, (-p[0], p[1], p[2])))
    return smin(d, smin(one, two, .035), .030)


def pelvis_paint(p, u, v):
    x, y, z = p
    q = abs(x)
    c = fabric(PANTS, p, 31.0, .55)
    seam = lambda d: line(d, .0010) * .45
    if z < 0:
        c = times(c, 1 - .28 * math.exp(-(x / .010) ** 2) * ease(.03, -.03, y))
        c = times(c, 1 - .35 * math.exp(-((y + .158) / .014) ** 2))
        c = times(c, 1 - seam(x) - seam(y - .012 + .10 * q))
        a, b = abs(q - .080), y + .050
        edge = max(a - .038 - b * .08, abs(b) - .040 + max(0, -b) * a * 6)
        c = times(c, 1.05 if edge < 0 else 1)
        c = times(c, 1 - .5 * line(edge, .0010))
        c = mix(c, times(c, 1.5), line(edge + .0045, .0007) * (1 if math.sin((a + y) * 1100) > 0 else 0))
    else:
        c = times(c, 1 - seam(x) - seam(math.hypot(q - .165, y - .055) - .085))
        c = times(c, 1 - .30 * line(q - .035 - .3 * max(0, -.04 - y), .002, .006) * ease(-.06, -.12, y))
    return times(c, 1 - seam(z - .012) * (1 if q > .1 else 0))


C = (0, 512, 512, 768)
pelvis = flip(wrap(pelvis_field, span(-.178, .02, 20)[:-1] + span(.02, .094, 5), lambda y: (0, 0), around(48, .42), True))
paint(pelvis, C, pelvis_paint)
D = (256, 896, 384, 1024)
belt = flip(band(pelvis_field, .048, .084, lambda y: (0, 0), .006))
paint(belt, D, lambda p, u, v: times(fabric(LEATHER, p, 41.0, .3), 1.3 if .2 < v < .28 or .72 < v < .8 else .95))
WHITE = (384, 896, 416, 928)
paint([[(0, 0, 0)] * 2] * 2, WHITE, lambda p, u, v: (1, 1, 1))


def box(c, r, col, sharp=5):
    field = lambda p: (sum(abs((p[k] - c[k]) / r[k]) ** sharp for k in range(3)) ** (1 / sharp) - 1) * min(r)
    linear = tuple(((v + .055) / 1.055) ** 2.4 for v in col)
    return skin(flip(wrap(field, [c[1] + r[1] * k for k in (-.985, -.86, -.5, .5, .86, .985)], lambda y: (c[0], c[2]), around(16), reach=max(r) * 2)), WHITE, linear)


hip = part("Pelvis", (0, .94, 0), join(skin(pelvis, C), skin(belt, D), box((0, .066, .108), (.024, .017, .007), METAL), box((0, .066, .112), (.014, .009, .006), LEATHER),
    box((.172, .015, .040), (.024, .046, .040), LEATHER), box((.174, .046, .040), (.024, .018, .043), times(LEATHER, 1.25)), box((.198, .034, .040), (.004, .007, .007), METAL)))
trunk = part("Torso", (0, .08, 0), join(skin(torso, A), skin(scarf, B)), hip)


def head_field(p):
    x, y, z = p
    q = (abs(x), y, z)
    d = smin(egg(p, (0, .168, -.012), (.073, .092, .088)), egg(p, (0, .112, .020), (.054, .070, .062)), .035)
    d = smin(d, egg(p, (0, .062, .050), (.019, .015, .019)), .030)
    d = smin(d, egg(q, (.031, .108, .046), (.026, .024, .027)), .022)
    d = smax(d, -egg(q, (.029, .1385, .092), (.017, .010, .014)), .014)
    d = smin(d, rod(p, (0, .143, .074), (0, .113, .087), .0050, .0076), .012)
    d = smin(d, egg(q, (.0065, .110, .084), (.0055, .0045, .0065)), .006)
    d = smin(d, egg(p, (0, .0865, .0765), (.017, .0085, .0080)), .010)
    d = smin(d, egg(q, (.071, .124, -.006), (.008, .021, .014)), .005)
    return smin(d, rod(p, (0, -.06, -.018), (0, .075, -.016), .046, .040), .020)


def head_paint(p, u, v):
    x, y, z = p
    q = abs(x)
    c = times(SKIN, .95 + .08 * noise(x * 40, y * 40, z * 40))
    c = times(c, 1 - .34 * ease(.052, .028, y) * ease(.075, .03, z + (0 if y > .02 else -.02)))
    if z < .02:
        return times(c, .92)
    c = mix(c, (.80, .43, .36), .42 * math.exp(-((q - .038) / .015) ** 2 - ((y - .108) / .013) ** 2))
    c = mix(c, (.80, .45, .38), .25 * math.exp(-(x / .008) ** 2 - ((y - .114) / .008) ** 2))
    c = times(c, 1 - .22 * math.exp(-((q - .024) / .015) ** 2 - ((y - .147) / .007) ** 2))
    c = times(c, 1 - .16 * math.exp(-((q - .010) / .004) ** 2 - ((y - .122) / .016) ** 2))
    c = times(c, 1 + .10 * math.exp(-(x / .0035) ** 2) * ease(.105, .115, y) * ease(.16, .14, y))
    c = times(c, 1 - .55 * math.exp(-((q - .0055) / .0026) ** 2 - ((y - .1055) / .0016) ** 2))
    c = times(c, 1 - .18 * math.exp(-(x / .012) ** 2 - ((y - .0755) / .0032) ** 2))
    if noise(x * 520, y * 520, 7) > .87 and .104 < y < .124 and q < .046:
        c = times(c, .93)
    ex, ey = (q - .0290) / .0148, y - .1375 - .0014 * (q - .029) / .0148
    if abs(ex) < 1.25:
        top, low = .0074 * max(0, 1 - abs(ex) ** 2.2), -.0054 * max(0, 1 - ex * ex)
        if abs(ex) < 1 and low < ey < top:
            c = times((.93, .91, .87), 1 - .28 * ease(top - .004, top, ey) - .15 * ex * ex)
            r = math.hypot(q - .0288, ey - .0008)
            c = mix(c, mix((.42, .50, .30), (.16, .24, .16), ease(.0030, .0060, r)), 1 - ease(.0058, .0064, r))
            c = mix(c, (.05, .04, .04), 1 - ease(.0024, .0030, r))
            c = mix(c, (1, 1, 1), 1 - ease(.0010, .0016, math.hypot(x - (.0290 if x > 0 else -.0270) - .0016, ey - .0032)))
        rim = .0074 * max(0, 1 - min(1, abs(ex)) ** 2.2) + max(0, ex - .85) * .006
        if -1.02 < ex < 1.22:
            c = mix(c, (.12, .07, .06), line(ey - rim - .0006, .0009 + .0011 * ease(-1, .6, ex), .0007))
        if abs(ex) < 1:
            c = mix(c, times(c, .62), .75 * line(ey - low, .0006, .0006))
            c = mix(c, times(c, .72), .7 * line(ey - rim - .0050 + .001 * ex * ex, .0006, .0008))
    bx = (q - .0305) / .0185
    if abs(bx) < 1.05:
        arch = .1590 + .0035 * (1 - (bx - .25) ** 2) - .0010 * bx
        c = mix(c, (.27, .155, .10), .9 * line(y - arch, .0026 * (1 - .75 * ease(.0, 1.05, bx)) * ease(-1.05, -.7, bx), .0011))
    mx = q / .0195
    if mx < 1.05:
        seam = .0868 + .0010 * mx * mx - .0007 * math.exp(-(mx / .2) ** 2)
        up = seam + .0058 * max(0, 1 - mx ** 1.7) * (1 - .22 * math.exp(-(mx / .13) ** 2))
        low = seam - .0075 * max(0, 1 - mx ** 2.1)
        if low < y < up:
            c = mix((.71, .33, .30), (.60, .25, .24), 1 if y > seam else 0)
            c = mix(c, (.88, .56, .50), .45 * math.exp(-(x / .008) ** 2 - ((y - seam + .0038) / .0016) ** 2))
        c = mix(c, (.33, .12, .11), .9 * line(y - seam, .0006, .0006))
    return c


E = (512, 0, 1024, 512)
head = flip(wrap(head_field, span(-.045, .045, 5)[:-1] + span(.045, .175, 28)[:-1] + span(.175, .258, 7), lambda y: (0, -.014 + .012 * ease(.03, .08, y) * ease(.2, .12, y)), around(48, .55), reach=.16))
paint(head, E, head_paint)


def cap_field(p):
    q = (abs(p[0]), p[1], p[2])
    d = egg(p, (0, .172, -.018), (.082, .101, .096))
    d = smin(d, egg(p, (0, .198, -.084), (.040, .036, .030)), .040)
    d = smin(d, egg(p, (0, .092, -.050), (.056, .060, .050)), .040)
    d = smax(d, -egg(q, (.0, .105, .108), (.066, .098, .094)), .010)
    d = smax(d, -egg(q, (.052, .070, .035), (.040, .048, .058)), .010)
    d = smin(d, rod(p, (-.018, .236, .058), (.040, .212, .076), .017, .017), .012)
    d = smin(d, rod(p, (.040, .212, .076), (.070, .168, .052), .016, .013), .012)
    d = smin(d, rod(p, (.070, .168, .052), (.071, .108, .034), .011, .004), .010)
    d = smin(d, rod(p, (-.018, .236, .058), (-.058, .200, .058), .016, .014), .012)
    d = smin(d, rod(p, (-.058, .200, .058), (-.074, .150, .038), .013, .010), .010)
    return smin(d, rod(p, (-.074, .150, .038), (-.070, .098, .034), .009, .003), .010)


def hair_paint(p, u, v):
    x, y, z = p
    a = math.atan2(x + .018, z + .05) if y > .1 else math.atan2(x, z)
    s = noise(a * 26, y * 9 + z * 6, 5) * .55 + noise(a * 70, y * 14 + z * 9, 9) * .45
    c = times(HAIR, .58 + .85 * s)
    c = mix(c, (.68, .43, .27), .38 * s * math.exp(-((y - .222) / .020) ** 2))
    return times(c, 1 - .30 * ease(.13, .07, y))


F = (512, 768, 1024, 1024)
cap = flip(wrap(cap_field, span(.058, .262, 22) + [.270], lambda y: (0, -.016), around(48, .40), reach=.17))
paint(cap, F, hair_paint)
strands, marks = loft(TAIL, [.020, .034, .040, .040, .037, .032, .024, .005], 14, 1.08)
G = (832, 512, 1024, 768)


def tail_paint(p, u, v):
    a = u * math.tau
    s = noise(a * 5 + math.sin(v * 9) * .8, v * 7, 3) * .5 + noise(a * 13 + math.sin(v * 7), v * 9, 8) * .5
    c = times(HAIR, .55 + .95 * s)
    c = mix(c, (.70, .44, .28), .45 * s * math.exp(-((v - .28) / .12) ** 2))
    return mix(c, (.66, .42, .28), .30 * ease(.6, 1, v))


paint(strands, G, tail_paint)
tie, tied = loft([(0, .213, -.103), (0, .219, -.122)], [.027, .027], 14)
tied = [.3] * len(tied)
whole = lambda p: min(cap_field(p), head_field(p))
strap = flip(band(whole, .186, .206, lambda y: (0, -.016), .0035, 36))
lamp = join(box((0, .199, .090), (.019, .018, .016), (.34, .31, .27), 2.6), box((0, .199, .100), (.0135, .0125, .0095), (.98, .93, .76), 2))
part("Head", (0, .455, 0), join(skin(head, E), skin(cap, F), skin(strands, G, marks=marks), skin(tie, WHITE, (.30, .06, .03), tied), skin(strap, WHITE, (.045, .038, .032)), lamp), trunk)

ARM = [(-.31, .029, .031, 0, 0), (-.27, .0315, .034, 0, 0), (-.20, .034, .037, 0, 0), (-.12, .038, .042, 0, 0), (-.05, .042, .046, 0, 0), (.0, .042, .047, 0, -.004), (.026, .035, .041, 0, -.012), (.042, .022, .028, 0, -.020)]
arm = shape(ARM, 2.0)
sleeve = lambda p: arm(p) - .0045 * ease(-.132, -.128, p[1])


def arm_paint(p, u, v):
    y = p[1]
    if y < -.130:
        c = times(SKIN, .93 + .09 * noise(p[0] * 40, y * 30, p[2] * 40))
        return times(c, 1 - .35 * ease(-.150, -.130, y))
    c = fabric(TOP, p, 3.0, .55)
    c = times(c, 1 - .35 * line(y + .108, .0014))
    return times(c, 1.06 if y < -.108 else 1 - .18 * ease(.0, .03, y))


H = (512, 512, 672, 640)
upper = flip(wrap(sleeve, [-.305, -.29, -.25, -.20, -.16, -.133, -.127, -.108, -.08, -.04, 0, .02, .035, .045], lambda y: (curve(ARM, y)[3], 0), around(16), reach=.12))
paint(upper, H, arm_paint)
FORE = [(-.27, .024, .031, .002, 0), (-.225, .021, .027, 0, 0), (-.19, .0245, .027, 0, 0), (-.12, .030, .033, 0, 0), (-.06, .034, .037, 0, 0), (-.01, .032, .035, 0, 0), (.03, .024, .026, 0, 0)]
fore = shape(FORE, 2.0)


def fore_field(p):
    d = fore(p) - .0055 * ease(-.166, -.170, p[1])
    if p[1] < -.20:
        d = min(d, 1) if p[1] > -.235 else 1
        d = smin(d, rod(p, (0, -.215, .001), (0, -.262, .006), .019, .021), .018)
        for k, l in ((-.021, .338), (-.007, .352), (.008, .350), (.022, .338)):
            d = smin(d, rod(p, (0, -.262, .004 + k * .85), (-.013, -l, .010 + k), .0108, .0078), .007)
        d = smin(d, rod(p, (-.004, -.238, .022), (-.012, -.292, .046), .0115, .0085), .010)
    return d


def fore_paint(p, u, v):
    y = p[1]
    if y > -.168:
        return times(times(SKIN, .93 + .09 * noise(p[0] * 40, y * 30, p[2] * 40)), 1 - .3 * ease(-.145, -.168, y))
    c = fabric(GLOVE, p, 51.0, .4)
    return times(c, 1 - .4 * line(y + .184, .0014))


I = (672, 512, 832, 640)
lower = flip(wrap(fore_field, [-.356, -.35, -.34, -.325, -.31, -.295, -.28, -.265, -.25, -.235, -.22, -.205, -.19, -.171, -.165, -.13, -.09, -.05, -.01, .015, .028], lambda y: (-.012 * ease(-.26, -.35, y), .004 + .004 * ease(-.26, -.35, y)), around(20), reach=.10))
paint(lower, I, fore_paint)

LEG = [(-.455, .040, .042, 0, 0), (-.43, .050, .054, .001, 0), (-.38, .053, .058, .003, -.001), (-.28, .067, .074, .003, -.002), (-.17, .084, .091, .001, -.003), (-.08, .094, .100, -.003, -.002), (-.02, .093, .097, -.004, 0), (.03, .072, .074, -.004, 0), (.055, .036, .040, -.004, 0)]
leg = shape(LEG)


def leg_paint(p, u, v):
    x, y, z = p
    c = fabric(PANTS, p, 31.0, .6)
    c = times(c, 1 - .40 * line(z - .004, .0011) * (1 if abs(x) > .02 else 0))
    if z > 0:
        e = max(abs(x) - .040, abs(y + .385) - .062)
        c = mix(c, times(c, 1.12), 1 if e < 0 else 0)
        c = times(c, 1 - .45 * line(e, .0011))
        c = mix(c, times(c, 1.5), line(e + .005, .0007) * (1 if math.sin((x + y) * 1100) > 0 else 0))
    for k in range(3):
        c = times(c, 1 - .16 * line(y + .37 + k * .022 - .010 * math.sin(x * 40 + k), .0018, .004) * (1 if z < 0 else 0))
    return c


J = (0, 768, 256, 896)
thigh = flip(wrap(leg, span(-.45, -.10, 10)[:-1] + span(-.10, .052, 8), lambda y: (0, 0), around(24), reach=.2))
paint(thigh, J, leg_paint)
SHIN = [(-.40, .044, .050, -.006, 0), (-.36, .042, .047, -.010, 0), (-.30, .047, .051, -.010, 0), (-.235, .053, .057, -.010, 0), (-.20, .046, .050, -.010, 0), (-.13, .051, .056, -.010, 0), (-.07, .053, .059, -.007, 0), (0, .050, .054, .0, 0), (.035, .038, .042, .0, 0)]
shin = shape(SHIN, 2.1)
calf = lambda p: shin(p) - .008 * ease(-.224, -.229, p[1]) - .012 * math.exp(-((p[1] + .205) / .014) ** 2)


def shin_paint(p, u, v):
    x, y, z = p
    if y > -.226:
        c = fabric(PANTS, p, 31.0, .7)
        return times(c, 1 - .3 * ease(-.19, -.224, y))
    c = fabric(BOOT, p, 61.0, .4)
    if z > .02 and abs(x) < .022:
        s = (y * 62) % 1
        c = mix(times(c, .7), (.62, .50, .34), line(abs(x) - .020 * abs(2 * s - 1), .0032, .001))
    return times(c, 1.25 if y > -.242 else 1)


K = (256, 768, 512, 896)
low = flip(wrap(calf, [-.40, -.38, -.35, -.32, -.29, -.26, -.24, -.230, -.224, -.215, -.205, -.19, -.16, -.12, -.08, -.04, 0, .02, .033], lambda y: (0, -.008), around(20), reach=.14))
paint(low, K, shin_paint)


def foot_field(p):
    sole = max(rod((p[0], 0, p[2]), (0, 0, -.030), (.004, 0, .118), .038, .044), abs(p[1] + .457) - .012)
    upper = smin(egg(p, (0, -.420, -.018), (.043, .070, .054)), egg(p, (.003, -.440, .085), (.043, .042, .080)), .035)
    upper = smin(upper, egg(p, (0, -.405, .035), (.034, .045, .065)), .03)
    return min(sole, max(upper, -.462 - p[1]))


def foot_paint(p, u, v):
    if p[1] < -.4455:
        return times((.12, .10, .09), .8 + .5 * noise(p[0] * 60, p[1] * 60, p[2] * 60))
    c = fabric(BOOT, p, 61.0, .5)
    c = mix(c, times(c, .72), line(p[2] - .088 + 2.2 * p[0] ** 2 * 5, .0016))
    return times(c, 1.18 if p[2] > .09 else 1)


M = (672, 640, 832, 768)
foot = flip(wrap(foot_field, [-.4685, -.466, -.452, -.4455, -.444, -.435, -.42, -.405, -.39, -.375, -.36], lambda y: (.002, .035 - .040 * ease(-.42, -.37, y)), around(28), reach=.24))
paint(foot, M, foot_paint)

for side, name in ((1, "L"), (-1, "R")):
    a = part("UpperArm" + name, (side * .153, .346, -.008), skin(upper, H, mirror=side < 0), trunk)
    arm = skin(lower, I, mirror=side < 0)
    f = part("ForeArm" + name, (0, -.27, 0), cut(arm, -.232, 1, 0), a)
    part("Hand" + name, (0, -.215, 0), cut(arm, -1, -.19, .215), f)
    t = part("Thigh" + name, (side * .098, -.05, 0), skin(thigh, J, mirror=side < 0), hip)
    s = part("Shin" + name, (0, -.42, 0), skin(low, K, mirror=side < 0), t)
    part("Foot" + name, (0, -.40, 0), cut(skin(foot, M, mirror=side < 0), -1, 1, .40), s)

blob, views, access, shapes = bytearray(), [], [], []


def store(rows, code, kind, width, target, bounds=False):
    while len(blob) % 4:
        blob.append(0)
    flat = [v for row in rows for v in row] if width > 1 else rows
    views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(flat) * struct.calcsize(code), "target": target})
    blob.extend(struct.pack("<%d%s" % (len(flat), code), *flat))
    one = {"bufferView": len(views) - 1, "componentType": {"f": 5126, "H": 5123}[code], "count": len(rows), "type": kind}
    if bounds:
        one["min"] = [min(struct.unpack("f", struct.pack("f", r[k]))[0] for r in rows) for k in range(width)]
        one["max"] = [max(struct.unpack("f", struct.pack("f", r[k]))[0] for r in rows) for k in range(width)]
    access.append(one)
    return len(access) - 1


count = 0
for name, geo in meshes:
    count += len(geo["f"]) // 3
    shapes.append({"name": name, "primitives": [{"attributes": {
        "POSITION": store(geo["p"], "f", "VEC3", 3, 34962, True), "NORMAL": store(geo["n"], "f", "VEC3", 3, 34962),
        "TEXCOORD_0": store(geo["u"], "f", "VEC2", 2, 34962), "TEXCOORD_1": store(geo["w"], "f", "VEC2", 2, 34962),
        "COLOR_0": store(geo["c"], "f", "VEC4", 4, 34962)}, "indices": store(geo["f"], "H", "SCALAR", 1, 34963)}]})
doc = json.dumps({"asset": {"version": "2.0", "generator": "actor_f.py"}, "scene": 0, "scenes": [{"nodes": [hip]}], "nodes": nodes, "meshes": shapes,
    "buffers": [{"byteLength": len(blob)}], "bufferViews": views, "accessors": access}, separators=(",", ":")).encode()
doc += b" " * (-len(doc) % 4)
blob += b"\0" * (-len(blob) % 4)
(ROOT / "game/world/actor_f.glb").write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(doc) + len(blob)) + struct.pack("<II", len(doc), 0x4E4F534A) + doc + struct.pack("<II", len(blob), 0x004E4942) + blob)
raw = bytearray()
for y in range(SIZE):
    raw.append(0)
    for x in range(SIZE):
        raw += bytes(min(255, max(0, round(v * 255))) for v in (canvas[y * SIZE + x] or (.5, .5, .5)))
chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
(ROOT / "game/world/actor_f.png").write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b""))
print("TRIS", count)
