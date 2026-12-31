#!/usr/bin/env python3
"""Animated sprite-vs-3D comparison videos + per-bone jump analysis (driver of tools/dev/har_anim_video.gd).

  env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with pillow python tools/dev/har_anim_video.py \
      render --har jaguar --moves idle,walk_fwd,punch --out ~/.hermes/cache/scratch/review/anim_videos
  ... analyze --har jaguar [--moves 11,10,42] [--top 10]       (poses.json only, no display needed)
  ... scale   --out /abs/dir                                    (fight-view scale table of all 11 HARs)

Videos are encoded at 30 fps from one image per game tick (1 tick = 28 ms = 35.7/s at speed 10), so playback is
0.84x real time. Output contains original-game sprites: never commit it.
"""
import argparse, json, math, os, subprocess, sys, shutil
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
ANIM_NAMES = {1: "jumping", 2: "stand-up", 3: "stunned", 4: "crouch", 5: "stand-block", 6: "crouch-block", 9: "damage",
              10: "walking", 11: "idle", 12: "scrap", 48: "victory", 49: "defeat"}


ALIAS = {"throw": "20", "throw2": "22", "hit": "9", "victory": "48", "defeat": "49"}  # Jaguar AF ids; see docs/comparison/ANIM_VIDEO.md
CYCLIC = ("idle", "walk_fwd", "walk_back", "crouch", "block", "victory")


def godot(args, display=True):
    env = dict(os.environ)
    env.setdefault("XDG_RUNTIME_DIR", "/run/user/%d" % os.getuid())
    env.setdefault("WAYLAND_DISPLAY", "wayland-1")
    cmd = ["nice", "-n", "19", "godot", "--path", str(REPO), "--display-driver", "wayland",
           "-s", "tools/dev/har_anim_video.gd", "--"] + args
    r = subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=1500)
    sys.stdout.write("".join(l + "\n" for l in r.stdout.splitlines() if l.startswith(("MOVE", "SCALE", "SCRIPT"))))
    if r.returncode != 0 or "SCRIPT ERROR" in r.stdout + r.stderr:
        sys.stderr.write(r.stdout[-2000:] + r.stderr[-2000:])


def font(size):
    from PIL import ImageFont
    for p in ("/usr/share/fonts/dejavu-sans-mono-fonts/DejaVuSansMono.ttf", "/usr/share/fonts/dejavu/DejaVuSansMono.ttf"):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default(size)


def label(meta, t, har, move, hdr_h=56):
    return "%s  move %s (anim %d %s)  tick %d/%d (%.2fs)  sprite %d  IoU %.2f  flip %d" % (
        har.upper(), move, t["anim"], ANIM_NAMES.get(t["anim"], "move"), t["tick"], len(meta["ticks"]) - 1,
        t["tick"] * meta["ms_per_tick"] / 1000.0, t["sprite"], t["iou"], t["flip"])


def stats(meta):
    ts = meta["ticks"]
    # cycle seams (move restart / return to idle) are artefacts of looping the clip, not of the animation: skip them
    for i, t in enumerate(ts):
        t["seam"] = i == 0 or t["cycle"] != ts[i - 1]["cycle"] or t["anim"] != ts[i - 1]["anim"]
    ious = [t["iou"] for t in ts if t["spr_px"] > 0]
    d = {"ticks": len(ts), "iou_mean": sum(ious) / max(len(ious), 1), "iou_min": min(ious, default=0),
         "max_spr_chg": max((t["spr_chg"] for t in ts if not t["seam"]), default=0),
         "max_mod_chg": max((t["mod_chg"] for t in ts if not t["seam"]), default=0),
         "no_pose_ticks": sum(1 for t in ts if not t["has_pose"])}
    diffs = [(abs(t["mod_chg"] - t["spr_chg"]), t["tick"]) for t in ts if not t["seam"]]
    d["max_chg_gap"], d["max_chg_gap_tick"] = max(diffs, default=(0, 0))
    d["max_model_jump_tick"] = max(((t["mod_chg"], t["tick"]) for t in ts if not t["seam"]), default=(0, 0))[1]
    return d


def build(raw_dir, out_dir, har, move, fps):
    from PIL import Image, ImageDraw
    meta = json.load(open(raw_dir / "meta.json"))
    ts = meta["ticks"]
    lab = Path(str(raw_dir) + "_lab")
    shutil.rmtree(lab, ignore_errors=True)
    lab.mkdir()
    f1, f2 = font(18), font(15)
    frames = []
    for t in ts:
        im = Image.open(raw_dir / ("f%04d.png" % t["tick"])).convert("RGB")
        w, h = im.size
        hh = 56
        canvas = Image.new("RGB", (w, h + hh + (h + hh) % 2), (20, 20, 24))
        canvas.paste(im, (0, hh))
        d = ImageDraw.Draw(canvas)
        d.text((8, 6), label(meta, t, har, move), fill=(235, 235, 235), font=f1)
        pw = (w - 4) // 3
        for i, s in enumerate(("ORIGINAL SPRITE (AF data)", "3D MODEL (HarView3D, fight path)", "OVERLAY orange=sprite grey=model")):
            d.text((8 + i * (pw + 2), 32), s, fill=(255, 170, 60) if i != 1 else (150, 200, 255), font=f2)
        p = lab / ("f%04d.png" % t["tick"])
        canvas.save(p)
        frames.append(p)
    mp4 = out_dir / ("%s_%s.mp4" % (har, move))
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-framerate", str(fps), "-i", str(lab / "f%04d.png"), "-c:v", "libx264",
                    "-pix_fmt", "yuv420p", "-crf", "20", "-movflags", "+faststart", str(mp4)], check=True)
    # poster: 6 frames evenly over time, 2 columns
    act = [t["tick"] for t in ts if t["cycle"] == ts[0]["cycle"] and (move in CYCLIC or t["anim"] != 11)] or list(range(len(ts)))
    idx = [act[round(i * (len(act) - 1) / 5)] for i in range(6)]  # 6 ticks across the first run of the move
    ims = [Image.open(frames[i]).convert("RGB") for i in idx]
    w, h = ims[0].size
    w2, h2 = w // 2, h // 2
    post = Image.new("RGB", (w2 * 2, h2 * 3))
    for k, im in enumerate(ims):
        post.paste(im.resize((w2, h2), Image.LANCZOS), ((k % 2) * w2, (k // 2) * h2))
    post.save(out_dir / ("%s_%s_poster.png" % (har, move)))
    st = stats(meta)
    json.dump(st, open(out_dir / ("%s_%s.stats.json" % (har, move)), "w"))
    shutil.rmtree(lab, ignore_errors=True)
    return st


# ---- per-bone rotation jumps from poses.json --------------------------------------------------------

def qmul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
            aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz)


def qinv(a):
    n = sum(c * c for c in a) or 1.0
    return (-a[0] / n, -a[1] / n, -a[2] / n, a[3] / n)


def qangle(q):
    w = max(-1.0, min(1.0, abs(q[3]) / math.sqrt(sum(c * c for c in q))))
    return math.degrees(2 * math.acos(w))


def bone_quats(pose, bones):
    out = {}
    for b in bones:
        t = pose["b"].get(b)
        out[b] = tuple(t[:4]) if t and len(t) >= 7 else (0.0, 0.0, 0.0, 1.0)
    return out


def local_jump(qa, qb, bone, parent):
    """Angle (deg) between the PARENT-RELATIVE orientation of `bone` in pose a and b (rest-independent)."""
    if parent is None:
        return qangle(qmul(qinv(qa[bone]), qb[bone]))
    return qangle(qmul(qmul(qinv(qa[bone]), qa[parent]), qmul(qinv(qb[parent]), qb[bone])))


def played_pairs(raw_root, har):
    """(anim, sprite_a, sprite_b) transitions actually played in the recorded clips (same anim, consecutive distinct sprites)."""
    pairs = {}
    for p in sorted(Path(raw_root).glob("%s_*/meta.json" % har)):
        ts = json.load(open(p))["ticks"]
        for x, y in zip(ts, ts[1:]):
            if x["anim"] == y["anim"] and x["sprite"] != y["sprite"]:
                pairs[(str(x["anim"]), str(x["sprite"]), str(y["sprite"]))] = 1
    return list(pairs)


def analyze(har, pairs, bones_json):
    """Per bone parent-relative rotation jump (deg) for every played frame transition, worst first."""
    lib = json.load(open(REPO / ("data/hars/%s/poses.json" % har)))
    bones = lib["bones"]
    bj = json.load(open(bones_json))
    parent = {b: (bj["bones"][p] if p >= 0 else None) for b, p in zip(bj["bones"], bj["parent"])}
    rows = []
    for mv, a, b in pairs:
        fr = lib["poses"].get(mv, {})
        if a not in fr or b not in fr:
            continue
        qa, qb = bone_quats(fr[a], bones), bone_quats(fr[b], bones)
        for bone in bones:
            rows.append((local_jump(qa, qb, bone, parent.get(bone)), mv, a, b, bone))
    rows.sort(reverse=True)
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["render", "analyze", "scale"])
    ap.add_argument("--har", default="jaguar")
    ap.add_argument("--moves", default="idle")
    ap.add_argument("--out", default=str(Path.home() / ".hermes/cache/scratch/review/anim_videos"))
    ap.add_argument("--colors", default="0,1,2")
    ap.add_argument("--mirror", action="store_true")
    ap.add_argument("--min-s", default="3")
    ap.add_argument("--max-s", default="6")
    ap.add_argument("--fps", default="30")
    ap.add_argument("--top", type=int, default=10)
    ap.add_argument("--keep-raw", action="store_true")
    ap.add_argument("--reuse-raw", action="store_true", help="skip the Godot render, rebuild videos from <out>/raw")
    a = ap.parse_args()
    out = Path(a.out).expanduser()
    out.mkdir(parents=True, exist_ok=True)
    moves = [m for m in a.moves.split(",") if m]
    if a.cmd == "scale":
        godot(["--scale-check=%s/scale.json" % out])
        return
    if a.cmd == "render":
        raw = out / "raw"
        gd_moves = [ALIAS.get(m, m) for m in moves]
        gargs = ["--har=" + a.har, "--moves=" + ",".join(gd_moves), "--out=" + str(raw), "--colors=" + a.colors, "--min-s=" + a.min_s,
                 "--max-s=" + a.max_s] + (["--mirror"] if a.mirror else [])
        if not a.reuse_raw:
            godot(gargs)
        for m, gm in zip(moves, gd_moves):
            st = build(raw / ("%s_%s" % (a.har, gm)), out, a.har, m, a.fps)
            print("VIDEO", out / ("%s_%s.mp4" % (a.har, m)), json.dumps({k: round(v, 3) if isinstance(v, float) else v for k, v in st.items()}))
            if not a.keep_raw:
                shutil.rmtree(raw / ("%s_%s" % (a.har, gm)), ignore_errors=True)
        return
    raw = out / "raw"
    pairs = played_pairs(raw, a.har)
    rows = analyze(a.har, pairs, raw / ("%s_bones.json" % a.har))
    print("played transitions: %d, bone rows: %d" % (len(pairs), len(rows)))
    print("| deg | move | frame a->b | bone |\n|---|---|---|---|")
    for d, mv, fa, fb, bone in rows[:a.top]:
        print("| %.0f | %s | %s->%s | %s |" % (d, mv, fa, fb, bone))
    worst = {}
    for d, mv, fa, fb, bone in rows:
        worst[mv] = max(worst.get(mv, 0), d)
    print("per-move worst (deg):", {k: round(v) for k, v in sorted(worst.items(), key=lambda kv: -kv[1])})


if __name__ == "__main__":
    main()
