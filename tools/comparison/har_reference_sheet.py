"""One reference sheet per HAR: VS front (orig | HD) + MECHLAB views 0,3,5,10,15 (orig | HD), all at 4x native.

    uv run -q --no-project --with pillow python tools/comparison/har_reference_sheet.py [har ...] [--views 0,3,5,10,15]

Needs extract_turntable.py and extract_vs_front.py output (reference/local/turntable, reference/local/vs_front); the
HD columns come from the Remastered atlas (reference/local/omf2097-remastered, optional; AI upscale, may have
artifacts: original wins). Writes git-ignored reference/local/ref_sheets/<har>.png. Local reference only.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/extraction"))
from extract_hd_reference import HARS, HD, SCALE, Pack  # noqa: E402
from extract_local import RAW  # noqa: E402
from omf_formats import read_bk  # noqa: E402

OUT = ROOT / "reference/local/ref_sheets"
BG = (24, 26, 30)
HD_TAG = "(AI: may have artifacts)"


def up(path: Path) -> Image.Image | None:
    if not path.exists():
        return None
    im = Image.open(path).convert("RGBA")
    return im.resize((im.width * SCALE, im.height * SCALE), Image.NEAREST)


def sheet(name: str, views: list[int], pack: Pack | None, vs, mech) -> Path:
    hid = HARS.index(name)
    cols: list[tuple[str, Image.Image | None]] = []
    cols.append(("VS front (original)", up(ROOT / f"reference/local/vs_front/{name}.png")))
    cols.append((f"HD VS front\n{HD_TAG}", pack.image(vs.sprites[hid], "scene-VS") if pack else None))
    tt = ROOT / f"reference/local/turntable/{name}"
    for v in views:
        cols.append((f"MECHLAB {v} (original)", up(tt / f"f{v:02d}.png")))
    for v in views:
        cols.append((f"HD MECHLAB {v}\n{HD_TAG}", pack.image(mech.sprites[v], "scene-MECHLAB") if pack else None))
    cols = [(t, i) for t, i in cols if i is not None]
    pad, head = 8, 44
    w = sum(i.width for _, i in cols) + pad * (len(cols) + 1)
    h = max(i.height for _, i in cols) + head + pad
    sh = Image.new("RGB", (w, h), BG)
    d = ImageDraw.Draw(sh)
    x = pad
    for t, i in cols:
        d.multiline_text((x, 4), t, fill=(200, 220, 200))
        sh.paste(i, (x, h - pad - i.height), i)  # bottom aligned
        x += i.width + pad
    OUT.mkdir(parents=True, exist_ok=True)
    p = OUT / f"{name}.png"
    sh.save(p)
    return p


def main(argv: list[str]) -> None:
    views = [0, 3, 5, 10, 15]
    if "--views" in argv:
        k = argv.index("--views")
        views = [int(v) for v in argv[k + 1].split(",")]
        del argv[k:k + 2]
    names = [a for a in argv if not a.startswith("-")] or HARS
    pack = Pack() if (HD / "index.json").exists() else None
    if pack is None:
        print("no Remastered atlas: HD columns skipped")
    vs = read_bk((RAW / "VS.BK").read_bytes()).anims[5].animation
    mbk = read_bk((RAW / "MECHLAB.BK").read_bytes())
    for name in names:
        p = sheet(name, views, pack, vs, mbk.anims[15 + HARS.index(name)].animation)
        print(p, Image.open(p).size)


if __name__ == "__main__":
    main(sys.argv[1:])
