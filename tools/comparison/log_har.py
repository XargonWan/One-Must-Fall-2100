"""Append a comparison row per reference pose to docs/comparison/<HAR>.md from build/<har>/compare.txt.

    python3 tools/comparison/log_har.py <har> "<model description>" "<idle notes>" "<punch notes>" "<kick notes>"
"""
import datetime
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
har, desc, *notes = sys.argv[1:]
spec = json.loads((ROOT / f"tools/blender/hars/{har}.json").read_text())
poses = json.loads((ROOT / f"build/{har}/poses.json").read_text())
px = {}
for line in (ROOT / f"build/{har}/compare.txt").read_text().splitlines():
    tag, _mf, _, val = line.split()
    px[tag] = val
md = ROOT / f"docs/comparison/{har.upper()}.md"
if not md.exists():
    md.write_text(f"# {har.capitalize()} comparison log\n\nReference: FIGHTR{spec['id']}.AF (local original data). Reproduce: "
                  f"`tools/blender/build_and_compare.sh {har}`. Overlays (build/{har}/compare_*.png) contain original "
                  "sprites and stay local. IoU is a guide; human review decides.\n\n"
                  "| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |\n|---|---|---|---|---|\n")
today = datetime.date(2026, 12, 22).isoformat()
rows = []
for (tag, p), note in zip(poses.items(), notes + [""] * 3):
    mv, fr = p["frame"]
    rows.append(f"| {today} | {desc} | m{mv} f{fr} ({tag}) | {px.get(tag, '?')} / {p['iou_2d']} | {note} |")
with md.open("a") as f:
    f.write("\n".join(rows) + "\n")
print("\n".join(rows))
