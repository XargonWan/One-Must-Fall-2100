"""Procedural lightning strike (sharp electric crack + short rolling thunder) for the OMF:2100 intro logo
and the menu logo flicker. Our own asset (CC0 by the OMF:2100 team).

    env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with numpy --with scipy python tools/audio/make_thunder_sfx.py
Writes assets/audio/sfx/thunder_strike.wav (~1.6 s) and zap_small.wav (~0.25 s), 22050 Hz mono 16-bit.
"""
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, lfilter

SR = 22050
OUT = Path(__file__).resolve().parents[2] / "assets/audio/sfx"


def band(x, lo, hi, order=2):
    b, a = butter(order, [lo / (SR / 2), hi / (SR / 2)], btype="band")
    return lfilter(b, a, x)


def crack(rng, dur):
    n = int(SR * dur)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    hiss = band(noise, 1800, 9000) * np.exp(-t * 18)
    pops = np.zeros(n)
    idx = rng.choice(n, size=int(dur * 1400), replace=False)
    pops[idx] = rng.uniform(-1, 1, idx.size) * 4 * np.exp(-t[idx] * 10)
    buzz = 0.3 * np.sign(np.sin(2 * np.pi * 120 * t)) * np.exp(-t * 14)
    return hiss + band(pops, 2500, 10000, 1) + buzz


def thunder(rng, dur):
    n = int(SR * dur)
    t = np.arange(n) / SR
    rumble = band(rng.standard_normal(n), 30, 220) * 6
    env = (1 - np.exp(-t * 25)) * np.exp(-t * 2.6)
    roll = 0.7 + 0.3 * np.sin(2 * np.pi * 3.1 * t + 1.0) * np.sin(2 * np.pi * 1.3 * t)
    return rumble * env * roll


def write(name, x):
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.9
    data = (x * 32767).astype("<i2").tobytes()
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


def main():
    rng = np.random.default_rng(2100)
    OUT.mkdir(parents=True, exist_ok=True)
    total = int(SR * 1.6)
    x = np.zeros(total)
    c = crack(rng, 0.45)
    x[: c.size] += c * 1.0
    th = thunder(rng, 1.5)
    x[int(SR * 0.05): int(SR * 0.05) + th.size] += th
    write("thunder_strike.wav", x)
    write("zap_small.wav", crack(rng, 0.25) * 0.6)


if __name__ == "__main__":
    main()

# Post-process applied to thunder_strike.wav (owner: louder):
# ffmpeg -af "acompressor=threshold=-24dB:ratio=6:attack=2:release=200:makeup=10dB,alimiter=limit=0.95" then
# "acompressor=threshold=-30dB:ratio=10:attack=1:release=300:makeup=16dB,alimiter=limit=0.97:level=false"
