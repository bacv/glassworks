import json
import math
import sys
import time
from pathlib import Path

import numpy as np
from numba import njit, prange

ROOT = Path(__file__).resolve().parent.parent
PLAN = json.loads((ROOT / "game/tunnel/plan.json").read_text())
FLOOR, BRICK, ROCK, PLASTER, CEMENT, CHECKER, BOARDS, SLAB = range(8)
SKINS = {"brick": BRICK, "rock": ROCK, "plaster": PLASTER, "cement": CEMENT}
GROUNDS = {"checker": CHECKER, "boards": BOARDS, "slab": SLAB}


def smooth_line(points, step=0.25):
    p = np.array(points, float)
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(q) - 2):
        n = max(2, int(np.linalg.norm(q[i + 1] - q[i]) / step))
        for t in np.arange(n) / n:
            out.append(0.5 * (2 * q[i] + (q[i + 1] - q[i - 1]) * t + (2 * q[i - 1] - 5 * q[i] + 4 * q[i + 1] - q[i + 2]) * t**2 + (3 * q[i] - q[i - 1] - 3 * q[i + 1] + q[i + 2]) * t**3))
    out.append(p[-1])
    return np.array(out)


def ways():
    head, segs, ribs = [], [], []
    for w in PLAN["ways"]:
        line = smooth_line(w["points"])
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        falls = w.get("falls", [1e9, 2e9, 0.0])
        t = np.clip((run - falls[0]) / (falls[1] - falls[0]), 0, 1)
        high = falls[2] * t * t * (3 - 2 * t)
        if falls[2]:
            high += 0.12 * np.exp(-(((run - falls[0]) / 1.1) ** 2))
        start = len(segs)
        for i in range(len(line) - 1):
            segs.append([*line[i], *line[i + 1], run[i], run[i + 1], high[i], high[i + 1]])
        rib = len(ribs)
        ribs += w["ribs"]
        head.append([start, len(segs), w["wide"], w["spring"], w["rise"], SKINS[w["kind"]], rib, len(ribs), line[:, 0].min(), line[:, 0].max(), line[:, 1].min(), line[:, 1].max()])
    return np.array(head), np.array(segs), np.array(ribs + [0.0])


def rooms():
    out = []
    for r in PLAN["rooms"].values():
        a = math.radians(r["yaw"])
        half = r.get("half", [r.get("round", 0)] * 2)
        out.append([*r["at"], math.cos(a), math.sin(a), *half, r["high"], {"flat": 0, "barrel": 1}.get(r.get("roof"), 0), r.get("round", 0), SKINS[r.get("skin", "brick")], GROUNDS[r.get("ground", "slab")]])
    return np.array(out, float)


WAYS, SEGS, RIBS = ways()
ROOMS = rooms()
_h = PLAN["hall"]
HALL = np.array([*_h["at"], math.cos(math.radians(_h["yaw"])), math.sin(math.radians(_h["yaw"])), *_h["bays"], _h["bay"], _h["half"], _h["spring"], _h["rise"], _h["margin"]], float)
CAVE = np.array(PLAN["cave"]["blobs"], float)
LAKE = np.array(PLAN["cave"]["lake"], float)
DEEP = PLAN["cave"]["floor"]
RAIL = smooth_line(PLAN["rail"] + [PLAN["rail"][0]], 0.5)


@njit
def hash3(x, y, z):
    v = math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453
    return v - math.floor(v)


@njit
def noise(x, y, z):
    ix, iy, iz = math.floor(x), math.floor(y), math.floor(z)
    fx, fy, fz = x - ix, y - iy, z - iz
    fx, fy, fz = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy), fz * fz * (3 - 2 * fz)
    s = 0.0
    for a in range(2):
        for b in range(2):
            for c in range(2):
                s += hash3(ix + a, iy + b, iz + c) * (fx if a else 1 - fx) * (fy if b else 1 - fy) * (fz if c else 1 - fz)
    return s * 2 - 1


@njit
def vault(d, y, w, spring, rise):
    if y < spring:
        return d - w
    k = math.sqrt((d / w) ** 2 + ((y - spring) / rise) ** 2)
    return (k - 1) * min(w, rise)


@njit
def near_room(x, z):
    best = 1e9
    for r in ROOMS:
        dx, dz = x - r[0], z - r[1]
        u, v = dx * r[2] - dz * r[3], dx * r[3] + dz * r[2]
        best = min(best, max(abs(u) - r[4], abs(v) - r[5]))
    return best


@njit
def near_rail(x, z):
    best = 1e9
    for i in range(len(RAIL)):
        best = min(best, (RAIL[i, 0] - x) ** 2 + (RAIL[i, 1] - z) ** 2)
    return math.sqrt(best)


@njit
def dips(x, z):
    n = noise(x * 0.42, 3.0, z * 0.42) * 0.6 + noise(x * 1.15, 9.0, z * 1.15) * 0.3 + noise(x * 3.1, 5.0, z * 3.1) * 0.1
    k = min(1.0, max(0.0, near_room(x, z) - 0.15) / 1.3)
    return (n * 0.13 - 0.02) * k


@njit
def cave_floor(x, z):
    d = math.sqrt(((x - LAKE[0]) / LAKE[2]) ** 2 + ((z - LAKE[1]) / LAKE[3]) ** 2)
    t = min(1.0, max(0.0, (1.18 - d) / 0.55))
    rough = noise(x * 0.5, 1.0, z * 0.5) * 0.13 + noise(x * 1.7, 2.0, z * 1.7) * 0.05
    k = min(1.0, max(0.0, near_rail(x, z) - 0.7) / 1.0)
    return DEEP + rough * k - 0.75 * t * t * (3 - 2 * t) * min(1.0, 0.35 + k)


@njit
def air(x, y, z, fine):
    best, owner, mode, a_uv, b_uv = 1e9, -1, 0, 0.0, 0.0
    low = dips(x, z)
    rough = fine * (0.028 * noise(x * 1.9, y * 1.9, z * 1.9) + 0.016 * noise(x * 5.0, y * 5.0, z * 5.0))
    crag = 0.34 * noise(x * 0.62, y * 0.62, z * 0.62) + 0.17 * noise(x * 1.5, y * 1.5, z * 1.5) + fine * 0.07 * noise(x * 3.9, y * 3.9, z * 3.9)
    for i in range(len(WAYS)):
        w = WAYS[i]
        if x < w[8] - 4 or x > w[9] + 4 or z < w[10] - 4 or z > w[11] + 4:
            continue
        d2, s, h, sx, sz, side = 1e18, 0.0, 0.0, 0.0, 0.0, 0.0
        for k in range(int(w[0]), int(w[1])):
            g = SEGS[k]
            ex, ez = g[2] - g[0], g[3] - g[1]
            t = min(1.0, max(0.0, ((x - g[0]) * ex + (z - g[1]) * ez) / (ex * ex + ez * ez)))
            px, pz = g[0] + ex * t - x, g[1] + ez * t - z
            e = px * px + pz * pz
            if e < d2:
                d2, s, h = e, g[4] + (g[5] - g[4]) * t, g[6] + (g[7] - g[6]) * t
                side = 1.0 if px * ez - pz * ex > 0 else -1.0
        d = math.sqrt(d2)
        wide, rise, spring = w[2], w[4], w[3]
        ground = h + (low if w[5] == BRICK else low * 0.35)
        yy = y - h
        bump = rough
        if w[5] == ROCK:
            bump = crag * 0.62 * min(1.0, max(0.0, yy + 0.1) / 0.8) * min(1.0, 0.25 + s / 3.0) - 0.05
        else:
            for k in range(int(w[6]), int(w[7])):
                if abs(s - RIBS[k]) < 0.24:
                    wide -= 0.17
                    rise -= 0.17
        f = max(vault(d, yy, wide, spring, rise) - bump, ground - y)
        if f < best:
            best, owner = f, i
            mode = 1
            a_uv = s
            b_uv = side * (yy if yy < spring else spring + (wide + rise) * 0.5 * math.atan2((yy - spring) / rise, d / wide))
    for i in range(len(ROOMS)):
        r = ROOMS[i]
        dx, dz = x - r[0], z - r[1]
        if dx * dx + dz * dz > 100:
            continue
        u, v = dx * r[2] - dz * r[3], dx * r[3] + dz * r[2]
        if r[8] > 0:
            f = max(math.sqrt(u * u + v * v) - r[8] - rough, max(y - r[6], -y))
        else:
            f = max(max(abs(u) - r[4], abs(v) - r[5]), max(y - r[6], -y))
            if r[7] == 1:
                f = max(f, vault(abs(u), y, r[4] + 0.02, r[6] - 0.9, 0.9))
        if f < best:
            best, owner, mode, a_uv, b_uv = f, 100 + i, 2, u, v
    h = HALL
    dx, dz = x - h[0], z - h[1]
    if dx * dx + dz * dz < 170:
        u, v = dx * h[2] - dz * h[3], dx * h[3] + dz * h[2]
        bay = h[6]
        pu, pv = u + h[4] * bay / 2, v + h[5] * bay / 2
        cu, cv = min(max(math.floor(pu / bay), 0), h[4] - 1), min(max(math.floor(pv / bay), 0), h[5] - 1)
        mu, mv = abs(pu - (cu + 0.5) * bay), abs(pv - (cv + 0.5) * bay)
        fu, fv = vault(mu, y, h[7], h[8], h[9]), vault(mv, y, h[7], h[8], h[9])
        rect = max(abs(u) - h[4] * bay / 2 - h[10], abs(v) - h[5] * bay / 2 - h[10])
        f = max(max(min(fu, fv) - rough, rect), low - y)
        if f < best:
            best, owner = f, 200
            if rect > min(fu, fv) - rough - 0.004:
                mode, a_uv, b_uv = 2, u, v
            else:
                m, along = (pu - (cu + 0.5) * bay, v) if fu < fv else (pv - (cv + 0.5) * bay, u)
                mode = 3 if fu < fv else 4
                a_uv = along
                b_uv = (1.0 if m > 0 else -1.0) * (y if y < h[8] else h[8] + 1.73 * math.atan2((y - h[8]) / h[9], abs(m) / h[7]))
    floor = 0.0
    if z > 36:
        floor = cave_floor(x, z)
        for i in range(len(CAVE)):
            c = CAVE[i]
            k = math.sqrt(((x - c[0]) / c[2]) ** 2 + ((z - c[1]) / c[3]) ** 2 + (max(0.0, y + 0.6) / c[4]) ** 2)
            f = max((k - 1) * 3.6 - crag * 1.25, floor - y)
            if f < best:
                best, owner, mode, a_uv, b_uv = f, 300, 0, x, z
    return best, owner, mode, a_uv, b_uv


@njit(parallel=True)
def field(P, fine):
    out = np.empty(len(P), np.float32)
    for i in prange(len(P)):
        out[i] = air(P[i, 0], P[i, 1], P[i, 2], fine)[0]
    return out


@njit(parallel=True)
def grid_field(low, n, cell, fine):
    out = np.empty((n[0], n[1], n[2]), np.float32)
    for i in prange(n[0]):
        for j in range(n[1]):
            for k in range(n[2]):
                out[i, j, k] = air(low[0] + i * cell, low[1] + j * cell, low[2] + k * cell, fine)[0]
    return out


@njit(parallel=True)
def owners(P):
    out = np.empty((len(P), 4), np.float64)
    for i in prange(len(P)):
        _, o, m, a, b = air(P[i, 0], P[i, 1], P[i, 2], 1.0)
        out[i, 0], out[i, 1], out[i, 2], out[i, 3] = o, m, a, b
    return out


def slope(P, fine, e=0.012):
    g = np.empty_like(P)
    for a in range(3):
        d = np.zeros(3)
        d[a] = e
        g[:, a] = field(P + d, fine) - field(P - d, fine)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


def contour(cell, fine):
    low = np.array([-0.5, PLAN["low"], -0.5]) + 0.0137
    n = np.array([int((PLAN["size"][0] + 1) / cell), int((PLAN["high"] - PLAN["low"]) / cell), int((PLAN["size"][1] + 1) / cell)])
    F = grid_field(low, n, cell, fine)
    inside = F < 0
    ids = np.full(n, -1, np.int64)
    cells, points, flips = [], [], []
    quads = []
    for axis in range(3):
        a = [slice(None)] * 3
        b = [slice(None)] * 3
        a[axis], b[axis] = slice(0, -1), slice(1, None)
        cross = inside[tuple(a)] != inside[tuple(b)]
        e = np.argwhere(cross)
        e = e[(e > 0).all(1) & (e < n - 2).all(1)]
        fa = F[e[:, 0], e[:, 1], e[:, 2]]
        end = e.copy()
        end[:, axis] += 1
        fb = F[end[:, 0], end[:, 1], end[:, 2]]
        p = low + e * cell
        lo, hi = np.zeros(len(e)), np.ones(len(e))
        t = fa / (fa - fb)
        for _ in range(5):
            q = p.copy()
            q[:, axis] += t * cell
            f = field(q, fine)
            same = (f < 0) == (fa < 0)
            lo, hi = np.where(same, t, lo), np.where(same, hi, t)
            t = (lo + hi) / 2
        q = p.copy()
        q[:, axis] += t * cell
        o1, o2 = (axis + 1) % 3, (axis + 2) % 3
        four = []
        for d1, d2 in ((0, 0), (-1, 0), (-1, -1), (0, -1)):
            c = e.copy()
            c[:, o1] += d1
            c[:, o2] += d2
            four.append(np.ravel_multi_index(c.T, n))
        quads.append(np.stack(four, 1))
        flips.append(fa < 0)
        points.append(q)
    q = np.vstack(points)
    quads = np.vstack(quads)
    flip = np.concatenate(flips)
    nrm = slope(q, fine)
    uniq, inv = np.unique(quads, return_inverse=True)
    inv = inv.reshape(-1, 4)
    m = len(uniq)
    count = np.zeros(m)
    mass = np.zeros((m, 3))
    for k in range(4):
        np.add.at(count, inv[:, k], 1)
        np.add.at(mass, inv[:, k], q)
    mass /= count[:, None]
    A = np.zeros((m, 3, 3))
    B = np.zeros((m, 3))
    outer = nrm[:, :, None] * nrm[:, None, :]
    for k in range(4):
        c = inv[:, k]
        off = ((q - mass[c]) * nrm).sum(1)
        np.add.at(A, c, outer)
        np.add.at(B, c, nrm * off[:, None])
    A += np.eye(3) * 0.06
    x = np.linalg.solve(A, B[:, :, None])[:, :, 0]
    corner = low + np.stack(np.unravel_index(uniq, n), 1) * cell
    V = np.clip(mass + x, corner - 0.05 * cell, corner + 1.05 * cell)
    a, b, c, d = V[inv[:, 0]], V[inv[:, 1]], V[inv[:, 2]], V[inv[:, 3]]
    short = np.linalg.norm(a - c, axis=1) <= np.linalg.norm(b - d, axis=1)
    T = np.where(short[:, None, None], np.stack([inv[:, [0, 1, 2]], inv[:, [0, 2, 3]]], 1), np.stack([inv[:, [0, 1, 3]], inv[:, [1, 2, 3]]], 1))
    T[flip] = T[flip][:, :, ::-1]
    T = T.reshape(-1, 3)
    mid = V[T].mean(1)
    face = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    size = np.linalg.norm(face, axis=1)
    T, mid, face = T[size > 1e-9], mid[size > 1e-9], face[size > 1e-9]
    want = -slope(mid[:4000], fine)
    if (face[:4000] * want).sum() < 0:
        T = T[:, ::-1]
    return V, T


def dress(V, T):
    a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    flat = np.cross(b - a, c - a)
    flat /= np.maximum(np.linalg.norm(flat, axis=1, keepdims=True), 1e-12)
    mid = (a + b + c) / 3
    own = owners(mid + flat * 0.02)
    who, mode = own[:, 0].astype(int), own[:, 1].astype(int)
    kind = np.full(len(T), BRICK)
    up = flat[:, 1] > 0.72
    way_kind = WAYS[:, 5].astype(int)
    is_way = (who >= 0) & (who < 100)
    kind[is_way] = way_kind[who[is_way]]
    is_room = (who >= 100) & (who < 200)
    kind[is_room] = ROOMS[who[is_room] - 100, 9].astype(int)
    kind[who == 300] = ROCK
    kind[up & ~is_room & (mid[:, 1] < 0.6)] = FLOOR
    floor_room = is_room & up & (mid[:, 1] < 0.05)
    kind[floor_room] = ROOMS[who[floor_room] - 100, 10].astype(int)
    free = (kind == ROCK) | (kind == FLOOR)
    corners = V[T]
    uv = np.zeros((len(T), 3, 2))
    for k in range(3):
        p = corners[:, k]
        o = owners(p * 0.96 + mid * 0.04 + flat * 0.02)
        same = (o[:, 0] == own[:, 0]) & (o[:, 1] == own[:, 1]) & (np.abs(o[:, 2] - own[:, 2]) < 0.8) & (np.abs(o[:, 3] - own[:, 3]) < 0.8)
        uv[:, k] = np.where(same[:, None], o[:, 2:4], np.nan)
    bad = np.isnan(uv).any((1, 2)) & np.isin(mode, (1, 3, 4))
    boxed = (mode == 2) | bad | (kind == FLOOR) | np.isin(kind, (CHECKER, BOARDS, SLAB)) | (mode == 0)
    yaw = np.zeros(len(T))
    yaw[is_room] = np.arctan2(ROOMS[who[is_room] - 100, 3], ROOMS[who[is_room] - 100, 2])
    yaw[who == 200] = math.atan2(HALL[3], HALL[2])
    org = np.zeros((len(T), 2))
    org[is_room] = ROOMS[who[is_room] - 100, :2]
    org[who == 200] = HALL[:2]
    cy, sy = np.cos(yaw), np.sin(yaw)
    nu, nv = flat[:, 0] * cy - flat[:, 2] * sy, flat[:, 0] * sy + flat[:, 2] * cy
    level = np.abs(flat[:, 1]) > 0.72
    for k in range(3):
        p = corners[:, k]
        dx, dz = p[:, 0] - org[:, 0], p[:, 2] - org[:, 1]
        u, v = dx * cy - dz * sy, dx * sy + dz * cy
        side = np.where(np.abs(nu) > np.abs(nv), v, u)
        box = np.where(level[:, None], np.stack([u, v], 1), np.stack([side, p[:, 1]], 1))
        uv[:, k] = np.where(boxed[:, None], box, uv[:, k])
    smooth = np.zeros_like(V)
    area = np.cross(b - a, c - a)
    for k in range(3):
        np.add.at(smooth, T[:, k], area)
    smooth /= np.maximum(np.linalg.norm(smooth, axis=1, keepdims=True), 1e-12)
    sm = smooth[T]
    keep = (sm * flat[:, None, :]).sum(2) > np.where(free, 0.2, 0.80)[:, None]
    normal = np.where(keep[:, :, None], sm, flat[:, None, :])
    uv[free] = corners[free][:, :, [0, 2]]
    return kind, uv, normal, who


def weld(V, T, kind, uv, normal):
    P = V[T].reshape(-1, 3)
    N = normal.reshape(-1, 3)
    U = uv.reshape(-1, 2)
    K = np.repeat(kind, 3)
    key = np.column_stack([np.round(P * 2000), np.round(N * 40), np.round(U * 300), K]).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return P[first], N[first], U[first], K[first], inv.reshape(-1, 3)


def pools(cell=0.3):
    out = []
    for which, level in enumerate(PLAN["water"]):
        xs = np.arange(0, PLAN["size"][0], cell)
        zs = np.arange(0, PLAN["size"][1], cell)
        X, Z = np.meshgrid(xs, zs, indexing="ij")
        P = np.column_stack([X.ravel(), np.full(X.size, level + 0.03), Z.ravel()])
        o = owners(P)[:, 0].reshape(X.shape)
        deep = (field(P - [0, 0.60, 0], 1.0) < 0).reshape(X.shape)
        mine = [i for i, w in enumerate(PLAN["ways"]) if w["kind"] == "rock"]
        ok = np.isin(o, mine + [300]) if which else ~np.isin(o, mine + [300]) & ~((o >= 100) & (o < 200))
        wet = (field(P, 1.0).reshape(X.shape) < 0.25) & ok
        if not which:
            wet &= ~deep
        grow = wet.copy()
        grow[1:] |= wet[:-1]
        grow[:-1] |= wet[1:]
        grow[:, 1:] |= wet[:, :-1]
        grow[:, :-1] |= wet[:, 1:]
        if not which:
            grow &= ~np.isin(o, mine + [300])
        c = np.argwhere(grow)
        c = c[(c[:, 0] < len(xs) - 1) & (c[:, 1] < len(zs) - 1)]
        corners = np.stack([xs[c[:, 0]], zs[c[:, 1]]], 1)
        quads = np.stack([corners, corners + [cell, 0], corners + [cell, cell], corners + [0, cell]], 1)
        pts = quads.reshape(-1, 2)
        P = np.column_stack([pts[:, 0], np.full(len(pts), level), pts[:, 1]])
        base = np.zeros(len(P))
        for i, (x, z) in enumerate(pts):
            base[i] = cave_floor(x, z) if which else dips(x, z)
        idx = (np.arange(len(c))[:, None] * 4 + np.array([[0, 1, 2, 0, 2, 3]])).ravel()
        out.append((P.astype(np.float32), np.clip(level - base, 0, 1).astype(np.float32), idx.astype(np.int32)))
    return out


def ground_map():
    xs, zs = np.arange(0, PLAN["size"][0], 0.25), np.arange(0, PLAN["size"][1], 0.25)
    X, Z = np.meshgrid(xs, zs, indexing="ij")
    best = np.full(X.shape, 0.0)
    done = np.zeros(X.shape, bool)
    for y in np.arange(-2.7, 0.45, 0.02):
        P = np.column_stack([X.ravel(), np.full(X.size, y), Z.ravel()])
        hit = (field(P, 1.0) < 0).reshape(X.shape) & ~done
        best[hit] = y
        done |= hit
    return best.astype(np.float32)


def rail_line(G):
    def at(x, z):
        return G[min(max(int(round(x * 4)), 0), G.shape[0] - 1), min(max(int(round(z * 4)), 0), G.shape[1] - 1)]

    y = np.array([at(x, z) for x, z in RAIL])[:-1]
    for _ in range(12):
        y = (np.roll(y, 1) + y * 2 + np.roll(y, -1)) / 4
    return np.column_stack([RAIL[:-1, 0], y + 0.015, RAIL[:-1, 1]])


def spikes(V, T, kind, who, G):
    rng = np.random.default_rng(1977)
    a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    n = np.cross(b - a, c - a)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    mid = (a + b + c) / 3
    ok = np.argwhere((who == 300) & (n[:, 1] < 0.8)).ravel()
    out = []
    for i in rng.permutation(ok):
        p = mid[i]
        if min(np.hypot(RAIL[:, 0] - p[0], RAIL[:, 1] - p[2])) < 1.5 and p[1] < 2.2:
            continue
        if any(np.linalg.norm(p - np.array(q[:3])) < 2.6 for q in out):
            continue
        out.append([*p, *n[i], float(rng.uniform(0.35, 0.9)), float(rng.uniform(0.06, 0.12)), int(rng.integers(5))])
        if len(out) == 20:
            break
    return np.array(out)


def drips():
    rng = np.random.default_rng(5)
    out = []
    while len(out) < 26:
        x, z = rng.uniform(4, 62), rng.uniform(12, 50)
        deep = z > 40
        level = PLAN["water"][1 if deep else 0]
        base = cave_floor(x, z) if deep else dips(x, z)
        if level - base < 0.03 or air(x, level + 0.4, z, 1.0)[0] > -0.35 or near_rail(x, z) < 0.6:
            continue
        o = air(x, level + 0.4, z, 1.0)[1]
        if deep != (o == 300) or 100 <= o < 200 or (not deep and o >= 0 and o < 100 and WAYS[int(o), 5] == ROCK):
            continue
        y = level + 0.4
        while air(x, y, z, 1.0)[0] < 0 and y < 7:
            y += 0.05
        out.append([x, y - 0.03, z, level])
    return np.array(out)


def build(out):
    out.mkdir(parents=True, exist_ok=True)
    t = time.time()
    V, T = contour(0.19, 1.0)
    print("fine", len(V), "points", len(T), "triangles", round(time.time() - t), "s")
    kind, uv, normal, who = dress(V, T)
    P, N, U, K, I = weld(V, T, kind, uv, normal)
    print("welded", len(P), {k: int((kind == k).sum()) for k in range(8)})
    CV, CT = contour(0.30, 0.0)
    print("collision", len(CT), "triangles")
    water = pools()
    G = ground_map()
    S = spikes(V, T, kind, who, G)
    print('spikes', len(S))
    np.savez(out / "shell.npz", P=P, N=N, U=U, K=K, I=I, T=kind, G=G, R=rail_line(G), S=S, D=drips(), C=CV[CT].reshape(-1, 3), w0=water[0][0], d0=water[0][1], i0=water[0][2], w1=water[1][0], d1=water[1][1], i1=water[1][2])
    print("water", len(water[0][2]) // 6, len(water[1][2]) // 6, "cells", round(time.time() - t), "s")


def picture(out, path):
    from PIL import Image

    n = 14
    w, h = PLAN["size"]
    X, Z = np.meshgrid(np.arange(w * n) / n, np.arange(h * n) / n)
    img = np.zeros((h * n, w * n, 3))
    for y, tone in ((1.0, (0.5, 0.42, 0.35)), (-1.0, (0.2, 0.3, 0.45))):
        P = np.column_stack([X.ravel(), np.full(X.size, y), Z.ravel()])
        img[(field(P, 1.0) < 0).reshape(X.shape)] += tone
    P = np.column_stack([X.ravel(), np.full(X.size, PLAN["water"][0]), Z.ravel()])
    img[(field(P, 1.0) < 0).reshape(X.shape) & (img[:, :, 0] > 0.45) & (img[:, :, 2] < 0.5)] = (0.15, 0.4, 0.7)
    P = np.column_stack([X.ravel(), np.full(X.size, PLAN["water"][1]), Z.ravel()])
    img[(field(P, 1.0) < 0).reshape(X.shape) & (Z > 38)] = (0.1, 0.5, 0.6)
    for x, z in RAIL:
        img[int(z * n) - 1 : int(z * n) + 2, int(x * n) - 1 : int(x * n) + 2] = (1, 0.8, 0.1)
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(path)


if __name__ == "__main__":
    where = Path(sys.argv[2])
    if sys.argv[1] == "build":
        build(where)
    elif sys.argv[1] == "plan":
        picture(None, where)
