"""Owner's OMF:2100 logo (art_source/Logo 2100.png, black background) -> transparent game asset.

    env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with pillow --with numpy --with scipy python tools/conversion/build_logo.py
Writes assets/ui/logo/omf2100_logo.png (trimmed, alpha from the outer black region with a soft edge so
the blue/green glow is kept).
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art_source/Logo 2100.png"
OUT = ROOT / "assets/ui/logo/omf2100_logo.png"


def main() -> None:
    im = np.asarray(Image.open(SRC).convert("RGB")).astype(np.float32)
    lum = im.max(axis=2)
    dark = lum < 18
    lab, _ = ndimage.label(dark)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    outside = np.isin(lab, list(border))
    # soft alpha: inside = 255; outside near the logo keeps glow proportional to brightness
    dist = ndimage.distance_transform_edt(outside)
    glow = np.clip(lum / 90.0, 0, 1) * np.clip(1 - dist / 40.0, 0, 1)
    alpha = np.where(outside, glow, 1.0)
    alpha = ndimage.gaussian_filter(alpha, 0.6)
    rgba = np.dstack([im, alpha * 255]).clip(0, 255).astype(np.uint8)
    out = Image.fromarray(rgba, "RGBA")
    out = out.crop(out.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox())
    OUT.parent.mkdir(parents=True, exist_ok=True)
    out.thumbnail((1024, 1024))  # keep the AppImage small
    out.save(OUT, optimize=True)
    print("wrote", OUT, out.size)


if __name__ == "__main__":
    main()
