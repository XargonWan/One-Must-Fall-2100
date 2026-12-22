# Jaguar comparison log

| Date | Asset | Reference | Silhouette IoU | Notes |
|---|---|---|---|---|
| 2026-12-22 | jaguar_blockout (primitive boxes, 23 meshes, 8 components) | FIGHTR0.AF move 11 frame 0 (idle) | 0.727 | Blockout only: proportions and joint pivots from the idle sprite. Not a faithful model yet. Reproduce: `blender -b -P tools/blender/build_jaguar_blockout.py -- build/jaguar` then `tools/comparison/silhouette_compare.py`. |
| 2026-12-22 | jaguar (generator v1: `tools/blender/build_har.py` + `hars/jaguar.json`, 29 lofted chamfered plates/hinges, 7 components, base skeleton + `x_jaguar_fin`) | FIGHTR0.AF m11 f0 (idle) | 0.895 (Blender render 8x; 2D fit 0.938) | Rest pose = idle. Helmet with forward visor, rear crest, back fin, big far shoulder pad, near pad, hinge joints at hips/knees/elbows. Paint mask from palette indices: body almost entirely tertiary (0x20-0x2F), primary at belt/knee/foot details, secondary stripe on near pad/chest. Silhouette misses: chest detail notches, thin claw tips. |
| 2026-12-22 | jaguar (same) | FIGHTR0.AF m42 f2 (punch) | 0.741 | Pose fitted automatically (screen-plane bone angles, `har_model.fit_pose`). Near arm extended matches; the sprite turns the torso towards the camera, which a screen-plane rig pose cannot reproduce (far shoulder pad stays visible). |
| 2026-12-22 | jaguar (same) | FIGHTR0.AF m41 f2 (kick) | 0.612 | Far (back) leg front-kick found by the fitter; extended shin is right, foot tip and torso turn differ. Fitter also lifts the far pad to cover the turned torso: animation will need hand keys, the model is fine. Not yet "faithful": needs human review of the overlays (build/jaguar/compare_*.png, local only because they contain original sprites). |
| 2026-12-22 | jaguar (detail pass 1: near-hand claw tips `claw_r1/claw_r2` on `hand_r`, helmet crest tip) | FIGHTR0.AF m11 f0 / m42 f2 / m41 f2 | idle 0.898 (was 0.895; 2D fit 0.940, was 0.938), punch 0.741, kick 0.612 (unchanged) | Closes the claw-tip and crest-tip misses of the idle overlay. Remaining misses: chest notch, the torso turn of punch/kick frames (pose library, see README). |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.887, kick 0.603, punch 0.738
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Vision review of side-by-side (idle/punch/kick): silhouette and proportions match (big near shoulder pad, ear fin, visor head); armour is now smooth rounded plates instead of chamfered boxes. Still off: kick pose puts the raised leg behind the body (pose-fit depth), the sprite reads more flat-paneled/angular than the model, no panel-line detail.

## v3 hand-authored faceted armour (feat/har-models-v3)

New path: `tools/blender/hars/jaguar.py` lists 50 named pieces built with `tools/blender/armour.py`
(`slab` = sprite-traced outline extruded in depth with bevelled edges, `loft` = wedge rings, `pin` = joint
n-gon). Outlines were traced on the zoomed idle sprite (m11 f0) and checked on walk (m10), punch (m42),
kick (m41), crouch (m4) and jump (m1) frames. Flat shading (planar facets), explicit paint per piece:
body tertiary, joints/belt/neck primary, cat-head emblem and visor eye secondary, recesses fixed metal.
Same skeleton and joints as v2, so `data/hars/jaguar/poses.json` is unchanged and valid; review renders
now use the pose-library transforms (what the game shows) instead of a fresh fit.

Pieces: wedge helmet brim + face, dark visor with cream eye, antenna, V shoulder spikes (near one on
`x_jaguar_fin`, far one on the chest; the idle "crest" behind the head is the far spike seen edge-on),
chest plate, cat-head emblem with eye slit, red belt with buckle, ribbed abdomen, hip plate, deep near
shoulder pad, big angled far pad slab, forearm guard with ridge, red hand with three metal claws, thigh
plates, shin guards, pointed feet, red octagonal joint pins.

IoU (Blender ortho render vs sprite): idle 0.841, punch 0.715, kick 0.706, walk 0.736, walk2 0.823,
crouch 0.670, jump 0.689 (v2: idle 0.887, punch 0.738, kick 0.603). Idle silhouette is a little lower
than v2 (traced outlines are tighter, bevels round off one pixel); the gain is recognisability: angular
plates, the emblem, pads, spikes and claws now read like the sprite. The raised kick leg is the near
leg and draws in front of the body.

Honest gaps: walk/punch sprites turn the torso towards the camera (emblem centred), which a
screen-plane pose cannot do, so the emblem stays at the chest's near-right edge in those frames;
joint pins are a little large; the far forearm is a simple bar hidden behind the waist.
Review sheet (local only, contains original art): `build/jaguar/sheet_v3.png`.
