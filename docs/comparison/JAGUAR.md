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
