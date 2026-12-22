"""Shadow (FIGHTR1.AF): hand-authored faceted ninja armour.

Traced on the zoomed idle sprite (move 11 frame 0, 85x78 px; `python3 tools/blender/sprite_ref.py 1 11 0`),
checked on punch (m43), kick (m42), walk (m10) and crouch (m4). Paint from the sprite palette ranges:
blue (tertiary) hood, wide shoulder yoke, body, thighs, forearms; red (primary) coiled sleeves and shins
(with dark coil bands); cream (secondary) yoke rivets, belt, eye slit, three-prong claws and toe claws.
"""
import math

from armour import loft, pin, slab

T, P, S, M = "T", "P", "S", "#"


def bands(name, comp, bone, a, b, width, n, d0, d1, t0=0.1, t1=0.9):
    """n dark coil bands across the limb segment a->b (sprite px), as thin raised strips."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    ln = math.hypot(dx, dy)
    ux, uy = dx / ln, dy / ln
    nx, ny = -uy, ux
    out = []
    for i in range(n):
        t = t0 + (t1 - t0) * i / max(1, n - 1)
        cx, cy = a[0] + dx * t, a[1] + dy * t
        hw = width / 2
        poly = [(cx + nx * hw, cy + ny * hw), (cx + nx * hw + ux * 0.8, cy + ny * hw + uy * 0.8),
                (cx - nx * hw + ux * 0.8, cy - ny * hw + uy * 0.8), (cx - nx * hw, cy - ny * hw)]
        out.append(slab(f"{name}{i}", comp, bone, M, poly, d0, d1, bevel=0.0))
    return out


STUDS = [(39.4, 16), (43.4, 21.4), (48, 27.2), (55.4, 26), (52, 31.4), (64, 17), (60.4, 21.6), (46.6, 37)]

PIECES = [
    # ---------------------------------------------------------------- head: round hood, dark face
    loft("hood", "head", "head", T, [
        ([(47.6, 1), (55.4, 1), (58, 4.4), (57.6, 8.6), (54.6, 11.2), (45, 11.4), (43.2, 7), (44.8, 2.8)], -6.4),
        ([(47, 0), (56, 0), (59.2, 4), (58.8, 9), (55.4, 12.2), (44, 12.4), (42, 7), (44, 2)], -5),
        ([(47, 0), (56, 0), (59.2, 4), (58.8, 9), (55.4, 12.2), (44, 12.4), (42, 7), (44, 2)], 5),
        ([(47.6, 1), (55.4, 1), (58, 4.4), (57.6, 8.6), (54.6, 11.2), (45, 11.4), (43.2, 7), (44.8, 2.8)], 6.4)]),
    slab("face", "head", "head", M, [(48, 4.6), (56.6, 5), (56, 10.8), (49, 11.4), (47.4, 8)], -7, -5.6, bevel=0.3),
    slab("eye_slit", "head", "head", S, [(51.4, 7.8), (56.6, 7.8), (56.2, 9.4), (51.8, 9.4)], -7.5, -6.8, bevel=0.2),
    slab("neck", "head", "neck", P, [(46.6, 10.6), (52.4, 10.6), (52.4, 13.2), (46.6, 13.2)], -3, 3, bevel=0.5),
    # ---------------------------------------------------------------- torso: wide riveted yoke
    slab("shoulder_yoke", "torso", "chest", T,
         [(27, 10), (33, 8.4), (42, 11.4), (66, 9.8), (70.4, 11.2), (69.4, 15.4), (64, 19.8), (36, 19.8), (28, 16.4)],
         -9.5, 9.5, bevel=1.8),
    slab("chest", "torso", "chest", T, [(30, 15), (68, 14), (62.4, 28), (57.6, 38.8), (42.4, 38.8), (36, 28)], -7.6, 7.6,
         bevel=2.0),
    slab("chest_ridge", "torso", "chest", T, [(40, 20), (60, 20), (56, 34), (45, 34)], -8.4, -7.2, bevel=0.4),
    slab("yoke_tip_l", "torso", "chest", S, [(28.6, 8.6), (31.6, 7.6), (33, 10.6), (29.6, 11)], -1.2, 1.2, bevel=0.3),
    slab("yoke_tip_r", "torso", "chest", S, [(65, 10), (68, 9.6), (68.6, 12.6), (65.6, 12.8)], -10.4, -9, bevel=0.3),
] + [
    pin(f"rivet{i}", "torso", "chest", S, x, y, 1.1, -9.4 if y < 20 else -8.6, -7.6, n=6, bevel=0.3)
    for i, (x, y) in enumerate(STUDS)
] + [
    slab("belt", "torso", "spine", S, [(40.6, 38.4), (58.4, 38.4), (58.4, 41), (40.6, 41.2)], -7.2, 7.2, bevel=0.6),
    slab("waist", "torso", "spine", T, [(41, 33), (59, 33), (58.4, 38.6), (41.4, 38.6)], -6.6, 6.6, bevel=1.0),
    # ---------------------------------------------------------------- pelvis
    slab("hip_plate", "pelvis", "pelvis", T, [(39, 41), (61, 41), (64.4, 46), (37, 46.4)], -7.6, 7.6, bevel=1.4),
    # ---------------------------------------------------------------- near arm (r): red coil sleeve, claw hand
    slab("sleeve_r", "arm_r", "upperarm_r", P, [(57, 19.6), (64.4, 19.6), (63.4, 34), (58, 36.4)], -11.6, -6,
         bevel=1.2),
] + bands("sleeve_r_band", "arm_r", "upperarm_r", (60.6, 20), (60.6, 35.6), 7.6, 6, -12.2, -11.0) + [
    pin("elbow_r", "arm_r", "forearm_r", T, 60.4, 34.6, 2.2, -12, -5.6),
    slab("forearm_r", "arm_r", "forearm_r", T, [(60, 32), (76, 32.8), (77, 38.4), (60, 38.4)], -11.4, -6.4,
         bevel=1.2),
    slab("hand_r", "arm_r", "hand_r", T, [(75, 31.6), (80, 32.4), (81, 38.8), (75, 39.4)], -11, -6.6, bevel=0.6),
    slab("claw_r1", "arm_r", "hand_r", S, [(79, 33), (84.6, 30.2), (80.6, 34.6)], -9.8, -8.4, bevel=0.2),
    slab("claw_r2", "arm_r", "hand_r", S, [(80, 35.6), (85, 36.4), (80, 37.8)], -9.6, -8.2, bevel=0.2),
    slab("claw_r3", "arm_r", "hand_r", S, [(79.6, 38.2), (84.2, 42.6), (78.6, 39.6)], -9.4, -8.0, bevel=0.2),
    # ---------------------------------------------------------------- far arm (l)
    slab("sleeve_l", "arm_l", "upperarm_l", P, [(26, 18), (37, 15.4), (38.4, 20.6), (30.4, 25.6), (22, 26)], 6, 12,
         bevel=1.2),
] + bands("sleeve_l_band", "arm_l", "upperarm_l", (37, 18), (23, 23.4), 7, 5, 5.0, 5.8) + [
    slab("forearm_l", "arm_l", "forearm_l", T, [(16, 26), (31, 25), (33, 29), (17, 31.4)], 6.4, 11.4, bevel=0.9),
    slab("claw_l1", "arm_l", "hand_l", S, [(12, 20.6), (19.6, 25.4), (16.4, 26.6)], 8, 9.4, bevel=0.2),
    slab("claw_l2", "arm_l", "hand_l", S, [(16, 28), (9.6, 29.4), (16, 30)], 8.2, 9.6, bevel=0.2),
    slab("claw_l3", "arm_l", "hand_l", S, [(18, 31.2), (16, 36.4), (20.4, 31)], 8.4, 9.8, bevel=0.2),
    # ---------------------------------------------------------------- legs: blue thighs, red coil shins
    slab("thigh_r", "leg_r", "thigh_r", T, [(47, 42), (58, 42), (69, 50), (72.4, 55), (67, 57.4), (55, 48.4)],
         -9.6, -1, bevel=1.8),
    slab("shin_r", "leg_r", "shin_r", P, [(65, 55.6), (72.4, 55.6), (68, 64), (63, 71.6), (56, 71.6), (60, 63)],
         -8.6, -1.4, bevel=1.4),
] + bands("shin_r_band", "leg_r", "shin_r", (68.6, 56), (59.6, 71), 7.6, 7, -9.2, -8.0) + [
    slab("foot_r", "leg_r", "foot_r", T, [(54, 70.6), (64, 70.6), (64.6, 73.4), (54, 73.8)], -8.4, -1.6, bevel=0.8),
    slab("toe_claw_r1", "leg_r", "foot_r", S, [(50, 72.8), (57, 72.2), (56, 74.6), (50, 74.4)], -7, -3, bevel=0.3),
    slab("toe_claw_r2", "leg_r", "foot_r", S, [(62, 73), (69, 73.2), (71.4, 76.8), (64, 75.2)], -7, -3, bevel=0.3),
    slab("thigh_l", "leg_l", "thigh_l", T, [(40, 42), (50, 42), (44, 48.4), (37, 55), (31, 58.8), (23, 58.8),
                                          (30, 50)], 1, 9.6, bevel=1.8),
    slab("shin_l", "leg_l", "shin_l", P, [(24, 57), (36, 57), (30, 64), (18, 71.4), (8, 71.4), (14, 65)], 1.4, 8.6,
         bevel=1.4),
] + bands("shin_l_band", "leg_l", "shin_l", (31, 57.4), (12, 71), 7.6, 7, 0.4, 1.6) + [
    slab("foot_l", "leg_l", "foot_l", T, [(5, 69.6), (16, 69.6), (16.4, 73), (5, 73.4)], 1.6, 8.4, bevel=0.8),
    slab("toe_claw_l1", "leg_l", "foot_l", S, [(0, 71.6), (8, 71), (8, 73.2), (0, 73.2)], 3, 7, bevel=0.3),
    slab("toe_claw_l2", "leg_l", "foot_l", S, [(9, 73), (17, 74), (20.4, 77.8), (13, 75.8)], 3, 7, bevel=0.3),
]
