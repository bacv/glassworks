import json
import math
import struct
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
COAT, PANTS, BOOT, FACE, PACK, HAT, LAMP = (.23, .25, .16), (.13, .12, .11), (.07, .05, .04), (.50, .33, .24), (.34, .19, .08), (.17, .10, .07), (1, .92, .7)
NAPE, SCARF, ROLL, GLOVE = (.06, .045, .035), (.42, .13, .07), (.16, .17, .12), (.10, .08, .06)
SKIN, CLOTH, HAIR = (.37, .215, .145), (0, 0, 1), (0, 1, 0)
BEARD = (.085, .052, .038)
CREASE = math.cos(math.radians(50))


def between(secs):
    out = []
    for i in range(len(secs) - 1):
        a, b, c, d = secs[max(i - 1, 0)], secs[i], secs[i + 1], secs[min(i + 2, len(secs) - 1)]
        out.append(b)
        out.append(tuple((9 * (q + r) - p - s) / 16 for p, q, r, s in zip(a, b, c, d)))
    return out + [secs[-1]]


def dome(sec, way, tall=None):
    x, y, z, w, d = sec
    tall = d if tall is None else tall
    out = []
    for k in range(1, 7):
        a = k * math.pi / 12.4
        out.append((x, y, z + way * tall * math.sin(a), w * math.cos(a), d * math.cos(a)))
    return out


def loft(secs, col, n=10, sharp=2.6, top=False, foot=False, tall=None, shift=None):
    n, sharp = n + 6, min(sharp, 2.6) - .3 if sharp < 4 else sharp
    ends = secs[0], secs[-1]
    secs = between(secs) if len(secs) > 2 else list(secs)
    down = ends[0][2] > ends[1][2]
    if top:
        secs = dome(ends[0], 1 if down else -1, tall)[::-1] + secs
    if foot:
        secs = secs + dome(ends[1], -1 if down else 1, tall)
    v, f = [], []
    for x, y, z, w, d in secs:
        for i in range(n):
            a = math.tau * i / n
            q = lambda t: math.copysign(abs(t) ** (2 / sharp), t)
            v.append((x + q(math.cos(a)) * w, y + q(math.sin(a)) * d, z))
    for s in range(len(secs) - 1):
        for i in range(n):
            j = (i + 1) % n
            f.append((s * n + i, s * n + j, s * n + n + j, s * n + n + i))
    f.append(tuple(reversed(range(n))))
    f.append(tuple(range((len(secs) - 1) * n, len(secs) * n)))
    if down:
        f = [tuple(reversed(q)) for q in f]
    if shift:
        v = [shift(p) for p in v]
    return v, f, [col] * len(f)


def egg(c, r, col, n=10):
    return loft([(c[0], c[1], c[2] + .02 * r[2], r[0], r[1]), (c[0], c[1], c[2] - .02 * r[2], r[0], r[1])], col, n - 6, 2.3, True, True, r[2])


def move(geo, by):
    v, f, c = geo
    return [tuple(p + d for p, d in zip(q, by)) for q in v], f, c


def join(*parts):
    v, f, c = [], [], []
    for pv, pf, pc in parts:
        o = len(v)
        v += pv
        f += [tuple(i + o for i in q) for q in pf]
        c += pc
    return v, f, c


def smooth(geo):
    v, f, c = geo
    v = np.array(v, float)
    normals, around = [], [[] for _ in v]
    for k, q in enumerate(f):
        p = v[list(q)]
        n = np.cross(p, np.roll(p, -1, 0)).sum(0)
        normals.append(n)
        for i in q:
            around[i].append(k)
    size = [max(np.linalg.norm(n), 1e-12) for n in normals]
    unit = [n / s for n, s in zip(normals, size)]
    seen, out, index = {}, {"p": [], "n": [], "c": []}, []
    for k, q in enumerate(f):
        ids = []
        for i in q:
            n = sum((normals[o] for o in around[i] if unit[o] @ unit[k] > CREASE), np.zeros(3))
            n = n / max(np.linalg.norm(n), 1e-12)
            key = (i, *np.round(n, 4), *c[k])
            if key not in seen:
                seen[key] = len(out["p"])
                out["p"].append((v[i][0], v[i][2], -v[i][1]))
                out["n"].append((n[0], n[2], -n[1]))
                out["c"].append((*c[k], 1.0))
            ids.append(seen[key])
        for i in range(1, len(ids) - 1):
            index += [ids[0], ids[i], ids[i + 1]]
    return out, index


class Figure:
    def __init__(self):
        self.nodes, self.meshes, self.blob, self.views, self.access, self.count = [], [], bytearray(), [], [], 0

    def store(self, rows, code, kind, target, bounds=False):
        a = np.array(rows, {"f": "<f4", "H": "<u2"}[code])
        self.blob += b"\0" * (-len(self.blob) % 4)
        self.views.append({"buffer": 0, "byteOffset": len(self.blob), "byteLength": a.nbytes, "target": target})
        self.blob += a.tobytes()
        one = {"bufferView": len(self.views) - 1, "componentType": {"f": 5126, "H": 5123}[code], "count": len(a), "type": kind}
        if bounds:
            one["min"], one["max"] = a.min(0).tolist(), a.max(0).tolist()
        self.access.append(one)
        return len(self.access) - 1

    def part(self, name, at, geo, parent=None):
        out, index = smooth(geo)
        self.count += len(index) // 3
        self.meshes.append({"name": name, "primitives": [{"attributes": {"POSITION": self.store(out["p"], "f", "VEC3", 34962, True), "NORMAL": self.store(out["n"], "f", "VEC3", 34962), "COLOR_0": self.store(out["c"], "f", "VEC4", 34962)}, "indices": self.store(index, "H", "SCALAR", 34963)}]})
        self.nodes.append({"name": name, "mesh": len(self.meshes) - 1, "translation": [at[0], at[2], -at[1]]})
        if parent is not None:
            self.nodes[parent].setdefault("children", []).append(len(self.nodes) - 1)
        return len(self.nodes) - 1

    def save(self, name):
        doc = json.dumps({"asset": {"version": "2.0", "generator": "actor.py"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": self.nodes, "meshes": self.meshes, "buffers": [{"byteLength": len(self.blob)}], "bufferViews": self.views, "accessors": self.access}, separators=(",", ":")).encode()
        doc += b" " * (-len(doc) % 4)
        blob = bytes(self.blob) + b"\0" * (-len(self.blob) % 4)
        (ROOT / "game/world" / name).write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(doc) + len(blob)) + struct.pack("<II", len(doc), 0x4E4F534A) + doc + struct.pack("<II", len(blob), 0x004E4942) + blob)
        print(name, self.count, "triangles")


def head(skin, hat, nape, lamp, beard=False):
    out = [loft([(0, 0, -.03, .055, .058), (0, 0, .05, .055, .06)], skin, 8),
           loft([(0, -.012, .035, .045, .055), (0, -.012, .08, .068, .082), (0, 0, .16, .078, .096), (0, .005, .21, .076, .094)], skin, 10),
           loft([(0, .012, .155, .084, .100), (0, .01, .22, .084, .102), (0, .01, .265, .066, .082), (0, .01, .285, .03, .04)], hat, 10),
           loft([(0, .045, .08, .070, .062), (0, .03, .17, .082, .085)], nape, 10),
           loft([(0, -.095, .10, .012, .018), (0, -.09, .135, .009, .010)], skin, 6)]
    if lamp:
        out.append(loft([(0, -.102, .185, .026, .02), (0, -.102, .222, .026, .02)], LAMP, 8))
    else:
        out += [egg((s * .080, .008, .125), (.010, .020, .030), skin) for s in (-1, 1)]
    if beard:
        out += [loft([(0, -.013, .020, .040, .050), (0, -.015, .036, .0505, .0610), (0, -.016, .056, .0635, .0760), (0, -.013, .078, .0705, .0815)], BEARD, 10, top=True, tall=.010),
                loft([(0, -.066, .070, .040, .0310), (0, -.066, .083, .033, .0300)], BEARD, 8),
                *[loft([(s * .050, -.040, .070, .0215, .046), (s * .0610, -.024, .105, .0165, .036), (s * .0700, -.006, .150, .0110, .020), (s * .0725, .000, .185, .0095, .016)], BEARD, 6) for s in (-1, 1)],
                *[loft([(s * .003, -.0985, .1020, .010, .0080), (s * .022, -.0930, .0985, .016, .0085), (s * .037, -.0800, .0880, .011, .0110)], BEARD, 4, 2.3, True, True, .004) for s in (-1, 1)]]
    return join(*out)


def dressed():
    man = Figure()
    hip = man.part("Pelvis", (0, 0, .94), join(loft([(0, 0, -.10, .15, .11), (0, 0, .02, .175, .125), (0, 0, .10, .16, .115)], PANTS, top=True, tall=.05), loft([(0, 0, .05, .172, .128), (0, 0, .10, .172, .128)], BOOT)))
    trunk = man.part("Torso", (0, 0, .08), join(
        loft([(0, 0, -.16, .205, .150), (0, 0, 0, .175, .130), (0, .01, .20, .200, .140), (0, .01, .36, .215, .135), (0, .01, .45, .15, .105), (0, .01, .49, .075, .075)], COAT, 12),
        loft([(0, .01, .43, .115, .10), (0, .015, .50, .105, .10), (0, .02, .54, .09, .085)], COAT),
        loft([(0, .01, -.30, .225, .175), (0, 0, -.18, .205, .155), (0, 0, -.04, .180, .134)], COAT, 12),
        loft([(0, -.005, .445, .100, .098), (0, -.01, .475, .112, .108), (0, -.005, .505, .096, .094)], SCARF, 10),
        loft([(0, 0, -.045, .186, .140), (0, 0, .005, .184, .139)], BOOT, 12),
        loft([(0, .20, .02, .15, .085), (0, .215, .12, .165, .10), (0, .21, .34, .155, .09), (0, .19, .42, .11, .06)], PACK, 10, 4),
        loft([(0, .20, .43, .17, .055), (0, .20, .52, .17, .055)], ROLL, 8),
        loft([(-.12, -.135, .06, .022, .012), (-.13, -.14, .34, .022, .012), (-.12, -.06, .45, .022, .02)], BOOT, 6),
        loft([(.12, -.135, .06, .022, .012), (.13, -.14, .34, .022, .012), (.12, -.06, .45, .022, .02)], BOOT, 6)), hip)
    man.part("Head", (0, .01, .50), head(FACE, HAT, NAPE, True), trunk)
    for s, n in ((-1, "R"), (1, "L")):
        arm = man.part("UpperArm" + n, (s * .225, .01, .41), loft([(s * .004, 0, 0, .061, .064), (s * .008, 0, -.05, .061, .064), (s * .008, 0, -.16, .052, .056), (0, 0, -.28, .046, .048)], COAT, 9, top=True, foot=True), trunk)
        low = man.part("ForeArm" + n, (0, 0, -.28), join(
            loft([(0, 0, 0, .0452, .0472), (0, 0, -.05, .047, .049), (0, 0, -.12, .045, .047), (0, 0, -.215, .038, .040), (0, 0, -.222, .030, .033)], COAT, 9, top=True),
            loft([(0, 0, -.19, .024, .028), (0, 0, -.225, .024, .028)], GLOVE, 8, foot=True, tall=.02)), arm)
        man.part("Hand" + n, (0, 0, -.225), move(loft([(0, 0, -.225, .0255, .0295), (0, -.005, -.27, .026, .042), (0, -.012, -.33, .020, .036), (0, -.015, -.38, .012, .022)], GLOVE, 8, top=True, foot=True, tall=.012), (0, 0, .225)), low)
        leg = man.part("Thigh" + n, (s * .09, 0, -.05), loft([(0, 0, 0, .081, .091), (0, 0, -.12, .082, .092), (0, 0, -.30, .063, .070), (0, 0, -.42, .057, .062)], PANTS, 10, top=True, foot=True), hip)
        low = man.part("Shin" + n, (0, 0, -.42), join(
            loft([(0, 0, 0, .0562, .0612), (0, .004, -.05, .058, .064), (0, .010, -.11, .058, .066), (0, .006, -.24, .046, .05)], PANTS, 10, top=True),
            loft([(0, .007, -.190, .050, .055), (0, .005, -.196, .058, .062), (0, 0, -.33, .054, .062), (0, 0, -.395, .051, .062)], BOOT, 10, foot=True)), leg)
        man.part("Foot" + n, (0, 0, -.40), move(loft([(0, -.055, -.468, .054, .135), (0, -.055, -.43, .054, .135), (0, -.022, -.385, .050, .085)], BOOT, 10, top=True, tall=.03), (0, 0, .40)), low)
    man.save("actor.glb")


def bare(name, slim=1.0, beard=False):
    man = Figure()
    hip = man.part("Pelvis", (0, 0, .94), join(
        loft([(0, 0, -.09, .150, .112), (0, 0, .0, .176, .128), (0, 0, .085, .174, .129), (0, 0, .093, .163, .117)], CLOTH, 12, top=True, tall=.05),
        loft([(0, 0, .02, .160, .114), (0, 0, .12, .166, .122)], SKIN, 12)))
    trunk = man.part("Torso", (0, 0, .08), join(
        loft([(0, 0, .015, .160, .116), (0, 0, .05, .167, .123), (0, .005, .11, .178, .130), (0, .01, .22, .200 * slim ** .5, .140), (0, .01, .34, .206 * slim, .134), (0, .01, .41, .176 * slim, .118), (0, .01, .455, .120, .092), (0, .01, .49, .072, .072), (0, .008, .53, .056, .060)], SKIN, 14, top=True, tall=.04),
        *[egg((k * .080 * slim, -.078, .320), (.084 * slim, .054, .056), SKIN, 14) for k in (-1, 1)], *[egg((k * .165 * slim, .012, .405), (.088, .064, .060), SKIN, 14) for k in (-1, 1)]), hip)
    man.part("Head", (0, .01, .50), head(SKIN, HAIR, HAIR, False, beard), trunk)
    for s, n in ((-1, "R"), (1, "L")):
        arm = man.part("UpperArm" + n, (s * .225 * slim, .01, .41), loft([(-s * .010, 0, 0, .064, .066), (-s * .002, 0, -.05, .061, .064), (0, -.004, -.13, .051, .057), (0, 0, -.22, .041, .046), (0, 0, -.28, .040, .043)], SKIN, 10, top=True, foot=True), trunk)
        hand = [loft([(0, 0, 0, .0393, .0423), (0, 0, -.05, .042, .046), (0, 0, -.12, .037, .041), (0, 0, -.20, .026, .031), (0, 0, -.235, .021, .029)], SKIN, 10, top=True, foot=True, tall=.014)]
        palm = [loft([(0, 0, -.235, .0206, .0286), (0, -.002, -.275, .019, .038), (0, -.003, -.315, .016, .038)], SKIN, 10, top=True, foot=True, tall=.014)]
        for k, long in enumerate((.050, .060, .062, .048)):
            y = -.031 + k * .0187
            palm.append(loft([(0, y, -.312, .0098, .0092), (-s * .004, y, -.312 - long, .0085, .0080)], SKIN, 3, 2.3, True, True))
        palm.append(loft([(0, -.030, -.262, .0125, .0125), (-s * .006, -.056, -.312, .0098, .0098)], SKIN, 3, 2.3, True, True))
        fore = man.part("ForeArm" + n, (0, 0, -.28), join(*hand), arm)
        man.part("Hand" + n, (0, 0, -.235), move(join(*palm), (0, 0, .235)), fore)
        leg = man.part("Thigh" + n, (s * .09, 0, -.05), join(
            loft([(0, 0, -.05, .078, .088), (0, 0, -.14, .080, .090), (0, 0, -.24, .069, .079), (0, 0, -.34, .058, .065), (0, 0, -.42, .053, .058)], SKIN, 11, foot=True),
            loft([(0, 0, 0, .088, .101), (0, 0, -.08, .093, .105), (0, 0, -.205, .096, .107), (0, 0, -.212, .092, .103), (0, 0, -.205, .086, .097), (0, 0, -.16, .076, .086)], CLOTH, 12, top=True)), hip)
        foot = lambda p: (p[0], -p[2], p[1])
        low = [loft([(0, 0, 0, .0522, .0572), (0, .002, -.05, .050, .056), (0, .014, -.13, .053, .061), (0, .012, -.22, .042, .049), (0, .004, -.33, .031, .037), (0, .004, -.395, .034, .042)], SKIN, 11, top=True, foot=True, tall=.03),
               loft([(0, -.438, -.045, .030, .030), (0, -.425, .0, .035, .042), (0, -.431, .055, .039, .036), (s * .003, -.443, .11, .046, .024), (s * .003, -.449, .145, .043, .018)], SKIN, 10, top=True, foot=True, tall=.022, shift=foot)]
        for k, (r, far) in enumerate(((.0145, .182), (.0105, .182), (.0098, .174), (.0092, .165), (.0085, .154))):
            x = -s * (.030 - [0, .0235, .042, .058, .072][k])
            low.append(loft([(x, -.452, .135, r, r * .92), (x, -.4535, far, r * .95, r * .85)], SKIN, 3, 2.3, True, True, shift=foot))
        shin = man.part("Shin" + n, (0, 0, -.42), low[0], leg)
        man.part("Foot" + n, (0, 0, -.40), move(join(*low[1:]), (0, 0, .40)), shin)
    man.save(name)


dressed()
bare("actor_bare.glb")
bare("actor_mg.glb", .86, True)
