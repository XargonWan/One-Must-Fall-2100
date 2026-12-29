"""Pose overlay tool: position a HAR model onto an original sprite frame and save the pose (Blender).

Interactive (sprite as semi-transparent camera background, live IoU in the console + panel 'Pose overlay'):
    blender --python tools/blender/pose_overlay.py -- --har electra --move 1 --frame 5
Headless review render (model over the sprite, 50 %) and scripted corrections:
    blender -b --python tools/blender/pose_overlay.py -- --har electra --move 1 --frame 5 --render out.png \
        --set thigh_l=0,0,20,0,0,0 --set root=0,0,0,0.05,0,0 [--save]

Same maths as tools/blender/fit_pose_library_3d.py: the model is yawed by view.json/poses.json yaw_deg and seen
side-on orthographically on the X/Z plane at the sprite scale (1 px = 0.05 m); score = silhouette IoU of the
point proxy (build/<har>/proxy.json, made by export_pose_proxy.py) against the sprite mask. Poses are read from /
written to data/hars/<har>/poses.json (format 2: per bone [qx,qy,qz,qw,dx,dy,dz], global rotation about the rest
pivot + offset, Godot axes); only the chosen move/frame entry is ever replaced; poses.json.bak is written once.
--set bone=rx,ry,rz,ox,oy,oz : extra LOCAL rotation of the bone (degrees, Godot axes X right, Y up, Z to camera,
applied after the stored one) and an extra translation (metres, Godot axes) of the bone and its children.
The numpy core (PoseState, Scorer) has no Blender dependency: fit scripts import it.
Original sprites are read from reference/local (LOCAL ONLY, never commit the renders).
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
ROOT = HERE.parents[1]
PX = 0.05  # m per sprite px
PAD = 40
SC = 4  # render px per sprite px
C = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)  # Blender (x, y, z) -> Godot (x, z, -y)
W_CH = {1: 0.35, 2: 0.2, 3: 0.15}


def rot(axis, a):
    x, y, z = axis
    c, s, t = math.cos(a), math.sin(a), 1 - math.cos(a)
    return np.array([[t * x * x + c, t * x * y - s * z, t * x * z + s * y],
                     [t * x * y + s * z, t * y * y + c, t * y * z - s * x],
                     [t * x * z - s * y, t * y * z + s * x, t * z * z + c]])


def q2m(q):
    x, y, z, w = q
    n = math.sqrt(x * x + y * y + z * z + w * w) or 1.0
    x, y, z, w = x / n, y / n, z / n, w / n
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def m2q(R):
    t = R[0, 0] + R[1, 1] + R[2, 2]
    if t > 0:
        s = math.sqrt(t + 1) * 2
        return ((R[2, 1] - R[1, 2]) / s, (R[0, 2] - R[2, 0]) / s, (R[1, 0] - R[0, 1]) / s, s / 4)
    i = int(np.argmax([R[0, 0], R[1, 1], R[2, 2]]))
    j, k = (i + 1) % 3, (i + 2) % 3
    s = math.sqrt(1 + R[i, i] - R[j, j] - R[k, k]) * 2
    q = [0.0, 0.0, 0.0, (R[k, j] - R[j, k]) / s]
    q[i] = s / 4
    q[j] = (R[j, i] + R[i, j]) / s
    q[k] = (R[k, i] + R[i, k]) / s
    return tuple(q)


def rotvec(v):
    a = float(np.linalg.norm(v))
    return np.eye(3) if a < 1e-12 else rot(np.asarray(v) / a, a)


def angle_of(R):
    return math.acos(max(-1.0, min(1.0, (np.trace(R) - 1) / 2)))


class Rig:
    """Rest data of the point proxy (Blender coords, px)."""

    def __init__(self, har, proxy=None):
        p = json.loads(Path(proxy or ROOT / f"build/{har}/proxy.json").read_text())
        self.bones, self.parent = p["bones"], p["parent"]
        self.head = {b: np.array(p["head"][b]) / PX for b in self.bones}
        self.pts, self.pch = {}, {}
        for b, a in p["points"].items():
            a = np.array(a) / PX
            k = np.sort(np.unique(np.round(a / 0.45).astype(np.int32), axis=0, return_index=True)[1])
            self.pts[b] = a[k] - self.head[b]
            self.pch[b] = np.array(p["pch"][b])[k] if b in p.get("pch", {}) else np.full(len(k), 3)
        self.ch_all = np.concatenate([self.pch[b] for b in self.bones if b in self.pts])


class PoseState:
    """Local rotations L[b] (Blender axes, parent-relative) + root/bone translations T[b] (px, added after FK)."""

    def __init__(self, rig, yaw_deg):
        self.rig, self.yaw = rig, yaw_deg
        self.V = rot((0, 0, 1), -math.radians(yaw_deg))
        self.L = {b: np.eye(3) for b in rig.bones}
        self.T = {b: np.zeros(3) for b in rig.bones}

    def copy(self):
        s = PoseState(self.rig, self.yaw)
        s.L = {b: v.copy() for b, v in self.L.items()}
        s.T = {b: v.copy() for b, v in self.T.items()}
        return s

    @classmethod
    def from_entry(cls, rig, yaw_deg, entry):
        """entry = poses.json {'b': {bone: [q(4), d(3)]}} -> state (exact round trip)."""
        s = cls(rig, yaw_deg)
        Rg, hd = {}, {}
        for b in rig.bones:
            v = (entry or {}).get("b", {}).get(b)
            if v is None:
                Rg[b], hd[b] = np.eye(3), rig.head[b].copy()
            else:
                Rg[b] = C.T @ q2m(v[:4]) @ C
                hd[b] = rig.head[b] + (C.T @ np.array(v[4:7])) / PX
        for b in rig.bones:
            p = rig.parent[b]
            Rp = Rg[p] if p else np.eye(3)
            s.L[b] = Rp.T @ Rg[b]
            hp = hd[p] if p else None
            pred = (hp + Rp @ (rig.head[b] - rig.head[p])) if p else rig.head[b]
            s.T[b] = hd[b] - pred
        return s

    def fk(self):
        w = {}
        for b in self.rig.bones:
            p = self.rig.parent[b]
            if p is None:
                w[b] = (self.L[b], self.rig.head[b] + self.T[b])
            else:
                Rp, hp = w[p]
                w[b] = (Rp @ self.L[b], hp + Rp @ (self.rig.head[b] - self.rig.head[p]) + self.T[b])
        return w

    def entry(self, iou=None):
        out = {}
        for b, (R, h) in self.fk().items():
            d = (h - self.rig.head[b]) * PX
            if np.allclose(R, np.eye(3), atol=1e-4) and np.abs(d).max() < 1e-4:
                continue
            out[b] = [round(float(v), 4) for v in (*m2q(C @ R @ C.T), *(C @ d))]
        e = {"b": out}
        if iou is not None:
            e = {"iou": round(float(iou), 3), "b": out}
        return e

    def apply_edit(self, bone, rx=0, ry=0, rz=0, ox=0, oy=0, oz=0):
        """Godot-axes local rotation (deg) + translation (m) of bone and subtree."""
        Rg = rot((1, 0, 0), math.radians(rx)) @ rot((0, 1, 0), math.radians(ry)) @ rot((0, 0, 1), math.radians(rz))
        self.L[bone] = self.L[bone] @ (C.T @ Rg @ C)
        self.T[bone] = self.T[bone] + C.T @ np.array([ox, oy, oz]) / PX

    def points(self):
        w = self.fk()
        P = np.concatenate([(self.rig.pts[b] @ R.T) + h for b, (R, h) in w.items() if b in self.rig.pts])
        return P @ self.V.T  # screen x, depth (toward -Y camera = smaller), z


def dil(m):
    d = m.copy()
    d[1:, :] |= m[:-1, :]; d[:-1, :] |= m[1:, :]
    e = d.copy()
    e[:, 1:] |= d[:, :-1]; e[:, :-1] |= d[:, 1:]
    return e


class Scorer:
    """Silhouette IoU + landmark colour agreement (P joints chamfer, S emblem, T armour) vs a sprite frame."""

    def __init__(self, rig, har_id, move, frame):
        ch = json.loads((ROOT / f"reference/local/hars/{har_id}/channels/m{move:02d}_f{frame:02d}.json").read_text())
        self.ch, W, H = ch, ch["w"], ch["h"]
        self.W, self.H = W + 2 * PAD, H + 2 * PAD
        self.x0, self.z0 = ch["x"] - PAD, ch["y"] - PAD
        rows = ch["rows"]
        pad = lambda a: np.pad(a, PAD)
        self.T = pad(np.array([[c != "." for c in r] for r in rows], bool))
        self.TC = {k: dil(pad(np.array([[c == ch_ for c in r] for r in rows], bool)))
                   for k, ch_ in ((2, "S"), (3, "T"))}
        self.TP = np.argwhere(pad(np.array([[c == "P" for c in r] for r in rows], bool)))
        self.rig = rig

    def project(self, P):
        px = np.floor(P[:, 0] - self.x0).astype(np.int32)
        py = np.floor(-P[:, 2] - self.z0).astype(np.int32)
        ok = (px >= 0) & (px < self.W) & (py >= 0) & (py < self.H)
        return px, py, ok

    def mask(self, P):
        px, py, ok = self.project(P)
        m = np.zeros((self.H + 2, self.W + 2), bool)
        m[py[ok] + 1, px[ok] + 1] = True
        d = m.copy()
        d[1:, :] |= m[:-1, :]; d[:-1, :] |= m[1:, :]
        d2 = d.copy()
        d2[:, 1:] |= d[:, :-1]; d2[:, :-1] |= d[:, 1:]
        e = d2.copy()
        e[1:, :] &= d2[:-1, :]; e[:-1, :] &= d2[1:, :]
        e2 = e.copy()
        e2[:, 1:] &= e[:, :-1]; e2[:, :-1] &= e[:, 1:]
        return e2[1:-1, 1:-1]

    def iou(self, P):
        m = self.mask(P)
        return float((m & self.T).sum() / max((m | self.T).sum(), 1))

    def colour(self, P):
        """Mean landmark agreement 0..1 (P chamfer, S and T region IoU; S/T skipped when absent in the sprite)."""
        px, py, ok = self.project(P)
        px, py, d, c = px[ok], py[ok], P[ok, 1], self.rig.ch_all[ok]
        o = np.argsort(-d)
        img = np.zeros((self.H, self.W), np.int8)
        img[py[o], px[o]] = c[o]
        vals, wts = [], []
        a = np.argwhere(img == 1)
        if len(a) and len(self.TP):
            if len(a) > 300:
                a = a[:: len(a) // 300 + 1]
            dd = np.sqrt(((a[:, None, :] - self.TP[None, :, :]) ** 2).sum(-1))
            vals.append(1 - (np.minimum(dd.min(1), 8).mean() + np.minimum(dd.min(0), 8).mean()) / 16)
            wts.append(W_CH[1])
        for k in (2, 3):
            t = self.TC[k]
            if t.any():
                mk = dil(img == k)
                vals.append((mk & t).sum() / max((mk | t).sum(), 1))
                wts.append(W_CH[k])
        return float(np.dot(vals, wts) / sum(wts)) if vals else 0.0

    def score(self, P, colour_w=0.7):
        return self.iou(P) + colour_w * self.colour(P) * 0.5


# ---------------------------------------------------------------- poses.json
def poses_path(har):
    return ROOT / f"data/hars/{har}/poses.json"


def load_lib(har):
    return json.loads(poses_path(har).read_text())


def save_entry(har, move, frame, entry):
    """Replace ONLY lib['poses'][move][frame]; compact format of the fitter; backup poses.json.bak once."""
    p = poses_path(har)
    bak = p.with_name(p.name + ".bak")
    if not bak.exists():
        bak.write_bytes(p.read_bytes())
    lib = json.loads(p.read_text())
    lib["poses"][str(move)][str(frame)] = entry
    p.write_text(json.dumps(lib, separators=(",", ":")))


def parse_args(argv):
    a = {"har": "electra", "move": 1, "frame": 4, "render": None, "set": [], "save": False, "blend": None}
    i = 0
    while i < len(argv):
        t = argv[i]
        if t in ("--har", "--render", "--blend"):
            a[t[2:]] = argv[i + 1]; i += 2
        elif t in ("--move", "--frame"):
            a[t[2:]] = int(argv[i + 1]); i += 2
        elif t == "--set":
            a["set"].append(argv[i + 1]); i += 2
        elif t == "--save":
            a["save"] = True; i += 1
        else:
            i += 1
    return a


def apply_sets(st, sets):
    for s in sets:
        bone, vals = s.split("=")
        v = [float(x) for x in vals.split(",")] + [0.0] * 6
        st.apply_edit(bone, *v[:6])


# ---------------------------------------------------------------- Blender part
def main_blender():
    import bpy
    from mathutils import Matrix, Vector

    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    a = parse_args(argv)
    har, move, frame = a["har"], a["move"], a["frame"]
    lib = load_lib(har)
    yaw = float(lib.get("yaw_deg", 60))
    blend = a["blend"] or str(ROOT / f"art_source/blender/{har}.blend")
    bpy.ops.wm.open_mainfile(filepath=blend)
    rig_obj = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    rig = Rig(har)
    scorer = Scorer(rig, lib["id"], move, frame)
    stored = lib["poses"][str(move)][str(frame)]
    ctx = {"state": PoseState.from_entry(rig, yaw, stored)}
    apply_sets(ctx["state"], a["set"])
    basis_inv = rig_obj.matrix_basis.inverted()
    rest = {b.name: b.matrix_local.copy() for b in rig_obj.data.bones}

    # yaw pivot: the model turns about Z by -yaw, the camera looks +Y at the X/Z plane
    pivot = bpy.data.objects.new("yaw_pivot", None)
    bpy.context.scene.collection.objects.link(pivot)
    pivot.rotation_euler = (0, 0, -math.radians(yaw))
    rig_obj.parent = pivot
    bpy.context.view_layer.objects.active = rig_obj
    bpy.ops.object.mode_set(mode="POSE") if bpy.context.mode != "POSE" else None
    rig_obj.data.pose_position = "POSE"

    def show(st):
        for b, (R, h) in st.fk().items():
            pb = rig_obj.pose.bones.get(b)
            if pb is None:
                continue
            R4 = Matrix(R.tolist()).to_4x4()
            M = Matrix.Translation(Vector((h * PX).tolist())) @ R4 @ Matrix.Translation(-Vector((rig.head[b] * PX).tolist())) @ rest[b]
            pb.matrix = basis_inv @ M
            bpy.context.view_layer.update()

    def read_back():
        st = PoseState(rig, yaw)
        Rg, hd = {}, {}
        for b in rig.bones:
            pb = rig_obj.pose.bones.get(b)
            if pb is None:
                Rg[b], hd[b] = np.eye(3), rig.head[b].copy(); continue
            M = rig_obj.matrix_basis @ pb.matrix
            R = np.array((M @ rest[b].inverted()).to_3x3()) if False else np.array(M.to_3x3()) @ np.array(rest[b].to_3x3()).T
            Rg[b], hd[b] = R, np.array(M.translation) / PX
        for b in rig.bones:
            p = rig.parent[b]
            Rp = Rg[p] if p else np.eye(3)
            st.L[b] = Rp.T @ Rg[b]
            st.T[b] = hd[b] - ((hd[p] + Rp @ (rig.head[b] - rig.head[p])) if p else rig.head[b])
        return st

    def report(tag=""):
        P = read_back().points()
        iou, col = scorer.iou(P), scorer.colour(P)
        print(f"POSE_OVERLAY {har} m{move} f{frame} {tag} IoU {iou:.3f} colour {col:.3f} (stored {stored.get('iou')})", flush=True)
        return iou

    show(ctx["state"])
    # camera: orthographic, side view, window of the sprite frame + PAD (same px scale as the fitter)
    sc = bpy.context.scene
    W, H = scorer.W, scorer.H
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = max(W, H) * PX
    cam.rotation_euler = (math.radians(90), 0, 0)
    cam.location = ((scorer.x0 + W / 2) * PX, -30, -(scorer.z0 + H / 2) * PX)
    sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = W * SC, H * SC
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.render.film_transparent = True
    sc.display.shading.light = "FLAT"
    sc.display.shading.color_type = "MATERIAL"
    # sprite as background image
    spr_png = ROOT / f"reference/local/hars/{lib['id']}/frames/m{move:02d}_f{frame:02d}.png"
    bg = None
    try:
        im = bpy.data.images.load(str(spr_png))
        w0, h0 = im.size
        arr = np.array(im.pixels[:], np.float32).reshape(h0, w0, 4)  # bottom-up rows
        full = np.zeros((H, W, 4), np.float32)
        ch = scorer.ch
        y_off = ch["y"] - scorer.z0
        x_off = ch["x"] - scorer.x0
        top = arr[::-1]
        full[y_off:y_off + min(h0, H - y_off), x_off:x_off + min(w0, W - x_off)] = top[:H - y_off, :W - x_off]
        bg = full[::-1].copy()
        img = bpy.data.images.new("sprite_bg", W, H, alpha=True)
        img.pixels = bg.ravel().tolist()
        cam.data.show_background_images = True
        b = cam.data.background_images.new()
        b.image = img
        b.alpha = 0.5
        b.display_depth = "BACK"
        b.frame_method = "STRETCH"
    except Exception as e:  # sprite missing: still usable without background
        print("POSE_OVERLAY no sprite background:", e)
    report("loaded")

    if a["save"]:
        st = read_back()
        iou = scorer.iou(st.points())
        save_entry(har, move, frame, st.entry(iou))
        print(f"POSE_OVERLAY saved {har} m{move} f{frame} IoU {iou:.3f} -> {poses_path(har)}")

    if bpy.app.background:
        if a["render"]:
            bpy.context.scene.render.filepath = a["render"] + ".model.png"
            bpy.ops.render.render(write_still=True)
            r = bpy.data.images.load(a["render"] + ".model.png")
            m = np.array(r.pixels[:], np.float32).reshape(H * SC, W * SC, 4)
            out = np.zeros_like(m)
            out[..., :3] = 0.12
            out[..., 3] = 1
            if bg is not None:
                b2 = np.repeat(np.repeat(bg, SC, 0), SC, 1).copy()
                b2[..., :3] = np.array([1.0, 0.5, 0.1])  # sprite tinted orange, model stays grey: overlap = light
                out[..., :3] = out[..., :3] * (1 - b2[..., 3:] * 0.5) + b2[..., :3] * b2[..., 3:] * 0.5
            out[..., :3] = out[..., :3] * (1 - m[..., 3:]) + m[..., :3] * m[..., 3:] * 0.5 + out[..., :3] * m[..., 3:] * 0.5
            o = bpy.data.images.new("out", W * SC, H * SC, alpha=True)
            o.pixels = out.ravel().tolist()
            o.filepath_raw = a["render"]
            o.file_format = "PNG"
            o.save()
            print("POSE_OVERLAY render", a["render"])
        return

    # ---- interactive: panel, operators, live IoU
    class POSE_OT_save(bpy.types.Operator):
        bl_idname, bl_label = "pose_overlay.save", "Save pose to poses.json"

        def execute(self, context):
            st = read_back()
            iou = scorer.iou(st.points())
            save_entry(har, move, frame, st.entry(iou))
            self.report({"INFO"}, f"saved m{move} f{frame} IoU {iou:.3f}")
            return {"FINISHED"}

    class POSE_OT_reset(bpy.types.Operator):
        bl_idname, bl_label = "pose_overlay.reset", "Reset to stored pose"

        def execute(self, context):
            show(PoseState.from_entry(rig, yaw, load_lib(har)["poses"][str(move)][str(frame)]))
            report("reset")
            return {"FINISHED"}

    class POSE_OT_iou(bpy.types.Operator):
        bl_idname, bl_label = "pose_overlay.iou", "Print IoU"

        def execute(self, context):
            report("manual")
            return {"FINISHED"}

    class POSE_PT_panel(bpy.types.Panel):
        bl_label, bl_idname = "Pose overlay", "POSE_PT_overlay"
        bl_space_type, bl_region_type, bl_category = "VIEW_3D", "UI", "Pose overlay"

        def draw(self, context):
            self.layout.label(text=f"{har} move {move} frame {frame}")
            self.layout.operator("pose_overlay.iou")
            self.layout.operator("pose_overlay.save")
            self.layout.operator("pose_overlay.reset")
            self.layout.label(text="Ctrl+Shift+S: save, Ctrl+Shift+R: reset")

    for c in (POSE_OT_save, POSE_OT_reset, POSE_OT_iou, POSE_PT_panel):
        bpy.utils.register_class(c)
    km = bpy.context.window_manager.keyconfigs.addon.keymaps.new(name="3D View", space_type="VIEW_3D")
    km.keymap_items.new("pose_overlay.save", "S", "PRESS", ctrl=True, shift=True)
    km.keymap_items.new("pose_overlay.reset", "R", "PRESS", ctrl=True, shift=True)
    last = {"t": 0.0}

    def on_update(scene, depsgraph=None):
        import time
        if time.time() - last["t"] > 0.3:  # throttled live IoU
            last["t"] = time.time()
            report("live")

    bpy.app.handlers.depsgraph_update_post.append(on_update)
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            area.spaces[0].region_3d.view_perspective = "CAMERA"


if __name__ == "__main__":
    try:
        import bpy  # noqa: F401
        main_blender()
    except ImportError:
        print(__doc__)
