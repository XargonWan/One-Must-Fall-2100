"""Nova fin fan + horn measurement: sprite vs model (same projection as har_chan_metric.py).

    uv run -q --no-project --with numpy --with pillow python tools/comparison/nova_fin_measure.py [views=0,3,5,10]

Region = frame rows 0-14 (shoulder plate starts ~row 13), split in the fan (|col-axis| > 10) and the head zone.
Prints silhouette pixel area of the fan region (sprite vs model, whole and split by model part: fin / horn / other)
and the row widths (outermost span per row) of the region.
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_chan_metric as H  # noqa: E402

R0, R1, DX = 0, 15, 10


def stats(views):
    ax, D = H.load("nova")
    names = [p[0] for p in D["PARTS"]]
    src = H.ROOT / "reference/local/turntable/nova"
    out = {}
    for k in views:
        m, ref = H.ref_map(src, k)
        mod = H.render(D, ax, k)
        bp = H.render(D, ax, k, by_part=True)
        y0 = m["y"]
        cols = np.arange(320)[None, :]
        zone = np.zeros((200, 320), bool)
        zone[y0 + R0:y0 + R1, :] = True
        fan = zone & (np.abs(cols - ax) > DX)
        s_area = int(((ref > 0) & fan).sum())
        m_area = int(((mod > 0) & fan).sum())
        fin = int(sum(((bp == i + 1) & fan).sum() for i, n in enumerate(names) if n.startswith("fin")))
        horn = int(sum(((bp == i + 1) & fan).sum() for i, n in enumerate(names) if n.startswith("horn")))
        hz = zone & ~fan
        fz = fan & (np.arange(200)[:, None] < y0 + 13)  # fin fan proper: rows 0-12 (plate starts row 13)
        sp, mp = int(((ref == 1) & fz).sum()), int(((mod == 1) & fz).sum())
        sh_, mh = int(((ref > 0) & fz).sum()), int(((mod > 0) & fz).sum())
        print(f"view {k}: FIN FAN rows 0-12 |dx|>{DX}: P-px sprite {sp} model {mp} ({100.0 * mp / max(sp, 1):.0f}%), "
              f"any-px sprite {sh_} model {mh} ({100.0 * mh / max(sh_, 1):.0f}%)")
        hz_ = (np.abs(cols - ax) > 6.5) & (np.abs(cols - ax) <= DX) & (np.arange(200)[:, None] >= y0) & (np.arange(200)[:, None] < y0 + 7)
        hs, hm = int(((ref > 0) & hz_).sum()), int(((mod > 0) & hz_).sum())
        print(f"view {k}: HORN zone rows 0-6 6.5<|dx|<=10: px sprite {hs} model {hm} ({100.0 * hm / max(hs, 1):.0f}%)")
        rows = []
        for r in range(y0 + R0, y0 + R1):
            def span(a):
                c = np.nonzero(a[r])[0]
                return (int(c.min()), int(c.max()), int((a[r] > 0).sum())) if len(c) else (0, 0, 0)
            rows.append((r - y0, span(ref > 0), span(mod > 0)))
        out[k] = dict(sprite=s_area, model=m_area, fin=fin, horn=horn, head_s=int(((ref > 0) & hz).sum()),
                      head_m=int(((mod > 0) & hz).sum()), rows=rows)
        print(f"view {k}: fan area sprite {s_area} model {m_area} ({100.0 * m_area / max(s_area, 1):.0f}%) "
              f"[model fin px {fin}, horn px {horn}]  head-zone sprite {out[k]['head_s']} model {out[k]['head_m']}")
        for r, s, mo in rows:
            print(f"   row {r:2d} sprite {s} model {mo}")
    return out


if __name__ == "__main__":
    stats([int(v) for v in sys.argv[1].split(",")] if len(sys.argv) > 1 else [0, 3, 5, 10])
