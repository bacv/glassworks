import base64
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game/textures/screens"
design, camp, chrome = (Path(a) for a in sys.argv[1:4])
theme = (design / "Theme/ColorPalette.qml").read_text()
dark = (design / "Theme/DarkTheme.qml").read_text()


def colour(name):
    key = re.search(rf"color {name}: colors\.(\w+)", dark).group(1)
    return re.search(rf"color {key}: *\"(#\w+)\"", theme).group(1)


C = {n: colour(n) for n in ("background", "backgroundSecondary", "backgroundTertiary", "backgroundElevated", "surface", "text", "textSecondary", "textTertiary", "primary", "success", "borderSecondary")}


def inline(path):
    kind = {".svg": "image/svg+xml", ".ttf": "font/ttf"}[path.suffix]
    return f"data:{kind};base64," + base64.b64encode(path.read_bytes()).decode()


def icon(name, tint, size=20):
    path = design / f"Icons/icons/{name}.svg"
    return f'<i style="width:{size}px;height:{size}px;background:{tint};-webkit-mask:url({inline(path)}) center/contain no-repeat"></i>'


def page(title, tabs, body, own, pill="ONLINE", tone="success"):
    side = "".join(f'<div class="s{" on" if i == own else ""}">{letter}</div>' for i, letter in enumerate(("St", "De", "Bc")))
    foot = "".join(f'<div class="s">{icon(n, C["textSecondary"])}</div>' for n in ("grid", "pages", "more"))
    head = "".join(f'<span class="{"t on" if i == 0 else "t"}">{t}</span>' for i, t in enumerate(tabs))
    fonts = "".join(f'@font-face{{font-family:P;font-weight:{w};src:url({inline(design / f"Theme/fonts/PublicSans-{n}.ttf")})}}' for w, n in ((400, "Regular"), (500, "Medium"), (700, "Bold")))
    lamp = inline(camp / "shell-common/Basecamp/Icons/logos-lambda.svg")
    return f"""<meta charset=utf-8><style>{fonts}
*{{box-sizing:border-box;margin:0}} i{{display:inline-block}}
body{{width:512px;height:320px;background:{C['background']};color:{C['text']};font:500 13px P;display:flex;padding:7px;gap:7px;overflow:hidden}}
.side{{width:44px;border-radius:12px;background:{C['backgroundSecondary']};display:flex;flex-direction:column;align-items:center;gap:7px;padding:10px 0}}
.side img{{width:15px;height:20px}} .s{{width:30px;height:30px;border-radius:8px;display:flex;align-items:center;justify-content:center;background:{C['backgroundElevated']};color:{C['textSecondary']};font-weight:700}}
.s.on{{background:{C['primary']};color:#1b1b1b}} .gap{{flex:1}}
.main{{flex:1;display:flex;flex-direction:column;gap:7px;min-width:0}} .tabs{{display:flex;gap:6px}}
.t{{padding:5px 11px;border-radius:8px;color:{C['textSecondary']};background:{C['backgroundSecondary']}}} .t.on{{color:{C['text']};border-bottom:2px solid {C['primary']}}}
h1{{font:700 21px P;display:flex;justify-content:space-between;align-items:center}} .pill{{font:700 11px P;color:{C['success']};border:1px solid {C['success']};border-radius:9px;padding:2px 9px}}
.row{{display:flex;gap:7px}} .card{{flex:1;background:{C['backgroundSecondary']};border-radius:10px;padding:8px 11px;min-width:0}} small{{display:block;color:{C['textTertiary']};font:500 11px P}} b{{font:700 19px P}}
.l{{display:flex;justify-content:space-between;padding:5px 0;border-bottom:1px solid {C['borderSecondary']};white-space:nowrap}} .l span:last-child{{color:{C['textSecondary']}}} .new{{color:{C['primary']}}}
.bar{{height:9px;border-radius:5px;background:{C['backgroundElevated']};margin-top:6px}} .bar div{{height:9px;border-radius:5px;background:{C['primary']}}}
</style><div class=side><img src="{lamp}">{side}<div class=gap></div>{foot}</div><div class=main><div class=tabs>{head}</div><h1>{title}<span class=pill style="color:{C[tone]};border-color:{C[tone]}">{pill}</span></h1>{body}</div>"""


def cards(*all):
    return '<div class=row>' + "".join(f"<div class=card><small>{a}</small><b>{b}</b></div>" for a, b in all) + "</div>"


def rows(title, all):
    return f'<div class=card><small>{title}</small>' + "".join(f'<div class="l{" new" if i == 0 else ""}"><span>{a}</span><span>{b}</span></div>' for i, (a, b) in enumerate(all)) + "</div>"


FILES = [("recipe-book.pdf", "4.1 MB"), ("night-shift.ogg", "18.6 MB"), ("floor-plan.png", "2.3 MB"), ("glass-1974.tar", "96 MB")]
TALK = [("/glassworks/1/chat", "Is anybody at the furnace?"), ("/glassworks/1/moves", "14 samples"), ("/glassworks/1/claims", "a claim was heard"), ("/glassworks/1/chat", "The power is back.")]


def storage(n):
    use = 61 + n
    gauge = f'<div class=card><small>Disk Utilization Rate</small><b>{use} %</b><div class=bar><div style="width:{use}%"></div></div></div>'
    return page("Logos Storage", ["Storage", "Settings"], cards(("PEERS", 12 + n % 2), ("Manifests", 128 + n)) + gauge + rows("Manifests", FILES[n:] [:3]), 0)


def delivery(n):
    turn = TALK[n:] + TALK[:n]
    return page("Logos Delivery", ["Delivery", "Event log"], cards(("Relay peers", 9 + n % 2), ("Messages", 2047 + 3 * n), ("Lost", 0)) + rows("Event log", turn[:4]), 1)


def chain(n):
    top = 48213 + n
    blocks = [(f"Block {top - i}", f"slot {6871040 + 21 * (n - i)} · {[3, 0, 1, 2, 5, 1][(top - i) % 6]} txs") for i in range(4)]
    return page("Blockchain Node", ["Node", "Explorer", "Wallet"], cards(("Height", f"{top:,}"), ("Peers", 24 + n % 2), ("Consensus", "Online")) + rows("Explorer", blocks), 2)


def waiting(n):
    tries = [(f"try {41 + n - i}", "base node: no answer") for i in range(4)]
    return page("Blockchain Node", ["Node", "Explorer", "Wallet"], cards(("Height", 0), ("Peers", 0), ("Mode", "Waiting")) + rows("Initial block download", tries), 2, "NO PEERS", "primary")


def syncing(n):
    top = 31877 + 412 * n
    use = 66 + n
    gauge = f'<div class=card><small>Initial block download</small><b>{use} %</b><div class=bar><div style="width:{use}%"></div></div></div>'
    return page("Blockchain Node", ["Node", "Explorer", "Wallet"], cards(("Height", f"{top:,}"), ("Peers", 1), ("Mode", "Bootstrapping")) + gauge + rows("Blocks", [(f"Block {top - i}", "checked") for i in range(2)]), 2, "SYNCING", "primary")


def code(name, lines):
    body = "".join(f'<div style="color:{tone}">{text or "&nbsp;"}</div>' for tone, text in lines)
    return face(f"body{{width:512px;height:320px;background:{C['background']};color:{C['text']};font:700 15px P;padding:12px 16px;line-height:23px;white-space:pre}}small{{color:{C['textTertiary']};font:700 12px P}}", f"<small>{name}</small>{body}")


LIGHT, WARM, DIM, GOOD = C["text"], C["primary"], C["textTertiary"], C["success"]


def rust(n):
    old = [(DIM, "// loop {"), (DIM, "//     if let Some(block) = node.poll() { check(block); }"), (DIM, "//     sleep(ONE_SECOND).await; // why"), (DIM, "// }")]
    new = [(WARM, "let mut blocks = node.blocks()"), (LIGHT, "    .map(check)"), (LIGHT, f"    .buffer_unordered({16 if n else 8});"), (LIGHT, ""), (WARM, "while let Some(block) = blocks.next().await {"), (LIGHT, "    chain.apply(block?)?;"), (WARM, "}")]
    return code("follow.rs", old + new)


def bindings(n):
    more = [(LIGHT, "$ train --from genesis --epochs 1"), (GOOD, "training loss    0.000"), (WARM, "validation loss  see other nodes"), (LIGHT, "sampling block 48214 from weights ..."), (WARM, "parent: hallucinated" if n else "parent: thinking ...")]
    return code("blockchain_module", [(LIGHT, "$ make module"), (WARM, "undefined symbol: free_cstring"), (LIGHT, "$ make module  # with feeling"), (WARM, "double free detected"), (LIGHT, "")] + more)


def badge():
    return face(f"body{{width:320px;height:320px;background:transparent;display:flex;align-items:center;justify-content:center}}div{{width:300px;height:300px;border-radius:150px;background:#101012;border:7px solid {C['primary']};display:flex;flex-direction:column;align-items:center;justify-content:center;gap:12px;color:#f2f0ea;font:700 30px P}}img{{height:140px}}", f'<div><img src="{inline(camp / "shell-common/Basecamp/Icons/logos-lambda.svg")}">UNSAFE</div>')


ROWS = [
    ["ESC", *"1234567890-=", ("BACK", 2)],
    [("TAB", 1.5), *"QWERTYUIOP[]", ("\\", 1.5)],
    [("CAPS", 1.75), *"ASDFGHJKL;'", ("ENTER", 2.25)],
    [("SHIFT", 2.25), *"ZXCVBNM,./", ("SHIFT", 2.75)],
    [("CTRL", 1.25), ("OPT", 1.25), ("ALT", 1.25), ("", 6.25), ("ALT", 1.25), ("OPT", 1.25), ("FN", 1.25), ("CTRL", 1.25)],
]


def face(style, body):
    return f"<meta charset=utf-8><style>@font-face{{font-family:P;font-weight:700;src:url({inline(design / 'Theme/fonts/PublicSans-Bold.ttf')})}}*{{margin:0;box-sizing:border-box}}{style}</style>{body}"


def legends():
    body = ""
    for row in ROWS:
        for one in row:
            text, wide = one if isinstance(one, tuple) else (one, 1)
            light = len(text) != 1 or wide > 1
            body += f'<b style="width:{wide * 48}px;color:{"#e8e6dc" if light else "#2b2a28"};font-size:{11 if light else 21}px">{text}</b>'
    return face("body{width:720px;height:240px;display:flex;flex-wrap:wrap;font:700 21px P;background:transparent}b{height:48px;display:flex;align-items:center;justify-content:center}", body)


def sticker():
    return face("body{width:320px;height:320px;background:transparent}", """<svg width=320 height=320 viewBox="0 0 320 320" fill=none stroke=#f2f0ea stroke-width=9>
<circle cx=160 cy=160 r=150 fill=#141414 stroke-width=6 /><path d="M50 160Q160 70 270 160Q160 250 50 160Z"/><circle cx=160 cy=160 r=36 /><circle cx=160 cy=160 r=13 fill=#f2f0ea />
<path id=a d="M40 160A120 120 0 0 1 280 160" stroke=none /><path id=b d="M20 160A140 140 0 0 0 300 160" stroke=none />
<g fill=#f2f0ea stroke=none font-family=P font-weight=700 font-size=33 text-anchor=middle><text><textPath href=#a startOffset=50%>RUN YOUR</textPath></text><text><textPath href=#b startOffset=50%>OWN NODE</textPath></text></g></svg>""")


JOBS = [(f"{name}{n}", make(n), 512, 320, 2) for name, make in (("storage", storage), ("delivery", delivery), ("blockchain", chain), ("wait", waiting), ("sync", syncing), ("rust", rust), ("bind", bindings)) for n in range(2)]
JOBS += [("keys", legends(), 720, 240, 1.5), ("sticker", sticker(), 320, 320, 1), ("lambda", badge(), 320, 320, 1)]
LEAST = {"lambda": 9000}
OUT.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory(dir=Path.home()) as work:
    for name, text, wide, high, scale in JOBS:
        html = Path(work) / "page.html"
        html.write_text(text)
        shot = OUT / f"{name}.png"
        for again in range(12):
            shot.unlink(missing_ok=True)
            subprocess.run([str(chrome), "--headless", "--no-sandbox", "--disable-gpu", "--hide-scrollbars", "--virtual-time-budget=4000", "--default-background-color=00000000", f"--force-device-scale-factor={scale}", f"--window-size={wide},{high}", f"--user-data-dir={work}/profile", f"--screenshot={shot}", html.as_uri()], capture_output=True)
            if shot.exists() and shot.stat().st_size > LEAST.get(name, 26000):
                break
        else:
            raise SystemExit(f"{name}: the lettering never came")
        print(shot.name, shot.stat().st_size)
