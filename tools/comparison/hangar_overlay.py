"""Hangar overlay: does our 3D model agree with the ORIGINAL hangar/repair-bay pictures (shape AND detail)?

    uv run -q --no-project --with pillow --with numpy python tools/comparison/hangar_overlay.py [har ...] \
        [--views 0,3,5,10,15] [--sign auto|1|-1] [--arm 48] [--reuse] [--no-hd] [--scale calibrated|game]

--scale (which scale the SHEET and report["views"] use; both numbers are always computed and the doc shows both):
  calibrated (default)  the model is drawn at the true MECHLAB turntable calibration: 1 sprite pixel = hull_s world
                        units (the same camera as tools/blender/mechlab_render.py / parts_overlay.py --render, hull_s
                        read from the armature custom property of art_source/blender/<har>.blend), no per-HAR
                        fit-to-viewport rescale; only a translation puts the model's bottom-centre on the sprite's.
  game                  the old behaviour: `HarStage3D.turntable_draw_rect(box)` / the repair-bay fit (model height =
                        sprite box height). That scales every HAR by 0.9-1.0 of the sprite scale, so its 'model N px
                        too short/narrow' numbers are largely a scale artefact. `game_scale_ratio` in the report =
                        in-game scale / 1:1 (hangar: k_game * hull_s; repair: game fit / robot-height fit).

Renders every HAR with the production HarStage3D (tools/dev/hangar_views.gd, run under nice, one godot at a time) in
  (a) the hangar console pose: MECHLAB.BK anim 15+har turntable, T-pose, 18 deg yaw steps (view k = k*18 deg; 0 front,
      5 side, 10 back), drawn exactly like mechlab.gd (`turntable_draw_rect` over the union box of the sprites), and
  (b) the repair-bay picture VS.BK anim 5: front view, upper arms lowered (`set_repair_pose`, default 48 deg), at the
      game scale (model height = sprite height), bottom-centre aligned on the sprite's robot mask,
and compares each with the original sprite (reference/local/turntable, reference/local/vs_front; the HD VS from the
Remastered pack is compared too and tagged 'AI may have artifacts'). Per view: IoU, sprite-only %, model-only %
(of the union), paint-channel (P/S/T/fixed) mismatch inside the overlap, and per-region numbers (head, shoulders, chest,
arms, hands, waist, thighs, shins, feet) with sprite/model bounding boxes in logical (320x200) pixels.
Outputs (git-ignored, original art): reference/local/hangar_overlay/<har>.png (+report.json). Tracked, numbers only:
docs/comparison/HANGAR_OVERLAY.md (table between the generated markers).

The VS picture also contains the cage; only P/S/T pixels (not the '#' fixed/cage/shadow ones) are taken as the robot.
Numeric helpers (iou, diff_stats, split_regions, region_report, channel_mismatch) are pure numpy: tests/showcase.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
HARS = ["jaguar", "shadow", "thorn", "pyros", "electra", "katana", "shredder", "flail", "gargoyle", "chronos", "nova"]
S = 4  # panel scale (native px -> 4x)
REGIONS = ["head", "shoulders", "chest", "arms", "hands", "waist", "thighs", "shins", "feet"]
OUT = ROOT / "reference/local/hangar_overlay"
DOC = ROOT / "docs/comparison/HANGAR_OVERLAY.md"
MARK = ("<!-- hangar-overlay:start -->", "<!-- hangar-overlay:end -->")


# ---------------------------------------------------------------- numeric helpers (pure numpy)
def iou(a: np.ndarray, b: np.ndarray) -> float:
    a, b = a.astype(bool), b.astype(bool)
    u = int((a | b).sum())
    return 1.0 if u == 0 else float((a & b).sum()) / u


def diff_stats(sprite: np.ndarray, model: np.ndarray) -> dict:
    """IoU and the two exclusive parts as % of the union (sprite-only = red, model-only = green)."""
    a, b = sprite.astype(bool), model.astype(bool)
    u = max(1, int((a | b).sum()))
    return {"iou": iou(a, b), "sprite_only_pct": 100.0 * int((a & ~b).sum()) / u,
            "model_only_pct": 100.0 * int((b & ~a).sum()) / u}


def bbox(m: np.ndarray):
    ys, xs = np.nonzero(m)
    if len(ys) == 0:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1  # x0, y0, x1, y1 (exclusive)


def split_regions(ref: np.ndarray) -> dict[str, np.ndarray]:
    """Split the silhouette `ref` (the sprite) into body regions by height bands of its bbox, torso half-width
    (0.19 H) and arms = outside the torso column beside the shoulders; hands = the arm pixels farthest (>= 85%) from
    the shoulder point. Rows above/below the bbox fall into head/feet. All masks share ref's shape."""
    h, w = ref.shape
    box = bbox(ref)
    reg = {k: np.zeros_like(ref, dtype=bool) for k in REGIONS}
    if box is None:
        return reg
    x0, y0, x1, y1 = box
    hh = float(y1 - y0)
    cx = (x0 + x1) / 2.0
    th = 0.19 * hh
    yy, xx = np.mgrid[0:h, 0:w]
    f = (yy + 0.5 - y0) / hh
    dx = np.abs(xx + 0.5 - cx)
    inner = dx <= th
    reg["head"] = (f < 0.15) & inner
    arm_zone = (f < 0.72) & ~inner
    reg["arms"] = arm_zone
    reg["shoulders"] = (f >= 0.15) & (f < 0.27) & inner
    reg["chest"] = (f >= 0.27) & (f < 0.48) & inner
    reg["waist"] = (f >= 0.48) & (f < 0.60) & inner
    reg["thighs"] = (f >= 0.60) & (f < 0.78)
    reg["shins"] = (f >= 0.78) & (f < 0.93)
    reg["feet"] = f >= 0.93
    for k in ("waist", "thighs", "shins", "feet"):
        reg[k] &= inner | (f >= 0.72)
    reg["thighs"] &= ~arm_zone
    # hands: farthest arm pixels from the shoulder point (either side), judged on the sprite silhouette
    sy = y0 + 0.2 * hh
    dist = np.hypot(np.where(xx + 0.5 < cx, xx + 0.5 - (cx - th), xx + 0.5 - (cx + th)), yy + 0.5 - sy)
    arm_ref = reg["arms"] & ref
    if arm_ref.any():
        best = float(dist[arm_ref].max())
        reg["hands"] = reg["arms"] & (dist >= 0.85 * best)
        reg["arms"] = reg["arms"] & ~reg["hands"]
    return reg


def region_report(sprite: np.ndarray, model: np.ndarray, scale: int = S) -> dict:
    """Per region: sprite-only/model-only px (native px units), mismatch contribution (% of the whole union),
    region mismatch (% of the region union), sprite/model bbox and their deltas (model - sprite, native px)."""
    reg = split_regions_ref(sprite, model)
    total = max(1, int((sprite | model).sum()))
    out = {}
    for name, m in reg.items():
        sp, md = sprite & m, model & m
        un = max(1, int((sp | md).sum()))
        so, mo = int((sp & ~md).sum()), int((md & ~sp).sum())
        bs, bm = bbox(sp), bbox(md)
        d = None
        if bs and bm:
            d = {"top": (bm[1] - bs[1]) / scale, "bottom": (bm[3] - bs[3]) / scale,
                 "width": ((bm[2] - bm[0]) - (bs[2] - bs[0])) / scale,
                 "height": ((bm[3] - bm[1]) - (bs[3] - bs[1])) / scale,
                 "centre_x": ((bm[0] + bm[2]) - (bs[0] + bs[2])) / 2 / scale}
        mm = (sp ^ md) & m
        out[name] = {"sprite_px": int(sp.sum()) // scale**2, "model_px": int(md.sum()) // scale**2,
                     "sprite_only_px": so // scale**2, "model_only_px": mo // scale**2,
                     "mismatch_of_total_pct": 100.0 * int(mm.sum()) / total,
                     "region_mismatch_pct": 100.0 * (so + mo) / un,
                     "sprite_bbox": [v / scale for v in bs] if bs else None,
                     "model_bbox": [v / scale for v in bm] if bm else None,
                     "mismatch_bbox": [v / scale for v in bbox(mm)] if mm.any() else None, "delta": d}
    return out


def split_regions_ref(sprite: np.ndarray, model: np.ndarray) -> dict[str, np.ndarray]:
    return split_regions(sprite) if sprite.any() else split_regions(model)


def worst_regions(rep: dict, n: int = 3) -> list[dict]:
    rows = sorted(rep.items(), key=lambda kv: -kv[1]["mismatch_of_total_pct"])
    return [dict(region=k, **{x: v[x] for x in ("mismatch_of_total_pct", "region_mismatch_pct", "mismatch_bbox", "delta")})
            for k, v in rows[:n]]


def channel_mismatch(sp_ch: np.ndarray, md_ch: np.ndarray, both: np.ndarray, regions: dict | None = None) -> dict:
    """Paint-channel disagreement (P/S/T/fixed codes) on pixels inside both silhouettes: % overall and per region."""
    both = both & (sp_ch != 255)
    bad = (sp_ch != md_ch) & both
    n = max(1, int(both.sum()))
    res = {"pct": 100.0 * int(bad.sum()) / n}
    if regions:
        res["regions"] = {k: 100.0 * int((bad & m).sum()) / max(1, int((both & m).sum())) for k, m in regions.items()}
    return res


# ---------------------------------------------------------------- images
def _pil():
    from PIL import Image
    return Image


def edges(lum: np.ndarray) -> np.ndarray:
    gy, gx = np.gradient(lum.astype(float))
    g = np.hypot(gx, gy)
    return g > max(8.0, g.max() * 0.18)


def ch_codes(rgb: np.ndarray, a: np.ndarray) -> np.ndarray:
    """Unlit channel render -> 0 P (red), 1 S (green), 2 T (blue), 3 fixed (grey/other)."""
    r, g, b = [rgb[..., i].astype(int) for i in range(3)]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    code = np.full(r.shape, 3, dtype=np.uint8)
    col = (mx - mn) > 40
    code[col & (r >= g) & (r >= b)] = 0
    code[col & (g > r) & (g >= b)] = 1
    code[col & (b > r) & (b > g)] = 2
    code[a < 128] = 255
    return code


CH = {"P": 0, "S": 1, "T": 2, "#": 3}


def rows_to_codes(rows: list[str]) -> np.ndarray:
    return np.array([[CH.get(c, 255) for c in r] for r in rows], dtype=np.uint8)


class Canvas:
    """Native-pixel rectangle at 4x (origin ox, oy in native screen/sprite coords)."""

    def __init__(self, ox: int, oy: int, w: int, h: int):
        self.ox, self.oy, self.w, self.h = ox, oy, w, h

    def put(self, img, x: float, y: float, w: float, h: float, resample=None):
        """Draw RGBA PIL `img` scaled into native rect (x,y,w,h) onto a transparent 4x canvas."""
        Image = _pil()
        resample = resample or Image.LANCZOS
        c = Image.new("RGBA", (self.w * S, self.h * S), (0, 0, 0, 0))
        r = img.convert("RGBA").resize((max(1, round(w * S)), max(1, round(h * S))), resample)
        _paste_clip(c, r, round((x - self.ox) * S), round((y - self.oy) * S))
        return c


def _paste_clip(dst, src, px: int, py: int) -> None:
    w, h = dst.size
    sx0, sy0 = max(0, -px), max(0, -py)
    sx1, sy1 = min(src.width, w - px), min(src.height, h - py)
    if sx1 <= sx0 or sy1 <= sy0:
        return
    dst.alpha_composite(src.crop((sx0, sy0, sx1, sy1)), (px + sx0, py + sy0))


# ---------------------------------------------------------------- reference data
def load_sprite_tt(har: str, v: int):
    d = ROOT / f"reference/local/turntable/{har}"
    Image = _pil()
    idx = json.loads((d / "index.json").read_text())["frames"][v]
    im = Image.open(d / f"f{v:02d}.png").convert("RGBA")
    rows = json.loads((d / f"f{v:02d}.json").read_text())["rows"]
    return im, idx, rows


def turntable_box(har: str) -> tuple[int, int, int, int]:
    fr = json.loads((ROOT / f"reference/local/turntable/{har}/index.json").read_text())["frames"]
    fr = [f for f in fr if f["w"] <= 320 and f["h"] <= 200]
    x0, y0 = min(f["x"] for f in fr), min(f["y"] for f in fr)
    x1, y1 = max(f["x"] + f["w"] for f in fr), max(f["y"] + f["h"] for f in fr)
    return x0, y0, x1 - x0, y1 - y0


def hull_scales() -> dict:
    """World units per MECHLAB sprite pixel (armature property hull_s written by sculpt_clean.writer) per HAR; read
    once with `blender -b art_source/blender/<har>.blend` and cached in reference/local/hangar_overlay/hull_s.json."""
    f = OUT / "hull_s.json"
    cache = json.loads(f.read_text()) if f.exists() else {}
    probe = Path.home() / ".hermes/cache/scratch/hull_s_probe.py"
    for har in HARS:
        if har in cache:
            continue
        probe.parent.mkdir(parents=True, exist_ok=True)
        probe.write_text("import bpy\nr = next(o for o in bpy.data.objects if o.type == 'ARMATURE')\nprint('HULL_S', float(r['hull_s']))\n")
        r = subprocess.run(["nice", "-n", "19", "blender", "-b", str(ROOT / f"art_source/blender/{har}.blend"), "-P", str(probe)],
                           capture_output=True, text=True, timeout=300)
        m = [ln for ln in r.stdout.splitlines() if ln.startswith("HULL_S ")]
        if not m:
            raise RuntimeError(f"hull_s missing for {har}: {r.stdout[-300:]} {r.stderr[-200:]}")
        cache[har] = float(m[0].split()[1])
        OUT.mkdir(parents=True, exist_ok=True)
        f.write_text(json.dumps(cache, indent=1))
    return cache


def calibrated_rect(tdr, tt_ext: float, hull_s: float):
    """Turntable texture rect at 1:1 with the sprite grid: side = viewport ortho size / hull_s logical px, same centre
    as the game rect (the bottom-centre alignment shift replaces the centre)."""
    side = tt_ext / hull_s
    return (tdr[0] + tdr[2] / 2 - side / 2, tdr[1] + tdr[3] / 2 - side / 2, side, side)


def run_godot(har: str, views: list[int], sign: float, arm: float, out: Path) -> None:
    box = turntable_box(har)
    import os
    env = dict(os.environ, WAYLAND_DISPLAY="wayland-1", XDG_RUNTIME_DIR=f"/run/user/{os.getuid()}")
    cmd = ["nice", "-n", "19", "godot", "--path", str(ROOT), "--display-driver", "wayland", "-s", "tools/dev/hangar_views.gd",
           "--", f"--har={har}", "--box=" + ",".join(map(str, box)), "--views=" + ",".join(map(str, views)),
           f"--sign={sign}", f"--arm={arm}", f"--out={out}"]
    r = subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=600)
    if not (out / "meta.json").exists():
        raise RuntimeError(f"godot failed for {har}: {r.stdout[-400:]} {r.stderr[-400:]}")


def model_layers(canvas: Canvas, grey, ch, rect):
    """Grey + channel renders drawn into the canvas; returns (rgba grey, alpha mask, channel codes)."""
    g = canvas.put(grey, *rect)
    c = canvas.put(ch, *rect, resample=_pil().BILINEAR)
    ga = np.array(g)
    ca = np.array(c)
    return ga, ga[..., 3] >= 128, ch_codes(ca[..., :3], ca[..., 3])


def aligned_model(canvas: Canvas, grey, ch, rect, sp_mask: np.ndarray):
    """Model at the given (game) rect, then shifted (no rescale) so its silhouette's bottom-centre lands on the
    sprite's: returns layers + the shift applied in native px (= the game placement error)."""
    g, m, c = model_layers(canvas, grey, ch, rect)
    bs, bm = bbox(sp_mask), bbox(m)
    if bs is None or bm is None:
        return g, m, c, (0.0, 0.0)
    dx = ((bs[0] + bs[2]) - (bm[0] + bm[2])) / 2.0 / S
    dy = (bs[3] - bm[3]) / S
    r2 = (rect[0] + dx, rect[1] + dy, rect[2], rect[3])
    g, m, c = model_layers(canvas, grey, ch, r2)
    return g, m, c, (dx, dy)


def sprite_layers(canvas: Canvas, im, x: float, y: float, mask_rows: list[str] | None, robot_only: bool):
    """Sprite at native resolution -> 4x nearest canvas; mask and channel codes from the json rows."""
    Image = _pil()
    w, h = im.size
    c = Image.new("RGBA", (canvas.w * S, canvas.h * S), (0, 0, 0, 0))
    r = im.resize((w * S, h * S), Image.NEAREST)
    _paste_clip(c, r, round((x - canvas.ox) * S), round((y - canvas.oy) * S))
    arr = np.array(c)
    codes = np.full((canvas.h * S, canvas.w * S), 255, dtype=np.uint8)
    if mask_rows is not None:
        rc = np.kron(rows_to_codes(mask_rows), np.ones((S, S), dtype=np.uint8))
        full = np.full_like(codes, 255)
        px, py = round((x - canvas.ox) * S), round((y - canvas.oy) * S)
        y0, x0 = max(0, py), max(0, px)
        y1, x1 = min(codes.shape[0], py + rc.shape[0]), min(codes.shape[1], px + rc.shape[1])
        full[y0:y1, x0:x1] = rc[y0 - py:y1 - py, x0 - px:x1 - px]
        codes = full
    mask = codes != 255
    if robot_only:  # P/S/T pixels only (cage = '#'); the VS art is hatched, so close 2 px gaps at native resolution
        nat = rows_to_codes(mask_rows) <= 2
        nat = erode(dilate(nat, 2), 2)
        mf = np.kron(nat, np.ones((S, S), dtype=bool))
        mask = np.zeros_like(codes, dtype=bool)
        px, py = round((x - canvas.ox) * S), round((y - canvas.oy) * S)
        y0, x0 = max(0, py), max(0, px)
        y1, x1 = min(mask.shape[0], py + mf.shape[0]), min(mask.shape[1], px + mf.shape[1])
        mask[y0:y1, x0:x1] = mf[y0 - py:y1 - py, x0 - px:x1 - px]
    if mask_rows is None:
        mask = arr[..., 3] >= 128
    return arr, mask, codes


def lum(arr: np.ndarray) -> np.ndarray:
    return arr[..., :3].astype(float) @ np.array([0.299, 0.587, 0.114])


def panels(sp_rgba, sp_mask, md_rgba, md_mask, sp_ch, md_ch, tag_hd: bool = False) -> list:
    Image = _pil()
    H, W = sp_mask.shape
    bg = np.zeros((H, W, 3), np.uint8) + np.array([34, 36, 44], np.uint8)

    def comp(rgba, mask=None):
        a = (rgba[..., 3:4] / 255.0) if mask is None else mask[..., None].astype(float)
        return (rgba[..., :3] * a + bg * (1 - a)).astype(np.uint8)

    p_sp = comp(sp_rgba, sp_mask)
    p_md = comp(md_rgba)
    blend = ((p_sp.astype(int) + p_md.astype(int)) // 2).astype(np.uint8)
    d = bg.copy()
    d[sp_mask & md_mask] = (90, 90, 90)
    d[sp_mask & ~md_mask] = (230, 40, 40)
    d[md_mask & ~sp_mask] = (40, 220, 60)
    # key edges: sprite red, model green (both yellow) over the dimmed blend
    es = edges(lum(p_sp))
    em = edges(lum(p_md))
    ed = (blend * 0.45).astype(np.uint8)
    ed[es] = (255, 60, 60)
    ed[em] = (60, 255, 90)
    ed[es & em] = (255, 255, 60)
    # paint channel mismatch inside the overlap (4x): grey = same, magenta = differs, dark = no overlap
    cm = bg.copy()
    both = sp_mask & md_mask
    same = both & (sp_ch == md_ch)
    cm[both] = (255, 0, 200)
    cm[same] = (70, 110, 70)
    cm[sp_mask & ~md_mask] = (120, 40, 40)
    cm[md_mask & ~sp_mask] = (40, 90, 50)
    return [Image.fromarray(x) for x in (p_sp, p_md, blend, d, ed, cm)]


TITLES = ["original", "model", "50% blend", "red sprite-only / green model-only", "edges red sprite, green model", "paint channel mismatch (magenta)"]


def process_view(har, label, sp_rgba, sp_mask, sp_ch, md_g, md_mask, md_ch, tag=""):
    both = sp_mask & md_mask
    st = diff_stats(sp_mask, md_mask)
    rep = region_report(sp_mask, md_mask)
    reg = split_regions_ref(sp_mask, md_mask)
    cm = channel_mismatch(sp_ch, md_ch, both, reg)
    bs, bm = bbox(sp_mask), bbox(md_mask)
    res = {"view": label, **st, "channel_mismatch_pct": cm["pct"], "channel_mismatch_by_region": cm["regions"],
           "sprite_bbox": [v / S for v in bs] if bs else None, "model_bbox": [v / S for v in bm] if bm else None,
           "regions": rep, "worst": worst_regions(rep)}
    if bs and bm:
        res["height_delta_px"] = ((bm[3] - bm[1]) - (bs[3] - bs[1])) / S
        res["width_delta_px"] = ((bm[2] - bm[0]) - (bs[2] - bs[0])) / S
    res["tag"] = tag
    return res, panels(sp_rgba, sp_mask, md_g, md_mask, sp_ch, md_ch)


def build_sheet(rows: list[tuple[str, list]], path: Path) -> None:
    from PIL import ImageDraw
    Image = _pil()
    pw, ph = rows[0][1][0].size
    head, pad = 26, 6
    sh = Image.new("RGB", (pw * 6 + pad * 7, (ph + head) * len(rows) + pad), (16, 16, 20))
    d = ImageDraw.Draw(sh)
    y = 0
    for k, (label, ims) in enumerate(rows):
        d.text((pad, y + 4), label, fill=(210, 230, 210))
        if k == 0:
            for j, t in enumerate(TITLES):
                d.text((pad + j * (pw + pad) + 300, y + 4), t, fill=(150, 180, 150))
        for j, im in enumerate(ims):
            sh.paste(im, (pad + j * (pw + pad), y + head))
        y += ph + head
    path.parent.mkdir(parents=True, exist_ok=True)
    sh.save(path)


# ---------------------------------------------------------------- per-HAR pipeline
def tt_canvas(har: str) -> Canvas:
    x, y, w, h = turntable_box(har)
    return Canvas(x - 6, y - 6, w + 12, h + 12)


def eval_tt(har: str, v: int, rdir: Path, meta: dict, canvas: Canvas, scale: str = "calibrated", hull_s: float = 0.0):
    Image = _pil()
    sp_im, fr, rows = load_sprite_tt(har, v)
    sp_rgba, sp_mask, sp_ch = sprite_layers(canvas, sp_im, fr["x"], fr["y"], rows, robot_only=False)
    t = meta["tdr"]
    if scale == "calibrated":
        t = calibrated_rect(t, meta["tt_ext"], hull_s)
    grey = Image.open(rdir / f"tt{v:02d}_grey.png")
    ch = Image.open(rdir / f"tt{v:02d}_ch.png")
    md_g, md_mask, md_ch, off = aligned_model(canvas, grey, ch, t, sp_mask)
    res, ims = process_view(har, f"MECHLAB {v} (yaw {v * 18})", sp_rgba, sp_mask, sp_ch, md_g, md_mask, md_ch)
    res["game_offset_px"] = list(off)  # shift needed to bottom-centre align = placement error of mechlab.gd
    return res, ims


def rep_k(sh: int, scale: str, bb, sb) -> float:
    """Canvas px (4x) per render px of the 720-high repair texture. game: viewport height = the whole VS sprite
    height (plug_report.gd, REPAIR_BODY empty). calibrated: the VS art has its own scale (not MECHLAB's, no hull_s
    grid), so the model's head-to-feet height is fitted to the robot mask's (cage excluded)."""
    if scale == "calibrated":
        return (sb[3] - sb[1]) / float(bb[3] - bb[1])
    return sh * S / 720.0

def eval_rep(har: str, rdir: Path, meta: dict, scale: str = "calibrated", hull_s: float = 0.0):
    """Repair-bay front. Returns (result, panels); result["rep_k"] = canvas px per render px used."""
    Image = _pil()
    d = ROOT / "reference/local/vs_front"
    info = json.loads((d / f"{har}.json").read_text())
    sw, sh = info["w"], info["h"]
    canvas = Canvas(-44, -8, sw + 88, sh + 16)
    sp_im = Image.open(d / f"{har}.png").convert("RGBA")
    sp_rgba, sp_mask, sp_ch = sprite_layers(canvas, sp_im, 0, 0, info["rows"], robot_only=True)
    grey = Image.open(rdir / "rep_grey.png")
    ch = Image.open(rdir / "rep_ch.png")
    # model alpha bbox in its own render to align bottom-centre on the sprite's robot mask bbox
    a = np.array(grey)[..., 3] >= 128
    bb = bbox(a)
    sb = bbox(sp_mask)
    if bb is None or sb is None:
        raise RuntimeError("empty mask")
    k = rep_k(sh, scale, bb, sb)
    gx = ((bb[0] + bb[2]) / 2) * k
    gy = bb[3] * k
    px = (sb[0] + sb[2]) / 2 - gx
    py = sb[3] - gy
    rect = ((px / S) + canvas.ox, (py / S) + canvas.oy, grey.width * k / S, grey.height * k / S)
    md_g, md_mask, md_ch = model_layers(canvas, grey, ch, rect)
    label = "REPAIR VS a5 (arms %.0f deg)" % meta["arm"]
    res, ims = process_view(har, label, sp_rgba, sp_mask, sp_ch, md_g, md_mask, md_ch)
    res["rep_k"] = k
    return res, ims


def erode(m: np.ndarray, r: int) -> np.ndarray:
    return ~dilate(~m, r)


def dilate(m: np.ndarray, r: int) -> np.ndarray:
    out = m.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            out |= np.roll(np.roll(m, dy, 0), dx, 1)
    return out


def hd_vs(har: str):
    """HD VS front (4x native, Remastered pack) or None."""
    sys.path.insert(0, str(ROOT / "tools/extraction"))
    try:
        from extract_hd_reference import HD, Pack
        from extract_local import RAW
        from omf_formats import read_bk
    except Exception:
        return None
    if not (HD / "index.json").exists():
        return None
    vs = read_bk((RAW / "VS.BK").read_bytes()).anims[5].animation
    return Pack().image(vs.sprites[HARS.index(har)], "scene-VS")


def game_scale_ratio(meta: dict, hull_s: float, rep_cal: dict, rep_game: dict) -> dict:
    """In-game scale / reference scale. hangar: turntable_draw_rect vs true 1:1 (1.0 = the MECHLAB sprite pixel grid).
    repair: the game's fit (viewport = whole VS sprite height) vs the robot-height fit (the VS art has no hull_s grid)."""
    t = meta["tdr"]
    return {"hangar": (t[2] / meta["tt_ext"]) * hull_s, "repair": rep_game["rep_k"] / rep_cal["rep_k"]}


def run_har(har: str, views: list[int], sign: float, arm: float, reuse: bool, with_hd: bool, work: Path,
            scale: str = "calibrated") -> dict:
    rdir = work / har
    meta_f = rdir / "meta.json"
    if not (reuse and meta_f.exists() and "tt_ext" in json.loads(meta_f.read_text())):
        run_godot(har, views, sign, arm, rdir)
    meta = json.loads(meta_f.read_text())
    hs = hull_scales()[har]
    canvas = tt_canvas(har)
    sh = json.loads((ROOT / f"reference/local/vs_front/{har}.json").read_text())["h"]
    hd = hd_vs(har) if with_hd else None
    report = {"har": har, "sign": meta["sign"], "arm": meta["arm"], "mode": scale, "hull_s": hs,
              "by_scale": {}}
    sheets = {}
    for sc in ("calibrated", "game"):
        vs, rows = [], []
        for v in views:
            res, ims = eval_tt(har, v, rdir, meta, canvas, sc, hs)
            vs.append(res)
            rows.append((res["view"], ims))
        res, ims = eval_rep(har, rdir, meta, sc, hs)
        vs.append(res)
        rows.append((res["view"], ims))
        if hd is not None:
            res, ims = eval_rep_hd(har, rdir, meta, hd, sc, hs)
            vs.append(res)
            rows.append((res["view"], ims))
        report["by_scale"][sc] = vs
        sheets[sc] = rows
    report["game_scale_ratio"] = game_scale_ratio(meta, hs, _rep(report["by_scale"]["calibrated"]), _rep(report["by_scale"]["game"]))
    report["views"] = report["by_scale"][scale]
    build_sheet(sheets[scale], OUT / f"{har}.png")
    return report


def eval_rep_hd(har, rdir, meta, hdim, scale="calibrated", hull_s=0.0):
    """Same as eval_rep but the sprite panel/mask come from the HD VS image (robot = HD alpha near the original robot)."""
    Image = _pil()
    d = ROOT / "reference/local/vs_front"
    info = json.loads((d / f"{har}.json").read_text())
    sw, sh = info["w"], info["h"]
    canvas = Canvas(-44, -8, sw + 88, sh + 16)
    sp_im = Image.open(d / f"{har}.png").convert("RGBA")
    _, o_mask, sp_ch = sprite_layers(canvas, sp_im, 0, 0, info["rows"], robot_only=True)
    c = Image.new("RGBA", (canvas.w * S, canvas.h * S), (0, 0, 0, 0))
    _paste_clip(c, hdim.resize((sw * S, sh * S), Image.LANCZOS), round(-canvas.ox * S), round(-canvas.oy * S))
    hd_rgba = np.array(c)
    hd_mask = (hd_rgba[..., 3] >= 128) & dilate(o_mask[::4, ::4], 2).repeat(4, 0).repeat(4, 1)
    hd_rgba[~hd_mask] = 0
    grey = Image.open(rdir / "rep_grey.png")
    ch = Image.open(rdir / "rep_ch.png")
    bb = bbox(np.array(grey)[..., 3] >= 128)
    sb = bbox(hd_mask)
    if bb is None or sb is None:
        raise RuntimeError("empty mask")
    k = rep_k(sh, scale, bb, sb)
    px = (sb[0] + sb[2]) / 2 - ((bb[0] + bb[2]) / 2) * k
    py = sb[3] - bb[3] * k
    rect = ((px / S) + canvas.ox, (py / S) + canvas.oy, grey.width * k / S, grey.height * k / S)
    md_g, md_mask, md_ch = model_layers(canvas, grey, ch, rect)
    return process_view(har, "HD VS a5 - AI may have artifacts", hd_rgba, hd_mask, sp_ch, md_g, md_mask, md_ch,
                        "AI may have artifacts")


def pick_sign(arm: float, views: list[int], work: Path) -> float:
    """MECHLAB turns one way: render Jaguar both ways and keep the sign with the higher mean IoU on views 3/5/15."""
    best, bs = -1.0, 1.0
    canvas = tt_canvas("jaguar")
    for sg in (1.0, -1.0):
        d = work / f"_sign{int(sg)}"
        run_godot("jaguar", [3, 5, 15], sg, arm, d)
        meta = json.loads((d / "meta.json").read_text())
        m = float(np.mean([eval_tt("jaguar", v, d, meta, canvas, "game")[0]["iou"] for v in (3, 5, 15)]))
        print("sign", sg, "mean IoU(3,5,15) =", round(m, 3))
        if m > best:
            best, bs = m, sg
    return bs


# ---------------------------------------------------------------- doc
def fmt_worst(v: dict) -> str:
    out = []
    for w in v["worst"][:3]:
        d = w["delta"] or {}
        extra = ""
        if d:
            extra = " (top %+.1f, w %+.1f px)" % (d["top"], d["width"])
        out.append("%s %.0f%%%s" % (w["region"], w["mismatch_of_total_pct"], extra))
    return ", ".join(out)


def _rep(vs: list) -> dict:
    return [v for v in vs if v["view"].startswith("REPAIR")][0]


def write_doc(reports: list[dict]) -> None:
    cal = lambda r: r["by_scale"]["calibrated"]  # noqa: E731
    gam = lambda r: r["by_scale"]["game"]  # noqa: E731

    def score(r):
        return (cal(r)[0]["iou"] + _rep(cal(r))["iou"]) / 2

    def meanf(vs):
        return float(np.mean([v["iou"] for v in vs if v["view"].startswith("MECHLAB")]))

    ranked = sorted(reports, key=lambda r: -score(r))
    L = [MARK[0], "",
         "Generated by `tools/comparison/hangar_overlay.py` (numbers only; sheets live in git-ignored `reference/local/hangar_overlay/`).",
         "",
         "**Two scales.** `calibrated` (the default, `--scale calibrated`) draws the model at the true MECHLAB turntable calibration "
         "(1 sprite px = `hull_s` world units, the camera of `tools/blender/mechlab_render.py`), no per-HAR rescale, only translated so "
         "its bottom-centre sits on the sprite's (repair-bay column: the VS art has its own scale, so the model is fitted to the robot mask height). `game` (`--scale game`) is what the in-game hangar draws: `HarStage3D.turntable_draw_rect` "
         "(model height fitted to the sprite box) and, in the repair bay, model height = sprite height. The game hangar scale is 0.76-1.05 of "
         "1:1 (see the scale table), so the `game` numbers (head 'N px short', width -12 px...) are largely a scale artefact; trust `calibrated` "
         "for model errors and `game` only for what the player sees.",
         "",
         "IoU over the silhouettes at 4x; sprite-only / model-only are %% of the union; `chan` = %% of overlap pixels whose paint channel "
         "(P/S/T/fixed) differs. VS silhouettes use only P/S/T sprite pixels (the cage is '#'), so they are noisy: read them as a guide. "
         "Region deltas are model - sprite in logical px (top = region top edge, w = region width). "
         "Turntable sign (MECHLAB turn direction) = %+d, repair arms = %.0f deg." % (int(reports[0]["sign"]), reports[0]["arm"]),
         "",
         "## Ranking by calibrated front coherence (mean of MECHLAB 0 and repair-bay front IoU)", "",
         "| # | HAR | MECHLAB 0 IoU cal / game | repair IoU cal / game | mean MECHLAB IoU cal / game | top 3 real problems (calibrated, MECHLAB 0) |",
         "|---|---|---|---|---|---|"]
    for i, r in enumerate(ranked, 1):
        L.append("| %d | %s | %.2f / %.2f | %.2f / %.2f | %.2f / %.2f | %s |" % (
            i, r["har"], cal(r)[0]["iou"], gam(r)[0]["iou"], _rep(cal(r))["iou"], _rep(gam(r))["iou"],
            meanf(cal(r)), meanf(gam(r)), fmt_worst(cal(r)[0])))
    L += ["", "## In-game hangar/repair scale vs true 1:1 (`game_scale_ratio`)", "",
          "1.00 = the sprite pixel grid. `hangar` = `HarStage3D.turntable_draw_rect` (what mechlab.gd draws), `repair` = the plug-report "
          "repair-bay fit (viewport = the whole VS sprite height, cage included) relative to a robot-height fit (the VS art is not on the "
          "MECHLAB grid, so its `calibrated` column fits the model's head-to-feet height to the robot mask). Below 1.00 the in-game model "
          "is smaller than the original sprite. Finding only: the game rendering is unchanged.", "",
          "| HAR | hull_s (m/px) | hangar ratio | hangar % off 1:1 | repair ratio | repair % off 1:1 |", "|---|---|---|---|---|---|"]
    for h in HARS:
        r = [x for x in reports if x["har"] == h][0]
        g = r["game_scale_ratio"]
        L.append("| %s | %.5f | %.3f | %+.1f | %.3f | %+.1f |" % (h, r["hull_s"], g["hangar"], 100 * (g["hangar"] - 1), g["repair"], 100 * (g["repair"] - 1)))
    L += ["", "## Per HAR and view (calibrated | game)", ""]
    for r in sorted(reports, key=lambda r: HARS.index(r["har"])):
        L += ["### " + r["har"], "", "| view | IoU cal / game | sprite-only % cal / game | model-only % cal / game | chan % (cal) | height d px cal / game | width d px cal / game | worst regions calibrated | worst regions game |",
              "|---|---|---|---|---|---|---|---|---|"]
        for vc, vg in zip(cal(r), gam(r)):
            def hd(v, k):
                return "%+.1f" % v[k] if k in v else "-"
            L.append("| %s | %.2f / %.2f | %.1f / %.1f | %.1f / %.1f | %.0f | %s / %s | %s / %s | %s | %s |" % (
                vc["view"], vc["iou"], vg["iou"], vc["sprite_only_pct"], vg["sprite_only_pct"], vc["model_only_pct"], vg["model_only_pct"],
                vc["channel_mismatch_pct"], hd(vc, "height_delta_px"), hd(vg, "height_delta_px"), hd(vc, "width_delta_px"),
                hd(vg, "width_delta_px"), fmt_worst(vc), fmt_worst(vg)))
        L += ["", "Region offsets at MECHLAB 0 (model - sprite, logical px): top / bottom / width, calibrated | game", "",
              "| region | cal top | cal bottom | cal width | game top | game bottom | game width |", "|---|---|---|---|---|---|---|"]
        rc, rg = cal(r)[0]["regions"], gam(r)[0]["regions"]
        for k in REGIONS:
            dc, dg = rc[k]["delta"], rg[k]["delta"]
            f = lambda d, q: "%+.1f" % d[q] if d else "-"  # noqa: E731
            L.append("| %s | %s | %s | %s | %s | %s | %s |" % (k, f(dc, "top"), f(dc, "bottom"), f(dc, "width"), f(dg, "top"), f(dg, "bottom"), f(dg, "width")))
        L.append("")
    L.append(MARK[1])
    gen = "\n".join(L)
    old = DOC.read_text() if DOC.exists() else "# Hangar overlay: model vs original hangar/repair pictures\n\n"
    if MARK[0] in old:
        a, b = old.split(MARK[0], 1)
        b = b.split(MARK[1], 1)[1]
        new = a + gen + b
    else:
        new = old + "\n" + gen + "\n"
    DOC.parent.mkdir(parents=True, exist_ok=True)
    DOC.write_text(new)


def main(argv: list[str]) -> None:
    views = [0, 3, 5, 10, 15]
    sign: float | str = "auto"
    arm = 48.0
    reuse = "--reuse" in argv
    with_hd = "--no-hd" not in argv
    scale = "calibrated"
    it = iter(argv)
    names = []
    for a in it:
        if a == "--views":
            views = [int(x) for x in next(it).split(",")]
        elif a == "--sign":
            sign = next(it)
        elif a == "--scale":
            scale = next(it)
            assert scale in ("calibrated", "game"), scale
        elif a == "--arm":
            arm = float(next(it))
        elif not a.startswith("-"):
            names.append(a)
    names = names or HARS
    work = Path.home() / ".hermes/cache/scratch/hov"
    OUT.mkdir(parents=True, exist_ok=True)
    sf = OUT / "sign.json"
    if sign == "auto":
        if sf.exists():
            sign = json.loads(sf.read_text())["sign"]
        else:
            sign = pick_sign(arm, views, work)
            sf.write_text(json.dumps({"sign": sign}))
    sign = float(sign)
    rf = OUT / "report.json"
    allr = {r["har"]: r for r in json.loads(rf.read_text())} if rf.exists() else {}
    for h in names:
        print("==", h, flush=True)
        allr[h] = run_har(h, views, sign, arm, reuse, with_hd, work, scale)
        rf.write_text(json.dumps(list(allr.values()), indent=1))
        for v in allr[h]["views"]:
            print("  %-34s IoU %.2f (other scale %.2f)  sprite-only %.1f%%  model-only %.1f%%  chan %.0f%%" % (
                v["view"], v["iou"], [w for w in allr[h]["by_scale"]["game" if scale == "calibrated" else "calibrated"] if w["view"] == v["view"]][0]["iou"],
                v["sprite_only_pct"], v["model_only_pct"], v["channel_mismatch_pct"]), flush=True)
        print("  game_scale_ratio", allr[h]["game_scale_ratio"], flush=True)
    if all(h in allr for h in HARS):
        write_doc([allr[h] for h in HARS])
        print("doc", DOC)


if __name__ == "__main__":
    main(sys.argv[1:])
