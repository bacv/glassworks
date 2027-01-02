import colorsys
import hashlib
import json
import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FOLDER = ROOT / "app/src/qml/feats"
FONT = ROOT / "game/fonts/departure.otf"
INK = (26, 33, 24, 255)
SMALL = {"for", "the", "of", "at", "in", "on", "a", "to", "was"}
CAP = 40


def initials(name):
    words = re.findall(r"[a-z]+", name.lower())
    words = [w for w in words if w not in SMALL] or words
    return (words[0][0] + words[1][0] if len(words) > 1 else words[0][:2]).upper()


def shade(color, much):
    return tuple(int(c * much) for c in color) + (255,)


def tile(name, seed):
    digest = hashlib.sha256(seed.encode()).digest()
    face = tuple(int(c * 255) for c in colorsys.hsv_to_rgb(digest[0] / 256, 0.38, 0.62))
    im = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((2, 2, 125, 125), 20, (52, 58, 60, 255))
    d.rounded_rectangle((5, 5, 122, 122), 17, (18, 21, 23, 255))
    d.rounded_rectangle((13, 13, 114, 114), 7, face + (255,))
    d.rectangle((15, 15, 112, 19), shade(face, 0.86))
    size = next(s for s in range(11, 121, 11) if ImageFont.truetype(str(FONT), s).getbbox("H")[3] - ImageFont.truetype(str(FONT), s).getbbox("H")[1] >= CAP - 5)
    font = ImageFont.truetype(str(FONT), size)
    d.fontmode = "1"
    box = d.textbbox((0, 0), initials(name), font=font)
    d.text((64 - (box[0] + box[2]) / 2, 62 - (box[1] + box[3]) / 2), initials(name), INK, font)
    for i in range(8):
        on = digest[1] >> i & 1
        d.rectangle((26 + i * 10, 97, 32 + i * 10, 102), INK if on else shade(face, 0.87))
    return im


for feat in json.loads((ROOT / "module/rust-lib/core/src/feats.json").read_text())["feats"]:
    path = FOLDER / (feat["id"] + ".png")
    if not path.exists():
        tile(feat["name"], feat["id"]).save(path, optimize=True)
        print(path.name, initials(feat["name"]))
