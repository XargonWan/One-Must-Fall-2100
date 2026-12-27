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
