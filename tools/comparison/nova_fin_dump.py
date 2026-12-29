"""Nova fin dump: P-channel masks rows 0-30 (sprite vs model), run extents per row and the fin 3D bounding box.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/nova_fin_dump.py [out_dir]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_chan_metric as H  # noqa: E402

VIEWS = [0, 3, 5, 10]
R = 31


def runs(row):
    c = np.nonzero(row)[0]
    if not len(c):
        return "-"
    out, s, p = [], c[0], c[0]
    for x in c[1:]:
        if x != p + 1:
            out.append((s, p)); s = x
        p = x
    out.append((s, p))
    return " ".join(f"{a}-{b}" for a, b in out)


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    ax, D = H.load("nova")
    src = H.ROOT / "reference/local/turntable/nova"
    fin = [np.asarray(v, float) for n, b, (V, F, C) in D["PARTS"] if n.startswith("fin") for v in V]
    fin = np.array(fin)
    print("fin 3D bbox (x depth, y lateral, z up) model units:", fin.min(0).round(2), fin.max(0).round(2))
    for k in VIEWS:
        m, ref = H.ref_map(src, k)
        mod = H.render(D, ax, k)
        y0 = m["y"]
        s = ref[y0:y0 + R] == 1
        d = mod[y0:y0 + R] == 1
        print(f"--- view {k} (frame y {y0}) sprite P-pixels {s[:15].sum()} model {d[:15].sum()}")
        for r in range(0, 15):
            print(f" r{r:2d} S {runs(s[r])}   | M {runs(d[r])}")
        if out:
            out.mkdir(parents=True, exist_ok=True)
            img = np.zeros((R, 320, 3), np.uint8)
            img[s & d] = (255, 255, 0); img[s & ~d] = (255, 60, 60); img[~s & d] = (60, 255, 60)
            Image.fromarray(img).resize((320 * 3, R * 3), Image.NEAREST).save(out / f"fin_dump_v{k}.png")


main()
