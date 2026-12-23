# Flail comparison log

Reference: FIGHTR7.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh flail`. Overlays (build/flail/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | flail v1 blockout (horizontal body, raised strut x_flail_strut_l with ball, chain flails x_flail_chain_l/r as equipment_flail_*, spring column leg_r + spiked wheel leg_l, gearbox) | m11 f0 (idle) | 0.819 / 0.84 | Non-humanoid: horizontal hull, raised struts, two chain weights, single wheel. Wheel spikes and spring stripes not modelled (plain wheel/column); far lower strut arm too thin. Leg slots reused: leg_r = column on thigh_r/shin_r, leg_l = wheel on foot_l, so swaps keep the common sockets. |
| 2026-12-22 | flail v1 blockout (horizontal body, raised strut x_flail_strut_l with ball, chain flails x_flail_chain_l/r as equipment_flail_*, spring column leg_r + spiked wheel leg_l, gearbox) | m42 f2 (punch) | 0.542 / 0.545 | Auto-fitted; chain/flail swing not reproducible with rigid chain (needs x_flail_chain_* sub-bones). |
| 2026-12-22 | flail v1 blockout (horizontal body, raised strut x_flail_strut_l with ball, chain flails x_flail_chain_l/r as equipment_flail_*, spring column leg_r + spiked wheel leg_l, gearbox) | m41 f2 (kick) | 0.513 / 0.518 | Auto-fitted; low IoU, kick is a wheel/strut move. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.816, kick 0.527, punch 0.546
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Generic pass only; side-by-side generated (build/<har>_sbs.png, local only) but no HAR-specific sculpting yet. Not claimed instantly recognisable.

## Sculpt pass 1 (feat/sculpt-a, MECHLAB turntable reference)

Reference: MECHLAB.BK anim 22 (`tools/extraction/extract_turntable.py 7 flail`), `tools/blender/tt.sh flail`.
The generic T-pose stood Flail's level saucer body on end (its chest bone runs forward); the json now keeps
chest/neck/head at rest (`turntable_aim` null entries, supported by `turntable_render.py`).

Changes (`hars/flail.json` only): saucer body 70-78 px wide laterally, the two posts with ball tops moved
out to +-31 (as in the front view), flail chains at +-20, arms at the body edge (+-40), 20 px gearbox,
wheel turned into a 50 px axle drum + 57 px hub axle. Joint depths only, 2D bone lengths unchanged, so
the existing pose library stays valid (not refitted).

IoU: turntable mean 0.286 -> 0.408. Fight frames: idle 0.816 -> 0.789, punch 0.546 -> 0.527,
kick 0.527 -> 0.501.

Review (vision): front/back now show the wide saucer, twin posts and axle. Still off: the body stays 51 px
long in X (fight-sprite length; turntable side depth is ~30), so side views are poor; the spiked flail
balls are small and the hanging fist boxes are generic. In-game: ~/.hermes/cache/scratch/sculpt_flail.png.

## Refine pass B (feat/refine-b): twin spiked wheels, upper-arm rods, MECHLAB pose aims

New `hars/flail_sculpt.py`: the generic single 50 px drum is replaced by TWO spiked wheels as in the MECHLAB
front view (blue drums 19 px wide at +-9.5..28.5 px lateral, diameter ~17, three rings of ten red spikes) on the
existing axle, bound to foot_l (the fight view still sees one spiky disc face-on); upper-arm rods join the arms
to the saucer rim. json `turntable_aim`: the left post stands upright and both flail chains hang down in the
MECHLAB pose. A thinner saucer (w x0.65) was tried and reverted: fight idle 0.81 -> 0.75 for no turntable gain.
Pose library unchanged (no X/Z joint or part change).

| Metric (render vs reference) | Before (main) | After |
|---|---|---|
| Turntable mean IoU, ortho level camera | 0.41 | n/a (camera changed) |
| Turntable mean IoU, MECHLAB camera (`TT_CAM="15 6"`) | 0.413 | 0.443 |
| Fight idle (silhouette_compare) | 0.789 | 0.810 |
| Fight punch / kick | 0.527 / 0.501 | 0.536 / 0.513 |

Review (vision): the twin spiked wheels now read in front/back views. Still far from the original: the right post
is fixed to the chest (no bone) so it keeps its diagonal fight angle instead of standing upright; the saucer
is too thick and 51 px long in X (fight sprite; MECHLAB side ~25), so side and oblique views score 0.33-0.47;
arms float at mid-height rather than forming the original's flat bars at the saucer rim; the hanging fist
boxes and spiked flail balls are generic. Flail needs a dedicated pass (own strut_r bone or rebuilt hull).
In-game: ~/.hermes/cache/scratch/refine_flail.png.
