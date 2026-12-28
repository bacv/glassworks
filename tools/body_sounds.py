import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np
from kokoro_onnx import Kokoro
from scipy import signal

OUT = Path(sys.argv[1])
SR = 44100
rng = np.random.default_rng(77)
kokoro = Kokoro(sys.argv[2], sys.argv[3])


def band(x, lo, hi, order=2):
    return signal.sosfilt(signal.butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def room(x, tail, wet):
    t = np.arange(int(tail * SR)) / SR
    ir = band(rng.standard_normal(len(t)) * np.exp(-t * 6.5 / tail), 250, 7000)
    ir /= np.sqrt((ir ** 2).sum())
    out = np.concatenate([x, np.zeros(len(t) - 1)])
    return out + wet * signal.fftconvolve(x, ir)[:len(out)]


def save(name, x, peak):
    x = x / np.abs(x).max() * peak
    with tempfile.NamedTemporaryFile(suffix=".wav") as file:
        with wave.open(file.name, "wb") as out:
            out.setnchannels(1)
            out.setsampwidth(2)
            out.setframerate(SR)
            out.writeframes((x * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", file.name, "-c:a", "libvorbis", "-q:a", "4", OUT / f"{name}.ogg"], check=True)


def lips():
    first = np.linspace(1500, 2350, int(0.20 * SR)) ** 1.0
    second = np.concatenate([np.linspace(1700, 2700, int(0.13 * SR)), np.linspace(2700, 1500, int(0.27 * SR))])
    out = []
    for f in [first, second]:
        n = len(f)
        t = np.arange(n) / SR
        shake = 1 + 0.008 * np.sin(2 * np.pi * 7 * t)
        phase = 2 * np.pi * np.cumsum(f * shake) / SR
        env = np.minimum(1, np.minimum(t / 0.02, (n / SR - t) / 0.05))
        air = band(rng.standard_normal(n), 1400, 5200) * 0.10
        out += [(np.sin(phase) + 0.08 * np.sin(2 * phase) + air) * env, np.zeros(int(0.06 * SR))]
    return room(np.concatenate(out), 0.5, 0.25)


def clap():
    out = np.zeros(int(1.7 * SR))
    at = 0.0
    for _ in range(7):
        n = int(0.09 * SR)
        t = np.arange(n) / SR
        hit = band(rng.standard_normal(n), 700, 3800) * np.exp(-t * 75)
        hit += band(rng.standard_normal(n), 250, 900) * np.exp(-t * 50) * 0.5
        i = int(at * SR)
        out[i:i + n] += hit * rng.uniform(0.7, 1.0)
        at += rng.uniform(0.19, 0.23)
    return room(out, 0.35, 0.3)


def plunge():
    n = int(1.5 * SR)
    t = np.arange(n) / SR
    out = band(rng.standard_normal(n), 180, 2600) * np.minimum(t / 0.02, 1) * np.exp(-t * 4.5)
    out += band(rng.standard_normal(n), 60, 260) * np.exp(-t * 8) * 2.2
    for _ in range(26):
        at, size, f = rng.uniform(0.25, 1.2), rng.uniform(0.02, 0.07), rng.uniform(260, 900)
        k = int(size * SR)
        s = np.arange(k) / SR
        i = int(at * SR)
        out[i:i + k] += np.sin(2 * np.pi * (f + f * 2.0 * s / size) * s) * np.exp(-s * 45) * rng.uniform(0.1, 0.35)
    return room(out, 0.4, 0.2)


def horn():
    n = int(1.3 * SR)
    t = np.arange(n) / SR
    out = sum(np.sign(np.sin(2 * np.pi * f * t)) * a for f, a in [(311, 1.0), (370, 0.8), (466, 0.6)])
    out = band(out, 200, 3200) * np.minimum(1, np.minimum(t / 0.02, (n / SR - t) / 0.25))
    return room(out, 1.2, 0.35)


def tick():
    n = int(0.16 * SR)
    t = np.arange(n) / SR
    return np.sin(2 * np.pi * 880 * t) * np.exp(-t * 30)


def voice(who, text, speed, up):
    x, rate = kokoro.create(text, voice=who, speed=speed, lang="en-us")
    x = signal.resample_poly(np.asarray(x, float), SR, int(rate * up))
    x = np.tanh(x / np.abs(x).max() * 2.2)
    loud = np.flatnonzero(np.abs(x) > 0.02)
    return room(x[loud[0]:loud[-1]], 0.45, 0.22)


save("lips", lips(), 0.7)
save("clap", clap(), 0.75)
save("plunge", plunge(), 0.8)
save("horn", horn(), 0.65)
save("tick", tick(), 0.5)
for kind, who in [("m", "bm_george"), ("f", "af_heart")]:
    save(f"shout_{kind}", voice(who, "Hey! Over here!", 1.05, 1.06), 0.85)
    save(f"laugh_{kind}", voice(who, "Ha, ha, ha! Ha ha ha!", 1.25, 1.08), 0.8)
