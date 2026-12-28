# Shredder: rebuilt to match the sprites (owner: "mostly garbage, redo like the Jaguar")

Reference: native MECHLAB turntable (anim 21, `reference/local/turntable/shredder`) = shape authority; HD
remaster (local only) read for detail. Parts: `tools/blender/hars/shredder_parts.py`, rebuilt from scratch,
every number measured on the channel rows (no `shredder_tune.json` group fit any more). Bones unchanged, so the
previous traced pose library stays valid and was re-traced on the new mesh.

Acceptance sheet per view (orig colourised with the default scheme | model recoloured the same way | 50% blend |
channel diff: grey = same channel, red = sprite only, green = model only, magenta = wrong colour), views
f00/f03/f05/f10/f15: `~/.hermes/cache/scratch/shredder_final_sheet.png` (local, contains original art).
Same-scale silhouette IoU / channel agreement: f00 0.84/0.78, f03 0.79/0.61, f05 0.85/0.69, f10 0.81/0.77,
f15 0.81/0.69 (old model: 0.81/0.70, 0.78/0.62, 0.82/0.65, 0.80/0.59, 0.79/0.61). IoU is a guide only.

Default scheme: T = blue, P = gold, S = red (crest, claws, feet).

| View | Feature (sprite) | Model part | Matches by eye |
|---|---|---|---|
| front/back | round, wide dome head (rows 3-13, hw 10), not a box | `head` ellipsoid 14x8 facets | yes |
| front | gold round eye patches on the lower outer face (rows 8-12) | `eye` flat ellipsoids | yes (slightly lower/larger than the sprite's) |
| side | red mohawk: forward spike, swept-back top fin, lower back lobe | `crest`, `crest_base`, `crest_fin`, `crest_lobe` | yes |
| front/back | 2-4 px red stripe up the head centre | `crest_base` (4 px wide over the dome) | yes |
| all | short gold neck drum | `neck` | yes |
| front | ONE big gold inverted triangle, shoulders to row 33 | `chest_tri` (hw 13.4, proud 1 px) | yes |
| back | same big gold triangle on the back | `chest_tri_b` | yes |
| side | small gold triangle on each chest flank | `flank_tri` | yes |
| front | gold shoulder caps under blue up-out cone spikes | `sho_cap`, `sho_spike` (8-sided cones rooted in the caps) | mostly: caps read a bit taller than the sprite's thin collar |
| 54/270 | chest rounded at the corners (no box corners) | chest loft, chamfer 4 | mostly: chest still ~3 px deeper at the back corner in f03 |
| front/back | abdomen: tapering blue block, gold inverted triangle front and back, gold lugs at the waist sides | `abdomen`, `abd_tri(_b)`, `waist_lug` | yes |
| front | gold hip bar across the crotch top (rows 45-48) | `hip_bar` | yes |
| all | arms: two blue rods with a flat gold bar between, gold elbow bracket | `upper/fore_rod0/1`, `*_bar`, `elbow`, `wrist_brk` | yes (front/back); arm end-on in f05 reads as the sprite's gold "yoke" |
| front | red claw hand: prongs curl up (row 16) and down (row 25) | `claw0`, `claw1` | yes |
| side f05/f15 | "red 4-point star" at the hip | = the NEAR claw hand seen end-on, drawn ~15 rows lower by the 15 deg camera tilt: hand has four prongs in a cross (`claw2/3` forward/back) | yes (the HD remaster misreads it as a hip star; no hip part added) |
| all | legs: solid blue with a tapering gold V down every face; gold knee block | `thigh/shin` + `_vf/_vb/_vi/_vo` plates, `knee` | yes (the HD's open rods are not in the original) |
| all | red clawed feet, three toes + heel spur | `foot`, `toe0-2`, `spur` | mostly: toes slightly more comb-like than the sprite's outward-curling claws |

Still different (honest list): chest/abdomen a little too deep at the 54/270 corners (f03 green edge), shoulder
caps a bit tall, feet toes straighter than the sprite's curled claws, head ~1 px wide at row 5. In the fight view the
pose library is the previous trace re-solved on this mesh (same bones); see the strips in the scratch dir.

Pitfall found: `sculpt_clean.rect(a0, a1, ...)` assumes a0 < a1; the old parts files passed `rect(XF(..), XB(..))`
(front first, larger x) so every chamfer went OUTWARD and the chest/abdomen corners stuck out ~3 px at the 54 deg
views. `shredder_parts.py` wraps `rect` order-free. (Other HARs' parts files written the same way have the same bug.)

## Stage 1: repair bay (R), 2100 detail pass

Method: VS.BK anim 5 front sprite (`reference/local/vs_front/shredder.png`, har_id 6) vs `HarStage3D.set_repair_pose`
through `tools/dev/hangar_views.gd` (box 92,2,127,86), sprite | model | diff at 4x, crops = sprite bbox + 10%
(full/head/arms/legs). Scripts (local): `~/.hermes/cache/scratch/sr/` (run.sh, ev.py, sheet.py, scan.sh).
Arm scan (IoU / model bbox x, sprite bbox 44..176): 34 deg .469, 40 .506, 44 .554, 48 .604 (old default), 52 .632,
56 .619, 60 .591 (bbox 44..175), 64 .552. IoU favours 52-56 because the model arm is fatter; by eye the sprite arm is
a slightly bent line (upper arm ~48-50 deg below horizontal, forearm ~35 deg, small horizontal claw), so the fit is
arm 50 + forearm hanging 48 deg out from vertical (bent variants 55/65 and 60/70 read too broken, straight 56/60 too stiff).
Final: IoU .605, channel mismatch 43.7% (was 44.9%). Judged by eye, IoU only a guide.

| # | Part | Sprite vs model | Sev | px | Status |
|---|---|---|---|---|---|
| R1 | arm/forearm pose | sprite: upper arm ~50 deg down, forearm flatter (~35 deg), hands at hip height; model was one straight rod at 48 deg | H | ~8 | FIXED: `REPAIR_ARM_DEG[6]=50`, `REPAIR_FOREARM_DOWN` + `REPAIR_FOREARM_OUT[6]=48` |
| R2 | arm length/thickness | model arms (rods + gold bar) are fatter and ~6 px longer per side (model bbox 32..188 vs sprite 44..176); hands overshoot | H | 12 per side | PARTLY FIXED (repair only): `REPAIR_ARM_LEN[6]=0.82` + `REPAIR_PART_ADJ[6]` arm tubes x0.8; turntable arms unchanged (turntable is the authority) |
| R3 | hands/claws | sprite: small 3-prong claws ending nearly horizontal; model: long thin cone spikes pointing down-out | M | 5-7 | not fixed: structural with the owner's detachable-hands request |
| R4 | head | sprite: smaller egg/dome (~19 px) with ONE tall thin crest spike in the middle; model dome is wider (+3 px per side), onion-shaped with a short blocky stub, no spike | M | 3-4 | not fixed: crest rework (parts) |
| R5 | shoulders/collar | sprite: broad ribbed black/white collar band across the shoulders, spike pauldrons sweeping up-out; model: plain pale caps with a dark gap between arm root and torso, spikes shorter | M | 4-6 | FIXED (joint): `sho_collar` gold block on the upperarm bone straddles arm root, cap and chest (0.3 -> 8+ px overlap); ribbed band itself not modelled |
| R6 | chest | sprite chest is an inverted triangle with a bright diagonal highlight and a small gold mark; model similar outline (30% region mismatch), flat shading | L | 2 | accepted (VS art lighting) |
| R7 | waist | sprite: dark segmented belt band (dark rings) above the hips; model: smooth block, no band | M | 3 | not fixed: detail part |
| R8 | thighs | sprite thighs wider (~+2 px) with a visible gap line, left leg shifted ~2 px out; model slimmer | M | 2-3 | not fixed (repair-only adj possible: `REPAIR_PART_ADJ[6]`) |
| R9 | knees/shins | sprite: thin dark knee pin gap between wide thigh and narrower short shin; model: thick continuous shin, knee block green in diff | M | 3-4 | FIXED (joint only): thigh/shin reach 2.4/2.7 px into the knee block; thin pin/short shin shape not changed |
| R10 | feet | sprite: curled 3-claw feet; model: comb of straight square toes | M | 3 | not fixed: foot part rework |

Structural rework (not tweaks): R2 arms, R3 hands (detachable, owner note), R4 head crest, R5 shoulder collar/joint, R9 knees, R10 feet.
Tweak candidates (repair-only adj): R8.


## Joints pass (owner: hands floating, joints must connect)
- Measured in `shredder_parts.py` (hull px) at rest: wrist overlap forearm/hand 1.4 px -> 5.9 px (palm reaches back into the forearm + gold `wrist` block on the hand bone centred on the wrist pivot); shoulder arm/cap/chest 0.3 -> 8+ px (`sho_collar`); knee block overlap thigh/shin 0.7/1.0 -> 2.4/2.7 px (thigh and shin extended into it).
- Pose library (m11, m10, m41, m42; 21 frames, surface-sample distance, script `~/.hermes/cache/scratch/sr/gap4.py`): hand/forearm max gap 0.09 -> 0.07 px (it never separated: the 'floating' look came from thin claws on a 1.4 px overlap), upperarm/chest max gap 2.28 -> 0.16 px (the repair/arm-raised frames opened a gap at the arm root), thigh/shin 0.18 -> 0.16.
- Hands stay separate bones (`hand_r/l`) so they can still be detached. In the AF data Shredder's thrown projectile is the HEAD (anim 21, `spin_head_object`, drawn as sprite + `spin_trail`); no move throws a hand, `--fx-test=shredder,21` unchanged. Not done: R3 claw shape, R10 feet, R4 head, R7 belt.


## Chest structure: recessed red V-neck shirt under an open blue jacket (owner note)

Read at 8x from turntable views 0,1,2,3,5,8,10,12,15,19 (colour map, red = P, blue = T; local only, `reference/local/turntable/shredder`).
- **Front (v0)**: red V, 25 px wide at row 15 (cols 49-73), 21 at row 20, 15 at row 26, 8 at row 32, apex row 34 (~19 rows tall). Framed by two blue diagonal lapel stripes 5-9 px wide (cols 46-50 at row 20 -> 49-56 at row 32). Red also runs ACROSS the shoulder line (rows 15-16, cols 41-83) and into the arm roots: the shirt includes the shoulder tops.
- **Back (v10)**: same red V (24 px at row 17, apex row 34) with the same blue stripes; red over the shoulder tops (rows 15-16).
- **3/4 (v1-3, 8, 12)**: red V face plus red on the shoulder side; blue lapel visible as the diagonal edge; v15/19 are the mirrored cases.
- **Side (v5)**: 16 px deep; blue jacket bands 3-5 px wide at cols 2-6 and 10-14 (rows 22-33) with the small red flank triangle between them (cols 6-10); red shoulder wrap on top (rows 18-21, full width). NOTE: the sprite's silhouette extremes at rows 18-31 are 1-2 px RED (front/back red plane edge-on), so the sprite alone does not prove the blue stands proud; the recess follows the owner's reading of the shading (lapel edge shadow) and is kept small.
- Model: `chest_core` (P, closed solid, reaches 2.4 px into the abdomen), `shirt` (P loft over chest, back and shoulder tops, faces 1.9 px behind the jacket faces, side faces 0.8 px), `jacket_f/jacket_b` (blue lapel plates 1.9 px proud + 0.5 px buried, V-shaped inner edge from the sprite), `jacket_sf/jacket_sb` (blue side plates 1.6 px thick, 0.8 px proud, flank triangle shows between them), `flank_tri` (red, kept: it is the shirt seen through the jacket side opening). Old `chest`, `chest_tri`, `chest_tri_b` removed.
- Measured (har_chan_metric, colour P/S/T mismatch of shared pixels, before -> after): v0 26.6 -> 24.0%, v3 42.3 -> 34.9%, v10 27.6 -> 25.0%, v5 33.6 -> 34.6%. IoU 0.844/0.836/0.832/0.845 -> 0.842/0.816/0.854/0.839 (guide only).
- Connectivity (har_connectivity --hars shredder): weak joints 4 -> 3 (spine>chest 0.74 px overlap fixed), floating 0, worst posed gap 0.10 -> 0.07 px.
- Review image: `~/.hermes/cache/scratch/review/shredder_shirt.png` (local, contains original art).

## Chest curve measurements (shredder step 1, no model change)

Method: per frame row (row 0 = top of the f<NN>.json frame, cols in frame coords; frame x/y: v0 94/2, v3 121/2, v10 92/2), the P (red) run of the V is tracked row to row from a seed (v0 r20 c61, v3 r22 c30, v10 r20 c63; runs merged over 2 px gaps), blue = T run touching it within 3 px. Sprite = `reference/local/turntable/shredder/fNN.json`; model = `tools/comparison/har_chan_metric.py` projection of `shredder_parts.py` (exact MECHLAB camera, same channel buffer the metric uses; the Blender `mechlab_render` of the current .blend was used for the overlay image, not for classification, to avoid colour-threshold noise). dL/dR/dW = model minus sprite (px, + = model larger/right). Rows 16-18 of v0/v10 and 14-20 of v3 mix shoulder/arm red and are listed but not reliable for the V. Scripts: `~/.hermes/cache/scratch/shr/curves.py`, `mkdoc*.py` (local).

**View 0** (S = sprite, M = model; blue = lapel stripe cols nearest the red, left | right)

| row | S red L-R (w) | M red L-R (w) | dL | dR | dW | S blue L / R | M blue L / R |
|--:|:-:|:-:|--:|--:|--:|:-:|:-:|
| 16 | 49-73 (25) | 39-76 (38) | -10 | +3 | +13 | 47-48 / 74-75 | 7-38 / 77-78 |
| 17 | 49-73 (25) | 39-83 (45) | -10 | +10 | +20 | 46-48 / 74-76 | 26-38 / 84-96 |
| 18 | 50-72 (23) | 39-74 (36) | -11 | +2 | +13 | 46-49 / 73-76 | 13-38 / 75-76 |
| 19 | 50-72 (23) | 49-73 (25) | -1 | +1 | +2 | 45-49 / 73-77 | 45-48 / 74-77 |
| 20 | 51-71 (21) | 51-72 (22) | +0 | +1 | +1 | 46-50 / 72-76 | 46-50 / 73-77 |
| 21 | 51-71 (21) | 51-71 (21) | +0 | +0 | +0 | 46-50 / 72-76 | 46-50 / 72-77 |
| 22 | 52-70 (19) | 52-71 (20) | +0 | +1 | +1 | 47-51 / 71-75 | 45-51 / 72-77 |
| 23 | 52-69 (18) | 52-70 (19) | +0 | +1 | +1 | 26-51 / 70-75 | 46-51 / 71-77 |
| 24 | 53-69 (17) | 53-70 (18) | +0 | +1 | +1 | 47-52 / 70-75 | 46-52 / 71-77 |
| 25 | 53-68 (16) | 53-69 (17) | +0 | +1 | +1 | 48-52 / 69-74 | 46-52 / 70-76 |
| 26 | 54-68 (15) | 54-69 (16) | +0 | +1 | +1 | 48-53 / 69-74 | 47-53 / 70-76 |
| 27 | 55-67 (13) | 54-68 (15) | -1 | +1 | +2 | 49-54 / 68-73 | 47-53 / 69-75 |
| 28 | 55-67 (13) | 55-68 (14) | +0 | +1 | +1 | 49-54 / 68-73 | 47-54 / 69-75 |
| 29 | 56-66 (11) | 55-67 (13) | -1 | +1 | +2 | 49-55 / 67-73 | 47-54 / 68-75 |
| 30 | 56-65 (10) | 56-67 (12) | +0 | +2 | +2 | 50-55 / 66-72 | 48-55 / 68-75 |
| 31 | 57-65 (9) | 56-66 (11) | -1 | +1 | +2 | 50-56 / 66-72 | 48-55 / 67-75 |
| 32 | 57-64 (8) | 57-66 (10) | +0 | +2 | +2 | 48-56 / 65-74 | 48-56 / 67-74 |
| 33 | 58-63 (6) | 57-65 (9) | -1 | +2 | +3 | 48-57 / 64-74 | 48-56 / 66-74 |
| 34 | 59-63 (5) | 58-65 (8) | -1 | +2 | +3 | 53-58 / 64-69 | 49-57 / 66-74 |
| 35 | 60-62 (3) | - | - | - | - | 54-59 / 63-66 | - / - |
| 36 | 60-61 (2) | - | - | - | - | 58-59 / 62-64 | - / - |

**View 3** (S = sprite, M = model; blue = lapel stripe cols nearest the red, left | right)

| row | S red L-R (w) | M red L-R (w) | dL | dR | dW | S blue L / R | M blue L / R |
|--:|:-:|:-:|--:|--:|--:|:-:|:-:|
| 16 | 26-42 (17) | 24-43 (20) | -2 | +1 | +3 | 23-25 / 43-50 | 20-23 / 44-48 |
| 17 | 26-49 (24) | 24-43 (20) | -2 | -6 | -4 | 23-25 / - | 21-23 / 44-48 |
| 18 | 25-49 (25) | 24-36 (13) | -1 | -13 | -12 | 22-24 / - | 17-23 / 37-40 |
| 19 | 25-44 (20) | 25-36 (12) | +0 | -8 | -8 | 18-24 / 45-46 | 20-24 / 37-38 |
| 20 | 25-43 (19) | 25-35 (11) | +0 | -8 | -8 | 21-24 / 44-50 | 21-24 / 36-38 |
| 21 | 25-37 (13) | 25-35 (11) | +0 | -2 | -2 | 23-24 / 38-40 | 21-24 / 36-37 |
| 22 | 25-36 (12) | 25-35 (11) | +0 | -1 | -1 | 23-24 / 37-40 | 21-24 / 36-39 |
| 23 | 26-35 (10) | 26-34 (9) | +0 | -1 | -1 | 24-25 / 36-41 | 21-25 / 35-39 |
| 24 | 26-34 (9) | 26-34 (9) | +0 | +0 | +0 | 24-25 / 35-41 | 21-25 / 35-39 |
| 25 | 27-34 (8) | 26-34 (9) | -1 | +0 | +1 | 25-26 / 35-41 | 22-25 / 35-39 |
| 26 | 27-34 (8) | 27-33 (7) | +0 | -1 | -1 | 25-26 / 35-42 | 22-26 / 34-39 |
| 27 | 27-33 (7) | 27-33 (7) | +0 | +0 | +0 | 25-26 / 34-49 | 22-26 / 34-41 |
| 28 | 28-33 (6) | 27-33 (7) | -1 | +0 | +1 | 26-27 / 34-54 | 22-26 / 34-41 |
| 29 | 28-33 (6) | 27-32 (6) | -1 | -1 | +0 | 26-27 / 34-46 | 22-26 / 33-41 |
| 30 | 29-32 (4) | 27-32 (6) | -2 | +0 | +2 | 27-28 / 33-45 | 22-26 / 33-41 |
| 31 | 29-32 (4) | 27-32 (6) | -2 | +0 | +2 | 27-28 / 33-45 | 22-26 / 33-41 |
| 32 | 27-32 (6) | 27-32 (6) | +0 | +0 | +0 | - / 33-45 | 22-26 / 33-41 |
| 33 | 27-32 (6) | 27-31 (5) | +0 | -1 | -1 | - / 33-44 | 25-26 / 32-40 |
| 34 | 27-31 (5) | 24-31 (8) | -3 | +0 | +3 | - / 32-44 | - / 32-40 |
| 35 | 30-31 (2) | 29-31 (3) | -1 | +0 | +1 | 28-29 / 32-44 | 26-28 / 32-40 |
| 36 | 29-31 (3) | 31-32 (2) | +2 | +1 | -1 | 27-28 / 32-35 | 26-30 / 33-40 |

**View 10** (S = sprite, M = model; blue = lapel stripe cols nearest the red, left | right)

| row | S red L-R (w) | M red L-R (w) | dL | dR | dW | S blue L / R | M blue L / R |
|--:|:-:|:-:|--:|--:|--:|:-:|:-:|
| 16 | 61-67 (7) | 50-62 (13) | -11 | -5 | +6 | - / - | 46-49 / - |
| 17 | 52-75 (24) | 41-62 (22) | -11 | -13 | -2 | 49-51 / 76-78 | 13-40 / - |
| 18 | 52-75 (24) | 41-62 (22) | -11 | -13 | -2 | 48-51 / 76-79 | 27-40 / - |
| 19 | 53-74 (22) | 51-62 (12) | -2 | -12 | -10 | 48-52 / 75-79 | 47-50 / - |
| 20 | 53-74 (22) | 52-74 (23) | -1 | +0 | +1 | 48-52 / 75-79 | 47-51 / 75-79 |
| 21 | 54-74 (21) | 53-74 (22) | -1 | +0 | +1 | 49-53 / 75-79 | 47-52 / 75-79 |
| 22 | 54-73 (20) | 53-73 (21) | -1 | +0 | +1 | 49-53 / 74-78 | 47-52 / 74-79 |
| 23 | 55-73 (19) | 54-73 (20) | -1 | +0 | +1 | 50-54 / 74-77 | 47-53 / 74-79 |
| 24 | 56-72 (17) | 54-72 (19) | -2 | +0 | +2 | 29-55 / 73-98 | 48-53 / 73-79 |
| 25 | 56-71 (16) | 55-72 (18) | -1 | +1 | +2 | 50-55 / 72-77 | 48-54 / 73-78 |
| 26 | 57-71 (15) | 56-71 (16) | -1 | +0 | +1 | 51-56 / 72-76 | 49-55 / 72-78 |
| 27 | 57-70 (14) | 56-70 (15) | -1 | +0 | +1 | 51-56 / 71-76 | 49-55 / 71-78 |
| 28 | 58-70 (13) | 57-70 (14) | -1 | +0 | +1 | 52-57 / 71-76 | 49-56 / 71-77 |
| 29 | 58-69 (12) | 57-69 (13) | -1 | +0 | +1 | 52-57 / 70-75 | 49-56 / 70-77 |
| 30 | 59-68 (10) | 58-69 (12) | -1 | +1 | +2 | 52-58 / 69-75 | 50-57 / 70-77 |
| 31 | 60-68 (9) | 58-68 (11) | -2 | +0 | +2 | 52-59 / 69-75 | 50-57 / 69-77 |
| 32 | 60-67 (8) | 59-68 (10) | -1 | +1 | +2 | 53-59 / 68-75 | 50-58 / 69-76 |
| 33 | 61-67 (7) | 59-67 (9) | -2 | +0 | +2 | 51-60 / 68-77 | 50-58 / 68-76 |
| 34 | 62-66 (5) | 60-67 (8) | -2 | +1 | +3 | 51-61 / 67-77 | 50-59 / 68-76 |
| 35 | 63-66 (4) | - | - | - | - | 57-62 / 67-71 | - / - |
| 36 | 58-75 (18) | - | - | - | - | 56-57 / - | - / - |

**ASCII plot, red width per row (rows 19-34; `#` = both, `S` = sprite only, `M` = model only)**

```
view 0: red width per row, S=sprite M=model (1 char = 1 px, offset 0)
  r19 23/25 |#######################MM
  r20 21/22 |#####################M
  r21 21/21 |#####################
  r22 19/20 |###################M
  r23 18/19 |##################M
  r24 17/18 |#################M
  r25 16/17 |################M
  r26 15/16 |###############M
  r27 13/15 |#############MM
  r28 13/14 |#############M
  r29 11/13 |###########MM
  r30 10/12 |##########MM
  r31  9/11 |#########MM
  r32  8/10 |########MM
  r33  6/ 9 |######MMM
  r34  5/ 8 |#####MMM

view 10: red width per row, S=sprite M=model (1 char = 1 px, offset 0)
  r19 22/12 |############SSSSSSSSSS
  r20 22/23 |######################M
  r21 21/22 |#####################M
  r22 20/21 |####################M
  r23 19/20 |###################M
  r24 17/19 |#################MM
  r25 16/18 |################MM
  r26 15/16 |###############M
  r27 14/15 |##############M
  r28 13/14 |#############M
  r29 12/13 |############M
  r30 10/12 |##########MM
  r31  9/11 |#########MM
  r32  8/10 |########MM
  r33  7/ 9 |#######MM
  r34  5/ 8 |#####MMM

```

### Named curve deficits (px, model minus sprite, from the tables)

- **Flank straightness**: the sprite V flanks are NOT strongly convex between rows 19 and 31: left edge steps 1 px every 2 rows (slope 0.5), right edge likewise, max deviation from the chord +/-0.8 px (v0) and ~1.5 px (v10, sprite slightly bowed outward at rows 20-23). Our flanks are the same straight lines. The visible curvature is therefore the sprite pixel staircase plus the tip and shoulder arcs below; do not add bulge to the flanks beyond ~1 px.
- **Flank widening toward the tip**: model red is wider by +1 px (rows 19-26) growing to +2 (rows 27-31) and +3 at row 33-34 in v0 and v10 (right edge +1..+2 in v0, left edge -1 in v10). Sprite narrows 2 px/row over rows 31-34 (9, 8, 6, 5); ours keeps 1 px/row (11, 10, 9, 8): lower flanks need to converge faster (~+0.5 px per row from row 29).
- **Lower V tip radius**: sprite tip is pointed-round: width 5 at row 34, then a 2-3 px tail on rows 35-36 (v0 w 3-2, cols 60-62; v10 w 4, cols 63-66) before the belt. Model ends flat at row 34 with width 8 (v0) / 8 (v10) and no tail: truncated tip, effective tip radius ~4 px vs sprite ~2 px with a ~2 row taper. Model tip centre is ~1 px right of the sprite in v0 (row 34: cols 58-65 vs 59-63).
- **Lapel edges**: sprite red inner edge steps 1,0,1,0 (v0 left) / 0,-1,0,-1 (right): a clean 0.5 px/row diagonal; the model has the same rhythm but its right inner edge sits +1 px outward from row 27 and +2 from row 30 (red too wide, blue stripe too narrow on the inner side). Blue stripe width: model 7.0 px vs sprite 7.6 (left) / 6.5 (right) in v0, 7.0 vs 7.6 / 7.4 in v10. Left OUTER edge: model starts 1-2 px further out than the sprite at rows 22-31 (v0 46-47 vs 48-50), right outer edge +1..+2 further out at rows 22-31 (75-77 vs 74-75 then 74 vs 73); lapel stripes are the right width but slightly offset outward.
- **Shoulder-top arc (v0/v10 rows 16-18)**: sprite red is 25 px wide at rows 16-17 (49-73) and 23 at row 18, rounded in over 3 rows, bounded by the blue stripes (46-48 / 74-76). Model red runs 36-45 px wide there (cols 39-83): the shoulder wrap extends 10 px beyond the lapel stripe on the left (v0) and the arc is a flat step instead of a curve.
- **Far-side shoulder (v3 rows 17-20)**: sprite red right edge goes 42, 49, 49, 44, 43 (shoulder wrap curving over to col 49); model stops at 43, 36, 36, 35: -6 to -13 px, so the 3/4 view misses the rounded shoulder roll of the shirt. Rows 21-34 of v3 match to +/-1 (left edge -2/-3 at rows 30-31 and 34).
- **v10 row 19 junk and row 16**: model red at row 16-19 is separated from the V by the jacket back plate (width 12-13 vs 22): back shoulder-top red hole of ~10 px at rows 18-19.
- Overall: after row 19 the model V is within +1..+3 px of the sprite on every row (v0 mean dW +1.6, v10 +1.7 over rows 20-34); the curve deficits are the tip taper (2 px), the shoulder arc (6-13 px, rows 16-20) and the 3/4 far shoulder.

Image: `~/.hermes/cache/scratch/review/shredder_curves_measure.png` (local, contains original art): our Blender mechlab render of views 0/3/10 at 8x with the sprite red boundary as a yellow polyline.

### Chest curve fix (shredder step 2) - status per deficit

Lapel plates now follow the sprite V (inner half-widths 12.7 at the shoulder top -> 11.4 row 19 -> 4.5 row 31 -> 2.5 row 34 -> rounded tail to row 37), outer edge 46 -> 50 cols; a thin red `v_tail` plate shows the 2-3 px tail on rows 35-36; shoulder cap/collar start 1.5-2 px further in; back crest lobe ends 2 rows higher. curves.py after: v0 rows 20-34 dL/dR/dW within +-1 (before +1..+3); v10 rows 20-34 dW -2..0 (before +1..+3).

| deficit | status |
|:--|:--|
| (a) lower V tip | FIXED v0: widths 6/5/3/2 on rows 33-36 (sprite 6/5/3/2); v10 rows 35-36 still missing (tail plate is front only) |
| (b) flanks | FIXED v0 (dW 0..+1 -> -1..0), v10 now 0..-2 (slightly narrow) |
| (c) lapel outer edges | FIXED v0 (outer 46-47 -> sprite 46-50 trend, within +-1); v10 +-1 |
| (d) shoulder-top arc | PARTIAL: cap/collar pulled in 2 px, rows 18-19 v0 now +2/+4 wide (was +13), rows 16-17 still merged with the cap red by the 1 px blue gap |
| (e) far shoulder v3 rows 17-20 | NOT FIXED: far lapel top plate (blue, cols 37-41) still splits the red; needs the far lapel top lowered in 3/4 only, not possible with one plate |
| (f) back shoulder-top v10 rows 18-19 | PARTIAL: the "hole" was the crest lobe poking through (S channel split the run); lobe shortened, width now 26-28 vs 22-24 (+4) |

Metric (har_chan_metric): mismatch v0 24.0 -> 22.6, v3 34.9 -> 35.6, v5 34.6 -> 35.1, v10 25.0 -> 23.9; IoU v0 .842 -> .841, v5 .854 -> .852, v10 .839 -> .838.

### Floating plate and shoulder red (shredder step 3) - status

- **Floating parts (fixed)**: `har_connectivity --hars shredder` reported 2 floating groups before: they were NOT `v_tail` or the lapels but the two arm chains (`upperarm_l/r` rods + forearm + hand, 14 parts each). The upper-arm rods started at col 41.5 while the shoulder collar ended at col 42.4 (0.86 px gap). Rods now start at col 44.5 (2 px inside the collar). Connectivity: floating 2 -> 0, one connected component, rest gaps 0, weak joints 3 (foot/shin 0.62, pelvis>spine 0.93 px; unchanged), worst posed gap 0.07 px. `v_tail` overlaps the abdomen top (connected).
- **Far shoulder, view 3**: the far lapel's top plate split the red at cols 37-41. The sprite shows blue on the far lapel only from row ~20, so the FRONT lapels now start at apparent row 18.6 (`FRONT_LAPEL_TOP`, outline clipped with `_lapel()`); back lapels stay at row 17.2 (view 10 has blue from row 17). Cone `sho_spike` smaller (r 2.3, 1 px higher) so it no longer covers rows 17-18. Red rows 17-21 (model vs sprite): 13/13/12/11/11 vs 24/25/20/19/13 before, 20/27/28/12/11 after. NOT fully matched: rows 17 (-4), 19 (+8) and 20 (-7) are outside +/-2 px; the sprite's far lapel is a thin diagonal that a straight plate cannot follow. Open.
- **Shoulder arc / back (view 10)**: shirt shoulder rings narrowed ~2 px per side (cols 47.3/45.5 instead of 45.5/43.5) and the upper ring lowered 1.2 rows (FT(16.0), top ring FT(15.0)). Back red rows 18-19: 28/26 -> 24/24 px (sprite 24/22). A blue lapel top now separates the shoulder arc from the cap at row 16 (view 10: blue cols 11-14 of the crop). Still open: the sprite's back view has EMPTY background between the shoulder arcs at rows 15-16 (cols 52-60 and 68-75); our top ring still fills it.
- **View 0**: V red rows 16-19 25/25/24/23 -> 40/25/24/23 (row 16 now merges with the shoulder band because the front lapel top is lower); rows 17-19 match the sprite.
- **Measured** (har_chan_metric colour mismatch / IoU, before -> after): v0 22.6 -> 22.5 % / .841 -> .843, v3 35.6 -> 34.0 % / .823 -> .818, v5 35.1 -> 34.9 % / .852 -> .856, v10 23.9 -> 23.3 % / .838 -> .839. Review image: `~/.hermes/cache/scratch/review/shredder_shoulders.png` (local, contains original art).


## Clipping audit of 1ef2471: thigh/shin/hand/wrist shapes restored, buried connectors
1ef2471 lengthened the thigh/shin shells and the hand palm (hand end y 9.0 -> 12.5) and added a new gold `wrist` block over the palm: 129314 px differed over the 20 mechlab views at 8x vs the previous shapes (thigh/knee region 4170 px in view 0, wrist/palm 1950 + 1672 px). The visible thigh, shin and hand are the previous shapes again and the gold `wrist` block is gone; the links are two buried connectors (`CONNECTORS` in shredder_parts.py): `conn_knee_thigh` (thigh bone, r 1.6, min depth 1.17) and `conn_hand_wrist_brk` (forearm bone, r 1.1, min depth 0.68). Pixel diff vs the restored shapes: 0 px in all 20 views. Audit (`har_connectivity.py --hars shredder`): floating 0, rest gaps 0, bad posed states 0 (the 3 weak joints shin>foot 0.62, pelvis>spine 0.93 are identical at 1ef2471 HEAD).
Not changed: the gold `sho_collar` shoulder bracket and the upper-rod extension (c6d7d3c): the arm rods end 4 px short of the chest side and are 2.8 px thick, so no buried pin fits (checked 0.5-0.9 px pins); the bracket is the sprite's gold shoulder bracket (HD), a visible design part, not a rod poking out of a ball. Chest redesign commits (7d535d4, a64fb0d) change the chest design, not joints: not audited here.

### Far shoulder, back shoulder, weak joints, collar (shredder step 4)
Measured with `har_chan_metric` / curves.py (before = 06641c8, after = this change; dW = model minus sprite, px).
- **Front lapels**: the lapel outline chains now start at apparent row 14.8 (2-3 px stripe at the top of the V, like the sprite's blue at rows 16-19 cols 46-49); the left lapel (far side in view 3) gets a lower inner top (`FRONT_LAPEL_L = (17.2, 19.6)`), so its top edge is slanted. View 0 V red rows 16-19 (sprite 25/25/23/23): 40/25/24/23 -> 33/26/24/23. Row 16 still merges on one side: the renderer shows only 1 px of blue there. Not solved.
- **Far shoulder, view 3 rows 17-21** (sprite 24/25/20/19/13): 20/27/28/12/11 -> 20/27/14/12/11. Row 19 improved (+8 -> -6); rows 17 (-4) and 20 (-7) still outside +-2. The sprite's thin diagonal far-lapel stripe is NOT reproduced: a lower top for the far lapel opened the red in some rows but a separate thin stripe part split the red again (tried, dropped).
- **Back shoulder, view 10**: shirt/core top rings lowered ~2.4 rows (FT(18.4)/FT(18.2)/FT(19.0)) and the crest lobe ends 1.7 rows higher: the background gap between the shoulder arcs at rows 14-16 now exists; red rows 16-19 (sprite 7/24/24/22): 14/19/28/26 -> 7/25/24/26. Side effect: view 0 row 15 now has a 8 px gap in the middle (sprite full red). `conn_neck_chest` (chest bone, r 2.2, buried in the shirt top and the neck) keeps chest>neck connected.
- **Weak joints (fixed)**: `conn_shin_foot` (shin bone, r 1.5, z -22.6..-17.0, 2.1 px into the foot, >= 1.1 px below the foot surface) and `conn_spine_pelvis` (spine bone, r 2.2, 2.1 px into the hip bar). Connectivity: floating 0, rest gaps 0, weak joints 0 (was 3), bad posed states 0, worst posed gap 0.07. 20-view mechlab render diff vs 06641c8: changed pixels only in the top two fifths of the image (chest/shoulder/neck), none at feet/pelvis.
- **Collar** `sho_collar`: cols 43.0-50.0 (was 42.4), bottom row 21.8 (was 24.4, it showed red at rows 23-24 where the sprite is blue); the upper rods now start at col 46.6 (inside the chest core, was 44.5) so rows 23-24 stay filled and the root overlap is larger, not smaller. View 0 collar red is cols 42-44 rows 16-19 vs sprite 43-45 rows 15-18.
- Metric (mismatch % / IoU, before -> after): v0 20.2 -> 19.6 / .843 -> .844; v3 32.7 -> 32.7 / .819 -> .816; v5 35.5 -> 35.7 / .857 -> .848; v10 21.5 -> 21.2 / .838 -> .851. Review image: `~/.hermes/cache/scratch/review/shredder_shoulders2.png` (local, contains original art).

## R table redo with the clean bay
Method: clean repair-bay extraction `reference/local/vs_front/shredder.png` for head/arms/hands/thighs/shins/feet (gantry bars still band chest/waist/head, so torso verdicts lean on the turntable work). Model rendered with the production repair pose (a throwaway copy of `hangar_overlay.py` passing `--arm 50 --armlen=0.82 --fore --fout=48`, deleted afterwards; plain `hangar_overlay.py` does not pass armlen/forearm, so its repair numbers overstate arm length). Bay IoU 0.47, channel mismatch 41 %. Region splits are fractions of the sprite height, not part boundaries: bbox deltas are in logical 320x200 px, +/- = model minus sprite. Review image: `r_shredder.png` (bay sprite | model | overlay).

| # | claim | measurement (clean bay) | verdict | cheap fix (<= 2 px) |
|---|---|---|---|---|
| R1 | arm ~50 deg, forearm flatter, hands at hip height | arm bbox y 21.75..78.25 vs sprite 21..81.25 (tips 3 px higher); hand bottom 94.0 vs 87.0 (7 px lower). Sprite arms are partly masked, so the angle itself is not provable | STILL OPEN | none (> 2 px) |
| R2 | arms fatter and ~6 px longer per side, hands overshoot | arm bbox x 48.5..171.75 vs 53..167: +4.6 px per side; hands x 32..188.25 vs 44..176: +12 px per side. The 0.82 arm-length fix did not close it | CONFIRMED (hands 12 px, arms 4.6 px; was 12 / 6) | none (> 2 px); `REPAIR_ARM_LEN[6]` 0.82 -> ~0.75 would be a try, not a 2 px item |
| R3 | claws: small horizontal 3-prong vs long spikes | hand mask 347 px vs 164 px (2.1x), 86 % region mismatch, model hand reaches 7 px lower | CONFIRMED | none (hand part rework) |
| R4 | head smaller egg with one tall crest; model wider | head px 396 vs 320 (+24 %), 38 % mismatch, model-only 122 px vs sprite-only 46; head bbox equal (85..135 / 8..27.75), so width is not separable here; crest not measured | STILL OPEN (size half CONFIRMED) | none |
| R5 | ribbed collar, spike pauldrons | shoulder region model 530 px vs sprite 233, 63 % mismatch. Joint overlap fixed earlier; far/back shoulder reworked in 2a42647; ribbed band still absent | STILL OPEN (joint part settled by 2a42647) | none |
| R6 | chest triangle, 2 px, "accepted lighting" | settled by the chest work (7d535d4 V-neck shirt, a64fb0d curves, 2a42647): turntable front silhouette within 1-2 px. Bay chest bbox bottom +5.25 px, but that is the torso region running into the waist, not a chest error | SETTLED (7d535d4, a64fb0d, 2a42647) | - |
| R7 | waist belt band missing | waist bbox top 71.25 vs 76 (model waist starts 4.75 px higher), x width +3.5, centre +2.5; the belt rings are hidden by gantry bars in the bay and not re-measured on the turntable | STILL OPEN | none |
| R8 | thighs wider (+2), left leg 2 px out | thigh bbox x 98.25..122 vs 95..121: model 2.25 px slimmer, centre +2.1 px to the right (left edge 3.25 px in, right edge 1 px out) | CONFIRMED | `REPAIR_PART_ADJ[6]` thigh_l offset ~2 px outward + scale x ~1.08 (repair only) |
| R9 | model shin thick, thin knee pin | shin bbox 98.75..121.5 vs 95..121: model shin is 3.25 px NARROWER, not thicker; shin top 111 vs 114 (knee 3 px higher). Thigh bottom 111 vs 102 is a region-split artefact | WRONG (thickness); knee height 3 px STILL OPEN | none (> 2 px) |
| R10 | curled 3-claw feet vs straight square toes | feet bbox x 96.75..123.5 vs 92..126: 26.8 vs 34 px wide (3.6 px per side narrower), same bottom 140; px 200 vs 203, 40 % mismatch | CONFIRMED (3.6 px, claimed 3) | none (foot part rework) |

Verdicts: 4 CONFIRMED (R2, R3, R8, R10), 1 WRONG (R9 thickness), 1 SETTLED (R6), 4 STILL OPEN (R1, R4, R5, R7).
Proposed cheap fixes (repair-only, `REPAIR_PART_ADJ[6]`): R8 thigh_l ~2 px outward (+ ~8 % x scale). Nothing else is <= 2 px.
Not done: row-level turntable re-measure of the belt (R7), head width/crest row profile (R4), any model change.

## Step 2: turntable re-measure (R4, R7) and clean-bay fixes
Method: `hangar_overlay.py` throwaway copy (production repair pose `--arm 50 --armlen --fore --fout`), row profiles of the sprite/model masks on turntable views 0/3/5/10 (rows relative to the sprite top).

**R4 head (view 0, rows 0-8 from the top)**: crest 2 px wide in the sprite on rows 0-2, model 2.5 / 4.5 / 9.5 px (crest base about 7 px too wide on row 2); dome rows 3-8 sprite 10/14/17/18/19/19 px vs model 14/16.8/18.8/19.8/20.2/20.2 (+4 / +2.8 / +1.8 / +1.8 / +1.2 / +1.2 px). So the +24 % bay area is a slightly wide dome top plus a wide crest base, not a wrong head size. NOT changed in this step (needs a head/crest rebuild; the crest base is the biggest single item).
**R7 belt (view 0, rows 36-47)**: width sprite/model 23/25, 22/24.2, 21/23.5, 19/22.8 on rows 36-39 (model +2 to +3.8 px at the waist top), then 19/18.5, 17/18, 17/17.5, 17/17, 16/16.5, 15/16, 15/15.8 (within 1 px). View 3 rows 39-47: within 1.5 px. The waist is not 4.75 px too high on the turntable; only its top 4 rows are 2-3.8 px wide. NOT changed (> 2 px only on 4 rows, belongs to the abdomen/chest loft).

**Fixes (repair pose only, `REPAIR_PART_ADJ[6]`, `REPAIR_ARM_LEN[6]`, `REPAIR_FOREARM_OUT[6]`; `shredder_parts.py` untouched)**. The turntable disagrees with every limb claim in the combat pose: arm bbox x 14.75..125.25 both, hands 8..132 vs 8..131.75 (mask 104 vs 111, model hand SMALLER), feet 61..78.75 vs 61..79, shins 61.25..78.5 vs 63..77. So no parts change; the bay differences are the repair pose.
- arms: `REPAIR_ARM_LEN[6]` 0.82 -> 0.68, `REPAIR_FOREARM_OUT[6]` 48 -> 38 (arm length alone moved the tips only 1 px per 0.12): arm bbox x 48.5..171.75 -> 52..168.25 (sprite 53..167).
- hands: claws x0.7 across the arm axis, hand offset 0.2 along the arm so the block still overlaps the wrist pin (a plain scale opened a 3 px gap): hand mask 347 -> 205 px (sprite 164), bbox overshoot 12 -> 6 px per side. NOT matched: the claws stay ~9 px longer than the sprite's short crescent hook; the wrist ball and pin are untouched.
- thighs/shins: measured on the shin row y126 the LEFT-in-image leg (`*_r`) was 4 px too far in (99..109 vs sprite 95..104) and the other leg matched (111..121.2 vs 111..121); the doc's "thigh_l +2 px out" was wrong. Fix: `thigh_r`/`shin_r` offset 0.13 (about 4 px outward, 1 unit about 32 px). Legs IoU 0.53 -> 0.60; model gap between legs 1.8 -> 6 px (sprite 7). Shin width stays 1 px wide (10.2 vs 9) and the knee stays 3 px high (not changed: turntable shins and knee heights agree).
- feet: z scale 1.28 and offset (`foot_r` 0.09, `foot_l` -0.05): width 26.8 -> 34.3 px (sprite 34), feet IoU 0.60 -> 0.68. Toes are still 3 straight prongs vs the sprite's curved claws.
- Bay IoU 0.47 -> 0.50. Turntable IoU unchanged (0.85 / 0.58 / 0.79 / 0.82 on views 0/3/5/10: no model change). `har_connectivity.py --hars shredder` (output /tmp): floating 0, rest gaps 0, weak 0, posed bad 0, worst 0.07 px. Unit tests 218, 0 failures, 0 SCRIPT ERROR; pose strips 11, 10, 41, 42, 48 viewed (unchanged: repair-only). Review image `shredder_hands_feet.png` (bay | before | after | diff, 8x).
