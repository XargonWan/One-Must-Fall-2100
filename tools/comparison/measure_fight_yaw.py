"""Measure the body yaw of the fight sprites against the MECHLAB.BK turntable.

    python3 tools/comparison/measure_fight_yaw.py [har ...] [--sheet out.png]

For every HAR the idle fight sprite (move 11 frame 0, channels json from sprite_ref.py) is compared
with the 20 turntable frames (18 deg steps, frame 0 = facing the camera). Both silhouettes are scaled to
the same height, bottom aligned and the best horizontal shift is searched; mirrored frames are tried too
(the fight sprite faces right). Score = IoU of the upper body (head..pelvis, where the arms of the idle
guard and the T-pose arms overlap least) plus the leg band, so the T-pose arms do not dominate.
Turntable angle a (deg) of the best frame -> fight yaw: 90 = pure side profile, 0 = frontal.
Output: one line per HAR + JSON summary on the last line. Needs reference/local (original data).
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HARS = ["jaguar", "shadow", "thorn", "pyros", "electra", "katana", "shredder", "flail", "gargoyle", "chronos", "nova"]
H = 96
CH = "--channels" in sys.argv


def mask(rows):
    return [[(0 if c == "." else c) for c in r] for r in rows]


def crop(m):
    ys = [y for y, r in enumerate(m) if any(r)]
    xs = [x for r in m for x, v in enumerate(r) if v]
    x0, x1 = min(xs), max(xs) + 1
    return [r[x0:x1] for r in m[ys[0]:ys[-1] + 1]]


def scale(m, h=H):
    sh, sw = len(m), len(m[0])
    w = max(1, round(sw * h / sh))
    return [[m[min(sh - 1, int(y * sh / h))][min(sw - 1, int(x * sw / w))] for x in range(w)] for y in range(h)]


def score(a, b, bands):
    """best-shift IoU of masks a, b (same height) over row bands [(y0, y1), ...]."""
    best = 0.0
    wa, wb = len(a[0]), len(b[0])
    for dx in range(-wb, wa + 1):
        inter = uni = 0
        for y0, y1 in bands:
            for y in range(y0, y1):
                ra, rb = a[y], b[y]
                ia = sum(1 for v in ra if v)
                ib = sum(1 for v in rb if v)
                ov = sum(1 for x in range(max(0, dx), min(wa, dx + wb)) if ra[x] and rb[x - dx] and (ra[x] == rb[x - dx] or not CH))
                inter += ov
                uni += ia + ib - ov
        best = max(best, inter / max(uni, 1))
    return best


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    hars = args or HARS
    out = {}
    for har in hars:
        hid = HARS.index(har)
        sp = json.loads((ROOT / f"reference/local/hars/{hid}/channels/m11_f00.json").read_text())["rows"]
        S = scale(crop(mask(sp)))
        src = ROOT / f"reference/local/turntable/{har}"
        frames = json.loads((src / "index.json").read_text())["frames"]
        bands = [(0, int(H * 0.45))]
        res = []
        for f in frames:
            k = f["frame"]
            T = scale(crop(mask(json.loads((src / f"f{k:02d}.json").read_text())["rows"])))
            Tm = [list(reversed(r)) for r in T]
            res.append((k, score(S, T, bands), score(S, Tm, bands), score(S, T, [(0, H)]), score(S, Tm, [(0, H)])))
        best = max(res, key=lambda r: max(r[1], r[2]))
        k, s, sm = best[0], best[1], best[2]
        mirrored = sm > s
        # turntable angle folded to 0..180 (front..back); fight sprites never show the back
        ang = (18 * k) % 360
        prof = " ".join(f"{18 * r[0]:3d}:{max(r[1], r[2]):.2f}{'m' if r[2] > r[1] else ' '}" for r in res)
        print(f"{har:9s} best frame {k:2d} ({ang:3d} deg{' mirrored' if mirrored else ''}) iou {max(s, sm):.3f} | {prof}")
        out[har] = {"frame": k, "turntable_deg": ang, "mirrored": mirrored, "iou": round(max(s, sm), 3),
                    "profile": [[18 * r[0], round(max(r[1], r[2]), 3), round(max(r[3], r[4]), 3)] for r in res]}
    print(json.dumps(out))


if __name__ == "__main__":
    main()
