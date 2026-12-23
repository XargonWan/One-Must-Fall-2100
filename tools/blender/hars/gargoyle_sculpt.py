"""Gargoyle (FIGHTR8) sculpt pass: skeletal winged demon.

References: idle m11_f00 (fight view) + MECHLAB.BK turntable (anim 23): thin bony body with a beige
ribcage, beaked skull with a red crest, long thin arms ending in beige pincer claws, digitigrade legs
with beige three-talon feet, and two large bat wings (blue finger bones, red membranes with a scalloped
trailing edge, beige hook claws on the wrists) spread in a V behind the shoulders.
"""
from sculpt_kit_c import Kit

T, P, S, F = "T", "P", "S", "#"


def lerp(a, b, u):
    return tuple(x + (y - x) * u for x, y in zip(a, b))


def limb(k, comp, bone, a, b, ra, rb, bulge=0.0, ch=T, rd=None, expo=2.2):
    """Bony limb between two joints (idle-sprite px), radius ra->rb with a mid bulge."""
    A, B = k.joint(a), k.joint(b)
    m = lerp(A, B, 0.45)
    rm = (ra + rb) / 2 + bulge
    f = rd if rd is not None else 0.9
    k.tube(comp, bone, ch, [(*A, ra, ra * f), (*m, rm, rm * f), (*B, rb, rb * f)], segs=12, expo=expo)


def claw(k, comp, bone, base, pts, r0=1.3, ch=S):
    """Curved tapering hook from base through pts (last point = tip)."""
    path = [base] + pts
    n = len(path)
    k.tube(comp, bone, ch, [(*p, r0 * (1 - i / (n - 1)) + 0.05, r0 * 0.8 * (1 - i / (n - 1)) + 0.05)
                            for i, p in enumerate(path)], segs=8)


def wing(k, comp, bone, side):
    """Bat wing: arm bone root->elbow->wrist, fingers fanning back, red membranes between them."""
    s = 1 if side == "l" else -1
    if side == "l":  # far wing: big, spreads back-left in the fight view
        root, elbow, wrist = (47, 23, 6), (33, 12, 16), (22, 7, 24)
        tips = [(1, 19, 34), (2, 29, 32), (12, 34, 28), (26, 38, 20), (40, 37, 12)]
        hook = [(21, 2, 25), (24, -1, 25)]
    else:  # near wing: folded higher, mostly hidden behind the head/arm in the fight view
        root, elbow, wrist = (49, 30, -6), (41, 15, -16), (44, 6, -22)
        tips = [(25, 13, -30), (26, 27, -28), (31, 37, -22), (42, 38, -14)]
        hook = [(45, 1, -23), (41, -1, -23)]

    def spread(p):
        """MECHLAB front view: the wings fan out sideways (tips ~+-50 px); the fight sprite (3/4 view)
        shows that span as a backward sweep, so keep the sweep (fight view) and add the lateral span."""
        return (p[0], p[1] - 4.0, p[2] * 2.2)
    elbow, wrist = spread(elbow), spread(wrist)
    tips, hook = [spread(t) for t in tips], [spread(h) for h in hook]
    k.tube(comp, bone, T, [(*root, 2.6, 2.2), (*elbow, 2.0, 1.8), (*wrist, 1.7, 1.5)], segs=10)
    k.ball(comp, bone, T, *wrist, 2.2)
    claw(k, comp, bone, wrist, hook, r0=1.2)
    chain = [wrist] + tips
    for t in tips:  # finger bones taper to the scalloped edge
        mid = lerp(wrist, t, 0.5)
        k.tube(comp, bone, T, [(*wrist, 1.2, 1.0), (*mid, 0.9, 0.8), (*t, 0.3, 0.3)], segs=8)
    # membranes: wing arm -> first finger, between fingers, last finger -> body
    anchors = [(root, elbow, wrist, tips[0])]
    for a, b in zip(tips, tips[1:]):
        anchors.append((wrist, a, b))
    anchors.append((wrist, tips[-1], lerp(root, (root[0], root[1] + 8, root[2]), 1.0)))
    for poly in anchors:
        pts = list(poly)
        out = []
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            out.append(a)
            if a in tips and b in tips + [pts[-1]] and a != b:  # scallop: trailing edge sags toward the wrist
                out.append(lerp(lerp(a, b, 0.5), wrist, 0.18))
        k.slab(comp, bone, P, out, thick=0.8, normal=(0.35 * s, 1, 0) if side == "l" else (-0.35, 1, 0))


def post_build(rig, info, spec):
    k = Kit(rig, info, spec)
    k.remove_parts([p["name"] for p in spec["parts"]])  # every generic loft/hinge is replaced below

    # ---- torso: spine column + beige ribcage hooping around the front
    sp, ch_, nk = k.joint("spine"), k.joint("chest"), k.joint("neck")
    k.tube("torso", "spine", T, [(*sp, 4.5, 4.0), (*lerp(sp, ch_, 0.5), 3.8, 3.6), (*ch_, 5.5, 5.0)], segs=12)
    k.tube("torso", "chest", T, [(*ch_, 6.5, 6.0), (*lerp(ch_, nk, 0.5), 6.0, 6.0), (*nk, 3.5, 3.5)], segs=14)
    for i, u in enumerate((0.1, 0.35, 0.6, 0.85)):  # ribs: arcs over the chest front (+x), shrinking upward
        c = lerp(sp, nk, u)
        r = 6.6 - 0.6 * i
        arc = [(c[0] + r * 0.2, c[1] + 1.5, -r), (c[0] + r * 0.75, c[1] + 0.8, -r * 0.6), (c[0] + r, c[1], 0),
               (c[0] + r * 0.75, c[1] + 0.8, r * 0.6), (c[0] + r * 0.2, c[1] + 1.5, r)]
        k.tube("torso", "chest" if u > 0.4 else "spine", S, [(*p, 0.8, 0.6) for p in arc], segs=6, sub=4)
    # dorsal spines along the back
    for u in (0.2, 0.5, 0.8):
        c = lerp(sp, nk, u)
        k.tube("torso", "chest", T, [(c[0] - 3.5, c[1], 0, 1.3, 1.0), (c[0] - 7, c[1] - 2.5, 0, 0.1, 0.1)], segs=6)

    # ---- pelvis
    pv = k.joint("pelvis")
    k.tube("pelvis", "pelvis", T, [(pv[0] - 1, pv[1] + 2, 0, 4.5, 6.5), (pv[0], pv[1] - 1, 0, 5.0, 6.0),
                                   (*sp, 4.2, 4.0)], segs=12, expo=2.6)

    # ---- head: blue skull, red crest, long beige beak, horn spike up
    hd, ht = k.joint("head"), k.joint("head_top")
    k.tube("head", "neck", T, [(*nk, 2.6, 2.6), (*hd, 2.4, 2.4)], segs=10)
    k.tube("head", "head", T, [(hd[0] - 3, hd[1] - 0.5, 0, 3.5, 3.5), (hd[0] + 1, hd[1], 0, 5.0, 4.5),
                               (hd[0] + 6, hd[1] + 1.5, 0, 3.6, 3.4), (ht[0], ht[1] + 2.5, 0, 1.8, 1.7)], segs=14)
    k.tube("head", "head", S, [(ht[0] - 3, ht[1] + 3.5, 0, 1.6, 1.4), (ht[0] + 4, ht[1] + 4.5, 0, 1.0, 0.9),
                               (ht[0] + 13, ht[1] + 6.5, 0, 0.1, 0.1)], segs=8)  # beak/mandible spike
    k.slab("head", "head", P, [(hd[0] - 5, hd[1] - 2, 0), (hd[0] - 3, hd[1] - 8, 0), (hd[0] + 2, hd[1] - 7, 0),
                                (hd[0] + 5, hd[1] - 3, 0), (hd[0] + 1, hd[1] - 2, 0)], thick=2.4)  # crest
    for d in (-3.2, 3.2):  # eye ridges
        k.ball("head", "head", F, hd[0] + 4.5, hd[1] - 0.5, d, 1.1)
    claw(k, "head", "head", (hd[0] + 3, hd[1] - 6, 0), [(hd[0] + 6, hd[1] - 11, 0), (hd[0] + 11, hd[1] - 13, 0)],
         r0=1.0)  # horn

    # ---- arms: thin bony limbs, spiked elbows, beige pincer claws
    for s in ("r", "l"):
        comp = f"arm_{s}"
        sh, el, wr, he = (k.joint(f"{n}_{s}") for n in ("shoulder", "elbow", "wrist", "hand_end"))
        k.ball(comp, f"upperarm_{s}", T, *sh, 3.3)
        limb(k, comp, f"upperarm_{s}", f"shoulder_{s}", f"elbow_{s}", 2.6, 1.9, 0.5)
        k.ball(comp, f"forearm_{s}", T, *el, 2.2)
        k.tube(comp, f"forearm_{s}", T, [(el[0] - 1, el[1] + 1, el[2], 1.2, 1.0), (el[0] - 4, el[1] + 4, el[2], 0.1, 0.1)],
               segs=6)  # elbow spur
        limb(k, comp, f"forearm_{s}", f"elbow_{s}", f"wrist_{s}", 1.9, 1.5, 0.6)
        k.tube(comp, f"hand_{s}", T, [(*wr, 1.8, 1.6), (*lerp(wr, he, 0.4), 2.2, 1.8)], segs=10)
        base = lerp(wr, he, 0.4)
        dx, dy = he[0] - wr[0], he[1] - wr[1]
        for sg in (-1, 1):  # pincer: two curved prongs opening around the hand axis
            claw(k, comp, f"hand_{s}", base, [(base[0] + dx * 0.5 - sg * dy * 0.15 + 0, base[1] + dy * 0.5 + sg * 2.8, base[2]),
                                               (he[0] + 1.5, he[1] + sg * 3.2, he[2]),
                                               (he[0] + 0.5, he[1] + sg * 1.2, he[2])], r0=1.0)

    # ---- legs: digitigrade, knee spikes, beige talons
    for s in ("r", "l"):
        comp = f"leg_{s}"
        hp, kn, an, to = (k.joint(f"{n}_{s}") for n in ("hip", "knee", "ankle", "toe"))
        k.ball(comp, f"thigh_{s}", T, *hp, 3.4)
        limb(k, comp, f"thigh_{s}", f"hip_{s}", f"knee_{s}", 3.6, 2.6, 0.8)
        k.ball(comp, f"shin_{s}", T, *kn, 2.8)
        limb(k, comp, f"shin_{s}", f"knee_{s}", f"ankle_{s}", 2.4, 1.8, 0.5)
        k.ball(comp, f"foot_{s}", T, *an, 2.2)
        fx, fy = to[0] - an[0], to[1] - an[1]
        for d in (-2.2, 0.0, 2.2):  # three forward talons
            claw(k, comp, f"foot_{s}", (an[0], an[1], an[2] + d * 0.5),
                 [(an[0] + fx * 0.55, an[1] + fy * 0.55 + 0.5, an[2] + d), (to[0] + 1.5, to[1] + 0.5, an[2] + d * 1.3),
                  (to[0] + 3, to[1] + 3.0, an[2] + d * 1.3)], r0=1.6)
        claw(k, comp, f"foot_{s}", an, [(an[0] - fx * 0.3, an[1] + 2.5, an[2]), (an[0] - fx * 0.45, an[1] + 5, an[2])],
             r0=1.3)  # hallux

    # ---- wings
    wing(k, "equipment_wing_l", "x_gargoyle_wing_l", "l")
    wing(k, "equipment_wing_r", "x_gargoyle_wing_r", "r")
    k.commit()
