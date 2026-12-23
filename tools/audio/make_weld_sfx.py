"""Procedural arc-welding crackle ("tzz tzz") for the tournament repair bay. Our own asset (CC0 by the
OMF:2100 team): band-passed noise bursts with random crackle pops and a 100 Hz mains buzz.

    env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with numpy --with scipy python tools/audio/make_weld_sfx.py
Writes assets/audio/sfx/weld_0.wav .. weld_3.wav (short variations, 22050 Hz mono 16-bit).
"""
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, lfilter

SR = 22050
OUT = Path(__file__).resolve().parents[2] / "assets/audio/sfx"


def burst(rng: np.random.Generator, dur: float) -> np.ndarray:
    n = int(SR * dur)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    b, a = butter(2, [2500 / (SR / 2), 7500 / (SR / 2)], btype="band")
    hiss = lfilter(b, a, noise)
    # crackle: sparse sharp pops with random amplitude
    pops = np.zeros(n)
    idx = rng.choice(n, size=int(dur * 900), replace=False)
    pops[idx] = rng.uniform(-1, 1, idx.size) * 3.0
    b2, a2 = butter(1, 4000 / (SR / 2), btype="high")
    pops = lfilter(b2, a2, pops)
    buzz = 0.25 * np.sign(np.sin(2 * np.pi * 100 * t)) * (0.6 + 0.4 * rng.random(n))
    flicker = 0.55 + 0.45 * np.abs(np.sin(2 * np.pi * rng.uniform(18, 30) * t + rng.random() * 6))
    sig = (hiss * 1.2 + pops + buzz * 0.5) * flicker
    env = np.minimum(1.0, t / 0.008) * np.minimum(1.0, (dur - t) / 0.04)
    return sig * env


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for k in range(4):
        rng = np.random.default_rng(1000 + k)
        parts = []
        for _ in range(2):  # "tzz ... tzz"
            parts.append(burst(rng, rng.uniform(0.16, 0.28)))
            parts.append(np.zeros(int(SR * rng.uniform(0.06, 0.12))))
        x = np.concatenate(parts)
        x = x / (np.abs(x).max() + 1e-9) * 0.8
        pcm = (x * 32767).astype(np.int16)
        with wave.open(str(OUT / f"weld_{k}.wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        print("wrote", OUT / f"weld_{k}.wav", round(len(x) / SR, 2), "s")


if __name__ == "__main__":
    main()
