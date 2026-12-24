# Katana comparison log

Reference: FIGHTR5.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh katana`. Overlays (build/katana/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | katana v1 (template, horned helmet, forearm blade x_katana_blade_r) | m11 f0 (idle) | 0.896 / 0.923 | Samurai stance; horned helmet with red face, red chest/abdomen bands, big far shoulder pad, cream shin guards, long forearm blade. Blade lower half thin; chest band pattern approximated by face sampling. |
| 2026-12-22 | katana v1 (template, horned helmet, forearm blade x_katana_blade_r) | m42 f2 (punch) | 0.689 / 0.696 | Auto-fitted. |
| 2026-12-22 | katana v1 (template, horned helmet, forearm blade x_katana_blade_r) | m41 f2 (kick) | 0.659 / 0.663 | Auto-fitted. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.891, kick 0.663, punch 0.693
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Silhouette (horned head, blade forearms, broad shoulders) matches. Still off: the sprite torso is mostly red/tertiary centre with blue sides; the model torso is mostly blue with a red patch (paint sampling owner order), blades thinner than in sprite.

## Sculpt pass 1 (feat/sculpt-a, MECHLAB turntable reference)

Reference: MECHLAB.BK anim 20 turntable (`tools/extraction/extract_turntable.py 5 katana`), compared
with `tools/blender/tt.sh katana` (T-pose, 20 views, sign -1).

Changes (`hars/katana.json` + `hars/katana_sculpt.py`): faceted 8-segment armour; lateral widths from the
turntable front view (chest 36 px at its base narrowing to the neck, 10-32 px waist taper, 20-24 px hip
skirt, 12 px thighs, shoulders at +-19, legs at +-6.5); 3D V crescent crown and shoulder spikes; a second
sword blade on the far forearm (new bone `x_katana_blade_l`, MECHLAB shows a blade at each wrist; the
turntable T-pose stands blades upright); arms 1.35x the idle-sprite length. Pose library refitted:
346 poses, mean IoU 0.720.

IoU: turntable mean 0.400 -> 0.435. Fight frames: idle 0.891 -> 0.812, punch 0.693 -> 0.713,
kick 0.663 -> 0.615.

Review (vision): crown, two upright blades, broad pads and hip skirt now read as Katana from front/back.
Still off and honest: arm span ~80% of the original, the hips stay 13 px apart in X (the idle stance is
baked into the rest pose, so side views show the legs split front/back), the side view is too deep at
the chest (fight-sprite widths kept for the in-game side view), and 126-144 deg views stay ~0.3.
This is a recognisable pass, not a finished sculpt. In-game: ~/.hermes/cache/scratch/sculpt_katana.png
(and sculpt_katana_b.png).

## Refine pass (feat/refine-a)

Turntable numbers below use the calibrated MECHLAB camera of `tt.sh` (looks down 18 deg, perspective at
3.5x height; see JAGUAR.md). Main-branch Katana under the same camera: 0.402.

Changes (`hars/katana.json` + `hars/katana_sculpt.py`, which now calls `sculpt_kit.install_3d_lofts`
so lofts follow 3D joint axes):
- arms at true MECHLAB length (span 136 px) through joint depth: near arm reaches toward the camera,
  far forearm crosses IN FRONT of the chest like the idle sprite (it was behind), far shoulder pulled in
  so the T-pose arms attach to the chest (the 2D shoulder offsets used to become a lateral gap);
- 2D idle refit: far elbow/wrist up onto the sprite's crossing forearm line, thinner near forearm, near
  blade on the sprite's blade line, far blade upright in front of the chest, centred on the wrist so the
  T-pose blades stand symmetric about the hands like the MECHLAB frames; blades 8-9 px wide (were 1.6)
  in the lateral direction so the turntable front view shows the kite blades;
- hips pulled together in X (13 -> 6 px) and in depth (+-5), thighs 15 px / shins 11 px wide, wider hip
  armour, bigger crescent crown horns, crown-shaped helmet (narrow chin, wide brow);
- `turntable_aim` raises the shoulder line to ear level like the MECHLAB pose.
Pose library refit: 346 poses, mean IoU 0.724 (was 0.720); pose_coverage 52/52, 0.737 / 0.706.

IoU (before -> after): turntable 0.402 -> 0.540 (old level ortho camera 0.414 -> see tt.sh TT_ELEV=0);
idle 2D fit 0.841 -> 0.860; Blender render vs sprite idle 0.812 -> 0.813, punch 0.713 -> 0.666,
kick 0.615 -> 0.597 (the arms no longer gain 2D length, so punches reach less far).

Still differs (not identical): the near blade only reaches half way down in the fight sprite while the
MECHLAB blade is centred on the hand, so neither view is exact; the body is built so its side view is
the 3/4 fight sprite, which makes the side turntable views too deep (126-144 deg ~0.4); forearms are
thicker than the MECHLAB ones; the segmented abdomen and the blade curvature are not modelled; punch
IoU dropped. In-game: ~/.hermes/cache/scratch/refine_katana.png (refine_katana_200.png).

## Owner pass: blades and stance legs (clean-authored parts, katana_parts.py)
- Blades: the blade was a 2.5 px parallelogram scaled to 60% length by katana_tune.json; now a kite traced row
  by row on the front (f00) and side (f05) turntable views (tip row 0, 6 px wide at rows 11-21, point at row
  42), no tune. Blade crop IoU (Blender MECHLAB render) 0/90/180: 0.86/0.85/0.86.
- Legs: thighs bulge to the traced outer edge and keep the 1-px gap, cream greaves traced per leg with their
  2-px gap; leg crop 0/54/90/180 0.83/0.85/0.91/0.83 -> 0.88/0.80/0.89/0.87.
- parts_overlay.py now reads the turntable axis from <har>_hull.npz (katana 155.50, was the jaguar 155.21).
- All moves re-traced; fight sheets: idle 0.66, walk 0.67, punch 0.66, kick 0.64 (not yet coinciding: blade
  tips and feet still differ per frame; needs per-frame manual targets). 0 3D fallbacks in 2 CPU matches.
- Open: oblique turntable views (36-54, 126-144 deg) ~0.66-0.75: both blades shift the same way, which points to
  a depth offset of the arm line in the MECHLAB pose that the parts do not model yet.
