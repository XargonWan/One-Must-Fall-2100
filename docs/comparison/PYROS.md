# Pyros comparison log

Reference: FIGHTR3.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh pyros`. Overlays (build/pyros/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | pyros v1 (four arms: base arms + equipment_lowerarm_l/r on x_pyros_lowerarm_* bones; jet skirt split into leg_l/leg_r halves) | m11 f0 (idle) | 0.929 / 0.946 | Hovering jet robot: broad shoulders, cannon forearms, lower arm pair, flared skirt. Skirt halves keep the common leg bones so leg swaps still work; flame skirt red at hem not fully reproduced; head horns simplified to a flat-top helmet. |
| 2026-12-22 | pyros v1 (four arms: base arms + equipment_lowerarm_l/r on x_pyros_lowerarm_* bones; jet skirt split into leg_l/leg_r halves) | m42 f2 (punch) | 0.747 / 0.751 | Auto-fitted; forearm cannon reach OK (flame projectile not modelled, it is an effect). |
| 2026-12-22 | pyros v1 (four arms: base arms + equipment_lowerarm_l/r on x_pyros_lowerarm_* bones; jet skirt split into leg_l/leg_r halves) | m41 f2 (kick) | 0.686 / 0.688 | Auto-fitted; skirt flare approximate. |

## v2 smooth-armour pass (feat/har-models-v2)

Generator change (all HARs): 16-segment superellipse cross-sections instead of octagons, Catmull-Rom
densified sections (no overshoot of measured widths), domed caps, smooth shading with creases >58 deg,
paint mask cleaned (neighbour-majority filter + island removal), metallic 0.75 / roughness 0.33.
Bones unchanged, so data/hars/*/poses*.json stay valid.

IoU (Blender ortho render vs sprite): idle 0.920, kick 0.687, punch 0.748
(pre-pass Jaguar: 0.898 / 0.612 / 0.741 — silhouette essentially unchanged; the gain is surface quality).

Review: Generic pass only; side-by-side generated (build/<har>_sbs.png, local only) but no HAR-specific sculpting yet. Not claimed instantly recognisable.

## Sculpt pass 1 (feat/sculpt-a, MECHLAB turntable reference)

Reference: MECHLAB.BK anim 18 (`tools/extraction/extract_turntable.py 3 pyros`), `tools/blender/tt.sh pyros`
(json `turntable_aim`: lower arms straight out at the waist, legs a closed column, as in the MECHLAB pose).

Changes (`hars/pyros.json` only, no sculpt hook): lateral widths from a front-view width table
(18 px eared head, 46 px shoulder bar, chest tapering 36 -> 20 px, legs at +-5 merging into a 23-34 px
column that flares at the feet), thin 4 px upper arms with 9 px thruster forearm/fist blocks, near arm
to true length (22/17/8). Pose library refitted: 257 poses, mean IoU 0.743.

IoU: turntable mean 0.427 -> 0.491 (front 0.60, side 0.67, back 0.62). Fight frames: idle 0.920 -> 0.842,
punch 0.748 -> 0.765, kick 0.687 -> 0.680.

Review (vision): shoulder bar, thin arms with fist blocks and lower arms read in front/back views.
Still off: the legs stay two rounded limbs with bulbous feet instead of the original's single flame-like
flared column, the head is a round dome (original has two small ear fins), and lengthening the lower
arms to the turntable length cost too much idle IoU (0.92 -> 0.80) so they stay short.
In-game: ~/.hermes/cache/scratch/sculpt_pyros.png.

## Refine pass B (feat/refine-b): single jet column, flame hands, MECHLAB camera

Geometry now comes from `hars/pyros_sculpt.py` (all generic lofts skipped): stacked rings with X width from
the fight idle and lateral width from the MECHLAB front view; ONE flared robe/jet column (14 fold flutes
towards the hem) bound rigidly to the pelvis and split at the mid plane into the leg_r / leg_l components
(leg bones keep no geometry; json `jet_r/jet_l` parts on the pelvis bone keep the pose fitter consistent);
two ear points on the head; blue shoulder caps; cream upper-arm rods ending in red flame bundles (7 streamers
flaring past the hand end); lower cream rods with red end caps. Arms/lower arms reach their MECHLAB length
through joint depth (wrist/hand_end/la_el/la_hd pushed outwards: X/Z projection, i.e. the fight view, is
unchanged), elbow_r/wrist_r/hand_end_r moved up to the sprite's far flame hand (rows 31-40). Paint: front/back
faces sample the MECHLAB channel maps (f00/f10), flanks the fight idle channel map; lighter paint clean-up
(1 iteration, islands < 3) keeps the flame tongues. Pose library refitted: 257 poses, mean IoU 0.718.

Turntable camera: `turntable_render.py` takes optional `elev dist` (tt.sh: `TT_CAM="15 6"`): the MECHLAB frames
are a perspective render from ~15 deg above, so the ortho level camera mis-scored every oblique view (Pyros model
unchanged: 0.513 ortho -> 0.685 with 15 deg / 6 heights). Numbers below use `TT_CAM="15 6"`.

| Metric | Before (sculpt-a) | After |
|---|---|---|
| Turntable mean IoU (ortho, level) | 0.491 | 0.51 |
| Turntable mean IoU (MECHLAB camera 15 deg / 6) | 0.609 | 0.707 |
| Fight idle (Blender render vs sprite, silhouette_compare) | 0.842 | 0.895 |
| Fight punch / kick (refitted pose) | 0.765 / 0.680 | 0.765 / 0.678 |

Review (vision, side-by-side MECHLAB colour frames + idle): reads as Pyros now: single robe column, flame hands,
lower rod pair with red caps, eared head, blue body with red hem flames. Still different: (1) side views are too
wide (fight idle is a 3/4 drawing, so X widths come from it and the MECHLAB side view is ~25% narrower);
(2) the robe is a smooth fluted bell, the original is ragged vertical streamers with red flames rising higher;
(3) the flame hands are shorter/fewer streamers than the original's long fingers; (4) shoulders form a flatter
yoke than the original's rounded block. Turntable >= 0.85 not reached; thin arms make IoU very sensitive.
In-game: ~/.hermes/cache/scratch/refine_pyros.png (+ refine_pyros_b.png standing).

## Arms and hands 2026-12-31

Owner: "Pyros: hands and arms are wrong" (in-game the hand read as a gold cannon barrel with a claw ring, the lower rod ended in an
orange funnel). Read on the MECHLAB turntable (views 0, 3, 5, 10), vs_front, HD fight frames:

| segment | channel | front view (px) | what it is |
|---|---|---|---|
| upper arm (shoulder to wrist) | S (cream) | 7 thick x 28 long (cols 29-55, rows 16-22) | one plain round tube, no elbow bulge |
| hand | P (red) | 11 tall x 29 long (cols 0-28, rows 14-24) | a SHEAF of parallel round red fingers (about 9: centre + ring), flush at the wrist, ragged staggered tips over the last 3-4 px, slight fan; no barrel, no socket, no gold |
| lower rod | S | 4 thick, ends in a red round cap 8 tall x 5 long (cols 37-41) | a rounded knob, not a funnel |

Rebuilt (`pyros_parts.py` v6, names/bones kept): `cuff` = rounded wrist cuff r 5.9 (replaces the barrel), `blade0..8` = nine round
tapered fingers r 1.4 on a ring r 3.9 (+ centre), 0.2 px gaps, rounded tips, splay 0.05; `nozzle` = rounded cup r 4.0, 5.4 long (rod
lengthened to col 40 so it enters the cup 2 px, connector re-seated). Measured with `tools/comparison/pyros_arm_measure.py`:

| front view 0 | sprite | before | after |
|---|---|---|---|
| upper arm thickness x length | 7 x 28 | 7 x 28 (1.00 / 1.00) | 7 x 27 (1.00 / 0.96) |
| hand thickness x length | 11 x 29 | 10 x 31 (0.91 / 1.07) | 12 x 30 (1.09 / 1.03) |
| hand-region IoU views 0 / 3 / 5 / 10 | | .777 / .701 / .880 / .768 | .813 / .700 / .926 / .765 |
| turntable IoU mean (views 0,3,5,10) | | 0.854 | 0.861 |

Connectivity: 0 floating, 0 rest gaps, 0 bad posed. 380 unit tests, 0 failures. Remaining: the fingers are one-colour round rods, the sprite
has dark inter-finger shading (texture), tips are less ragged, and view 3 (3/4) shows small gaps between fingers.

## Flames as decals
Owner: "make the flames more like car decals". `pyros_flames.py` no longer thresholds the blurred sprite votes; `decal()`
reads the sprite orange region per part (chest/waist/robe loft rects) as a per-column top/bottom profile and redraws it:
a smooth base band along the bottom edge (~30% of the local flame height), a bezier tongue at every profile peak
(convex leading edge, concave trailing edge, thin tip leaning towards +u, same way everywhere), 1-2 shorter tongues
behind each tall one (clusters of 2-3), rasterised 4x supersampled (anti-aliased, no noise). Same two channels as before:
R = coverage, G = shade offset of the PRIMARY ramp (`har_recolor.gdshader`: shift = (G-0.45)*5): body 0.5, lighter core
tongue 1.0, thin dark outline 0.0, so recolouring by the primary paint channel is unchanged. Texture only (png), no mesh change.
Measured: decal area 647k -> 514k texels, IoU with the old mask 0.65 (11% of the new area is outside the old mask: swept
tips); har_chan_metric unchanged by construction (27.2% mean; it projects vertex channels, flames are T there); silhouette
IoU unchanged (0.861 mean); har_connectivity pyros 0/0/0/0.13 (unchanged); unit suite 394 tests, 0 failures.
Review sheet (sprite | before | after): by eye the tongues are pointed and swept with a visible lighter core and darker
edge, but the shade steps are only ~2-3 ramp bands so at game scale the two-tone reads subtly; the lead tongue on the
robe can look large. Not tested: in-game at 1x.

## Paint-channel audit (arms/hands/rod caps): no swap found
Per-part sprite channel vote (turntable views 0/3/5/10, har_chan_metric by-part buffer): upper-arm rods S 91-93%, lower
rods S 98%, nozzle caps P 89-99%, cuffs P 88-99%, all nine fingers P 64-100%. These are exactly the channels
`pyros_parts.py` uses, so no part channel was changed (mismatch stays 27.2%, IoU 0.861). The red-shaft/teal-hand look
comes from the palette: sprite S = game SECONDARY, P = game TERTIARY; with the default palette (blue/red/teal) secondary
is red and tertiary teal, while the sprite's own palette has secondary cream and tertiary red. Real remaining mismatch:
the body flames are sprite P (game tertiary: robe 50% P, chest 27% P) but the flame decal is recoloured by the PRIMARY
ramp (lighter shade of the body colour), so they never take the tertiary colour. Not changed (shader/texture change).

## Flame colour: audit correction, and the flames as a faithful HD copy
Correction of the channel audit above: the flames ARE already recoloured with the game's tertiary colour. In the shader the
"primary" ramp row is the one of the SPRITE channel P, which the engine fills with the game's TERTIARY colour (sprite T = game
primary = the body). Rendered with `har_topdown --colors=P,S,T`: palette 0,1,2 gives a blue body and teal flames (2 = tertiary),
palette 8,1,6 a grey body and orange flames. Nothing to change in `har_recolor.gdshader` (a first attempt that swapped the
rows inverted body and flames and was reverted).

Owner: "make the flames as in the ORIGINAL, only in HD": the stylised tongues of 8eb245c are gone. `pyros_flames.bake` now projects
every decal texel (16 per loft cell) into the 20 turntable views (visible, facing-weighted), reads the sprite's P/T pixels
bilinearly (`sprite_maps`), smooths ~0.55 sprite px, thresholds at 50% with an antialiased edge (specks < 2x2 px dropped, texels
no view sees take the nearest seen one). G = sprite palette index of the flame minus its broad lighting trend (sigma 3 cells,
clamped -2..+2.5 shades), so the sprite's lighter/darker flame bands survive as the shader's shade shift. Coverage 645.6k texels vs
644.7k of the old blob (same area, same places), but with sprite-pixel detail instead of per-quad votes. Review sheet
`~/.hermes/cache/scratch/review/pyros_flames2.png` (sprite | old blob | 8eb245c | new): same flame positions as the sprite
(hem of the robe, belt, chest); the new edges are jagged like the sprite, softer bands inside; limits: the chest rect's lower
edge is ragged where the belt hides the sprite, and the bands are subtle at game scale.

## Fingers: thicker overlapping tubes + dark grooves (T)
Fingers r 1.7 on a 3.6 ring (centre r 2.0), pitch ~1.7 r so neighbours overlap and the silhouette stays solid; tips
re-staggered; 16 thin T-channel groove strips sunk in the creases. Hand-region IoU (views 0/3/5/10) before .813/.700/.926/.765
-> after .817/.732/.932/.766. har_chan_metric mean mismatch 27.2% -> 28.8% (T grooves vs sprite P/dark; slightly worse).
connectivity: 0 floating / 0 rest gaps / 0 posed bad; unit suite 399 tests, 0 failures. Honest verdict: in a zoomed shaded
render the tubes already read as separate tubes before (own rounded tips); after, the tips are more staggered and the
grooves show as blue (T) strips in the gaps, but at 1x game scale the difference is small. Not tested in-game at 1x.

### Grooves removed (follow-up)
The T-channel groove strips showed as blue slabs between the tubes. A dark BORE-channel, thinner (0.25 px), shorter variant
sat fully inside the creases but was invisible in the shaded 3/4 render, so it was no better than cff2929 and the grooves are
removed; the staggered tips stay. Sheet before(7883a7c) | after: `~/.hermes/cache/scratch/review/pyros_hands4_shaded.png`:
after = clean red tubes with staggered pointed tips, no blue. har_chan_metric mean mismatch 28.8% -> 27.1% (mean IoU .863);
connectivity 0 floating / 0 rest gaps / 0 posed bad; unit suite 400 tests, 0 failures.

2026-12-31 v7 hand: the nine separate fingers are replaced by ONE solid fluted block (9-lobe star cross-section extruded along the arm, groove depth 28% of r 5.3, full solid core, staggered rounded lobe ends, channel P). Measured vs MECHLAB turntable (views 0/3/5/10): hand-region IoU .794/.769/.903/.841 (before .818/.735/.929/.767); hand thickness ratio 1.00 (was 1.09), length 1.00; channel mismatch 27.3%; har_connectivity pyros 0 floating / 0 rest gaps / 0 posed bad; unit suite 402 tests 0 failures. Judged by eye: reads as a fluted star extrusion; the nose faceting at the staggered ends is coarse.
