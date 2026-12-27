import shutil
import subprocess
import sys
import time
from pathlib import Path

root = Path(sys.argv[1])
out = root / "out"
out.mkdir(exist_ok=True)
engine = next(root.glob("variants/*/game/Godot.app/Contents/MacOS/Godot"))
old = root / "assets/lidl/game/game.pck"
new = root / "new.pck"
data = Path.home() / "Library/Application Support/Godot/app_userdata/Glassworks"


def run(name, frames, extra=(), pack=new, engine_args=()):
    begun = time.time()
    lines = []
    process = subprocess.Popen([str(engine), "--main-pack", str(pack), "--audio-driver", "Dummy", "--resolution", "1280x720", "--quit-after", str(frames), "--verbose", *engine_args, "--", "--timing=1", *extra], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    for line in process.stdout:
        lines.append("%7.2f %s" % (time.time() - begun, line.rstrip()))
        if time.time() - begun > 240:
            process.kill()
    process.wait()
    took = time.time() - begun
    (out / (name + ".txt")).write_text("\n".join(lines))
    print("%-24s %4d frames %7.2f s exit %s" % (name, frames, took, process.returncode), flush=True)
    for line in lines:
        if "GLASSWORKS" in line:
            print("    " + line[:160], flush=True)


shaders = Path.home() / "Library/Caches"
mobile = ("--rendering-method", "mobile")


def clean():
    shutil.rmtree(data, ignore_errors=True)


clean()
run("old-cold", 60, ["--quality=high"], old)
run("old-warm", 60, ["--quality=high"], old)
clean()
run("new-cold", 60)
run("new-warm", 60)
run("new-warm-again", 60)
clean()
run("mobile-cold", 60, (), new, mobile)
run("mobile-warm", 60, (), new, mobile)
