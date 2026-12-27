"""Measure the Katana arm-blade lozenge (S pixels) in turntable and fight channel maps.

    python3 tools/comparison/katana_blade_measure.py
Prints per frame: S bbox, per-row S extents of the blade column span (turntable: cols < 30 of the right arm).
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def load(p):
    return json.loads(Path(p).read_text())


def spans(rows, c0, c1):
    out = []
    for r, s in enumerate(rows):
        cs = [c for c in range(max(c0, 0), min(c1, len(s))) if s[c] == "S"]
        if cs:
            out.append((r, cs[0], cs[-1]))
    return out


def main():
    d = load(ROOT / "reference/local/turntable/katana/f00.json")
    rows = d["rows"]
    print("turntable f00 (x offset %d) right blade cols 0-14, left cols 121-135" % d["x"])
    for name, (c0, c1) in (("R", (0, 15)), ("L", (121, 136))):
        sp = spans(rows, c0, c1)
        print(name, "rows", sp[0][0], "-", sp[-1][0])
        for r, a, b in sp[::3]:
            print("  row", r, "cols", a, b, "w", b - a + 1)
    for f in ("f05", "f10"):
        d = load(ROOT / f"reference/local/turntable/katana/{f}.json")
        sp = spans(d["rows"], 0, d["w"])
        print(f, "S rows", sp[0][0], sp[-1][0])
    for m, f in (("m42", "f02"), ("m33", "f02"), ("m22", "f06"), ("m11", "f00")):
        d = load(ROOT / f"reference/local/hars/5/channels/{m}_{f}.json")
        rows = d["rows"]
        sp = spans(rows, 0, d["w"])
        print(m, f, "w", d["w"], "h", d["h"], "S rows", sp[0][0], "-", sp[-1][0], "cols", min(s[1] for s in sp), "-", max(s[2] for s in sp))
        for r, a, b in sp[::4]:
            print("  row", r, a, b)


main()
