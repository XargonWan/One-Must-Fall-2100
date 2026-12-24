"""Extract original OMF:2097 assets for local (git-ignored) use.

    python3 tools/extraction/extract_local.py

Reads reference/omf2097-data/_raw, writes to assets/*/unlicensed/ (git-ignored).
"""
from __future__ import annotations

import json
import shutil
import struct
import subprocess
import sys
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from omf_formats import decode_sprite, read_bk  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "reference/omf2097-data/_raw"


def write_png(path: Path, w: int, h: int, rgba: bytes) -> None:
    rows = b"".join(b"\x00" + rgba[y * w * 4:(y + 1) * w * 4] for y in range(h))
    def chunk(t: bytes, d: bytes) -> bytes:
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


def extract_bk(name: str, out: Path) -> dict:
    bk = read_bk((RAW / f"{name}.BK").read_bytes())
    pal = bk.palettes[0]
    bg = b"".join(bytes((*pal[i], 255)) for i in bk.background)
    write_png(out / f"{name.lower()}_bg.png", bk.width, bk.height, bg)
    meta = {"width": bk.width, "height": bk.height, "anims": {}}
    for no, a in sorted(bk.anims.items()):
        frames = []
        for fi, s in enumerate(a.animation.sprites):
            if s.data is None or s.w == 0 or s.h == 0:
                frames.append(None)
                continue
            fn = f"{name.lower()}_a{no:02d}_f{fi:02d}.png"
            write_png(out / "frames" / fn, s.w, s.h, decode_sprite(s, pal))
            frames.append({"file": fn, "x": s.x, "y": s.y, "w": s.w, "h": s.h})
        meta["anims"][no] = {"string": a.animation.anim_string, "start": [a.animation.start_x, a.animation.start_y],
                             "repeat": a.repeat, "frames": frames}
    (out / f"{name.lower()}.json").write_text(json.dumps(meta, indent=1))
    return meta


def convert_music(out: Path) -> list[str]:
    done = []
    out.mkdir(parents=True, exist_ok=True)
    for psm in sorted(RAW.glob("*.PSM")):
        dst = out / f"{psm.stem.lower()}.ogg"
        r = subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(psm), "-c:a", "libvorbis", "-q:a", "0", "-ac", "1", "-ar", "32000", str(dst)],
                           capture_output=True, text=True)
        if r.returncode == 0 and dst.exists():
            done.append(dst.name)
        else:
            print(f"music {psm.name}: {r.stderr.strip()[:200]}")
    return done


def extract_font(name: str, h: int, out: Path) -> None:
    """224 glyphs (chars 32..255), h bytes each, MSB-left 8 px wide; white on transparent atlas 16 cols."""
    data = (RAW / name).read_bytes()
    cols, rows = 16, 14
    w = 8
    img = bytearray(cols * w * rows * h * 4)
    stride = cols * w * 4
    for ch in range(224):
        gx, gy = (ch % cols) * w, (ch // cols) * h
        for i in range(h):
            b = data[ch * h + i]
            for k in range(h - 1, -1, -1):
                if b & (1 << k):
                    px = gx + (h - 1 - k)
                    p = (gy + i) * stride + px * 4
                    img[p:p + 4] = b"\xff\xff\xff\xff"
    write_png(out / f"{name.split('.')[0].lower()}.png", cols * w, rows * h, bytes(img))


def copy_runtime_data(out: Path) -> list[str]:
    """Files the game parses at runtime (af_file.gd, bk_file.gd, sound_bank.gd, omf_language.gd)."""
    out.mkdir(parents=True, exist_ok=True)
    names = [f"FIGHTR{i}.AF" for i in range(11)] + [f"ARENA{i}.BK" for i in range(5)] + [
        "ALTPALS.DAT", "SOUNDS.DAT", "MELEE.BK", "VS.BK", "ENGLISH.DAT",
        "NEWSROOM.BK", "MECHLAB.BK", "END.BK", "END1.BK", "END2.BK", "PLAYERS.PIC"] + [
        f"{t}.{e}" for t in ("NORTH_AM", "KATUSHAI", "WAR", "WORLD") for e in ("TRN", "PIC", "BK")]
    done = []
    for n in names:
        if (RAW / n).exists():
            shutil.copyfile(RAW / n, out / n)
            done.append(n)
    return done


if __name__ == "__main__":
    if not RAW.exists():
        sys.exit(f"missing original data in {RAW}")
    m = extract_bk("MAIN", ROOT / "assets/ui/unlicensed/main")
    print("MAIN.BK", m["width"], "x", m["height"], "anims", list(m["anims"]))
    bk = read_bk((RAW / "MAIN.BK").read_bytes())
    ui = {f"0x{i:02X}": "#%02x%02x%02x" % bk.palettes[0][i] for i in (0xC0, 0xFD, 0xFE, 0xFF)}
    (ROOT / "assets/ui/unlicensed/main/menu_colors.json").write_text(json.dumps(ui, indent=1))
    print("menu colors", ui)
    extract_font("GRAPHCHR.DAT", 8, ROOT / "assets/ui/unlicensed/fonts")
    extract_font("CHARSMAL.DAT", 6, ROOT / "assets/ui/unlicensed/fonts")
    print("music", convert_music(ROOT / "assets/audio/unlicensed/original"))
    print("runtime data", copy_runtime_data(ROOT / "assets/original/unlicensed"))
