import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

GAME = Path(__file__).resolve().parent.parent / "game"

picture = Image.open(sys.argv[1]).convert("RGB").resize((1280, 720), Image.LANCZOS)
a = np.asarray(picture).astype(float) / 255
y, x = np.mgrid[0:720, 0:1280]
a *= (0.80 - 0.45 * np.clip(np.hypot((x - 640) / 900, (y - 360) / 560), 0, 1) ** 2)[..., None]
picture = Image.fromarray((a * 255).astype(np.uint8)).convert("RGBA")
logo = Image.open(GAME / "logo.png").convert("RGBA")
logo = logo.resize((880, round(880 * logo.height / logo.width)), Image.LANCZOS)
place = ((1280 - logo.width) // 2, (720 - logo.height) // 2)
for blur, colour, strength in ((34, (255, 176, 92), 0.55), (9, (0, 0, 0), 0.8)):
    mask = Image.new("L", (1280, 720), 0)
    mask.paste(logo.getchannel("A"), place)
    mask = mask.filter(ImageFilter.GaussianBlur(blur)).point(lambda v, by=strength: int(v * by))
    picture.paste(Image.new("RGBA", picture.size, (*colour, 255)), (0, 0), mask)
picture.alpha_composite(logo, place)
picture.convert("RGB").save(GAME / "splash.png", optimize=True)
