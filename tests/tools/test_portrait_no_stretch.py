"""Portraits must never be deformed: head box width/height ratio is the same (<1%) in the
standard canvas and in every built crop, and x/y crop scales are identical.
run: nice -n 19 uv run -q --no-project --with pillow python tests/tools/test_portrait_no_stretch.py
"""
import sys
import unittest
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools" / "conversion"))
import build_pilot_portraits as B  # noqa: E402
import portrait_report as R  # noqa: E402


def synthetic(wide):
    img = Image.new("RGBA", (800, 800), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((400 - wide, 100, 400 + wide, 500), fill=(200, 150, 120, 255))  # head
    d.rectangle((340, 480, 460, 560), fill=(200, 150, 120, 255))  # neck
    d.rectangle((150, 560, 650, 640), fill=(60, 60, 200, 255))  # shoulders, bust ends at 640
    return img


class NoStretch(unittest.TestCase):
    def test_synthetic_head_ratio(self):
        for wide in (140, 200):
            norm = B.normalize(synthetic(wide))
            for kind in ("cell", "hd"):
                w, h, _ = B.TARGETS[kind]
                pl = B.crop_plan(norm, w, h, kind)
                out = B.std_crop(norm, w, h, kind)
                self.assertLessEqual(pl["f"], B.HEAD_CAP + 1e-9)
                s = out.height / pl["ch"]
                ow, oh = R.region_dims(out, round((B.HEAD_TOP * B.STD - pl["top"]) * s),
                                       round((min(B.HEAD_BOTTOM * B.STD, pl["bb"]) - pl["top"]) * s))
                nw, nh = R.region_dims(norm, int(B.HEAD_TOP * B.STD), int(min(B.HEAD_BOTTOM * B.STD, pl["bb"])),
                                       max(0, round(pl["left"])), min(B.STD, round(pl["left"] + pl["cw"])))
                self.assertLess(abs((ow / oh) / (nw / nh) - 1), 0.01, (wide, kind))

    def test_all_roster_pilots(self):
        rows = R.report()
        self.assertGreaterEqual(len(rows), 40)
        for r in rows:
            tag = (r["slug"], r["kind"])
            self.assertLess(abs(r["ratio_out"] / r["ratio_norm"] - 1), 0.01, tag)
            self.assertLess(r["xy_scale_diff"], 0.005, tag)
            self.assertLessEqual(r["head_f"], B.HEAD_CAP + 1e-9, tag)


if __name__ == "__main__":
    unittest.main()
