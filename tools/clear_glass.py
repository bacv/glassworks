import json
import struct
import sys

import numpy as np

WORLD, SLOTS = "game/world/world.glb", "game/world/slots.json"
NEAR, LEAST = 0.45, 0.2


def main():
    data = bytearray(open(WORLD, "rb").read())
    size = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20 : 20 + size])
    base = 20 + size + 8
    parts = json.load(open(SLOTS))["parts"]
    kinds = {5123: np.uint16, 5125: np.uint32, 5126: np.float32}

    def place(n):
        one = doc["accessors"][n]
        view = doc["bufferViews"][one["bufferView"]]
        return one, base + view.get("byteOffset", 0) + one.get("byteOffset", 0), view.get("byteStride")

    def read(n):
        one, at, stride = place(n)
        kind = np.dtype(kinds[one["componentType"]])
        wide = {"SCALAR": 1, "VEC3": 3}[one["type"]]
        step = stride or kind.itemsize * wide
        rows = [np.frombuffer(data, kind, wide, at + i * step) for i in range(one["count"])]
        return np.array(rows).reshape(-1, wide) if wide > 1 else np.array(rows).reshape(-1)

    def groups(faces, spots):
        up = {}

        def top(a):
            while up.setdefault(a, a) != a:
                a = up[a]
            return a

        names = [tuple(p) for p in np.round(spots, 4)]
        for a, b, c in faces:
            for other in (b, c):
                up[top(names[a])] = top(names[other])
        out = {}
        for i, face in enumerate(faces):
            out.setdefault(top(names[face[0]]), []).append(i)
        return out.values()

    def world(node, spots):
        turn = np.array(node.get("matrix", np.eye(4).T.reshape(-1))).reshape(4, 4).T
        if "matrix" not in node:
            x, y, z, w = node.get("rotation", [0, 0, 0, 1])
            spin = np.array(
                [
                    [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                    [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                    [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
                ]
            )
            turn[:3, :3] = spin * np.array(node.get("scale", [1, 1, 1]))
            turn[:3, 3] = node.get("translation", [0, 0, 0])
        return spots @ turn[:3, :3].T + turn[:3, 3]

    glass, cards = [], []
    for node in doc["nodes"]:
        if "mesh" not in node or node["name"] not in parts:
            continue
        for i, one in enumerate(doc["meshes"][node["mesh"]]["primitives"]):
            pane = node["name"].endswith("_glass")
            mural = parts[node["name"]]["materials"][i] == "murals"
            if not pane and not mural:
                continue
            spots = world(node, read(one["attributes"]["POSITION"]))
            faces = read(one["indices"]).reshape(-1, 3)
            if pane:
                glass.append(spots[faces])
            else:
                for group in groups(faces, spots):
                    cards.append((node["name"], one["indices"], group, spots[faces[group]].reshape(-1, 3)))
    glass = np.concatenate(glass)
    gone = 0
    for name, index, group, spots in cards:
        normal = np.cross(spots[1] - spots[0], spots[2] - spots[0])
        normal /= np.linalg.norm(normal)
        side = np.cross([0, 1, 0], normal)
        side /= np.linalg.norm(side)
        middle = (spots.min(0) + spots.max(0)) / 2
        low = np.array([(spots @ side).min(), spots[:, 1].min()])
        high = np.array([(spots @ side).max(), spots[:, 1].max()])
        near = np.abs((glass.mean(1) - middle) @ normal) < NEAR
        flat = np.stack([glass[near] @ side, glass[near][:, :, 1]], -1)
        cover = 0.0
        if len(flat):
            over = np.clip(np.minimum(flat.max(1), high) - np.maximum(flat.min(1), low), 0, None)
            cover = over.prod(1).sum() / 2 / (high - low).prod()
        print(f"{name} {np.round(middle, 1)} {np.round(high - low, 1)} glass {cover:.2f}{'  removed' if cover > LEAST else ''}")
        if cover > LEAST:
            gone += 1
            one, at, _ = place(index)
            kind = np.dtype(kinds[one["componentType"]])
            for face in group:
                spot = at + face * 3 * kind.itemsize
                data[spot : spot + 3 * kind.itemsize] = bytes(3 * kind.itemsize)
    print(gone, "of", len(cards), "murals lie over glass")
    if "--write" in sys.argv:
        open(WORLD, "wb").write(data)


main()
