"""Compact frame description for tracing: P-blob centroids + 2x-downsampled channel map (sprite px = 2*cell).
    python3 tools/comparison/trace_ascii.py <har_id> m:f [m:f ...]
Contains original sprite structure: print only, never commit output."""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "blender"))
hid = sys.argv[1]
for a in sys.argv[2:]:
    m, f = a.split(":")
    c = json.loads(Path(f"reference/local/hars/{hid}/channels/m{int(m):02d}_f{int(f):02d}.json").read_text())
    rows = c["rows"]
    H, W = len(rows), len(rows[0])
    seen, blobs = set(), []
    for y in range(H):
        for x in range(W):
            if rows[y][x] == "P" and (y, x) not in seen:
                st, comp = [(y, x)], []
                seen.add((y, x))
                while st:
                    cy, cx = st.pop()
                    comp.append((cy, cx))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            n = (cy + dy, cx + dx)
                            if 0 <= n[0] < H and 0 <= n[1] < W and n not in seen and rows[n[0]][n[1]] == "P":
                                seen.add(n)
                                st.append(n)
                ys = [p[0] for p in comp]; xs = [p[1] for p in comp]
                blobs.append((round(sum(xs) / len(xs)), round(sum(ys) / len(ys)), len(comp), min(xs), max(xs), min(ys), max(ys)))
    print(f"== m{m} f{f} {W}x{H}  P blobs (cx,cy,n,[x0-x1,y0-y1]):",
          " ".join(f"({b[0]},{b[1]},{b[2]},[{b[3]}-{b[4]},{b[5]}-{b[6]}])" for b in blobs))
    print("     " + "".join(str((2 * i) // 10 % 10) if (2 * i) % 10 == 0 else " " for i in range((W + 1) // 2)))
    for y in range(0, H, 2):
        line = ""
        for x in range(0, W, 2):
            cs = [rows[yy][xx] for yy in (y, y + 1) for xx in (x, x + 1) if yy < H and xx < W]
            line += "P" if "P" in cs else "S" if "S" in cs else "#" if sum(ch != "." for ch in cs) >= 2 else "+" if any(ch != "." for ch in cs) else "."
        print(f"{y:3d}  " + line.rstrip("."))
