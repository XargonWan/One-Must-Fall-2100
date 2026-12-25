#!/usr/bin/env python3
"""Workshop ambience clips: art_source/workshop/*.mp3 (owner's Pixabay drops) -> assets/audio/sfx/workshop/*.ogg
(mono 44.1 kHz OGG q6, trimmed, 8 ms fade in / 40 ms fade out, levelled: hits peak -4 dBFS, drills RMS ~ -19 dB
with a -4 dBFS limiter). Needs ffmpeg only. Run from the repo root."""
import re, subprocess, pathlib
SRC = pathlib.Path("art_source/workshop"); OUT = pathlib.Path("assets/audio/sfx/workshop")
F = {k: next(SRC.glob(v)) for k, v in {
    "m12": "floraphonic-metal-hit-12*", "m15": "floraphonic-metal-hit-15*", "bolt": "freesound*bolt-drop*",
    "sd": "freesound*screwdriver*", "hammer": "magiaz*", "drill": "voicebosch-drill*"}.items()}
# name, source, start, end, kind (hit = peak normalise, loop = rms normalise)
CLIPS = [
    ("metal_hit_12", "m12", 0.0, 1.17, "hit"), ("metal_hit_15", "m15", 0.0, 1.22, "hit"),
    ("bolt_drop", "bolt", 0.0, 1.7, "hit"),
    ("hammer_1", "hammer", 0.14, 0.62, "hit"), ("hammer_2", "hammer", 1.40, 1.82, "hit"),
    ("hammer_3", "hammer", 1.84, 2.45, "hit"), ("hammer_4", "hammer", 3.42, 3.82, "hit"),
    ("hammer_5", "hammer", 3.86, 4.50, "hit"),
    ("screwdriver_1", "sd", 12.80, 14.50, "loop"), ("screwdriver_2", "sd", 15.09, 16.25, "loop"),
    ("screwdriver_3", "sd", 21.00, 22.70, "loop"),
    ("screwdriver_5", "sd", 3.62, 4.52, "loop"),
    ("drill_1", "drill", 0.93, 2.80, "loop"), ("drill_2", "drill", 4.00, 5.60, "loop"),
    ("drill_3", "drill", 12.00, 14.00, "loop"), ("drill_4", "drill", 18.00, 19.80, "loop"),
    ("drill_5", "drill", 26.00, 28.00, "loop"), ("drill_6", "drill", 31.00, 32.60, "loop"),
]

def stat(src, ss, to):
    r = subprocess.run(["ffmpeg", "-nostats", "-ss", str(ss), "-to", str(to), "-i", str(src), "-af", "volumedetect",
                        "-f", "null", "-"], capture_output=True, text=True).stderr
    return (float(re.search(r"mean_volume: (-?[\d.]+)", r).group(1)), float(re.search(r"max_volume: (-?[\d.]+)", r).group(1)))

OUT.mkdir(parents=True, exist_ok=True)
for name, k, a, b, kind in CLIPS:
    mean, peak = stat(F[k], a, b)
    gain = (-4.0 - peak) if kind == "hit" else (-19.0 - mean)
    dur = b - a
    af = f"volume={gain:.2f}dB,afade=t=in:d=0.008,afade=t=out:st={dur - 0.04:.3f}:d=0.04,alimiter=limit=0.63:level=disabled"
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-ss", str(a), "-to", str(b), "-i", str(F[k]), "-af", af, "-ac", "1",
                    "-ar", "44100", "-c:a", "libvorbis", "-q:a", "6", str(OUT / f"{name}.ogg")], check=True)
    m2, p2 = stat(OUT / f"{name}.ogg", 0, 99)
    print(f"{name}: src {a:.2f}-{b:.2f}  gain {gain:+.1f} dB -> mean {m2} dB, peak {p2} dB")
