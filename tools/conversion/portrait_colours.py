#!/usr/bin/env python3
"""Derive each new pilot's 3 default HAR paint colours from its portrait.

Rule (owner): a pilot's HAR wears the 3 most significant colours of THEIR portrait.
Method: alpha-masked pixels, skin tones and grey/near-black/near-white low-saturation pixels
dropped, k-means in CIE Lab, clusters ranked by area * chroma, 3 mutually distinct picks
(primary = most significant), each mapped to the nearest ALTPALS ramp (0-15) by Lab distance
to the ramp's mid tones. Only base colours 0-15 are used: they are free/owned for every pilot,
and the melee/versus palette path (SpriteCache) only knows ALTPALS rows; signature colours
(17+) stay tournament unlocks. If fewer than 3 coloured clusters exist (monochrome art), grey
ramps fill the remaining channels by brightness. OVERRIDES fix picks that the vision check
found wrong (documented per entry).

Usage: portrait_colours.py [--write] [--sheet out.png]
  --write  updates data/pilots/omf2100_pilots.json "colors" for every pilot listed in PILOTS.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
PORTRAITS = ROOT / "art_source/portraits"
ALTPALS = ROOT / "assets/original/unlicensed/ALTPALS.DAT"
PILOTS_JSON = ROOT / "data/pilots/omf2100_pilots.json"

# pilot name in omf2100_pilots.json -> portrait source
PILOTS = {
    "NICK": "Old-P1.png", "ANNABELLE": "Old-P2.png", "MARCUS": "Old-P3.png", "MAYA": "Old-P4.png",
    "IMANI": "Imani.png", "REKKU": "Rekku.png", "ZERO": "Zero.png", "REI": "Rei.png",
    "P1": "P1.png", "P2": "P2.png", "P3": "P3.png", "P4": "P4.png", "P5": "P5.png", "P6": "P6.png",
}
# Manual corrections after inspecting the contact sheet: name -> [c1, c2, c3] (reason in comment).
# The automatic pass drops greys/whites/near-blacks and skin, so silver hair, white headbands,
# black coats and blue synth skin (defining colours here) are lost, and tanned skin still leaks
# into orange clusters. Vision check of pilot_colours_sheet.png, ALTPALS: 0 steel blue,
# 1 red, 2 teal (only green-ish ramp), 3 purple, 4 gold, 5 blue, 6 orange, 7 silver, 8 grey,
# 9 near-black slate, 10 blue-grey, 11 tan, 12 rust, 13 khaki gold, 14 mauve, 15 pale cyan.
OVERRIDES: dict = {
    "NICK": [9, 7, 5],        # black coat, silver hair, blue shades (auto lost coat/hair: grey)
    "ANNABELLE": [4, 13, 1],  # blond hair, golden shadow, red lips (auto 11 = skin)
    "MARCUS": [11, 9, 13],    # light-brown hair, dark clothes, khaki highlights (auto had steel blue)
    "MAYA": [11, 2, 1],       # honey hair, green top (teal), red lips (auto 8 grey)
    "IMANI": [12, 7, 2],      # rust-brown hood, white headband, green visor (auto 6 = skin)
    "REKKU": [9, 15, 3],      # owner: hoodie (dark navy) = main armour (ch1), cyan = emblem (ch2), purple hair = joints (ch3)
    "ZERO": [3, 15, 9],       # violet hair, cyan synth skin, black suit (auto 5/0 blues)
    "REI": [5, 15, 9],        # blue hair, cyan skin, black suit (auto 3 purple not in the art)
    "P1": [4, 9, 13],         # blond hair, dark coat, khaki beard (auto 11 = skin)
    "P2": [3, 1, 9],          # purple-black hair, red ribbon, dark top (auto 1 first, 5 blue)
    "P3": [1, 11, 9],         # red bandana, brown hair, dark (auto 6/4 = skin)
    "P4": [7, 9, 4],          # white headband, dark curls, gold earrings (auto 6/12 = skin)
    "P5": [7, 15, 0],         # white hair, cyan synth skin, steel-blue suit (auto lost hair)
    "P6": [1, 15, 14],        # pink hair, cyan synth skin, mauve shadow
}


def srgb_to_lab(rgb: np.ndarray) -> np.ndarray:
    c = rgb / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = c @ m.T / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[:, 1] - 16, 500 * (f[:, 0] - f[:, 1]), 200 * (f[:, 1] - f[:, 2])], 1)


def altpal_ramps() -> np.ndarray:
    raw = ALTPALS.read_bytes()[:768]
    pal = []
    for i in range(256):
        v = [b & 0x3F for b in raw[i * 3:i * 3 + 3]]
        pal.append([(x << 2) | ((x & 0x30) >> 4) for x in v])
    return np.array(pal, float).reshape(16, 16, 3)


def candidates(path: Path, k: int = 10):
    im = Image.open(path).convert("RGBA")
    im.thumbnail((256, 256))
    a = np.asarray(im).reshape(-1, 4).astype(float)
    px = a[a[:, 3] > 200][:, :3]
    hsv = np.asarray(Image.fromarray(px.reshape(1, -1, 3).astype(np.uint8)).convert("HSV")).reshape(-1, 3) / 255.0
    h, s, v = hsv[:, 0] * 360, hsv[:, 1], hsv[:, 2]
    skin = (((h < 50) | (h > 340)) & (s > 0.12) & (s < 0.68) & (v > 0.25))
    grey = (s < 0.18) | (v < 0.12) | ((v > 0.93) & (s < 0.25))
    keep = px[~skin & ~grey]
    if len(keep) < 50:
        keep = px[~grey] if (~grey).sum() >= 50 else px
    lab = srgb_to_lab(keep)
    rng = np.random.default_rng(1)
    cen = lab[rng.choice(len(lab), min(k, len(lab)), replace=False)]
    for _ in range(30):
        lbl = np.argmin(((lab[:, None] - cen[None]) ** 2).sum(-1), 1)
        cen = np.array([lab[lbl == j].mean(0) if (lbl == j).any() else cen[j] for j in range(len(cen))])
    out = []
    for j in range(len(cen)):
        n = int((lbl == j).sum())
        if n == 0:
            continue
        chroma = float(np.hypot(cen[j, 1], cen[j, 2]))
        rgb = keep[lbl == j].mean(0)
        out.append({"lab": cen[j], "rgb": rgb, "area": n / len(px), "chroma": chroma,
                    "score": n / len(px) * (chroma + 8)})
    out.sort(key=lambda c: -c["score"])
    return out


def pick3(cands):
    picks = []
    for c in cands:
        if all(np.linalg.norm(c["lab"] - p["lab"]) > 25 for p in picks):
            picks.append(c)
        if len(picks) == 3:
            break
    return picks


def map_colour(lab: np.ndarray, ramp_labs: np.ndarray, used: list) -> int:
    # distance to the closest of the ramp's mid tones (shades 5-12) so dark/light picks still match
    d = np.linalg.norm(ramp_labs[:, 5:13] - lab, axis=-1).min(1)
    for u in used:
        d[u] += 1e6 if len(used) < 3 else 0
    return int(np.argmin(d))


def main() -> None:
    ramps = altpal_ramps()
    ramp_labs = srgb_to_lab(ramps.reshape(-1, 3)).reshape(16, 16, 3)
    results = {}
    for name, src in PILOTS.items():
        picks = pick3(candidates(PORTRAITS / src))
        ids: list = []
        for p in picks:
            ids.append(map_colour(p["lab"], ramp_labs, ids))
        greys = [0, 8, 15]  # fallback channels for monochrome art: keep distinct ramps
        for g in greys:
            if len(ids) < 3 and g not in ids:
                ids.append(g)
        if name in OVERRIDES:
            ids = list(OVERRIDES[name])
        results[name] = {"src": src, "picks": picks, "ids": ids}
        print(name, ids, [tuple(int(x) for x in p["rgb"]) for p in picks])
    if "--write" in sys.argv:
        d = json.loads(PILOTS_JSON.read_text())
        for e in d["pilots"]:
            if e["name"].upper() in results:
                e["colors"] = results[e["name"].upper()]["ids"]
        PILOTS_JSON.write_text(json.dumps(d, indent=2, ensure_ascii=False) + "\n")
    if "--sheet" in sys.argv:
        out = Path(sys.argv[sys.argv.index("--sheet") + 1])
        cw, ch = 520, 150
        sheet = Image.new("RGB", (cw * 2, ch * ((len(results) + 1) // 2)), (20, 20, 24))
        dr = ImageDraw.Draw(sheet)
        for i, (name, r) in enumerate(results.items()):
            x0, y0 = (i % 2) * cw, (i // 2) * ch
            im = Image.open(PORTRAITS / r["src"]).convert("RGBA")
            im.thumbnail((140, 140))
            sheet.paste(im, (x0 + 4, y0 + 4), im)
            dr.text((x0 + 150, y0 + 4), f"{name}  {r['ids']}  (swatches: auto picks, ramps: final)", fill=(255, 255, 255))
            for c, p in enumerate(r["picks"]):
                dr.rectangle([x0 + 150, y0 + 22 + c * 40, x0 + 190, y0 + 56 + c * 40], fill=tuple(int(v) for v in p["rgb"]))
            for c, idx in enumerate(r["ids"]):
                for s in range(16):
                    col = tuple(int(v) for v in ramps[idx, s])
                    dr.rectangle([x0 + 200 + s * 18, y0 + 22 + c * 40, x0 + 217 + s * 18, y0 + 56 + c * 40], fill=col)
        sheet.save(out)
        print("sheet", out)


if __name__ == "__main__":
    main()
