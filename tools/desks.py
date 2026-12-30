import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(__file__).resolve().parent.parent / "game/textures/screens"
MONO, SANS = sys.argv[1:3]
W, H = 512, 320


def font(path, size):
    return ImageFont.truetype(path, size)


def code(name, title, lines):
    img = Image.new("RGB", (W, H), "#15171b")
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, W, 26), fill="#24272d")
    d.text((12, 5), title, font=font(SANS, 14), fill="#a8adb5")
    for i, (tone, text) in enumerate(lines):
        y = 36 + i * 27
        if text[:1] in "+-" and text:
            d.rectangle((0, y - 2, W, y + 23), fill="#17351f" if text[0] == "+" else "#45191b")
        d.text((12, y), text, font=font(MONO, 17), fill=tone)
    img.save(OUT / f"{name}.png", optimize=True)


PALE, RED, GREEN, WARM, DIM = "#dfe2e6", "#ff8f86", "#8fe0a0", "#ffb36b", "#80868f"

for n in range(2):
    code(f"diff{n}", "PR: small fix, trust me", [
        (DIM, "@@ queue.rs @@"),
        (RED, "- let q = unbounded();"),
        (GREEN, "+ let q = bounded(LIMIT);"),
        (WARM, "  > why this number?"),
        (WARM, "  > where is the test?"),
        (GREEN, "+ // because"),
        (WARM, "  > no"),
        (PALE, "  CHANGES REQUESTED" + (" _" if n else "")),
        (DIM, "  3 comments, 0 approvals"),
    ])
    code(f"nits{n}", "PRs waiting for me", [
        (PALE, "#1  fix the fix          nit"),
        (PALE, "#2  tiny change     +4096 -3"),
        (PALE, "#3  no test, sorry       hm"),
        (PALE, "#4  not published yet     3"),
        (PALE, "#5  works for me         no"),
        (DIM, ""),
        (GREEN, "approved this year: 1"),
        (WARM, "regression tests away: 1" + (" _" if n else "")),
    ])
    code(f"sql{n}", "logos sql", [
        (WARM, "sql> SELECT name, seen"),
        (WARM, "     FROM visitors;"),
        (DIM, " name      | seen"),
        (PALE, " Lena      | 41"),
        (PALE, " Bagira    | yes"),
        (PALE, " you       | now"),
        (GREEN, "3 rows, same on every node"),
        (DIM, ""),
        (WARM, "sql> " + ("_" if n else "")),
    ])
    code(f"types{n}", "cargo check", [
        (RED, "error: mismatched types"),
        (PALE, "  expected `NonZero<u64>`"),
        (PALE, "     found `optimism`"),
        (DIM, ""),
        (RED, "error: `+` is not allowed"),
        (GREEN, "  help: use checked_add"),
        (DIM, ""),
        (WARM, "2 errors. lovely." + (" _" if n else "")),
    ])

big = 2
img = Image.new("RGB", (W * big, H * big))
px = img.load()
for y in range(H * big):
    t = min(y / (H * big * 0.72), 1.0)
    row = (int(52 + 118 * t), int(112 + 92 * t), int(206 + 34 * t))
    for x in range(W * big):
        px[x, y] = row
luck = random.Random(7)
clouds = Image.new("L", img.size, 0)
c = ImageDraw.Draw(clouds)
for cx, cy, wide in ((150, 60, 120), (300, 110, 170), (420, 50, 90), (60, 135, 80), (470, 140, 70)):
    for _ in range(46):
        a, r = luck.random() * math.tau, luck.random()
        x, y = cx + math.cos(a) * r * wide / 2, cy + math.sin(a) * r * wide / 9
        s = luck.uniform(5, 15) * (1.2 - r)
        c.ellipse([(x - 1.6 * s) * big, (y - s * 0.7) * big, (x + 1.6 * s) * big, (y + s * 0.7) * big], fill=luck.randint(110, 215))
img.paste(Image.new("RGB", img.size, "white"), mask=clouds.filter(ImageFilter.GaussianBlur(7 * big / 2)))


def hill(edge, near, far):
    d = ImageDraw.Draw(img)
    for x in range(W * big):
        top = int(edge(x / big) * big)
        for y in range(top, H * big):
            t = min((y - top) / (90 * big), 1.0)
            light = 1.0 + 0.10 * math.sin(x / big / 61.0 + y / big / 23.0) + luck.uniform(-0.05, 0.05)
            px[x, y] = tuple(max(0, min(255, int((far[k] + (near[k] - far[k]) * t) * light))) for k in range(3))
    return d


hill(lambda x: 214 - 20 * math.sin((x + 40) / 150), (70, 128, 38), (112, 164, 66))
hill(lambda x: 236 - 46 * math.exp(-((x - 350) / 190) ** 2) + 10 * math.sin(x / 120), (62, 134, 28), (126, 186, 58))
img = img.resize((W, H), Image.LANCZOS)
d = ImageDraw.Draw(img)
for y in range(26):
    t = abs(y - 6) / 20
    d.line((0, H - 26 + y, W, H - 26 + y), fill=(int(58 - 26 * t), int(122 - 34 * t), int(238 - 30 * t)))
d.rounded_rectangle((-12, H - 26, 86, H), 10, fill="#3c9a3a")
d.text((24, H - 24), "start", font=font(SANS, 19), fill="white", stroke_width=0)
for k, tone in enumerate(("#e8562f", "#7fc03a", "#3f8fe0", "#f2c230")):
    d.rectangle((6 + (k % 2) * 7, H - 20 + (k // 2) * 7, 11 + (k % 2) * 7, H - 15 + (k // 2) * 7), fill=tone)
d.rounded_rectangle((100, H - 23, 232, H - 3), 4, fill="#2f6fe0")
d.text((108, H - 21), "regression_test", font=font(SANS, 14), fill="white")
d.rectangle((W - 70, H - 26, W, H), fill="#1c94e4")
d.text((W - 58, H - 22), "03:14", font=font(SANS, 15), fill="white")
for k, (tone, label) in enumerate((("#d8d2b8", "My PRs"), ("#e9c65a", "Nits"), ("#c9ced6", "Bin (full)"))):
    y = 12 + k * 62
    d.rounded_rectangle((22, y, 52, y + 26), 4, fill=tone, outline="#5a6470")
    d.text((38, y + 38), label, font=font(SANS, 13), fill="white", anchor="mm", stroke_width=1, stroke_fill="#24456e")
img.save(OUT / "hill.png", optimize=True)
