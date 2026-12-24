"""HD reference frames from the OMF-2097-Remastered asset pack (LOCAL REFERENCE ONLY, never commit or ship).

    uv run -q --no-project --with pillow python tools/extraction/extract_hd_reference.py [har ...] [--fight]

The pack (github.com/Jared-woodruff/OMF-2097-Remastered, public/hd/, AI-redrawn ~5x/6x art shared on the game's
free-of-charge terms) is cloned git-ignored at reference/local/omf2097-remastered/. Its index.json keys every HD
image by `pixelHash` (src/video/hd/pixelHash.ts: two FNV-1a lanes over w, h and the sprite's palette indices,
0 = transparent), so we decode the original MECHLAB.BK / FIGHTR<n>.AF sprites, hash them the same way and cut the
matching atlas rectangle. Each HD image covers the sprite plus `pad` native pixels per side at scale (sx, sy); we
strip the pad and resample to a uniform 4x of the native sprite (square native pixels, like every other
reference PNG here), so fNN_hd.png overlays reference/local/turntable/<har>/fNN.png scaled by 4.

Outputs (git-ignored): reference/local/hd/<har>/turntable/fNN.png, reference/local/hd/<har>/fight/m<move>_f<k>.png
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/extraction"))
from extract_local import RAW  # noqa: E402
from omf_formats import read_af, read_bk  # noqa: E402

HD = ROOT / "reference/local/omf2097-remastered/public/hd"
OUT = ROOT / "reference/local/hd"
HARS = ["jaguar", "shadow", "thorn", "pyros", "electra", "katana", "shredder", "flail", "gargoyle", "chronos", "nova"]
SCALE = 4
M32 = 0xFFFFFFFF


def indices(s) -> bytes:
    """Palette indices w*h (0 = transparent), same decoder as the remaster's decodeSprite."""
    w, h, d = s.w, s.h, s.data or b""
    if not d or not w or not h:
        return bytes(1)
    out = bytearray(w * h)
    i = x = y = 0
    while i + 1 < len(d):
        c = d[i] | (d[i + 1] << 8)
        op, n = c & 3, c >> 2
        i += 2
        if op == 0:
            x = n
        elif op == 2:
            y = n
        elif op == 1:
            while n > 0 and i < len(d):
                p = y * w + x
                if p >= w * h:
                    return bytes(out)
                out[p] = d[i]
                i += 1
                x += 1
                n -= 1
            x = 0
        else:
            break
    return bytes(out)


def pixel_hash(w: int, h: int, px: bytes) -> str:
    def fnv(data, seed):
        v = seed & M32
        for b in data:
            v = ((v ^ b) * 0x01000193) & M32
        return v
    a = fnv(px, fnv([w & 255, (w >> 8) & 255, h & 255, (h >> 8) & 255], 0x811C9DC5))
    b = (0x9747B28C ^ ((w * 0x85EBCA6B) & M32) ^ ((h * 0xC2B2AE35) & M32)) & M32
    for v in reversed(px):
        b = ((b ^ v) * 0x01000193) & M32
    return f"{a:08x}{b:08x}"


class Pack:
    def __init__(self):
        idx = json.loads((HD / "index.json").read_text())
        self.sx, self.sy = idx["scale"]["x"], idx["scale"]["y"]
        self.by_hash: dict[str, list[dict]] = {}
        for e in idx["entries"]:
            self.by_hash.setdefault(e["hash"], []).append(e)
        self.pages: dict[tuple[str, int], Image.Image] = {}

    def image(self, s, bundle: str) -> Image.Image | None:
        if not s.data or s.w > 320 or s.h > 200:
            return None
        es = self.by_hash.get(pixel_hash(s.w, s.h, indices(s)), [])
        es = [e for e in es if e["bundle"] == bundle] or es
        if not es:
            return None
        e = es[0]
        key = (e["bundle"], e["page"])
        if key not in self.pages:
            self.pages[key] = Image.open(HD / e["bundle"] / f"page_{e['page']}.webp").convert("RGBA")
        full = Image.new("RGBA", (e["fw"], e["fh"]), (0, 0, 0, 0))
        full.paste(self.pages[key].crop((e["x"], e["y"], e["x"] + e["w"], e["y"] + e["h"])), (e["tx"], e["ty"]))
        p = e["pad"]
        body = full.crop((p * self.sx, p * self.sy, p * self.sx + s.w * self.sx, p * self.sy + s.h * self.sy))
        return body.resize((s.w * SCALE, s.h * SCALE), Image.LANCZOS)


def main(names: list[str], fight: bool) -> None:
    pack = Pack()
    bk = read_bk((RAW / "MECHLAB.BK").read_bytes())
    for name in names:
        hid = HARS.index(name)
        out = OUT / name / "turntable"
        out.mkdir(parents=True, exist_ok=True)
        n = miss = 0
        for k, s in enumerate(bk.anims[15 + hid].animation.sprites):
            im = pack.image(s, "scene-MECHLAB")
            if im is None:
                miss += s.data is not None
                continue
            im.save(out / f"f{k:02d}.png")
            n += 1
        print(f"{name} turntable {n} frames, {miss} without HD match")
        if not fight:
            continue
        af = read_af((RAW / f"FIGHTR{hid}.AF").read_bytes())
        shared = {}
        for mv in af["moves"].values():
            for s in mv["animation"].sprites:
                if s.data:
                    shared.setdefault(s.index, s)
        out = OUT / name / "fight"
        out.mkdir(parents=True, exist_ok=True)
        n = miss = 0
        for no, mv in sorted(af["moves"].items()):
            for k, s in enumerate(mv["animation"].sprites):
                if not s.data and s.missing and s.index in shared:
                    src = shared[s.index]
                    s = type(s)(s.x, s.y, src.w, src.h, s.index, 0, src.data)
                im = pack.image(s, f"fighter-{name.upper()}")
                if im is None:
                    miss += s.data is not None
                    continue
                im.save(out / f"m{no}_f{k:02d}.png")
                n += 1
        print(f"{name} fight {n} frames, {miss} without HD match")


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    main(args or HARS, "--fight" in sys.argv)
