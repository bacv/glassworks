import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
rows = []
for line in (ROOT / "ASSETS.md").read_text().splitlines():
    cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
    if not line.startswith("|") or len(cells) < 3 or cells[0] in ("What", "---", "Poly Haven asset") or cells[2].startswith("made for this project"):
        continue
    what = re.sub(r"(, model)?( in)?,? `.*$", "", cells[0]) or cells[0].replace("`", "")
    where = re.sub(r",? (reduced|converted) by `[^`]*`", "", cells[1]).replace("`", "")
    if where.startswith("https://polyhaven.com/a/") and "CC0" not in cells[2]:
        cells[2] = "Poly Haven, CC0 1.0"
    row = [what[0].upper() + what[1:], f"{where}. {cells[2]}".replace("`", "")]
    if row not in rows:
        rows.append(row)
(ROOT / "game/world/credits.json").write_text(json.dumps(rows, ensure_ascii=False, indent=0) + "\n")
print(len(rows), "credits")
