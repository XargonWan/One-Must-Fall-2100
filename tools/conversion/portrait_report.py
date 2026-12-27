"""Objective no-deformation report for the pilot portraits.

For every roster pilot and kind (cell, hd) measure the head box in the source, in the
normalized standard canvas and in the built crop: width/height ratio must agree within 1%.
Also prints bust-bottom / scale / flat band per pilot.   usage: portrait_report.py [json_out]
"""
import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_pilot_portraits as B  # noqa: E402


def region_dims(img, y0, y1, x0=0, x1=None):
    """(width, height) of the opaque bbox inside the row band [y0,y1) and columns [x0,x1)."""
    x1 = x1 or img.width
    a = img.getchannel("A").point(lambda v: 255 if v > 64 else 0).crop((x0, max(0, y0), x1, y1))
    bb = a.getbbox()
    return (bb[2] - bb[0], bb[3] - bb[1]) if bb else (0, 0)


def roster():
    ids = B.ORIGINAL_SLUGS | {p["slug"] for p in json.loads((B.ROOT / "data/pilots/omf2100_pilots.json").read_text())["pilots"]}
    return ids


def report(kinds=("cell", "hd"), only=None):
    overrides = json.loads(B.OVERRIDES.read_text()) if B.OVERRIDES.exists() else {}
    rows = []
    ros = roster()
    for f in sorted(p for p in B.SRC.glob("*.png") if not p.name.startswith("_")):
        sl = B.slug(f.stem)
        if sl not in ros or (only and sl not in only):
            continue
        raw = Image.open(f).convert("RGBA")
        img = B.remove_solid_background(raw)
        cx, top, hh = B.head_box(img)
        fix = overrides.get(sl, {}).get("norm")
        norm = B.normalize(img, fix)
        k = B.HEAD_H * B.STD / hh if not fix else None
        # source head band (rows top..top+hh), measured on the source image
        sw, sh = region_dims(img, int(top), int(top + hh))
        face_x = overrides.get(sl, {}).get("face", {}).get("x")
        max_right = B.source_right(img, fix)
        ntop, nbot = int(B.HEAD_TOP * B.STD), int(B.HEAD_BOTTOM * B.STD)
        for kind in kinds:
            w, h, _ = B.TARGETS[kind]
            fx = face_x if kind in B.FACE_KINDS else None
            pl = B.crop_plan(norm, w, h, kind, sl, fx, max_right)
            bb = pl["bb"]
            l, r = round(pl["left"]), round(pl["left"] + pl["cw"])
            nw, nh = region_dims(norm, ntop, min(nbot, bb), max(0, l), min(B.STD, r))
            out = B.std_crop(norm, w, h, kind, sl, face_x=fx, max_right=max_right)
            s = out.height / pl["ch"]
            sx = out.width / (round(pl["left"] + pl["cw"]) - round(pl["left"]))
            ot, ob = round((ntop - pl["top"]) * s), round((min(nbot, bb) - pl["top"]) * s)
            ow, oh = region_dims(out, ot, ob)
            rows.append({"slug": sl, "kind": kind, "bust_bottom": bb, "head_box": [round(cx), round(top), round(hh)],
                         "head_f": round(pl["f"], 3), "scale_vs_std": round(pl["f"] / B.KIND_BOX[kind][0], 3),
                         "band_norm_px": pl["band"], "band_out_px": round(pl["band"] * s),
                         "chin_to_bottom_out": round((pl["top"] + pl["ch"] - B.HEAD_BOTTOM * B.STD) * s),
                         "ratio_src": sw / sh if sh else 0, "ratio_norm": nw / nh if nh else 0,
                         "ratio_out": ow / oh if oh else 0, "xy_scale_diff": abs(sx / s - 1)})
    return rows


if __name__ == "__main__":
    rows = report()
    for r in rows:
        print(r)
    if len(sys.argv) > 1:
        Path(sys.argv[1]).write_text(json.dumps(rows, indent=1))
