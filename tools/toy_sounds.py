import subprocess
import sys
import wave
from pathlib import Path

import numpy as np
from scipy import signal

OUT = Path(sys.argv[1])
ONLY = set(sys.argv[2:])
SR = 44100
rng = np.random.default_rng(1138)


def seconds(n):
    return np.arange(int(n * SR)) / SR


def noise(n):
    return rng.standard_normal(int(n * SR))


def band(x, lo, hi, order=2):
    return signal.sosfilt(signal.butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def low(x, hi):
    return signal.sosfilt(signal.butter(2, hi, "low", fs=SR, output="sos"), x)


def add(out, at, x):
    i = int(at * SR)
    if i < len(out):
        out[i:i + len(x)] += x[:len(out) - i]


def tone(f, n, kind="sine"):
    f = np.broadcast_to(np.asarray(f, float), int(n * SR))
    p = np.cumsum(f) / SR
    if kind == "sine":
        return np.sin(2 * np.pi * p)
    if kind == "square":
        return low(np.sign(np.sin(2 * np.pi * p)), 6000)
    if kind == "triangle":
        return 2 * np.abs(2 * (p % 1) - 1) - 1
    return low(2 * (p % 1) - 1, 5000)


def pluck(n, attack, fade):
    t = seconds(n)
    return np.minimum(t / attack, 1) * np.exp(-t * fade)


def room(x, tail, wet):
    t = seconds(tail)
    ir = band(rng.standard_normal(len(t)) * np.exp(-t * 6.5 / tail), 250, 7000)
    ir /= np.sqrt((ir ** 2).sum())
    out = np.concatenate([x, np.zeros(len(t) - 1)])
    return out + wet * signal.fftconvolve(x, ir)[:len(out)]


def save(name, x, peak=0.75, loop=False):
    if ONLY and name not in ONLY:
        return
    x = np.asarray(x, float)
    if loop:
        n = int(0.05 * SR)
        x[:n] = x[:n] * np.linspace(0, 1, n) + x[-n:] * np.linspace(1, 0, n)
        x = x[:-n]
    else:
        n = min(len(x), int(0.03 * SR))
        x[-n:] *= np.linspace(1, 0, n)
    x *= peak / np.abs(x).max()
    path = OUT / f"{name}.wav"
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-c:a", "libvorbis", "-q:a", "4", OUT / f"{name}.ogg"], check=True)
    path.unlink()


def rod_hum():
    t = seconds(2.05)
    wave_ = sum(a * np.sin(2 * np.pi * f * t) for f, a in ((94, 1), (188, 0.6), (282, 0.35), (47, 0.5), (470, 0.1)))
    return wave_ * (1 + 0.12 * np.sin(2 * np.pi * 6 * t))


def rod_swing(up):
    n = 0.42
    t = seconds(n)
    bend = np.exp(-((t - 0.16) / 0.09) ** 2)
    f = 95 * (1 + (0.9 if up else 0.65) * bend)
    x = tone(f, n) + 0.6 * tone(2 * f, n) + 0.4 * tone(3.02 * f, n)
    return (x + 0.5 * band(noise(n), 300, 2200)) * (0.15 + bend) * np.minimum(1, (n - t) / 0.08)


def rod_clash():
    n = 0.8
    t = seconds(n)
    x = band(noise(n), 700, 9000) * np.exp(-t * 9) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 57 * t)))
    x += 0.8 * tone(190 + 260 * np.exp(-t * 18), n, "saw") * np.exp(-t * 7)
    return room(x, 0.7, 0.25)


def rod_on():
    n = 0.7
    t = seconds(n)
    f = 94 * (0.25 + 0.75 * np.minimum(1, t / 0.25))
    return (tone(f, n) + 0.5 * tone(2 * f, n) + band(noise(n), 900, 7000) * np.exp(-t * 12) * 1.2) * np.minimum(1, (n - t) / 0.3)


def beam():
    n = 3.2
    t = seconds(n)
    x = np.zeros(len(t))
    for i in range(26):
        f = rng.uniform(900, 4200)
        x += np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * (0.5 + 0.5 * np.sin(2 * np.pi * rng.uniform(3, 11) * t + i)) * rng.uniform(0.2, 1)
    x *= np.sin(np.pi * t / n) ** 1.5 * 0.12
    x += 0.8 * (tone(330 + 60 * np.sin(np.pi * t / n), n) + tone(495, n) * 0.6) * np.sin(np.pi * t / n) ** 2
    return room(x, 1.0, 0.3)


def purr():
    n = 1.7
    t = seconds(n)
    x = low(noise(n), 700) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 24 * t))) * 2
    x += 0.6 * tone(620 + 240 * np.sin(2 * np.pi * 1.4 * t), n) * (0.5 + 0.5 * np.sin(2 * np.pi * 17 * t))
    return x * np.sin(np.pi * t / n)


def coo():
    out = np.zeros(int(5.2 * SR))
    for at, f, g in ((0.3, 285, 0.9), (0.75, 330, 1.0), (1.15, 300, 0.7), (3.0, 255, 0.6), (3.4, 300, 0.7), (3.8, 270, 0.5)):
        n = 0.42
        t = seconds(n)
        rough = 0.65 + 0.35 * np.sin(2 * np.pi * 26 * t)
        add(out, at, tone(f + 45 * np.sin(np.pi * t / n), n) * np.sin(np.pi * t / n) ** 0.8 * rough * g)
    return out + 0.0004 * noise(5.2)


def seeds():
    out = np.zeros(int(0.9 * SR))
    for _ in range(120):
        add(out, abs(rng.normal(0.18, 0.2)) % 0.85, band(noise(0.008), 2500, 9000) * rng.uniform(0.1, 0.7))
    return out


def squeak():
    n = 0.3
    t = seconds(n)
    return tone(900 + 700 * np.sin(np.pi * t / n), n, "triangle") * np.sin(np.pi * t / n)


def keys():
    out = np.zeros(int(1.3 * SR))
    at = 0.0
    while at < 1.1:
        add(out, at, band(noise(0.03), 1200, 7000) * np.exp(-seconds(0.03) * 180) * rng.uniform(0.5, 1))
        add(out, at, tone(190, 0.03) * np.exp(-seconds(0.03) * 120) * 0.6)
        at += rng.uniform(0.05, 0.13)
    return out


def grind():
    n = 2.4
    t = seconds(n)
    x = band(noise(n), 60, 900) * (0.6 + 0.4 * low(noise(n), 14) * 12)
    x = x * np.minimum(1, t / 0.15) * np.minimum(1, (n - t) / 0.3)
    end = np.concatenate([x, np.zeros(int(0.5 * SR))])
    add(end, n - 0.05, tone(62, 0.4) * np.exp(-seconds(0.4) * 14) * 3)
    return room(end, 1.3, 0.3)


def lever():
    out = np.zeros(int(0.5 * SR))
    for at, f in ((0, 420), (0.11, 260)):
        add(out, at, band(noise(0.05), 800, 6000) * np.exp(-seconds(0.05) * 90))
        add(out, at, tone(f, 0.2) * np.exp(-seconds(0.2) * 35))
    return out


def hatch():
    out = np.zeros(int(1.4 * SR))
    t = seconds(0.9)
    add(out, 0, tone(310 + 90 * np.sin(2 * np.pi * 2.3 * t) + 25 * low(noise(0.9), 30) * 10, 0.9, "saw") * np.sin(np.pi * t / 0.9) * 0.35)
    for f in (118, 233, 391, 640):
        add(out, 0.85, tone(f, 0.5) * np.exp(-seconds(0.5) * 9) * 0.8)
    add(out, 0.85, band(noise(0.1), 200, 5000) * np.exp(-seconds(0.1) * 40) * 1.6)
    return room(out, 1.4, 0.3)


def chime(notes, gap, fade):
    out = np.zeros(int((gap * len(notes) + 1.6) * SR))
    for i, f in enumerate(notes):
        for k, m in enumerate((1, 2.76, 5.4)):
            add(out, i * gap, tone(f * m, 1.5) * pluck(1.5, 0.002, fade * (1 + k)) / (1 + 2 * k))
    return room(out, 1.2, 0.3)


def blip(f, to, n, kind="square"):
    t = seconds(n)
    return tone(f + (to - f) * t / n, n, kind) * np.minimum(1, (n - t) / 0.02) * np.minimum(1, t / 0.003)


def booth():
    out = np.zeros(int(7.0 * SR))
    for i in range(4):
        t = seconds(1.5)
        up = np.sin(np.pi * t / 1.5)
        scrape = band(noise(1.5), 240, 1500) * (0.55 + 0.45 * np.sin(2 * np.pi * (34 + 12 * up) * t)) * up ** 1.4
        whine = tone(150 + 190 * up, 1.5, "saw") * up ** 2 * 0.35
        add(out, i * 1.6, (scrape + whine) * (1 - 0.2 * i))
    return room(out, 1.4, 0.35)


def ball():
    t = seconds(0.35)
    return tone(90 + 160 * np.exp(-t * 45), 0.35) * np.exp(-t * 16) + band(noise(0.35), 500, 3500) * np.exp(-t * 70) * 0.7


def whistle():
    n = 3.4
    t = seconds(n)
    lift = np.minimum(1, t / 0.35) * np.minimum(1, (n - t) / 0.7)
    x = sum(tone(f * (0.86 + 0.14 * lift), n) * a for f, a in ((440, 1), (554, 0.8), (660, 0.7), (881, 0.3)))
    x += band(noise(n), 700, 6000) * 0.9
    return room(x * lift, 2.2, 0.35)


def phone():
    out = np.zeros(int(3.0 * SR))
    for start in (0.0, 0.62):
        t = seconds(0.42)
        x = (tone(1180, 0.42) + tone(1490, 0.42) * 0.8 + tone(2950, 0.42) * 0.3) * (0.55 + 0.45 * np.sign(np.sin(2 * np.pi * 21 * t)))
        add(out, start, x * np.minimum(1, (0.42 - t) / 0.03))
    return out


def cart():
    n = 2.45
    t = seconds(n)
    x = low(noise(n), 260) * 2.2 + band(noise(n), 1400, 4200) * 0.10 * (0.6 + 0.4 * np.sin(2 * np.pi * 3.3 * t))
    x += 0.25 * tone(74 + 3 * np.sin(2 * np.pi * 1.25 * t), n, "saw")
    for k in range(4):
        for off in (0.0, 0.11):
            add(x, k * 0.6 + off + 0.1, (band(noise(0.06), 300, 2600) * 2.4 + tone(210, 0.06)) * np.exp(-seconds(0.06) * 60))
    return x


def crystal():
    out = np.zeros(int(3.2 * SR))
    for k, m in enumerate((1.0, 2.0, 2.99, 4.21, 5.43)):
        for beat in (0.0, 1.1):
            add(out, 0, tone(523.25 * m + beat, 3.0) * pluck(3.0, 0.004, 1.3 + 0.9 * k) / (1 + 1.3 * k))
    return room(out, 2.0, 0.35)


def answer():
    out = np.zeros(int(7.5 * SR))
    for i, (f, n) in enumerate(((146.83, 0.45), (164.81, 0.45), (130.81, 0.45), (65.41, 0.6), (98.0, 1.9))):
        at = sum((0.45, 0.45, 0.45, 0.6, 1.9)[:i])
        for m, a in ((1, 1.0), (2, 0.55), (3, 0.3), (0.5, 0.6)):
            add(out, at, tone(f * m, n + 0.2, "triangle") * np.minimum(1, seconds(n + 0.2) / 0.03) * np.minimum(1, (n + 0.2 - seconds(n + 0.2)) / 0.15) * a)
    return room(out, 2.4, 0.4)


def rocket():
    n = 1.0
    t = seconds(n)
    return (band(noise(n), 900, 7000) * 0.7 + tone(700 + 1500 * t, n) * 0.35) * np.minimum(1, t / 0.03) * (1 - t) ** 0.7


def boom():
    n = 2.6
    t = seconds(n)
    x = tone(38 + 90 * np.exp(-t * 16), n) * np.exp(-t * 4.5) * 1.8 + low(noise(n), 900) * np.exp(-t * 6) * 2.0
    for _ in range(90):
        add(x, 0.25 + rng.exponential(0.4), band(noise(0.012), 2500, 11000) * rng.uniform(0.1, 0.6))
    return room(x, 2.6, 0.4)


NOTE = {n: 440.0 * 2 ** ((i - 9) / 12) for i, n in enumerate(("c", "cs", "d", "ds", "e", "f", "fs", "g", "gs", "a", "as", "b"))}


def hz(name):
    return NOTE[name[:-1]] * 2.0 ** (int(name[-1]) - 4)


def drums(out, beat, bars, kick, snare, hat):
    for b in range(bars):
        for s in range(16):
            at = (b * 4 + s / 4) * beat
            if kick[s] == "x":
                add(out, at, tone(45 + 110 * np.exp(-seconds(0.22) * 32), 0.22) * np.exp(-seconds(0.22) * 13) * 1.3)
            if snare[s] == "x":
                add(out, at, band(noise(0.16), 900, 7000) * np.exp(-seconds(0.16) * 24) * 0.6)
            if hat[s] == "x":
                add(out, at, band(noise(0.04), 6000, 14000) * np.exp(-seconds(0.04) * 90) * 0.3)


def voice(out, beat, line, kind, fade, level):
    at = 0.0
    for part in line.split():
        name, length = part.split("/")
        n = float(length) * beat
        if name != "-":
            for one in name.split("+"):
                add(out, at, tone(hz(one), n, kind) * pluck(n, 0.006, fade) * level)
        at += n


def tune_walk():
    beat = 60 / 112
    out = np.zeros(int(32 * beat * SR))
    drums(out, beat, 8, "x...x...x...x...", "....x.......x..x", "..x...x...x...x.")
    bass = "a2/1 a2/.5 c3/.5 e3/1 g3/1 f2/1 f2/.5 a2/.5 c3/1 e3/1 d2/1 d3/.5 f3/.5 a2/1 c3/1 e2/1 e3/.5 gs2/.5 b2/1 d3/1 "
    voice(out, beat, bass * 2, "triangle", 3.0, 0.7)
    keys_ = "-/.5 a4+c5+e5/.5 -/1 -/.5 a4+c5+e5/.5 -/1 -/.5 f4+a4+c5/.5 -/1 -/.5 f4+a4+c5/.5 -/1 -/.5 d4+f4+a4/.5 -/1 -/.5 d4+f4+a4/.5 -/1 -/.5 e4+gs4+b4/.5 -/1 -/.5 e4+gs4+b4/.5 -/1 "
    voice(out, beat, keys_ * 2, "saw", 7.0, 0.22)
    lead = "e5/1.5 d5/.5 c5/1 a4/1 c5/1.5 a4/.5 f4/2 a4/1 d5/1 f5/1 e5/.5 d5/.5 b4/1.5 c5/.5 b4/1 gs4/1 a4/3 e4/1 f4/1 a4/1 c5/2 f5/1 e5/1 d5/1 a4/1 b4/2 e5/2 "
    voice(out, beat, lead, "square", 1.6, 0.18)
    return out


def tune_night():
    beat = 60 / 84
    out = np.zeros(int(32 * beat * SR))
    drums(out, beat, 8, "x.....x.x.......", "....x.......x...", "x.x.x.x.x.x.x.x.")
    voice(out, beat, "d2/2.5 d3/.5 a2/1 as1/2.5 as2/.5 f2/1 g2/2.5 g2/.5 d3/1 a2/2.5 a2/.5 cs3/1 " * 2, "sine", 1.0, 0.9)
    voice(out, beat, "d4+f4+a4+c5/4 as3+d4+f4+a4/4 g3+as3+d4+f4/4 a3+cs4+e4+g4/4 " * 2, "triangle", 0.55, 0.3)
    voice(out, beat, "-/2 a5/.5 f5/.5 d5/1 -/1 c5/.5 d5/1.5 f5/1 -/1.5 as4/.5 d5/1 g5/1 e5/3 -/1 d5/1 f5/1 a5/1.5 c6/.5 as5/2 a5/1 f5/1 g5/1 f5/.5 d5/.5 as4/2 cs5/3 -/1 ", "sine", 1.4, 0.3)
    out += low(noise(len(out) / SR + 1)[:len(out)], 3000) * 0.012
    return out


def tune_rave():
    beat = 60 / 132
    out = np.zeros(int(32 * beat * SR))
    drums(out, beat, 8, "x...x...x...x...", "....x.......x...", "..x...x...x...xx")
    voice(out, beat, ("e2/.25 e2/.25 e3/.25 e2/.25 " * 4 + "g2/.25 g2/.25 g3/.25 g2/.25 " * 4 + "d2/.25 d2/.25 d3/.25 d2/.25 " * 4 + "a2/.25 a2/.25 a3/.25 b2/.25 " * 4) * 2, "saw", 9.0, 0.5)
    arp = "e5/.25 g5/.25 b5/.25 g5/.25 " * 4 + "d5/.25 g5/.25 b5/.25 g5/.25 " * 4 + "d5/.25 fs5/.25 a5/.25 fs5/.25 " * 4 + "c5/.25 e5/.25 a5/.25 e5/.25 " * 4
    voice(out, beat, arp * 2, "square", 9.0, 0.22)
    return out



def splash():
    out = np.zeros(int(0.6 * SR))
    add(out, 0, band(noise(0.35), 350, 3200) * pluck(0.35, 0.012, 16) * 0.5)
    add(out, 0.05, band(noise(0.4), 1200, 7500) * pluck(0.4, 0.03, 14) * 0.25)
    for _ in range(9):
        n = rng.uniform(0.02, 0.06)
        f = rng.uniform(450, 1500)
        add(out, rng.uniform(0.02, 0.32), tone(np.linspace(f, f * 1.7, int(n * SR)), n) * pluck(n, 0.004, 50) * rng.uniform(0.1, 0.35))
    return room(out, 0.5, 0.35)


save("rod_hum", rod_hum(), 0.6, True)
save("rod_swing0", rod_swing(True))
save("rod_swing1", rod_swing(False))
save("rod_clash", rod_clash(), 0.8)
save("rod_on", rod_on(), 0.7)
save("beam", beam(), 0.7)
save("purr", purr(), 0.6)
save("squeak", squeak(), 0.5)
save("keys", keys(), 0.55)
save("grind", grind(), 0.8)
save("lever", lever(), 0.6)
save("hatch", hatch(), 0.75)
save("animal", chime([1047, 1319, 1568, 2093], 0.09, 3.0), 0.6)
save("blip_wall", blip(420, 420, 0.05), 0.35)
save("blip_brick", blip(760, 1250, 0.07), 0.35)
save("blip_lost", blip(420, 90, 0.5), 0.4)
save("coin", np.concatenate([blip(988, 988, 0.08), blip(1319, 1319, 0.35)]), 0.4)
save("booth", booth(), 0.75)
save("ball", ball(), 0.75)
save("whistle", whistle(), 0.75)
save("phone", phone(), 0.6)
save("tune0", tune_walk(), 0.6, True)
save("tune1", tune_night(), 0.6, True)
save("tune2", tune_rave(), 0.6, True)
save("cart", cart(), 0.7, True)
save("crystal", crystal(), 0.6)
save("answer", answer(), 0.75)
save("rocket", rocket(), 0.5)
save("boom", boom(), 0.85)
save("coo", coo(), 0.4, True)
save("seeds", seeds(), 0.5)
for i in range(4):
    save(f"splash{i}", splash(), 0.5)
