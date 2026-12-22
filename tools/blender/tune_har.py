"""2D silhouette diagnostics and idle-shape tuning for a HAR parameter file (stdlib only).

    python3 tools/blender/tune_har.py <har> diff [move frame]   # ASCII overlay: '#' both, 's' sprite only, 'm' model only
    python3 tools/blender/tune_har.py <har> tune                # nudge joints (+-2 px) / section widths (+-35 %) / offsets
                                                                 # to raise idle IoU, rewrite tools/blender/hars/<har>.json
The tuner keeps the hand-measured design: bounded changes, 0.5 px rounding, report before/after.
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_model as hm  # noqa: E402


def diff(spec, ch, angles=None, off=(0, 0)):
    m = hm.raster(hm.posed_polys(spec, angles or {}, off), ch["x"], ch["y"], ch["w"], ch["h"])
    t = hm.sprite_mask(ch)
    print("    " + "".join(str(i % 10) for i in range(ch["w"])))
    for y, (a, b) in enumerate(zip(t, m)):
        print(f"{y:3d} " + "".join("#" if x and z else "s" if x else "m" if z else "." for x, z in zip(a, b)))
    print("IoU", round(hm.iou(t, m), 3))


def tune(har):
    path = hm.ROOT / f"tools/blender/hars/{har}.json"
    raw = json.loads(path.read_text())
    spec = hm.load(har)
    ch = spec["idle_map"]
    target = hm.sprite_mask(ch)
    base_j = {k: list(v) for k, v in raw["joints"].items()}
    base_s = [[list(s) for s in p.get("sections", [])] for p in raw["parts"]]

    def score():
        return hm.frame_iou(spec, ch, {}, (0, 0), target)

    def sync():
        s2 = hm.load.__wrapped__(raw) if hasattr(hm.load, "__wrapped__") else None
        return s2

    def rebuild():
        for k, v in raw["joints"].items():
            d = spec["J"][k][1]
            spec["J"][k] = (v[0] + ch["x"], d, -(v[1] + ch["y"]))
        for p, rp in zip(spec["parts"], raw["parts"]):
            if "sections" in rp:
                p["sections"] = rp["sections"]

    start = best = score()
    for step in (1.0, 0.5):
        for _ in range(3):
            improved = False
            for k in raw["joints"]:
                for i in (0, 1):
                    for sg in (1, -1):
                        v = raw["joints"][k][i] + sg * step
                        if abs(v - base_j[k][i]) > 2:
                            continue
                        old = raw["joints"][k][i]
                        raw["joints"][k][i] = v
                        rebuild()
                        sc = score()
                        if sc > best + 1e-5:
                            best, improved = sc, True
                        else:
                            raw["joints"][k][i] = old
                            rebuild()
            for pi, rp in enumerate(raw["parts"]):
                for si, s in enumerate(rp.get("sections", [])):
                    for idx, lim in ((1, None), (3, 2.0)):
                        while len(s) <= idx:
                            s.append(0.0 if idx != 2 else s[1])
                        for sg in (1, -1):
                            v = s[idx] + sg * step
                            b = base_s[pi][si][idx] if idx < len(base_s[pi][si]) else 0.0
                            if (lim is None and not (0.65 * b <= v <= 1.35 * b)) or (lim and abs(v - b) > lim):
                                continue
                            old = s[idx]
                            s[idx] = v
                            rebuild()
                            sc = score()
                            if sc > best + 1e-5:
                                best, improved = sc, True
                            else:
                                s[idx] = old
                                rebuild()
            if not improved:
                break
    for rp in raw["parts"]:
        for s in rp.get("sections", []):
            while len(s) > 3 and s[-1] == 0.0:
                s.pop()
    path.write_text(dump(raw))
    print(f"idle IoU {start:.3f} -> {best:.3f}")


def dump(raw):
    """Compact JSON: one part per line."""
    head = {k: v for k, v in raw.items() if k not in ("joints", "parts")}
    lines = ["{"]
    for k, v in head.items():
        lines.append(f" {json.dumps(k)}: {json.dumps(v)},")
    lines.append(' "joints": {')
    js = [f"  {json.dumps(k)}: {json.dumps(v)}" for k, v in raw["joints"].items()]
    lines.append(",\n".join(js))
    lines.append(" },")
    lines.append(' "parts": [')
    lines.append(",\n".join("  " + json.dumps(p) for p in raw["parts"]))
    lines.append(" ]")
    lines.append("}")
    return "\n".join(lines) + "\n"


if __name__ == "__main__":
    har, cmd = sys.argv[1], sys.argv[2]
    if cmd == "tune":
        tune(har)
    elif cmd == "fmt":
        p = hm.ROOT / f"tools/blender/hars/{har}.json"
        p.write_text(dump(json.loads(p.read_text())))
    else:
        sp = hm.load(har)
        if len(sys.argv) > 4:
            ch = hm.load_channels(sp, int(sys.argv[3]), int(sys.argv[4]))
            ang, off, _ = hm.fit_pose(sp, ch)
            diff(sp, ch, ang, off)
        else:
            diff(sp, sp["idle_map"])
