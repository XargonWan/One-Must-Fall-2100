"""Per-HAR pose-library coverage report (stdlib, local data for the move list).

    python3 tools/comparison/pose_coverage.py [har ...]   # markdown table to stdout

Core moves are the OpenOMF animation ids every HAR shares (har.h ANIM_*); 'specials' are all
other HAR body moves (ids >= 18 except the standard punches/kicks). Coverage = sprite frames
with a fitted pose / sprite frames in the AF; IoU = silhouette IoU of the fitted pose.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/extraction"))
from extract_local import RAW  # noqa: E402
from omf_formats import read_af  # noqa: E402

# har.h ANIM_*: jumping 1, standup (knockdown/get-up) 2, stunned 3, crouching 4, standing/crouching block 5/6,
# damage 9, walking 10, idle 11; 7/8/12/13/14 are effect objects (oil, scrape, scrap, bolt, screw).
CORE = {1, 2, 3, 4, 5, 6, 9, 10, 11}
EFFECTS = {7, 8, 12, 13, 14}
HARS = ["jaguar", "shadow", "thorn", "pyros", "electra", "katana", "shredder", "flail", "gargoyle", "chronos", "nova"]


def report(har):
    lib = json.loads((ROOT / f"data/hars/{har}/poses.json").read_text())
    af = read_af((RAW / f"FIGHTR{lib['id']}.AF").read_bytes())
    acc = {"core": [0, 0, []], "moves": [0, 0, []]}
    for mid, m in af["moves"].items():
        if mid in EFFECTS:
            continue
        a = acc["core" if mid in CORE else "moves"]
        got = lib["poses"].get(str(mid), {})
        a[0] += len(m["animation"].sprites)
        a[1] += len(got)
        a[2] += [f["iou"] for f in got.values()]
    mean = lambda v: sum(v) / len(v) if v else 0.0  # noqa: E731
    c, mv = acc["core"], acc["moves"]
    allv = c[2] + mv[2]
    good = sum(v >= 0.7 for v in allv)
    return (f"| {har} | {c[1]}/{c[0]} | {mean(c[2]):.3f} | {mv[1]}/{mv[0]} | {mean(mv[2]):.3f} | "
            f"{100 * good / max(1, len(allv)):.0f}% |")


if __name__ == "__main__":
    print("| HAR | core frames posed | core IoU | attack/special frames posed | attack/special IoU | frames IoU>=0.70 |\n|---|---|---|---|---|---|")
    for h in sys.argv[1:] or HARS:
        print(report(h))
