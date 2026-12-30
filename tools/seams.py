import json
import struct
import sys
from collections import Counter, defaultdict

import numpy as np

WORLD, SLOTS = "game/world/world.glb", "game/world/slots.json"
KIND = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


class World:
    def __init__(self):
        self.data = bytearray(open(WORLD, "rb").read())
        size = struct.unpack("<I", self.data[12:16])[0]
        self.doc = json.loads(self.data[20:20 + size])
        self.base = 20 + size + 8
        self.parts = json.load(open(SLOTS))["parts"]

    def where(self, n):
        one = self.doc["accessors"][n]
        view = self.doc["bufferViews"][one["bufferView"]]
        kind = np.dtype(KIND[one["componentType"]])
        wide = WIDE[one["type"]]
        return one, self.base + view.get("byteOffset", 0) + one.get("byteOffset", 0), view.get("byteStride") or kind.itemsize * wide, kind, wide

    def read(self, n):
        one, at, step, kind, wide = self.where(n)
        raw = np.frombuffer(bytes(self.data[at:at + step * (one["count"] - 1) + kind.itemsize * wide]), np.uint8)
        rows = np.lib.stride_tricks.as_strided(raw, (one["count"], kind.itemsize * wide), (step, 1)).copy()
        out = rows.view(kind).reshape(one["count"], wide)
        return out if wide > 1 else out[:, 0]

    def turn(self, node):
        if "matrix" in node:
            return np.array(node["matrix"]).reshape(4, 4).T
        x, y, z, w = node.get("rotation", [0, 0, 0, 1])
        spin = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
        out = np.eye(4)
        out[:3, :3] = spin * np.array(node.get("scale", [1, 1, 1]))
        out[:3, 3] = node.get("translation", [0, 0, 0])
        return out

    def pieces(self):
        for node in self.doc["nodes"]:
            if "mesh" not in node:
                continue
            m = self.turn(node)
            for i, one in enumerate(self.doc["meshes"][node["mesh"]]["primitives"]):
                spots = self.read(one["attributes"]["POSITION"]) @ m[:3, :3].T + m[:3, 3]
                faces = self.read(one["indices"]).reshape(-1, 3).astype(int)
                named = self.parts.get(node["name"], {}).get("materials", [])
                yield node["name"], i, named[i] if i < len(named) else "?", one, spots, faces


def clip(subject, tri):
    out = list(subject)
    for i in range(3):
        a, b = tri[i], tri[(i + 1) % 3]
        src, out = out, []
        if not src:
            return []
        side = [(b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0]) for p in src]
        for k in range(len(src)):
            p, q, s, t = src[k], src[(k + 1) % len(src)], side[k], side[(k + 1) % len(src)]
            if s >= 0:
                out.append(p)
            if (s > 0 > t) or (s < 0 < t):
                r = s / (s - t)
                out.append((p[0] + (q[0] - p[0]) * r, p[1] + (q[1] - p[1]) * r))
    return out


def area(poly):
    return abs(sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly)))) / 2 if len(poly) > 2 else 0.0


def fights(world, gap=0.004):
    tris, names = [], []
    for name, i, mat, _, spots, faces in world.pieces():
        if name.endswith(("_glass", "_leaf")) or mat in ("murals", "leaf"):
            continue
        tris.append(spots[faces])
        names += [(name, i, mat, k) for k in range(len(faces))]
    tris = np.concatenate(tris)
    n = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
    size = np.linalg.norm(n, axis=1)
    good = size > 2e-3
    n[good] /= size[good, None]
    d = (n * tris[:, 0]).sum(1)
    cells = defaultdict(list)
    for k in np.nonzero(good)[0]:
        key = tuple(np.round(n[k] * 50).astype(int))
        for o in {int(np.floor(d[k] / 0.02)), int(np.floor((d[k] + gap) / 0.02))}:
            cells[key + (o,)].append(k)
    pairs = {}
    for key, ks in cells.items():
        if len(ks) < 2:
            continue
        ks = np.array(ks)
        axis = int(np.argmax(np.abs(n[ks[0]])))
        u, v = [a for a in range(3) if a != axis]
        flip = n[ks[0]][axis] * (1 if axis != 1 else -1) < 0
        flat = tris[ks][:, :, [u, v]]
        low, high = flat.min(1), flat.max(1)
        order = np.argsort(low[:, 0])
        for x, a in enumerate(order):
            for b in order[x + 1:]:
                if low[b, 0] >= high[a, 0] - 0.01:
                    break
                if low[b, 1] >= high[a, 1] - 0.01 or high[b, 1] <= low[a, 1] + 0.01 or abs(d[ks[a]] - d[ks[b]]) > gap:
                    continue
                key2 = (min(ks[a], ks[b]), max(ks[a], ks[b]))
                if key2 in pairs:
                    continue
                p, q = [tuple(r) for r in flat[a]], [tuple(r) for r in flat[b]]
                if flip:
                    p, q = p[::-1], q[::-1]
                if (q[1][0] - q[0][0]) * (q[2][1] - q[0][1]) - (q[1][1] - q[0][1]) * (q[2][0] - q[0][0]) < 0:
                    p, q = p[::-1], q[::-1]
                over = area(clip(p, q))
                if over > 0.002:
                    pairs[key2] = over
    return names, n, size / 2, pairs


def quads(world):
    out = []
    for name, i, mat, one, spots, faces in world.pieces():
        if name.endswith(("_glass", "_leaf")):
            continue
        k = 0
        while k + 1 < len(faces):
            ids = sorted(set(faces[k]) | set(faces[k + 1]))
            if len(ids) != 4:
                k += 1
                continue
            a, b, c = spots[faces[k]]
            n = np.cross(b - a, c - a)
            size = np.linalg.norm(n)
            if size > 0.02:
                out.append((name, i, mat, ids, spots[ids], n / size))
            k += 2
    return out


def ring(q):
    v, (_, y, _) = q[4], q[4].mean(0)
    order = np.argsort(np.arctan2(v[:, 2] - v[:, 2].mean(), v[:, 0] - v[:, 0].mean()))
    return [(order[k], order[(k + 1) % 4]) for k in range(4)]


def edge(a, b):
    return tuple(sorted([tuple(np.round(a, 2) + 0.0), tuple(np.round(b, 2) + 0.0)]))


def close_roofs(world):
    everything = quads(world)
    under = defaultdict(list)
    for q in everything:
        if q[5][1] < -0.3:
            under[tuple(np.floor(q[4].mean(0)[[0, 2]]).astype(int))].append(q)
    slabs = []
    for q in everything:
        if q[2] not in ("gravel", "corrugated") or q[5][1] < 0.3:
            continue
        x, z = np.floor(q[4].mean(0)[[0, 2]]).astype(int)
        flat = sorted(map(tuple, np.round(q[4][:, [0, 2]], 2)))
        for p in [p for i in (-1, 0, 1) for j in (-1, 0, 1) for p in under.get((x + i, z + j), [])]:
            thick = q[4].mean(0)[1] - p[4].mean(0)[1]
            if 0.09 < thick < 0.4 and np.allclose(flat, sorted(map(tuple, np.round(p[4][:, [0, 2]], 2))), atol=0.03):
                slabs.append((q, thick))
                break
    shared = Counter(edge(q[4][a], q[4][b]) for q, _ in slabs for a, b in ring(q))
    walls = {edge(q[4][a], q[4][b]) for q in everything if abs(q[5][1]) < 0.3 for a in range(4) for b in range(a)}
    fresh, length = defaultdict(list), 0.0
    for q, thick in slabs:
        name, i, mat, ids, v, _ = q
        named = world.parts[name]["materials"]
        to = named.index("concrete") if mat == "gravel" and "concrete" in named else i
        for a, b in ring(q):
            if shared[edge(v[a], v[b])] > 1 or edge(v[a], v[b]) in walls:
                continue
            p, r = v[a], v[b]
            way = r - p
            long = float(np.linalg.norm(way))
            out = np.cross(way, [0, 1, 0]) / long
            if out @ (v.mean(0) - p) > 0:
                out = -out
            fresh[(name, to)].append((i, ids[a], ids[b], p, r, np.array([0, -thick, 0]), out / np.linalg.norm(out), long))
            length += long
    return fresh, length


def widen(world, fresh):
    for node in world.doc["nodes"]:
        if "mesh" not in node:
            continue
        back = np.linalg.inv(world.turn(node))
        prims = world.doc["meshes"][node["mesh"]]["primitives"]
        old = [{k: world.read(n) for k, n in one["attributes"].items()} for one in prims]
        for i, one in enumerate(prims):
            sides = fresh.get((node["name"], i))
            if not sides:
                continue
            extra, faces = {k: [] for k in old[i]}, []
            count = len(old[i]["POSITION"])
            for j, a, b, p, r, down, out, long in sides:
                src = old[j]
                corners = [p, r, r + down, p + down]
                order = [0, 1, 2, 3] if np.cross(r - p, down) @ out > 0 else [0, 3, 2, 1]
                own = [a, b, b, a]
                middle = {k: src[k][[a, b]].mean(0) for k in src}
                for k in extra:
                    for c in range(4):
                        if k == "POSITION":
                            extra[k].append((back @ np.append(corners[c], 1))[:3])
                        elif k == "NORMAL":
                            extra[k].append(back[:3, :3] @ out)
                        elif k == "TEXCOORD_0":
                            extra[k].append([(0 if c in (0, 3) else long) / 2.0, (0 if c < 2 else -down[1]) / 2.0])
                        else:
                            extra[k].append(src[k][own[c]])
                faces += [count + order[0], count + order[1], count + order[2], count + order[0], count + order[2], count + order[3]]
                count += 4
            for k in extra:
                world.replace(one["attributes"], k, np.concatenate([old[i][k], np.array(extra[k])]))
            world.replace(one, "indices", np.concatenate([world.read(one["indices"]), np.array(faces)]))


def replace(self, holder, key, rows):
    old = self.doc["accessors"][holder[key]]
    kind = KIND[old["componentType"]]
    if key == "indices" and rows.max() > 65535:
        kind = np.uint32
    rows = rows.astype(kind)
    while len(self.data) % 4:
        self.data.append(0)
    self.doc["bufferViews"].append({"buffer": 0, "byteOffset": len(self.data) - self.base, "byteLength": rows.nbytes})
    one = {k: v for k, v in old.items() if k in ("type", "normalized")}
    one.update(bufferView=len(self.doc["bufferViews"]) - 1, componentType={np.uint8: 5121, np.uint16: 5123, np.uint32: 5125, np.float32: 5126}[kind], count=len(rows))
    if key == "POSITION":
        one.update(min=[float(v) for v in rows.min(0)], max=[float(v) for v in rows.max(0)])
    self.doc["accessors"].append(one)
    holder[key] = len(self.doc["accessors"]) - 1
    self.data += rows.tobytes()


World.replace = replace


def islands(faces, count):
    up = np.arange(count)

    def top(a):
        while up[a] != a:
            up[a] = up[up[a]]
            a = up[a]
        return a

    for a, b, c in faces:
        up[top(b)] = top(a)
        up[top(c)] = top(a)
    return np.array([top(f[0]) for f in faces])


LOSES = {"brick": 0, "ceiling": 1, "gravel": 2, "plaster": 2, "floor": 2}


def sink(world, step=0.005):
    names, n, size, pairs = fights(world, 0.003)
    group, flat, total = {}, {}, Counter()
    at = 0
    mats = []
    for name, i, mat, one, spots, faces in world.pieces():
        if name.endswith(("_glass", "_leaf")) or mat in ("murals", "leaf"):
            continue
        land = islands(faces, len(spots))
        for k in range(len(faces)):
            key = (name, i, int(land[k]))
            group[at + k] = key
            total[key] += size[at + k]
            if size[at + k] > 1e-6:
                m = n[at + k]
                if key not in flat:
                    flat[key] = m if np.linalg.norm(m) > 0.5 else None
                elif flat[key] is not None and np.linalg.norm(m) > 0.5 and flat[key] @ m < 0.9999:
                    flat[key] = None
        mats.append((name, i, mat))
        at += len(faces)
    named = {(a, b): c for a, b, c in mats}
    rank = lambda g: (LOSES.get(named[g[:2]], 5), -total[g], g)
    foes = defaultdict(set)
    for a, b in pairs:
        g, h = group[a], group[b]
        if g != h:
            foes[g].add(h)
            foes[h].add(g)
    level = {}
    for g in sorted(foes, key=rank, reverse=True):
        taken = {level[h] for h in foes[g] if h in level}
        level[g] = 0
        if flat.get(g) is not None:
            while level[g] in taken:
                level[g] += 1
    moved = 0
    for node in world.doc["nodes"]:
        if "mesh" not in node:
            continue
        back = np.linalg.inv(world.turn(node))[:3, :3]
        for i, one in enumerate(world.doc["meshes"][node["mesh"]]["primitives"]):
            mine = {g[2]: v for g, v in level.items() if g[:2] == (node["name"], i) and v}
            if not mine:
                continue
            faces = world.read(one["indices"]).reshape(-1, 3).astype(int)
            spots = world.read(one["attributes"]["POSITION"]).copy()
            land = islands(faces, len(spots))
            for root, deep in mine.items():
                ids = np.unique(faces[land == root])
                spots[ids] -= (back @ flat[(node["name"], i, root)]) * step * deep
                moved += 1
            world.write(one["attributes"]["POSITION"], spots)
    return len(pairs), sum(pairs.values()), moved, max(level.values(), default=0)


def write(self, n, rows):
    one, at, step, kind, wide = self.where(n)
    rows = rows.astype(kind)
    for k in range(len(rows)):
        self.data[at + k * step:at + k * step + kind.itemsize * wide] = rows[k].tobytes()
    one["min"], one["max"] = [float(v) for v in rows.min(0)], [float(v) for v in rows.max(0)]


World.write = write


def save(world):
    world.doc["buffers"][0]["byteLength"] = len(world.data) - world.base
    while len(world.data) % 4:
        world.data.append(0)
    head = json.dumps(world.doc, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    body = bytes(world.data[world.base:])
    out = struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(body)) + struct.pack("<I4s", len(head), b"JSON") + head + struct.pack("<I4s", len(body), b"BIN\0") + body
    open(WORLD, "wb").write(out)


def main():
    world = World()
    fresh, length = close_roofs(world)
    print(sum(map(len, fresh.values())), "roof sides,", round(length), "m")
    widen(world, fresh)
    for turn in range(6):
        pairs, over, moved, deep = sink(world)
        print(f"{pairs} fighting pairs, {over:.1f} m2, {moved} faces sunk, {deep} deep")
        if not moved:
            break
    if "--write" in sys.argv:
        save(world)


main()
