"""Fast truthful IoU of <har>_parts.py against the 20 MECHLAB frames (pure python raster), for tuning.

    from parts_eval import Ev; ev = Ev("jaguar"); ev.iou(parts) -> list of 20 IoU
"""
import json
import math
import runpy
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
AX, PHI, Y0, SIGN, SS = 155.21, math.radians(15.0), 60.0, -1.0, 2


def project(P, k):
    th = SIGN * math.radians(18 * k)
    c, s = math.cos(th), math.sin(th)
    qx = c * P[:, 0] - s * P[:, 1]
    qy = s * P[:, 0] + c * P[:, 1]
    return np.stack([qy + AX, Y0 - (P[:, 2] * math.cos(PHI) - qx * math.sin(PHI))], 1)


class Ev:
    def __init__(self, har):
        src = ROOT / f"reference/local/turntable/{har}"
        self.D = runpy.run_path(str(ROOT / f"tools/blender/hars/{har}_parts.py"))
        self.ms = []
        for k in range(20):
            m = json.loads((src / f"f{k:02d}.json").read_text())
            a = np.zeros((200, 320), bool)
            sp = np.asarray(Image.open(src / f"c{k:02d}.png").convert("RGBA"))[:, :, 3] > 40
            a[m["y"]:m["y"] + sp.shape[0], m["x"]:m["x"] + sp.shape[1]] = sp
            self.ms.append(a)

    def mask(self, parts, k):
        img = Image.new("L", (320 * SS, 200 * SS), 0)
        dr = ImageDraw.Draw(img)
        for _n, _b, (V, F, _C) in parts:
            Q = project(np.asarray(V, float), k) * SS
            for f in F:
                dr.polygon([tuple(p) for p in Q[f].tolist()], fill=255)
        return np.asarray(img.resize((320, 200), Image.BOX)) > 127

    def iou(self, parts=None, views=range(20)):
        parts = parts if parts is not None else self.D["PARTS"]
        out = []
        for k in views:
            mm, ms = self.mask(parts, k), self.ms[k]
            out.append(float((mm & ms).sum() / max((mm | ms).sum(), 1)))
        return out

    def counts(self, parts, k, box):
        """(sprite-only, model-only) pixel counts inside box (u0,v0,u1,v1) of view k."""
        mm, ms = self.mask(parts, k), self.ms[k]
        u0, v0, u1, v1 = box
        a, b = ms[v0:v1, u0:u1], mm[v0:v1, u0:u1]
        return int((a & ~b).sum()), int((b & ~a).sum())
