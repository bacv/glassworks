import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
KEPT = 960

picture = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(float)
green = picture[..., 1] - picture[..., [0, 2]].max(axis=2)
ground = np.median(picture[:40].reshape(-1, 3), axis=0)
full = ground[1] - max(ground[0], ground[2])
alike = np.abs(picture - ground).max(axis=2) < 45
sure, count = ndimage.label(alike & (green > full * 0.6))
sizes = ndimage.sum_labels(np.ones_like(sure), sure, range(1, count + 1))
empty = np.isin(sure, [i + 1 for i, size in enumerate(sizes) if size > 150])
edge = ndimage.binary_dilation(empty, iterations=6)
alpha = np.where(edge, 1 - np.clip(green / full, 0, 1), 1.0)
alpha[empty] = 0
alpha = np.where(alpha < 0.06, 0, np.where(alpha > 0.94, 1, alpha))
parts, count = ndimage.label(alpha > 0)
sizes = ndimage.sum_labels(np.ones_like(parts), parts, range(1, count + 1))
alpha[parts != 1 + int(np.argmax(sizes))] = 0
solid = np.maximum(alpha, 0.06)[..., None]
clean = np.where(edge[..., None], (picture - (1 - alpha[..., None]) * ground) / solid, picture)
spill = np.maximum(clean[..., 0], clean[..., 2])
clean[..., 1] = np.where(edge, np.minimum(clean[..., 1], spill), clean[..., 1])
out = np.dstack([np.clip(clean, 0, 255), alpha * 255])
out[alpha == 0] = 0
rows, cols = np.where(alpha > 0)
logo = Image.fromarray(out.round().astype(np.uint8), "RGBA")
logo = logo.crop((cols.min() - 4, rows.min() - 4, cols.max() + 5, rows.max() + 5))
print("full size", logo.size, "stray parts removed", count - 1)
if len(sys.argv) > 2:
    logo.save(sys.argv[2])
small = logo.convert("RGBa").resize((KEPT, round(KEPT * logo.height / logo.width)), Image.LANCZOS).convert("RGBA")
for place in ("game/logo.png", "app/src/qml/logo.png"):
    small.save(ROOT / place, optimize=True)
print("kept", small.size, (ROOT / "game/logo.png").stat().st_size)
