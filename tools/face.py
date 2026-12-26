import math
import random
import struct
import sys
import zlib

SIZE = 512
SKIN = (0.79, 0.53, 0.42)
HAIR = (0.33, 0.21, 0.14)


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def step(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def spot(x, y, cx, cy, rx, ry, turn=0.0):
    dx, dy = x - cx, y - cy
    u = dx * math.cos(turn) + dy * math.sin(turn)
    v = dy * math.cos(turn) - dx * math.sin(turn)
    return math.exp(-((u / rx) ** 2 + (v / ry) ** 2))


def curve(x, y, points, wide):
    best = 1e9
    for (ax, ay), (bx, by) in zip(points, points[1:]):
        t = max(0.0, min(1.0, ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2)))
        best = min(best, math.hypot(x - ax - (bx - ax) * t, y - ay - (by - ay) * t))
    return 1.0 - step(wide * 0.6, wide * 1.3, best)


def hairline(x):
    d = abs(x - 268) / 118.0
    return 108 + 20 * d + 70 * d ** 3 + 7 * math.sin(x * 0.11) + 4 * math.sin(x * 0.29)


def colour(x, y):
    c = SKIN
    c = mix(c, (0.90, 0.67, 0.55), 0.8 * spot(x, y, 268, 165, 62, 36))
    c = mix(c, (0.62, 0.38, 0.29), 0.55 * step(200, 120, x) + 0.45 * step(320, 400, x))
    for side in (-1, 1):
        c = mix(c, (0.88, 0.60, 0.50), 0.6 * spot(x, y, 251 + side * 72, 290, 32, 26))
        c = mix(c, (0.50, 0.29, 0.23), 0.6 * spot(x, y, 251 + side * 67, 232, 40, 16))
        c = mix(c, (0.58, 0.35, 0.29), 0.5 * spot(x, y, 251 + side * 64, 268, 30, 8, side * 0.12))
        c = mix(c, (0.60, 0.36, 0.28), 0.5 * spot(x, y, 251 + side * 52, 335, 9, 30, side * 0.35))
    c = mix(c, (0.93, 0.70, 0.58), 0.75 * spot(x, y, 256, 268, 10, 46))
    c = mix(c, (0.53, 0.30, 0.24), 0.7 * spot(x, y, 232, 276, 9, 44, -0.08))
    c = mix(c, (0.90, 0.64, 0.53), 0.6 * spot(x, y, 254, 312, 15, 10))
    c = mix(c, (0.40, 0.20, 0.16), 0.75 * spot(x, y, 250, 328, 25, 6))
    c = mix(c, (0.60, 0.35, 0.28), 0.4 * spot(x, y, 251, 390, 40, 7))
    c = mix(c, (0.88, 0.63, 0.52), 0.6 * spot(x, y, 252, 412, 32, 15))
    c = mix(c, (0.47, 0.27, 0.21), 0.6 * step(425, 470, y + 0.0012 * (x - 251) ** 2))
    c = mix(c, (0.66, 0.42, 0.33), 0.5 * step(105, 160, abs(x - 251)) * step(200, 240, y))
    if y < hairline(x):
        strand = 0.5 + 0.5 * math.sin((x - 268) * 0.16 + y * 0.03 * (1 if x > 268 else -1))
        c = mix(HAIR, (0.50, 0.34, 0.23), 0.7 * strand * spot(x, y, 262, 85, 110, 60))
        c = mix(c, (0.20, 0.12, 0.08), 0.65 * step(hairline(x) - 26, hairline(x), y) + 0.35 * spot(x, y, 290, 62, 16, 40))
    outside = step(128, 168, abs(x - 251))
    if y < 225:
        c = mix(c, HAIR, outside)
    return c


def features(x, y, c):
    for side in (-1, 1):
        ex, ey = 251 + side * 67, 243
        u = (x - ex) * side / 27.0
        lid = ey - 9.0 * max(0.0, 1 - u * u) ** 0.7 + 1.5 * u
        low = ey + 6.5 * max(0.0, 1 - u * u) + 1.0 * u
        if abs(u) < 1.0 and lid < y < low:
            c = (0.80, 0.74, 0.68)
            far = math.hypot(x - ex, y - ey + 1.5)
            if far < 9.5:
                c = (0.27, 0.36, 0.35) if far > 4.2 else (0.05, 0.05, 0.05)
            if math.hypot(x - ex + 3, y - ey + 4) < 1.8:
                c = (0.92, 0.90, 0.86)
            if y < lid + 3.0:
                c = mix(c, (0.20, 0.12, 0.10), 0.7)
        c = mix(c, (0.13, 0.08, 0.07), 0.95 * curve(x, y, [(ex - side * 28, ey + 1), (ex - side * 14, ey - 8), (ex, ey - 10), (ex + side * 16, ey - 7), (ex + side * 31, ey + 1)], 2.8))
        c = mix(c, (0.42, 0.24, 0.19), 0.6 * curve(x, y, [(ex - side * 24, ey + 5), (ex, ey + 9), (ex + side * 26, ey + 5)], 1.6))
        c = mix(c, (0.52, 0.31, 0.25), 0.6 * curve(x, y, [(ex - side * 24, ey - 11), (ex, ey - 18), (ex + side * 28, ey - 9)], 2.0))
        c = mix(c, (0.36, 0.25, 0.18), 0.85 * curve(x, y, [(ex - side * 34, ey - 25), (ex - side * 12, ey - 34), (ex + side * 10, ey - 36), (ex + side * 36, ey - 26)], 4.6))
        c = mix(c, (0.24, 0.12, 0.10), 0.8 * spot(x, y, 251 + side * 11, 326, 6, 3.4))
    u = (x - 251) / 46.0
    if abs(u) < 1.0:
        top = 366 - 11 * (1 - u * u) ** 0.8 + 3.5 * math.exp(-(u * 7) ** 2)
        low = 366 + 14 * (1 - u * u) ** 0.8
        if top < y < low:
            c = mix((0.58, 0.29, 0.27), (0.70, 0.39, 0.35), step(366, 376, y))
            c = mix(c, (0.80, 0.52, 0.47), 0.5 * spot(x, y, 246, 374, 15, 3))
    return mix(c, (0.27, 0.12, 0.11), 0.85 * curve(x, y, [(204, 368), (228, 365.5), (251, 367), (274, 365.5), (298, 368)], 1.8))


def cells(pace, dice):
    wide = SIZE // pace + 3
    return wide, [((i % wide - 1 + dice.random()) * pace, (i // wide - 1 + dice.random()) * pace, dice.uniform(-0.045, 0.045)) for i in range(wide * wide)]


def owner(x, y, pace, grid):
    wide, all_cells = grid
    gx, gy = int(x // pace) + 1, int(y // pace) + 1
    best, found = 1e9, None
    for j in range(max(0, gy - 1), min(wide, gy + 2)):
        for i in range(max(0, gx - 1), min(wide, gx + 2)):
            one = all_cells[j * wide + i]
            d = (one[0] - x) ** 2 + ((one[1] - y) * 1.25) ** 2
            if d < best:
                best, found = d, one
    return found


def main(path):
    dice = random.Random(11)
    broad, fine = cells(15, dice), cells(7, dice)
    rows = bytearray()
    for y in range(SIZE):
        rows.append(0)
        for x in range(SIZE):
            near = max(spot(x, y, 184, 240, 48, 34), spot(x, y, 318, 240, 48, 34), spot(x, y, 251, 366, 62, 24), spot(x, y, 251, 318, 34, 22))
            sx, sy, tone = owner(x, y, 7, fine) if near > 0.3 else owner(x, y, 15, broad)
            c = colour(sx, sy)
            c = tuple(v * (1 + tone) for v in c)
            c = features(x, y, c)
            rows += bytes(max(0, min(255, round(v * 255))) for v in c)

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    with open(path, "wb") as out:
        out.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b""))


main(sys.argv[1] if len(sys.argv) > 1 else "game/people/faces/lena.png")
