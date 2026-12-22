"""Katana (FIGHTR5.AF): hand-authored faceted samurai armour.

Traced on the zoomed idle sprite (move 11 frame 0, 64x84 px; `python3 tools/blender/sprite_ref.py 5 11 0`),
checked on punch (m42), kick (m41), walk (m10) and crouch (m4). Paint from the sprite palette ranges:
red (primary) chest centre, abdomen front, hip skirt and visor; blue (tertiary) chest sides, arms,
thighs, feet; cream (secondary) horned helmet, shoulder pad rims, forearm, shins and the blade.
"""
from armour import loft, pin, slab

T, P, S, M = "T", "P", "S", "#"

PIECES = [
    # ---------------------------------------------------------------- head: horned kabuto, red visor
    loft("helmet_bowl", "head", "head", S, [
        ([(30, 2.6), (37, 3.4), (44.6, 3.6), (44, 5.8), (31.4, 6.2)], -5.5),
        ([(28.6, 1.4), (37, 2.6), (46, 2.8), (45.6, 6.4), (31, 6.8)], -4.5),
        ([(28.6, 1.4), (37, 2.6), (46, 2.8), (45.6, 6.4), (31, 6.8)], 4.5),
        ([(30, 2.6), (37, 3.4), (44.6, 3.6), (44, 5.8), (31.4, 6.2)], 5.5)]),
    slab("horn_back", "head", "head", S, [(26.6, -1.2), (28.4, -1.2), (32, 2.8), (29.2, 3.2)], -1.2, 1.2, bevel=0.3),
    slab("horn_front_r", "head", "head", S, [(40.6, 3.8), (47.8, -1.0), (48.4, 0.2), (44.4, 4.8)], -5.6, -3.6, bevel=0.3),
    slab("horn_front_l", "head", "head", S, [(40.6, 3.8), (47.8, -1.0), (48.4, 0.2), (44.4, 4.8)], 3.6, 5.6, bevel=0.3),
    slab("face", "head", "head", T, [(31, 6), (42, 6), (41.6, 10.6), (33.4, 11.4), (31.4, 9.6)], -4.2, 4.2,
         bevel=1.0),
    slab("visor", "head", "head", P, [(35, 5.8), (42.4, 5.8), (42, 9.4), (36, 9.4)], -4.8, -2, bevel=0.4),
    slab("cheek_guard", "head", "head", S, [(41.6, 6), (45.6, 6.2), (46, 10.6), (43.4, 12.2), (41.6, 10)], -5.4,
         -3.4, bevel=0.4),
    slab("neck", "head", "neck", T, [(33.6, 10.6), (40.4, 10.6), (40.6, 13.4), (33.4, 13.4)], -3, 3, bevel=0.6),
    # ---------------------------------------------------------------- torso: blue sides, red centre
    slab("chest_plate", "torso", "chest", T,
         [(26, 12), (44, 11.6), (48.6, 15), (48, 25), (45, 28.6), (30, 28.6), (26.4, 24)], -7.5, 7.5, bevel=2.0),
    slab("chest_red", "torso", "chest", P, [(30, 15.4), (38, 14.6), (44.4, 14.8), (46.2, 24.4), (41, 24.6),
                                           (31.4, 24)], -8.1, -6.9, bevel=0.5),
    slab("collar", "torso", "chest", S, [(29, 11.6), (35, 11.8), (36, 14), (30, 14.6)], -8, -6.4, bevel=0.3),
    slab("chest_band", "torso", "chest", S, [(29.6, 23.6), (45.4, 23.6), (45, 28.2), (30.2, 28.6)], -8.4, -6.8,
         bevel=0.5),
    slab("waist", "torso", "spine", T, [(30, 28), (45.4, 28), (44.4, 37.6), (31, 37.6)], -6.2, 6.2, bevel=1.4),
    slab("abdomen_red", "torso", "spine", P, [(35.2, 28.8), (44.6, 28.8), (43.6, 37.4), (36, 37.4)], -6.8, -5.8,
         bevel=0.4),
    slab("abdomen_rib", "torso", "spine", T, [(35.4, 32.6), (44.2, 32.4), (44, 33.6), (35.6, 33.8)], -7.2, -6.4,
         bevel=0.2),
    # ---------------------------------------------------------------- pelvis: red skirt
    slab("hip_skirt", "pelvis", "pelvis", P, [(30, 37.4), (44.4, 37.4), (46.6, 43.6), (43, 48.8), (34.4, 48.8),
                                             (27, 43.6)], -7.6, 7.6, bevel=1.6),
    slab("hip_skirt_ridge", "pelvis", "pelvis", T, [(42.6, 38), (44.6, 38), (46.4, 43.6), (44.4, 47)], -8.2, -6.8,
         bevel=0.3),
    # ---------------------------------------------------------------- near arm (r): cream pad, cream forearm
    slab("shoulder_pad_r", "arm_r", "upperarm_r", S,
         [(44, 12), (51, 11.6), (56.6, 13.6), (57.4, 21.4), (53, 23.6), (47.6, 27), (44, 25.4)], -14, -5.5,
         bevel=2.0),
    slab("shoulder_pad_r_stripe", "arm_r", "upperarm_r", P, [(48, 16.8), (51.6, 16.8), (51.6, 20.2), (48, 20.2)],
         -14.6, -13.2, bevel=0.3),
    slab("shoulder_pad_r_insert", "arm_r", "upperarm_r", T, [(47, 13.6), (53.6, 13.8), (53.4, 16), (47.2, 16)],
         -14.6, -13.2, bevel=0.3),
    slab("upperarm_r", "arm_r", "upperarm_r", T, [(47, 20), (54.4, 20), (54.4, 30), (50, 31.4)], -12, -7, bevel=1.2),
    pin("elbow_r", "arm_r", "forearm_r", T, 52, 30, 2.2, -12.4, -6.6),
    slab("forearm_r", "arm_r", "forearm_r", S, [(49, 28), (55.4, 30), (50.4, 42.4), (44.8, 41.2)], -12, -6,
         bevel=1.3),
    slab("forearm_r_fin", "arm_r", "forearm_r", S, [(53.6, 29), (57.6, 25.6), (56, 31.6)], -10, -8, bevel=0.3),
    slab("hand_r", "arm_r", "hand_r", T, [(44, 40), (50, 40.2), (49, 44.6), (44, 45)], -11, -7, bevel=0.6),
    slab("blade", "arm_r", "x_katana_blade_r", S, [(35, 54), (46.6, 40.4), (64.4, 21), (51.4, 42.4), (37.6, 54.6)],
         -10, -8.4, bevel=0.4),
    slab("tsuba", "arm_r", "x_katana_blade_r", M, [(44, 42.6), (47.6, 38.2), (49.4, 39.8), (45.8, 44.2)], -11.4,
         -7, bevel=0.3),
    # ---------------------------------------------------------------- far arm (l)
    slab("shoulder_pad_l", "arm_l", "upperarm_l", S, [(16, 12.4), (20, 10), (26.4, 8.8), (27, 12), (22, 13.6),
                                                     (17, 15.4)], 5.5, 13.5, bevel=1.2),
    slab("upperarm_l", "arm_l", "upperarm_l", T, [(16.6, 13), (29, 12), (30, 22), (27.4, 27.6), (21, 26),
                                                 (18, 21)], 5, 12.5, bevel=1.8),
    slab("forearm_l", "arm_l", "forearm_l", T, [(25, 26), (34, 28), (33.4, 31.4), (25, 30.4)], 5.5, 10.5,
         bevel=0.8),
    slab("forearm_l_blade", "arm_l", "forearm_l", S, [(27, 26.2), (36, 25.2), (34, 27.6)], 7, 8.6, bevel=0.3),
    slab("hand_l", "arm_l", "hand_l", T, [(32.6, 29), (36.4, 30.4), (36, 33), (32.6, 32)], 6, 10, bevel=0.4),
    # ---------------------------------------------------------------- legs: blue thighs, cream shins
    slab("thigh_r", "leg_r", "thigh_r", T, [(41, 44), (49, 45), (56.4, 49), (63.4, 54), (64, 58.4), (61, 62.2),
                                          (52, 62.2), (44, 52)], -9.6, -1, bevel=1.8),
    slab("thigh_r_plate", "leg_r", "thigh_r", T, [(47, 48), (55, 50.6), (60.4, 55), (55.6, 57.6), (49, 53)], -10.4,
         -9.2, bevel=0.4),
    slab("knee_r", "leg_r", "shin_r", S, [(53, 61.4), (62.6, 61.4), (62.4, 65.6), (53.6, 66)], -10, -0.4,
         bevel=1.2),
    slab("shin_r", "leg_r", "shin_r", S, [(52, 64), (62, 64), (60.8, 67), (56.4, 78.4), (47, 78.4), (50, 67)], -8.6,
         -1.4, bevel=1.6),
    slab("foot_r", "leg_r", "foot_r", T, [(46, 77.6), (52.4, 77.6), (57.4, 80), (57.4, 82.4), (43, 82.4),
                                         (43, 80)], -8.8, -1.2, bevel=1.0),
    slab("thigh_l", "leg_l", "thigh_l", T, [(24, 43), (33, 43), (33.4, 50), (32, 58), (31, 64.6), (18, 65.4),
                                          (18, 56), (21, 48)], 1, 9.6, bevel=1.8),
] + [
    slab(f"thigh_l_rib{i}", "leg_l", "thigh_l", M, [(19.4, y), (32.6, y - 0.4), (32.6, y + 0.6), (19.4, y + 1)],
         0.3, 1.4, bevel=0.0) for i, y in enumerate((49.6, 53.6, 57.6, 61.4))
] + [
    slab("knee_l", "leg_l", "shin_l", S, [(17.6, 63), (29, 63), (28, 67.4), (18, 67.4)], 0.4, 10, bevel=1.2),
    slab("shin_l", "leg_l", "shin_l", S, [(17, 64), (29, 64), (26, 68.4), (15, 77.6), (5, 78.4), (9, 73)], 1.4, 8.6,
         bevel=1.6),
    slab("foot_l", "leg_l", "foot_l", T, [(4, 77), (9, 78), (14, 80), (14, 84), (0, 84), (0, 82)], 1.2, 8.8,
         bevel=1.0),
]
