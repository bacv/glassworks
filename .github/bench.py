import shutil
import subprocess
import sys
import time
from pathlib import Path

root = Path(sys.argv[1])
out = root / "out"
out.mkdir(exist_ok=True)
engine = next(root.glob("variants/*/game/Godot.app/Contents/MacOS/Godot"))
pack = root / "assets/lidl/game/game.pck"
data = Path.home() / "Library/Application Support/Godot/app_userdata/Glassworks"


def run(name, frames, extra=()):
    begun = time.time()
    lines = []
    process = subprocess.Popen([str(engine), "--main-pack", str(pack), "--audio-driver", "Dummy", "--resolution", "1280x720", "--quit-after", str(frames), "--verbose", "--", *extra], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    for line in process.stdout:
        lines.append("%7.2f %s" % (time.time() - begun, line.rstrip()))
        if time.time() - begun > 240:
            process.kill()
    process.wait()
    took = time.time() - begun
    (out / (name + ".txt")).write_text("\n".join(lines))
    print("%-24s %4d frames %7.2f s exit %s" % (name, frames, took, process.returncode), flush=True)
    for line in lines:
        if "GLASSWORKS" in line or "Metal " in line or "Vulkan " in line:
            print("    " + line[:160], flush=True)


for quality in ("high", "low"):
    shutil.rmtree(data, ignore_errors=True)
    run("cold-%s-1" % quality, 1, ["--quality=" + quality])
    shutil.rmtree(data, ignore_errors=True)
    run("cold-%s-60" % quality, 60, ["--quality=" + quality])
    run("warm-%s-1" % quality, 1, ["--quality=" + quality])
    run("warm-%s-60" % quality, 60, ["--quality=" + quality])
    run("warm-%s-400" % quality, 400, ["--quality=" + quality])
