import json
import math
import sys
import time
from pathlib import Path

import numpy as np
from numba import njit, prange

sys.path.insert(0, str(Path(__file__).resolve().parent))
import under

TONES = np.array([[0.13, 0.10, 0.075], [0.27, 0.155, 0.105], [0.17, 0.155, 0.15], [0.30, 0.27, 0.21], [0.24, 0.235, 0.22], [0.16, 0.13, 0.12], [0.22, 0.15, 0.09], [0.17, 0.165, 0.155]])
STEP = 0.5


def tree(A, B, C, leaf=4):
    low, high = np.minimum(np.minimum(A, B), C), np.maximum(np.maximum(A, B), C)
    mid = (low + high) / 2
    order = np.arange(len(A))
    boxes, links = [], []
    todo = [(0, len(A), -1, 0)]
    while todo:
        a, b, parent, which = todo.pop()
        me = len(boxes)
        if parent >= 0:
            links[parent][which] = me
        o = order[a:b]
        lo, hi = low[o].min(0), high[o].max(0)
        boxes.append(np.concatenate([lo, hi]))
        if b - a <= leaf:
            links.append([-1, -1, a, b])
            continue
        links.append([0, 0, a, b])
        span = mid[o].max(0) - mid[o].min(0)
        axis = int(span.argmax())
        half = (b - a) // 2
        order[a:b] = o[np.argpartition(mid[o, axis], half)]
        todo.append((a, a + half, me, 0))
        todo.append((a + half, b, me, 1))
    return np.array(boxes, np.float32), np.array(links, np.int32), order


@njit(cache=True, fastmath=True)
def cast(ox, oy, oz, dx, dy, dz, far, any_hit, box, link, A, E1, E2):
    ix, iy, iz = 1 / (dx if abs(dx) > 1e-9 else 1e-9), 1 / (dy if abs(dy) > 1e-9 else 1e-9), 1 / (dz if abs(dz) > 1e-9 else 1e-9)
    stack = np.empty(64, np.int32)
    top, stack[0] = 1, 0
    best, found = far, -1
    while top:
        top -= 1
        n = stack[top]
        b = box[n]
        t1, t2 = (b[0] - ox) * ix, (b[3] - ox) * ix
        lo, hi = min(t1, t2), max(t1, t2)
        t1, t2 = (b[1] - oy) * iy, (b[4] - oy) * iy
        lo, hi = max(lo, min(t1, t2)), min(hi, max(t1, t2))
        t1, t2 = (b[2] - oz) * iz, (b[5] - oz) * iz
        lo, hi = max(lo, min(t1, t2)), min(hi, max(t1, t2))
        if hi < max(lo, 0.0) or lo > best:
            continue
        if link[n, 0] >= 0:
            stack[top], stack[top + 1] = link[n, 0], link[n, 1]
            top += 2
            continue
        for i in range(link[n, 2], link[n, 3]):
            e1, e2 = E1[i], E2[i]
            px, py, pz = dy * e2[2] - dz * e2[1], dz * e2[0] - dx * e2[2], dx * e2[1] - dy * e2[0]
            det = e1[0] * px + e1[1] * py + e1[2] * pz
            if abs(det) < 1e-12:
                continue
            k = 1 / det
            tx, ty, tz = ox - A[i, 0], oy - A[i, 1], oz - A[i, 2]
            u = (tx * px + ty * py + tz * pz) * k
            if u < 0 or u > 1:
                continue
            qx, qy, qz = ty * e1[2] - tz * e1[1], tz * e1[0] - tx * e1[2], tx * e1[1] - ty * e1[0]
            v = (dx * qx + dy * qy + dz * qz) * k
            if v < 0 or u + v > 1:
                continue
            t = (e2[0] * qx + e2[1] * qy + e2[2] * qz) * k
            if 1e-4 < t < best:
                best, found = t, i
                if any_hit:
                    return best, found
    return best, found


@njit(cache=True, fastmath=True)
def direct(x, y, z, nx, ny, nz, round_, rays, lights, out, box, link, A, E1, E2):
    for l in range(len(lights)):
        g = lights[l]
        cx, cy, cz = g[0] - x, g[1] - y, g[2] - z
        d2 = cx * cx + cy * cy + cz * cz
        power = max(g[3], g[4], g[5])
        if power / (d2 + 0.02) < 0.0025:
            continue
        d = math.sqrt(d2)
        ux, uy, uz = cx / d, cy / d, cz / d
        face = 0.25 if round_ else nx * ux + ny * uy + nz * uz
        if face <= 0:
            continue
        aim = 1.0
        if g[9] > -1:
            c = -(ux * g[6] + uy * g[7] + uz * g[8])
            aim = min(1.0, max(0.0, (c - g[9]) / (g[10] - g[9])))
            aim = aim * aim * (3 - 2 * aim)
            if aim <= 0:
                continue
        seen = 0
        for _ in range(rays):
            jx, jy, jz = (np.random.random() - 0.5) * g[11], (np.random.random() - 0.5) * g[11], (np.random.random() - 0.5) * g[11]
            vx, vy, vz = cx + jx, cy + jy, cz + jz
            far = math.sqrt(vx * vx + vy * vy + vz * vz)
            if cast(x, y, z, vx / far, vy / far, vz / far, far - 0.10, True, box, link, A, E1, E2)[1] < 0:
                seen += 1
        if not seen:
            continue
        f = face * aim * seen / rays / (d2 + 0.02)
        at = 0 if g[12] == 0 else 3
        for c in range(3):
            out[at + c] += g[3 + c] * f
        lum = (g[3] * 0.3 + g[4] * 0.6 + g[5] * 0.1) * f
        out[6] += ux * lum
        out[7] += uy * lum
        out[8] += uz * lum
        out[9] += lum


@njit(parallel=True, cache=True, fastmath=True)
def shine(P, N, round_, rays, lights, box, link, A, E1, E2):
    out = np.zeros((len(P), 10), np.float32)
    for i in prange(len(P)):
        direct(P[i, 0], P[i, 1], P[i, 2], N[i, 0], N[i, 1], N[i, 2], round_, rays, lights, out[i], box, link, A, E1, E2)
    return out


@njit(parallel=True, cache=True, fastmath=True)
def gather(P, N, round_, rays, glow, box, link, A, E1, E2):
    out = np.zeros((len(P), 10), np.float32)
    for i in prange(len(P)):
        nx, ny, nz = N[i, 0], N[i, 1], N[i, 2]
        if abs(ny) < 0.9:
            l = math.sqrt(nx * nx + nz * nz)
            tx, ty, tz = nz / l, 0.0, -nx / l
        else:
            l = math.sqrt(ny * ny + nz * nz)
            tx, ty, tz = 0.0, -nz / l, ny / l
        bx, by, bz = ny * tz - nz * ty, nz * tx - nx * tz, nx * ty - ny * tx
        turn = np.random.random()
        for r in range(rays):
            a = 2 * math.pi * ((r * 0.6180339887 + turn) % 1.0)
            h = (r + np.random.random()) / rays
            if round_:
                dy = 1 - 2 * h
                s = math.sqrt(max(0.0, 1 - dy * dy))
                dx, dz = math.cos(a) * s, math.sin(a) * s
            else:
                s, c = math.sqrt(h), math.sqrt(1 - h)
                u, v = math.cos(a) * s, math.sin(a) * s
                dx, dy, dz = tx * u + bx * v + nx * c, ty * u + by * v + ny * c, tz * u + bz * v + nz * c
            t, k = cast(P[i, 0], P[i, 1], P[i, 2], dx, dy, dz, 60.0, False, box, link, A, E1, E2)
            if k < 0:
                continue
            for c in range(6):
                out[i, c] += glow[k, c]
            lum = (glow[k, 0] + glow[k, 3]) * 0.3 + (glow[k, 1] + glow[k, 4]) * 0.6 + (glow[k, 2] + glow[k, 5]) * 0.1
            out[i, 6] += dx * lum
            out[i, 7] += dy * lum
            out[i, 8] += dz * lum
            out[i, 9] += lum
        for c in range(10):
            out[i, c] /= rays
    return out


def bake(where, quick=False):
    start = time.time()
    s = np.load(where / "shell.npz")
    P, N, I, kind = s["P"], s["N"], s["I"], s["T"]
    props = json.loads((where / "props.json").read_text())
    extra = np.array(props["faces"], np.float64).reshape(-1, 3, 3)
    tint = np.array(props["tones"], np.float64).reshape(-1, 3)
    lights = np.array(props["lights"], np.float64).reshape(-1, 13)
    tri = np.concatenate([P[I], extra])
    tone = np.concatenate([TONES[kind], tint])
    A, B, C = tri[:, 0], tri[:, 1], tri[:, 2]
    box, link, order = tree(A, B, C)
    A, B, C, tone = A[order], B[order], C[order], tone[order]
    E1, E2 = B - A, C - A
    n = np.cross(E1, E2)
    size = np.linalg.norm(n, axis=1, keepdims=True)
    n /= np.maximum(size, 1e-12)
    print("tree", len(A), "triangles", len(lights), "lights", round(time.time() - start), "s", flush=True)
    world = (box, link, A, E1, E2)
    mid = (A + B + C) / 3 + n * 0.02
    first = shine(mid, n, False, 3, lights, *world)[:, :6] / math.pi
    total = first.copy()
    tone6 = np.concatenate([tone, tone], 1)
    for turn in range(2 if quick else 4):
        total = first + gather(mid, n, False, 16 if quick else 72, (total * tone6).astype(np.float32), *world)[:, :6]
        print("bounce", turn, float(total.mean()), round(time.time() - start), "s", flush=True)
    glow = (total * tone6).astype(np.float32)

    def finish(p, normal, round_, rays):
        d = shine(p, normal, round_, 4 if quick else 16, lights, *world) / math.pi
        g = gather(p, normal, round_, rays, glow, *world)
        full = d + g
        aim = full[:, 6:9] / np.maximum(full[:, 9:10], 1e-7)
        return np.concatenate([full[:, :6], aim], 1).astype(np.float32)

    lit = finish(P + N * 0.025, N, False, 48 if quick else 320)
    print("walls", round(time.time() - start), "s", flush=True)
    low = np.array([0.0, under.PLAN["low"], 0.0])
    dims = np.array([int(under.PLAN["size"][0] / STEP) + 1, int((under.PLAN["high"] - under.PLAN["low"]) / STEP) + 1, int(under.PLAN["size"][1] / STEP) + 1])
    X = np.stack(np.meshgrid(*[np.arange(d) for d in dims], indexing="ij"), -1).reshape(-1, 3)
    G = low + X * STEP
    inside = under.field(G, 1.0) < -0.06
    grid = np.zeros((len(G), 9), np.float32)
    grid[inside] = finish(G[inside], np.tile([0.0, 1.0, 0.0], (int(inside.sum()), 1)), True, 64 if quick else 400)
    grid = grid.reshape(*dims, 9)
    have = inside.reshape(dims).copy()
    for _ in range(4):
        add, many = np.zeros_like(grid), np.zeros(dims, np.float32)
        for axis in range(3):
            for way in (-1, 1):
                g, h = np.roll(grid * have[..., None], way, axis), np.roll(have, way, axis)
                add += g
                many += h
        new = ~have & (many > 0)
        grid[new] = add[new] / many[new][:, None]
        have |= new
    print("air", int(inside.sum()), "of", len(G), round(time.time() - start), "s", flush=True)
    np.savez(where / "light.npz", lit=lit, grid=grid)
    return lit, grid


def pack(where, dest):
    s = np.load(where / "shell.npz")
    l = np.load(where / "light.npz")
    P, N, U, K, I, kind, lit, grid = s["P"], s["N"], s["U"], s["K"], s["I"], s["T"], l["lit"], l["grid"]
    from PIL import Image

    head, blob = {"parts": [], "water": [], "tints": []}, bytearray()
    for called, tone in zip(["dirt", "brick", "concrete", "plaster", "cement", "checker", "wood", "concrete"], TONES):
        a = np.asarray(Image.open(under.ROOT / f"game/textures/{called}.png").convert("RGB"), float) / 255
        mean = np.where(a < 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4).mean((0, 1))
        head["tints"].append(np.round(tone / mean, 4).tolist())

    def put(a):
        while len(blob) % 4:
            blob.append(0)
        at = len(blob)
        blob.extend(np.ascontiguousarray(a).tobytes())
        return [at, len(blob) - at]

    mid = P[I].mean(1)
    block = (mid[:, 0] // 14).astype(int) * 100 + (mid[:, 2] // 14).astype(int)
    for b in np.unique(block):
        for k in np.unique(kind[block == b]):
            t = I[(block == b) & (kind == k)]
            used, inv = np.unique(t, return_inverse=True)
            one = np.ones((len(used), 1), np.float32)
            head["parts"].append({"kind": int(k), "count": len(used), "p": put(P[used].astype("<f4")), "n": put(N[used].astype("<f4")), "u": put(U[used].astype("<f4")),
                "a": put(np.hstack([lit[used, :3], one]).astype("<f2")), "b": put(np.hstack([lit[used, 3:6], one]).astype("<f2")), "c": put(np.hstack([lit[used, 6:9], one]).astype("<f2")), "i": put(inv.reshape(-1, 3)[:, ::-1].astype("<i4"))})
    for i in "01":
        head["water"].append({"p": put(s["w" + i].astype("<f4")), "d": put(s["d" + i].astype("<f4")), "i": put(s["i" + i].astype("<i4"))})
    head["solid"] = put(s["C"].reshape(-1, 3, 3)[:, ::-1].astype("<f4"))
    d = grid.shape
    head["dims"], head["low"], head["step"] = [int(v) for v in d[:3]], [0.0, under.PLAN["low"], 0.0], STEP
    flat = grid.transpose(2, 1, 0, 3)
    one = np.ones(flat.shape[:3] + (1,), np.float32)
    for name, a in (("lamps", flat[..., 0:3]), ("rest", flat[..., 3:6]), ("aim", flat[..., 6:9])):
        head[name] = put(np.concatenate([a, one], -1).astype("<f2"))
    xs, zs = np.arange(0, under.PLAN["size"][0], 0.25), np.arange(0, under.PLAN["size"][1], 0.25)
    head["ground"], head["wide"] = put(s["G"].astype("<f4")), [len(xs), len(zs)]
    head["rail"] = np.round(s["R"], 3).tolist()
    head["spikes"] = np.round(s["S"], 3).tolist()
    head["drips"] = np.round(s["D"], 3).tolist()
    dest.mkdir(parents=True, exist_ok=True)
    (dest / "shell.json").write_text(json.dumps(head))
    (dest / "shell.bin").write_bytes(bytes(blob))
    print("packed", len(blob) >> 10, "KB", len(head["parts"]), "parts")


if __name__ == "__main__":
    where = Path(sys.argv[2])
    if sys.argv[1] == "bake":
        bake(where, "quick" in sys.argv)
        pack(where, Path(sys.argv[3]))
    elif sys.argv[1] == "blank":
        s = np.load(where / "shell.npz")
        d = [int(under.PLAN["size"][0] / STEP) + 1, int((under.PLAN["high"] - under.PLAN["low"]) / STEP) + 1, int(under.PLAN["size"][1] / STEP) + 1]
        np.savez(where / "light.npz", lit=np.full((len(s["P"]), 9), 0.12, np.float32), grid=np.full((*d, 9), 0.1, np.float32))
        pack(where, Path(sys.argv[3]))
