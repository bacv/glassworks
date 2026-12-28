import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

GAME = Path(__file__).resolve().parent.parent / "game"
HAND = json.loads((GAME / "world/hand.json").read_text())


def curve(points, steps=8):
    if len(points) < 3:
        return points
    out = []
    for i in range(len(points) - 1):
        p0, p1, p2, p3 = (np.array(points[min(max(k, 0), len(points) - 1)]) for k in (i - 1, i, i + 1, i + 2))
        for k in range(steps):
            t = k / steps
            out.append(tuple(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)))
    return out + [points[-1]]


def letter(draw, text, x, y, unit, thick, fill):
    for ch in text:
        if ch == " ":
            x += 3.6 * unit
            continue
        for stroke in HAND[ch][1:]:
            run = []
            for word in stroke.split():
                run.append(tuple(float(v) for v in word.rstrip("*").split(",")))
                if word.endswith("*"):
                    line(draw, curve(run), x, y, unit, thick, fill)
                    run = [run[-1]]
            line(draw, curve(run), x, y, unit, thick, fill)
        x += (HAND[ch][0] + 1.5) * unit


def line(draw, points, x, y, unit, thick, fill):
    at = [(x + (px + py * 0.1) * unit, y - py * unit) for px, py in points]
    draw.line(at, fill=fill, width=int(thick), joint="curve")
    for px, py in at:
        r = thick / 2
        draw.ellipse((px - r, py - r, px + r, py + r), fill=fill)


def wide(text, unit):
    return sum(3.6 if ch == " " else HAND[ch][0] + 1.5 for ch in text) * unit


picture = Image.open(sys.argv[1]).convert("RGB").resize((1280, 720), Image.LANCZOS)
a = np.asarray(picture).astype(float) / 255
y, x = np.mgrid[0:720, 0:1280]
a *= (0.80 - 0.45 * np.clip(np.hypot((x - 640) / 900, (y - 330) / 560), 0, 1) ** 2)[..., None]
picture = Image.fromarray((a * 255).astype(np.uint8)).convert("RGBA")
logo = Image.open(GAME / "logo.png").convert("RGBA")
logo = logo.resize((880, round(880 * logo.height / logo.width)), Image.LANCZOS)
place = ((1280 - logo.width) // 2, 318)
for blur, colour, strength in ((34, (255, 176, 92), 0.55), (9, (0, 0, 0), 0.8)):
    mask = Image.new("L", (1280, 720), 0)
    mask.paste(logo.getchannel("A"), place)
    mask = mask.filter(ImageFilter.GaussianBlur(blur)).point(lambda v, by=strength: int(v * by))
    picture.paste(Image.new("RGBA", picture.size, (*colour, 255)), (0, 0), mask)
picture.alpha_composite(logo, place)
for blur, shade in ((14, (0, 0, 0, 210)), (0, (240, 234, 218, 255))):
    layer = Image.new("RGBA", (2560, 1440), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    letter(draw, "lighting the furnace", (2560 - wide("lighting the furnace", 6)) / 2, 1318, 6, 8, shade)
    layer = layer.resize((1280, 720), Image.LANCZOS)
    picture.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur)) if blur else layer)
picture.convert("RGB").save(GAME / "splash.png", optimize=True)
