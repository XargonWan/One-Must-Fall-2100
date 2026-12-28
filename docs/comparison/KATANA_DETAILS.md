# Katana: HD-reference detail pass

Method as in JAGUAR_DETAILS.md: `tools/comparison/hd_detail.py katana build/katana/mech out.png 0,3,5,10 --zoom r0,r1`
(HD remastered MECHLAB frame | Blender model | blend, same 4x scale). HD art is local reference only.
Channel layout checked against the native sprite channels (`f00.json`): HD gold = P, blue = T, red = S.

Bones are unchanged (pivots kept), so the traced pose library stays valid without a re-trace.
Same-scale overlay IoU 0/54/90/180/270: 0.87 / 0.66 / 0.88 / 0.87 / 0.85 (mean 0.82).

| Part | HD reference | Model before | Status |
|---|---|---|---|
| Upper chest | blue (T) armour above row ~24 | all gold (P) | FIXED: chest split, upper half T |
| Lower chest | gold V plates with blue centre line | P + stripe | OK (kept) |
| Chest flanks | red (S) fins down the chest sides, rows 25-34 | none | FIXED: S flank fins |
| Face | gold (P) cheek plates beside the blue face | plain T helmet | FIXED: cheek plates |
| Abdomen | stack of gold ribs | plain block | FIXED: 3 proud ribs |
| Upper arm | smooth blue tube (NO rings: the sprite has none, see step 3) | smooth loft + elbow pin | FIXED step 3 |
| Horns | thick crescent horns, curling tips | flat V crown | OPEN (silhouette already matches; curl not modelled) |
| Forearm | cream cone tapering to the hilt | cone elbow -> hilt + thin pins | FIXED step 3 |
| Knee | ribbed blue knee over the red greave | hex ball | OPEN |
| Shins / feet / blades / shoulder spikes | match at this scale | | OK |

## Rebuild on the ORIGINAL sprites (owner: "mostly garbage, redo it like the Jaguar")

The previous parts were a block torso with horizontal colour bands: a different robot with a similar outline.
`katana_parts.py` is rewritten part by part on the native MECHLAB rows/columns (f00 front, f05 side, f10 back),
with `FR(r, x)` placing each edge at the row the 15-deg camera draws it. The silhouette-fit `katana_tune.json` is
removed (measured numbers rule). Skeleton (BONES, incl. the old leg fit) unchanged, so poses.json is kept.
Sheet: `tools/comparison/har_sheet.py katana build/katana/mech out.png 0,3,5,10,15`.

| Feature (sprite) | Model part | Matches by eye |
|---|---|---|
| Cream crescent horns from the brow, tips row 4 cols 54/82 | horn0/horn1 (S prisms) | yes |
| Narrow blue face cols 66-71, helmet 13 wide at the back | helmet, chin (T) | yes |
| Red cheek guard rows 11-15 beside the face, projecting forward (side cols 3-8) | cheek (P) | yes |
| Cream collar plates rows 16-20 sloping to the shoulders | collar (S) | yes |
| Red chevron (two strokes into a block) rows 18-22 | chevron (P) | yes (block 1 row tall) |
| Blue upper chest armour, blue back | chest_up, core (T) | yes |
| Red pectoral V plates rows 23-34, blue centre line, forward to x 10 | pec (P) + core | yes |
| Cream side fins rows 24-35 (front and back) | fin (S) | yes |
| Red abdomen with blue centre line and edges rows 34-42 | abdomen (P) + core | yes |
| Blue crotch trapezoid, red hip blocks, red loincloth V rows 42-53 | pelvis (T), hip, loin (P) | yes |
| Rounded blue thighs with the 1-col gap | thigh (T) | yes |
| Cream shin greaves rows 67-81 | shin (S) | yes |
| Blue feet rows 82-88 | foot (T) | yes |
| Cream shoulder balls and spikes (rows 10-17) | sho_ball, spike (S) | yes |
| Smooth blue upper arms | upperarm (T), elbow_pin, wrist_pin | yes |
| Cream forearm cones, blue hand guard, cream hilt | forearm, hand, hilt | yes |
| Swords: vertical cream lozenges, upper tip row 0, lower tip leaning in to row 42 | blade (S) | front yes; 54-deg view the blades sit ~2 px off |

Channel mismatch per view (P S T %), before -> after: f00 34/21/10 -> 15/8/15, f03 42/20/18 -> 31/11/21,
f05 58/20/25 -> 45/19/24, f10 79/22/22 -> 36/13/6, f15 59/22/23 -> 45/20/23. Silhouette sprite-only/model-only
f00 5%/10%, f10 6%/11%. The side views stay highest because arm, sword and body overlap there and the 1-px paint
borders differ.
In game: 0 sprite fallbacks in 2 CPU matches, pose strips clean, melee HAR page clean for both colour schemes.

## Visual audit (step 1 of the rebuild: the owner says the model must be redone substantially)

Sheets (local, contain original art, in `~/.hermes/cache/scratch/katana_audit/`): sprite | 3D | 50% blend for m11 f0, m10 f2,
m42 f1/f2, m41 f1/f2, m30 f2, m33 f2, m21 f3, m22/23/24 f6, m29 f2, m43 f2 (`limb_sheet.py` + `render_pose3d_batch.py`);
MECHLAB views 0/3/5/10/15 at 4x sprite | HD | model | blend | diff (`har_sheet.py`); hangar overlay (`hangar_overlay.py katana`,
numbers in HANGAR_OVERLAY.md, unchanged by this run); training screenshot (`versus_proto -- --training --versus-hars=5,0`);
VS front `reference/local/vs_front/katana.png` (tiny, only used through the hangar overlay). HD only read where it agrees with the sprite.
Blade/arm-sword moves of the AF: 22/23/24 (the three blade slashes, same sprites), 21 (100-dmg special, profile pose),
29/30/32 (jump/crouch/hard attacks), 33 (throw), 43/44 (spin attacks), 41/42 (kick/punch also swing the arm blades).
Note: the pose-fit IoU in the sheets is the fitted whole-frame silhouette IoU; the MECHLAB T-pose IoU is a different, much
better number (parts_overlay camera) because the T-pose has no limb problems.

### Numbers

| Measure | Value |
|---|---|
| T-pose parts overlay IoU views 0/3/5/10/15 | 0.86 / 0.65 / 0.87 / 0.85 / 0.86 (mean 0.82); 54-deg view worst |
| Channel mismatch views 0/3/5/10/15 (har_chan_metric) | 14 / 24 / 26 / 11 / 26 % ; side views worst in rows 13-45 (arm/sword/chest overlap) |
| Hangar overlay (production renderer) IoU view 0/3/5/10/15 | 0.49 / 0.44 / 0.79 / 0.45 / 0.79 ; repair VS 0.40, HD VS 0.37 |
| Pose-frame silhouette IoU (sprite vs 3D) | idle m11 0.67, walk m10 0.66, punch m42 0.65, kick m41 0.61/0.67, m30 0.66, m33 0.71, m21 0.62, m22-24 0.63, m29 0.61, m43 0.58 (mean of these 0.64) |
| Pose lint (`tools/blender/katana_pose_lint.py`, output KATANA_POSE_LINT.txt) | 138 violating (move, frame): roll>75 deg in 95, limb/blade through torso in 99, through head in 32 |

### Problem table (what the sprite has that the model lacks or has wrong)

| # | Area | Sprite | Model | Numbers / evidence |
|---|---|---|---|---|
| 1 | **Arm blades (structure)** | Tall cream lozenge/fin blade at each hand end, in fights a long spike far beyond the forearm (m42 f2, m33 f2: ~1.5-2x forearm length), swooshing curved blade tail in m22-24 | Short 3-point blade rigidly on the `hand` bone (hilt+blade parts), bone `x_katana_blade_l/r` exists but no part uses it; T-pose blade shorter and thinner | hangar front: hands top +22.8 px low, width -12.2 (back +23.8 / -13.2); repair VS (arms 48 deg): hands w +66 px, top -23.8 (blade swings out diagonally, sprite keeps it near-vertical); in fights blade tip misses the sprite tip by ~10-20 sprite px |
| 2 | Arms | Smooth blue tubes with a cream forearm cone, thin pins at the joints | Upper arm with 4 stacked ribs (arm_rib0-3 applique), reads as a ribbed hose | arms 27% region mismatch front, 31% back (top -1.2/+3.0, w -0.5), 20% at 54 deg (top -4.0, w -5.2) |
| 3 | Head / horns | Wide helmet with large crescent horns, face a narrow slit | Horns too low, helmet too shallow in front, too tall/narrow from the side | front head top +5.5 px short, w -2.8; back +6.2 / -2.8; side top -6.0 (too tall), w -6.8 (too narrow) |
| 4 | Shoulders / chest silhouette | Wide shoulder spikes and cream fins, chest wider at the pecs | Chest narrower, spikes shorter | 54 deg: chest 9% (w -2.2); side: chest 4% (w -2.0), shoulders 4% (w -2.8); overall width -12.2 front / -13.2 back comes mostly from blades+shoulders |
| 5 | Torso paint channels | Red (P) pectoral V, abdomen, hips; blue back with one red band | P regions misplaced on side/back, red too large in places | P mismatch f00 15%, f03 31%, f05 46%, f10 36%, f15 45%; S (cream) 8-20%; T 6-23% (bands rows 13-45 worst, 24-47%) |
| 6 | Legs | Thick blue thighs with the 1-px gap, cream shin greaves, feet big and splayed in the fighting stance | Thighs/shins boxy; idle/walk stance narrower than the sprite | 54 deg: thighs 10% (w +/-2), shins 8%; in the idle blend the front leg of the model is thicker and the rear leg is short of the sprite's heel |
| 7 | Poses: limb swaps | m41 f1 kick: sprite raises the leg to the right; m43 f2 spin: leg extends right | The model hangs the leg down and swings an arm blade to the right (limb swap: arm blade fits the silhouette better than the leg) | m41 f1 IoU 0.61, m43 f2 0.58 (worst), m29 f2 0.61 |
| 8 | Poses: clipping | Idle: right forearm crosses the chest in front, no intersection | forearm_r 83% inside the torso capsule in m11 f0; walk m10 f0-f4: right forearm 31-79% inside the torso, hand through the head (5-20%), hand 15-62% in the torso | KATANA_POSE_LINT.txt: worst m8 f0-f3, m7 f3, m13 f16-f18 (25 frames of m13), m9 (12 frames) |
| 9 | Poses: wrist/ankle roll | Wrist stays aligned with the forearm | hand/foot twist beyond 75 deg vs the limb | 95 frames; each causes a blade popping in the 50 ms blend |
| 10 | Ground contact | Sole on the floor line | Not measured: there is no `fit_katana_ground.py` yet | todo in step 2/4 |
| 11 | Training screenshot | Katana blue/cream with large blades | In the 3D training fight the model reads as a noisy blue/orange mass, blades not readable at the fight size (blue/orange = pilot colours, not a channel bug) | training.png (local) |
| 12 | Colour check | | The old note "HD gold = P, red = S" disagrees with the sprite json masks: use the masks (P red, S cream, T blue); `--colors` order primary->chest 32-47, secondary->body 16-31, tertiary->legs 0-15, so the grey/blue/orange in-game shot is the palette, not a wrong channel | har_chan_metric reads the json masks |

HD features ignored (single-frame or AI artifacts): horn curl, gold highlights, glossy ribs.

### Rebuild plan (ordered by impact)

1. **Blades as their own bone/part** (problem 1, biggest: hangar worst HAR 0.49/0.40). Measure the lozenge at 8x from f00/f05/f10 and the fight frames (m42 f2, m33 f2, m22 f6), build blade + hilt on `x_katana_blade_l/r` (child of hand, own pivot at the hilt) so the VS/repair pose can keep it vertical, T-pose length matches (tip row 0 .. row ~42). Blade length from the fights, not from the T-pose.
2. **Poses** (problems 7-9): IK overrides from sprite readings for m41/m42/m43/m30/m29/m33/m10/m11 and the blade slashes 22-24 (adapt `thorn_kick_overrides.py` + targets json), then lint to 0 on core moves (`katana_pose_lint.py`, reference list KATANA_POSE_LINT.txt), `fit_katana_ground.py` for the sole.
3. **Arms**: smooth upper arm (no applique ribs), forearm cone to the hilt, thin pin joints overlapping both limb parts; fix arm region 20-31% mismatch.
4. **Head and horns**: depth from the side view (-6 px too tall, 6.8 too narrow), horn height +5.5 px; then cheek guard/collar.
5. **Chest / shoulders / paint**: widen chest and spikes (-2 to -3 px), move P regions per f03/f05/f10 masks (side/back P mismatch 36-46%).
6. **Legs/feet**: thigh/shin widths and wider stance from the idle/walk blends.
7. **Re-fit** poses on the final bones (best-of-per-frame vs old), regenerate glb/blend/components, hangar overlay again (target front IoU > 0.75, VS > 0.6), in-game strips with `--colors`, 0 fallbacks.

No model or pose change was made in this audit step.

### Step 1 done: arm blades on their own bone (`x_katana_blade_l/r`)

Measured with `tools/comparison/katana_blade_measure.py` (S pixels of the turntable/fight channel maps):
- T-pose f00 (right blade): upper tip row 0 col 7-8, widths 2-3 (rows 0-9), 6 (rows 12-15), hilt cross-bar rows 18-21 cols 2-14, lower half w 6 (rows 24-27), 4 (30-33), 2-3 (36-39), tip row 42 col 14 leaning in (cols 5 -> 14). Left blade mirrored (cols 121-135). Blade total 43 rows, hilt row 18-21, i.e. the previous lozenge numbers were already right.
- Fights: m42 f02 front blade tip row 0 col 41-42, vertical lozenge to the hilt at rows 3-7 (w 2-5); the extended far arm shows a long diagonal spike ~45 px (rows 4-15, cols 66-109, about 3x the 14 px forearm); m22 f06 diagonal spike ~35 px (rows 24-40, cols 85-52). m33 f02 similar. The pipeline has no bone scale in poses, so the blade is NOT lengthened in attacks: one fixed 43 px blade (T-pose sprite length, within 0 px); the fight spike lengths are a pose job (step 2).
- Rebuild: bones `x_katana_blade_r/l` (child of forearm, defined in katana_parts.BONES, head = hilt col 7.5 row 19.5, tail = upper tip row 0), parts `hilt` and `blade` now on that bone (were on `hand`). `har_stage_3d.gd set_repair_pose` keeps bones named `x_*_blade_*` unrotated (they follow the hilt, stay upright).
- Hangar overlay before -> after: front/back unchanged (IoU 0.49/0.45, hands top +22.8, w -12.2: the geometry is identical, the width deficit is the arm/forearm length, not the blade); repair VS IoU 0.40 -> 0.40, hands width +66 -> +43.5 px, hands top -23.8 -> -19.8. Note the sprite repair picture shows the blades as outward-swept spikes near hip height, not purely vertical, so upright is only a partial match.
- Poses: unchanged (poses.json lists x_katana_blade_*, no rebase needed; blade rotation now follows the forearm instead of the hand, same rigid transform in the fights since the forearm and hand share rotation unless an override sets the hand). Unit tests: 181, 0 failures.
- Next: arms/forearm length (width -12 px), repair-pose blade angle, pose-based spike lengths.

### Step 3 done: arms and shoulders (katana_parts.py, no pose change)

Measured with `tools/comparison/katana_arm_measure.py` (turntable f00/f10 channel maps, MECHLAB px, right arm = image left; f05 shows no arm, only the 19 px deep shoulder/body):

| Part | Sprite (f00 = f10) | Model before | Model now |
|---|---|---|---|
| Shoulder ball + spike (S) | cols 42-49, rows 12-22, spike tip row 10 col 41-42 | ball r 3.6, half-length 2.5 | r 4.4, half-length 3.8 (+2.5 px per side across, +0.8 deep) |
| Upper arm (T) | cols 26-41, smooth: rows 15-22 (8 thick), bulge rows 14-22 at col 32, 7 thick at col 26, no rings | 4 rib rings (arm_rib0-3), 7-8 thick | one smooth loft, 5 rings, rows 14.5-23 (8-8.5 thick), chamfer 1.4-1.7; ribs removed |
| Elbow | col 24-26 (S/T mix, ~6 rows) | none | `elbow_pin` (T), 4 px long, r 4.0, cols 22.75-26.75, overlaps upper arm 2.25 px and forearm 2.75 px |
| Forearm cone (S, cream) | cols 11-25, 6 thick (rows 17-22) tapering to 5 (rows 18-22) at the hilt | 25 -> 10.5, rows 16-22.8 -> 17.8-22 | 25.5 -> 9.0 (cone ends at the hilt), 6.6 -> 5.2 -> 4.0 thick |
| Wrist / hand guard | col 9-11, T rows 18-19 | guard only | `wrist_pin` (T) r 3.2, cols 8.2-12.2, overlaps forearm 3.2 and hand box 2.0 px |
| Hilt / blade pivot | hilt cols 0-9, blade axis col 7.5, row 19.5 | same | unchanged (bone `x_katana_blade_l/r` head still FC(7.5), FR(19.5)) |

Hangar overlay (production HarStage3D, views 0/5/10) before -> after: front IoU 0.49 -> 0.49, side 0.79 -> 0.79, back 0.45 -> 0.45; arm channel mismatch front 22.2% -> 22.1%, back 20.1% -> 19.7% (the arm REGION mismatch in the audit, 27%/31%, counted the ribs and the S/T boundaries; now arms are smooth); shoulders width front -1.25 -> -0.5 px, back -1.75 -> 0.0 px; total width and hands top unchanged (-12.2 / -13.2 px, +22.8 / +23.8).
Mechlab IoU (Blender render of the same glb vs sprite, `parts_overlay.py --render`): 0.857/0.855/0.852 -> 0.861/0.855/0.857 (views 0/5/10); zoomed arm strip rows 8-30: front 0.863 -> 0.872, back 0.852 -> 0.868.

FINDING (why total width and hands top did not move): the hangar model is drawn at ~0.91-0.93 of the sprite scale for the whole HAR (width ratio model/sprite 0.910, height ratio 0.928; the same shrink is in every other HAR: jaguar 0.95/0.96, shadow 0.95/0.95, electra 0.90/0.95, shredder 0.91/0.92). The Blender mechlab render of the same glb is 137 px wide against the sprite's 136, the blade/hilt sit at col 7.5 like the sprite's, so the arms are NOT short in MECHLAB projection; only ~2 % of the 9 % deficit is Katana-specific. Lengthening the arms would shrink the rest further, because `turntable_draw_rect` derives the scale from the model radius, and would break the Blender match. The "hands" region numbers (top +22.8, width -12.2) come from a hands box defined by the outer sprite columns 7-15; the model blades lie at cols 13+ in the hangar render, so they miss that box: a hangar scale effect (HarStage3D.turntable_draw_rect, shared code, not touched here), not a hand offset. Open: check that scale rule per HAR (all models are 5-9 % small in the hangar).

Poses to rebase: arms. None needed yet: bone names, heads/tails and the blade pivot are unchanged and no arm length changed, so poses.json stays valid (181 unit tests, 0 failures). Rebase arms only if a later step moves the elbow/wrist bones.

### Step 4 done: head (katana_parts.py horns only; helmet/cheek/chin unchanged)

Sheet: `tools/comparison/katana_head_sheet.py <out.png>` (8x sprite | Blender mechlab render | blend | diff, views 0/3/5/10, window rows 0-18, cols axis +-17, bbox numbers). Measured sprite minus model (MECHLAB px):

| View | horn tip row | head width | height | area sprite/model | head IoU before -> after |
|---|---|---|---|---|---|
| 0 front | 4 vs 4 (0) | 34 vs 34 (0) | 15 vs 15 | 267/304 | 0.848 -> 0.836 |
| 3 (54) | 2 vs 1 (+1, model horn 1 px high) | 34 vs 34 | 17 vs 18 | 309/342 | 0.815 -> 0.808 |
| 5 side | 0 vs 0 | 15 vs 18 (model 3 px deeper, to the back, partly shoulder/neck below the head) | 19 vs 19 | 195/203 | 0.877 -> 0.877 |
| 10 back | 4 vs 4 | 34 vs 34 | 15 vs 15 | 266/304 | 0.828 -> 0.845 |

Finding: the premise "horns too low/short, head too narrow" does not hold on the Blender render: tip height and total width already match to 0 px; the model's horns are ~1 px too thick (model area +10-14%) and the horn tips are fatter at the outer edge. Edits: horns 3.6 px thinner in depth (x -2.0..1.6, was -1.0..2.5, sprite horn is a flat blade placed slightly behind the face), tip tucked to col 54.3 row 4.2 (was 54 / 3.8). Tried raising/lengthening the horns and fattening the inner edge: front IoU dropped (0.848 -> 0.823, tip row 3 vs 4), so reverted. Full mechlab IoU (parts_overlay --render) 0.861/0.855/0.857 -> 0.860/0.855/0.859 (views 0/5/10), mean 0.858 -> 0.858: neutral; the head is not a limiting region. Bones unchanged, poses valid.


## Repair-bay comparison (stage 1: VS.BK anim 5 vs `HarStage3D.set_repair_pose`)

Reference `reference/local/vs_front/katana.png` (sprite index 5). Rendered with `tools/dev/hangar_views.gd --har=katana --views=0 --arm=A --fore --fout=F --blade=B`, scored by `hangar_overlay.eval_rep`. Sheets (sprite | model | diff; full, head, arms, legs at 4-9x) are kept in git-ignored scratch (they contain original sprites).

### Pose fit (R1/R2)

| | upper arm | forearm | blade | repair-bay IoU |
|---|---|---|---|---|
| before (default 40 deg, straight rod, blade upright) | 40 | straight | upright | 0.457 (at 48 deg) |
| after: `REPAIR_ARM_DEG[5]=65`, `REPAIR_FOREARM_OUT[5]=-50`, `REPAIR_BLADE_DEG[5]=15` | 65 below horizontal | hangs from the elbow, 50 deg inward (hands at hips) | outward, 15 deg below horizontal | 0.568 |

Searched arm 35-90, forearm 0..-55, blade 10-25 (20 renders). IoU is only a guide; the table below is by eye.

### Table (severity H visible at game size, M close-up, L minor)

| # | Part | Sprite vs model | Sev | px | Status |
|---|------|-----------------|-----|----|--------|
| R1 | Arms pose | Sprite: upper arms drop steeply, elbows barely outside the shoulders, forearms fold back, hands at the hips. Model: arms stuck out wide, straight rods | H | ~30 wide/side | fixed (65 / -50) |
| R2 | Blades | Sprite: long thin spikes run outward from the waist, ~15 deg below horizontal. Model: blades hung vertically beside the legs | H | ~50x6 each | fixed (15 deg) |
| R3 | Blade root/length | Sprite spikes start at the belt line, inside the hands, and are slightly longer/thinner; model blades root at the hand hilt | M | ~8 offset | not fixed (root shift in/down cut repair IoU 0.572 -> 0.544; reverted, T-pose blade kept for the turntable) |
| R4 | Head crest | Sprite: two wide wings flaring up and out with a dark central V. Model: thin crescent, narrower and higher; sprite-only pixels on both flanks | M | ~10x6/flank | not fixed (wedge wings with a dark V cost 0.02-0.03 IoU on turntable views 0/10: turntable wins; sprite's wings are P inner + S tips, ~22 px wide) |
| R5 | Face | Sprite: dark mid-grey visor under the crest. Model: faceted white block with a nose ridge | M | ~14x14 | fixed: flat visor plate in the face (no nose ridge) |
| R6 | Shoulder/chest spikes | Sprite: horizontal spike pairs at shoulder and chest top, wider than the model's short upward spikes | M | ~12 each | not fixed (spikes are upper-arm rooted so the 65 deg pose swings them; a chest-rooted horizontal pair cost 0.03 IoU on view 0) |
| R7 | Chest and belt bands | Sprite: two dark segmented bands spanning almost the full width plus a dark V frame. Model: plain wedge, bands only as paint | M | torso | fixed (geometry): dark BORE slabs + 8/6 alternating T/P ribs on chest and belt |
| R8 | Shoulder pads | Model pads larger and rounder than the sprite's tight shoulders (model-only edge) | L | ~5 | fixed: shoulder ball r 4.4 -> 3.8 |
| R9 | Hands/hilts | Sprite: small dark hands at the hips. Model: oversized grey cuboids at the blade roots | L | ~6x6 | fixed: hand box 5.2x4 -> 4x3.6 |
| R10 | Hips/thighs | Model thighs 2-3 px wider on the outside; sprite has a dark centre gap, model a thin line | M | ~3/side | not fixed (thighs 2 px narrower + wider gap lowered repair IoU 0.572 -> 0.559 and turntable 10 by 0.025; reverted) |
| R11 | Shins | Sprite left shin wider, right leg shifted/shorter (perspective); model symmetric, right shin 4 px outside | M | ~4x20 | not fixed (not investigated: needs a pose/leg-offset check) |
| R12 | Feet | Model: two white blocks. Sprite: dark, narrower, angled | L | ~10x8 | not fixed (narrower feet reverted with R10; channel is T like the sprite, the 'dark' look is the sprite palette) |
| R13 | Paint channels | Channel mismatch 34% (chest 57%, feet 48%, shoulders 41%, head 33%) | M | - | partly: head 34 -> 47 % (worse), chest 58 -> 61 % (worse, ribs sit where the sprite has dark gaps), total 36.0 -> 37.9 %; not fixed |

Stage 1 result: repair-bay IoU 0.457 -> 0.568; remaining mismatch is mostly R4-R7 and R10-R11 (model passes).

### Stage 2 result (R3-R13 pass)

Repair-bay IoU 0.568 -> 0.572, channel mismatch 36.0 -> 37.9 %, sprite-only 16.1 -> 15.3 %, model-only 27.0 -> 27.6 %.
Turntable IoU (calibrated, views 0 / 3 / 5 / 10): before 0.835 / 0.523 / 0.821 / 0.802, after 0.820 / 0.531 / 0.815 / 0.788
(no view dropped by more than 0.02). Every repair-bay fix that broke a turntable view was reverted (turntable is the authority).
The sprite's crest/chest/belt layout is documented per pixel by `reference/local/vs_front/katana.json` (P/S/T/# rows);
useful next step: a repair-pose-only attachment (bones' scale) for the blades and horizontal chest spikes, since the T-pose cannot serve both.

### Stage 3 result (repair-pose-only part adjustments)

Mechanism (generic, `HarView3D.apply_repair_adjust`, table `HarStage3D.REPAIR_PART_ADJ[har_id][bone] = {offset, scale, hide}`; `tools/dev/hangar_views.gd --adj=<json>` overrides it): only edits the global transforms of a pose that carries `"repair": true`, so fights, menus and the turntable are untouched and nothing persists on the skeleton (unit test `tests/unit/test_repair_part_adj.gd`: fight and turntable pose identical before/after a repair call). The unit of adjustment is the bone's skinned geometry (the GLB merges parts per component). Repair-only geometry lives on bones named `*_rp_*`, which collapse (scale ~0) in every other pose; Katana has `x_katana_rp_wing_l/r`, `x_katana_rp_vee`, `x_katana_rp_cspike_l/r`.

Repair-bay IoU 0.572 -> 0.610 (sprite-only 15.3 -> 14.1 %, model-only 27.6 -> 24.9 %, channel mismatch 37.9 -> 38.7 %, head channel worse 47 -> 66 %: wings are all P, the sprite's tips are S). Turntable views 0 / 3 / 5 / 10 unchanged to 3 digits: 0.820 / 0.531 / 0.815 / 0.788.

| # | Status after stage 3 |
|---|---|
| R3 | fixed (repair only): blades x0.6 thickness, x1.05 length, root shifted 4 px toward the belt (IoU 0.572 -> 0.584) |
| R4 | fixed (repair only): P wings flaring up/out + dark BORE V (`_rp_` bones); neutral on IoU, tip heights/width match by eye; wing tips are not yet S-coloured |
| R6 | partly: horizontal chest spike pair added (repair only); the upper-arm spike pair still exists and is not hideable per part, so there are two pairs near the shoulder |
| R10 | partly: both legs shifted toward the sprite's centre (-0.15/-0.1 units); thigh width left as is (narrowing lowered IoU), the centre gap is still filled by the model |
| R11 | fixed by eye: the right leg offset + 0.8 width now follows the sprite's narrower, more central right shin (model symmetric in T-pose, the offset lives in the repair adj only) |
| R12 | fixed: feet 0.8 width (repair only) |

## Turntable perspective + 20-view pass (stage 4)

**The original MECHLAB turntable is slightly perspective, not orthographic.** Sprite silhouettes in views 1-4 / 6-9 sit ~4-5 px sideways and are wider than an
orthographic render (shift ~ sin(2*angle)); views 0/5/10/15 are unchanged. Fit (grid search, max mean IoU over all 20 views, `parts_overlay.py` projection):
pinhole at **D = 500 px** from the hull axis plane (scale 1 on that plane, f = D/(D - depth)), principal point (axis column, **row 30**); camera yaw sign =
the MECHLAB sign -1 (a negative D, i.e. the camera behind the robot, is worse: 0.670 Katana / 0.800 Jaguar). Next best: 400/30 0.753, 500/45 0.752, 500/15 0.750, 700/30, 1000/30 0.73.

| HAR | ortho mean | persp mean (500, 30) | note |
|---|---|---|---|
| Katana | 0.699 | **0.758** | fit set |
| Jaguar | 0.828 | **0.846** | validation, same optimum (500, 30) -> generic |

Per view Katana (ortho -> persp, python projection, before the detail edits): 0 .814->.743, 1 .704->.738, 2 .654->.746, 3 .634->.742, 4 .684->.750, 5 .863->.862, 6 .660->.763,
7 .626->.739, 8 .650->.757, 9 .701->.764, 10 .810->.747, 11 .706->.738, 12 .653->.739, 13 .625->.728, 14 .680->.730, 15 .850->.853, 16 .664->.760, 17 .634->.737, 18 .653->.755, 19 .707->.768.
Front/back views 0 and 10 get worse (the model is ~0.5 px too fat all round, which perspective magnifies: eroding the render by 0.5 px lifts the mean 0.756 -> 0.78); the 16 intermediate views gain 0.05-0.11.
Tools: `mechlab_render.py`, `parts_overlay.py`, `har_chan_metric.py` take `--persp [D,Y]` (default, 500/30) and `--ortho`. The Blender render matches the python projection (mean 0.766 vs 0.758).
`hangar_overlay.py` compares the IN-GAME hangar/repair camera, so it stays as is.

**Game camera: ORTHOGONAL.** `HarStage3D` turntable (`_cam.projection = PROJECTION_ORTHOGONAL`, har_stage_3d.gd:284, repair pose :489) and the fight camera
(`har_view_3d.gd:152`) are orthographic; the original turntable is perspective. Proposal (NOT changed here): turntable camera PERSPECTIVE with horizontal fov =
2*atan(160/500) = 35.5 deg, camera 500 sprite-px (x `hull_s`) from the axis, principal point at row 30 (`frustum_offset`), so the arms/blades of the 3/4 views are wider
and shifted like the sprites; fights stay ortho (sprite fights are 2D side views).

### 20-view pass, perspective (sheets sprite | model | diff, all 20 views seen)

| # | Part | View(s) | Sprite vs model | Sev | px | Status |
|---|---|---|---|---|---|---|
| T1 | Whole body | all intermediate | model ~0.5 px too fat on every edge (green fringe) | M | 0.5/side | partly fixed: helmet/chest/core/pelvis/thighs/shins/feet inset 0.5 px (mean 0.758 -> 0.763 python); not every part |
| T2 | Upper arm / forearm | 0-3, 7-10, 16-19 | tubes 1 row too thick above and below (green line along the arms) | M | ~1 row | fixed: upper arm depth/height trimmed, forearm cone thinner; IoU change small (+0.001) |
| T3 | Blades | 0-4, 6-9, 12-13, 16-19 | outer edge green / inner edge red: model lozenge ~1 px too wide and a touch outward | M | ~1.5 | partly fixed: blade half-widths x0.85; offset left |
| T4 | Crest horns / helmet top | 0, 1, 9-11, 17-19 | model horns slightly wider/longer at the tips, helmet top fatter (green) | M | 1-2 | partly fixed: helmet inset; horn tips untouched (turntable view 0/10 wins over repair bay) |
| T5 | Hips / loincloth | 2-4, 6-8, 12-14, 17 | model 2-3 px wider on one side in 3/4 views (green band hips + waist) | M | 2-3 | partly fixed (pelvis inset 0.5); hip blocks/loin not changed |
| T6 | Back (views 12-14) | 12-14 | sprite back is plain blue T plate; model shows a grey S strap across the upper back and a grey side panel (fins) | M | - | not fixed (fins/collar are S by the sprite's front; back colouring needs per-face paint) |
| T7 | Chest ribs | 0-3, 16-19 | model ribs read as separate bumps; sprite bands are flat | L | <1 | not fixed (repair-bay detail, kept) |
| T8 | Feet / shins | 0-4 | model feet 1 px wider, sprite-only slivers at the heel | L | 1 | fixed (inset 0.5) |

Result: Blender persp mean over 20 views 0.766 -> 0.766 (silhouette change within noise); ortho 0.699, python persp 0.758 -> 0.763. The remaining gap is the all-round fatness (T1) and
the arm/blade geometry, not a missing part. IoU is not acceptance evidence. Repair bay (`hangar_overlay.py`, game scale): 0.45 -> 0.51 (did not drop; the 0.610 of stage 3 is a different, adjusted measurement).
Review image: `~/.hermes/cache/scratch/review/katana_turntable_after.png`.

## Solid torso and waist (owner: "many holes at waist/torso height")

Before: the banded plates (band_up/band_lo, pec V plates, fins, abdomen, hips) sat on thin lofts, so background showed between chest and belt, beside and behind the V plates (side view), between belt and hips (3/4 view) and at the arm roots; the sprite torso is solid.
Fix in `katana_parts.py` (closed lofts, T, inside the old silhouette; bands/plates stay on top):
- `torso_core` (chest bone, rows 17.5-38, x +-6.3, cols 53.5-82.5) and `waist_core` (spine bone, rows 33.5-47.5, x +-5.5): 4.5 px mutual overlap, overlap pelvis/hips/bands/pecs/fins by >= 3 px.
- upper arm tube +3 px into the chest, `sho_ball` half-length 3.2 -> 5.3 (overlaps chest_up by ~2 px); shin top 1.5 px into the thigh, foot top 2 px into the shin, hilt 2.5 px into the forearm cone.
Connectivity (har_connectivity.py, katana): floating groups 4 -> 0 (2 arm groups + others), rest gaps 2 -> 0, bad posed states 17 -> 0, worst gap 1.61 -> 0.07 px. Rest-adjacent pairs that separate when posed: 5 -> 15 states, worst 1.18 px (pre-existing chest/head m10/f4), new ones <= 0.87 px (sho_ball vs chest in m42/m48).
Turntable silhouettes views 0/5/10: before/after mask IoU 0.993-0.994 (model grows <= 0.8%), so IoU vs sprite cannot drop by more than ~0.01.
Review image: `~/.hermes/cache/scratch/review/katana_torso_solid.png`. Test: `tests/unit/test_katana_solid.gd`.

## Rounded ornaments (shape reading)

> WRONG for chest/abdomen/belt/hip rows: superseded by 'Torso decorations re-reading (luminance + repair bay + HD)' at the end of this file (the channel-map reading missed the stacked plates and segments).

Owner: the muscle ornaments are ROUNDED in the original, ours are boxy/angular. Reading of turntable views 0, 3, 5 (sprite | channel map | our Blender mechlab render | diff, 8x, cols 38-100, rows 10-58) and the repair bay `vs_front/katana.png` (6x). Sheet (local, contains originals): `~/.hermes/cache/scratch/review/katana_rounded_reading.png`. Sizes are MECHLAB px (frame cols/rows); depth/taper values are estimates from the channel map and the current part numbers, not measured silhouettes (view 5 is a thin edge-on strip, so bulge depth cannot be read from it directly). No model change in this step.

| Ornament | Front outline word | Size px (w x h) | Side profile (bulge, taper) | Our part (katana_parts.py) | Our shape now | Channel |
|---|---|---|---|---|---|---|
| Pec plates | pair of rounded lobes / teardrops, fat at the outer shoulder, tapering to a point at the centre line (soft V, curved outer edge) | ~14 x 12 each (cols 53-67, rows 23-35) | bulge ~10 px at top (rows 24-27), thins to ~5 px by row 34; front face sloping, rounded in section | `pec` (+ `collar`, `chevron` on top) | 5-ring loft with hard straight edges, chamfer 0.8-1.2: reads as a faceted trapezoid/wedge | P |
| Chest rib blocks | row of small pills / rounded rectangles side by side, slightly domed | 8 blocks, ~2.7 x 3.6 each across cols 53.5-83 | stand ~1.4 px proud of the band, no taper | `rib_up0..7` on `band_up` | sharp-cornered boxes (chamfer 0.3) on a flat dark slab | alternating T / P |
| Belt rib blocks | same pills, shorter and denser | 6 blocks, ~2.4 x 5.2 each, cols 58.5-78 | ~1.4 px proud, no taper | `rib_lo0..5` on `band_lo` | sharp boxes on a flat slab | alternating T / P |
| Abdomen centre plates | two narrow rounded rectangles either side of a T centre line | ~5 x 8 each (cols 62-68, rows 34-42) | ~6 px deep, front slightly convex | `abdomen` | 2-ring box loft | P (T centre line) |
| Belt / waist saddle (red band across the waist) | wide rounded bow / pill, curved top edge, narrower in the middle | ~22 x 6 (cols 58-78, rows 36-42) | wraps the waist, ~6 px each side, curved | `band_lo`, `pelvis` | straight slab | P + T |
| Groin / hip plate | rounded rectangle / lobes pair (hip blocks) and a V-shaped loincloth tip | hips ~3-4 x 5.5 each; loin ~18 wide at row 47 to 2 at row 54 | hips full depth ~11 px, no taper; loin ~10 px deep, thin | `hip`, `loin`, `pelvis` | extruded flat polygons (wedge) with straight sides | P (hip, loin), T (core) |
| Shoulder balls | round ball partly hidden by the side fin | ~7-8 diameter | sphere | `sho_ball` (+ `spike`, `fin`) | round joint (already round); the fins/spikes around it are flat prisms | S |
| Collar / neck yoke | rounded horseshoe around the neck base | ~6 x 5 | ~11 px deep | `collar` | flat prism | S |

What the sheet shows: in the front sprite and the channel map the red P regions (pec lobes, abdomen plates, belt saddle) have curved outer edges and soft tips; our versions have ruler-straight edges and a flat front. The diff (column 4) is yellow on the silhouette, so the error is not in the outline but in the interior shapes: lobes versus trapezoids, pills versus boxes. In the repair bay the rib bands are long strips of thin, closely packed vertical pills (about 2 px wide, 60+ across), i.e. finer than our 8 + 6 blocks. Fix direction for the next step (not done here): round the section of `pec`, `hip`, `abdomen`, `loin` (more rings, larger chamfer or elliptical rings, shade smooth) and replace the rib boxes with capsule-like blocks.

### Rounded ornaments: status (step B)

Rebuilt with super-ellipse rings (`ering`, `pill` in katana_parts.py), smooth shaded. Review: `~/.hermes/cache/scratch/review/katana_rounded.png`.
- ROUNDED: chest rib blocks `rib_up0..7` and belt rib blocks `rib_lo0..5` (pills, T/P alternation kept); pec plates (6-ring teardrop lobes on torso_core); abdomen plates; waist saddle `band_lo`; hip blocks; loincloth V (rounded tip); collar (rounded horseshoe loft).
- NOT rounded (prisms): side fins, shoulder spikes, horns, chevron, repair-bay spikes/wings. `pelvis` core stays a box loft.
- Checks: connectivity 0 floating / 0 rest gaps (worst 0.06 px); silhouette IoU vs previous build 0.990/0.978/0.991 (views 0/5/10); chan mismatch views 0/3/5/10 = 21.5/21.6/30.0/15.3 %; 195 unit tests, 0 failures.
- Known: the repair-bay rib bands are finer (60+ thin pills); ours remain 8 + 6.

## Torso decorations re-reading (luminance + repair bay + HD)

Owner: "the pectoral and abdominal decorations are COMPLETELY WRONG". Cause: the earlier reading used only the red/blue channel map (it shows WHICH paint, not the shading), so red regions were read as separate teardrops/pills. Re-read from the grey LUMINANCE of the MECHLAB turntable (views 0, 2, 3, 5, 8, 10, 15, 8x nearest, row ruler, centred on the axis column 155.5 - frame x), the repair bay `vs_front/katana.png`, and the HD (4x, Lanczos to 8x; HD is AI art: used only where the sprite confirms). Sheet (local, contains originals): `~/.hermes/cache/scratch/review/katana_torso_reading2.png`. Step 1 only: no model change.

Rows below are MECHLAB frame rows (row 60 = ground reference of the turntable; shoulder line ~row 16-21, hip bottom ~row 52).

### Old table: wrong rows

In 'Rounded ornaments (shape reading)' above, these claims are WRONG (do not build from them): `Pec plates` (pair of teardrops: wrong, they are two broad SLOPED PLATES that join in a V at the sternum and cover rows 22-33, not lobes); `Chest rib blocks` (8 isolated pills on a slab: wrong, there is no pill row, the ribbing is horizontal grooves cut into plates); `Belt rib blocks` (6 pills: wrong); `Abdomen centre plates` (two isolated rounded rectangles: wrong, the abdomen is a STACK of 4-5 horizontal segments split by a centre groove); `Belt saddle` (bow: wrong, it is one narrow band between abdomen and hip plate); `Groin/hip plate` (pair of lobes + loincloth V: wrong, one wide convex plate with a V lower edge). Reason for all: read from the red/blue channel map only. Shoulder balls and collar rows are not part of this re-reading.

### Reading, top to bottom (front view, view 0)

| Rows | Element | Count | Front outline | Depth / profile (views 3, 5) | Channel |
|---|---|---|---|---|---|
| 12-15 | neck / collar yoke | 1 | rounded horseshoe around neck base, ~8 px wide | ~10 px deep | S (blue) with T edge |
| 15-21 | shoulder yoke: top band across both shoulders (bright), under it a darker band carrying the shoulder fins | 2 bands, full width ~45 px incl. arm roots | straight horizontal top edge, small V notch at the centre (rows 19-21) | flat shelf, ~12 px deep, no bulge | S blue; fins and spikes T cream |
| 22-33 | CHEST PLATES: left and right plate meeting at the centre line; top lip bright (rows 22-24), grey face (rows 26-29) with 1 horizontal groove at row ~25 and 1 at ~30, bright lower lip (rows 30-31) | 2 plates (mirror), each ~15 w x 11 h, fatter at the outer shoulder, edges slope down and in to a V at row ~33 | wide trapezoid-V: outer edge curved, bottom pointing in to the sternum; tapered rib cage (30 px wide at row 22, 11 px at row 33) | front face slopes down and back; ~4 px proud of the abdomen at row 24, thins to nothing by row 33 (view 5: forward bulge rows 20-27 only) | P (red) |
| 22-33 | sternum / centre line | 1 | 1-2 px vertical groove from the yoke notch down to row ~41 | recessed | T/S (blue strip between the two red plates) |
| 33-41 | ABDOMEN SEGMENTS: stack of horizontal bands, each split in two halves by the centre groove; bright band at rows 33-34, then grey bands ~2 px high at rows 35, 37, 39, with a narrow brighter band at 40-41 | 4-5 segments (4 clear, 5th is the belt line) | each ~12 px wide (narrower than the chest), slightly curved: top edge arches up in the middle; whole stack tapers 14 -> 11 px | ~10 px deep, constant; front convex (rounded drum), small forward bump at row 40 in view 5 (belt) | P red segments halves; T blue gaps between them |
| 41-43 | belt | 1 band, no buckle read | straight, ~14 px wide, 2 px high | ~11 px deep; small bump forward | S/T |
| 43-52 | HIP SKIRT PLATE: one wide convex plate, bright, with 1 horizontal groove at row ~46 and a V-shaped lower edge (tip at row ~52); thigh tops visible left/right of the V | 1 plate (some groove lines suggest 2 stacked tiers: row 43-46 band, 46-52 V) | ~20 px wide at row 44, V tip at the centre row 52 | ~13 px deep, thin lower edge, hangs in front of the thighs | P red |
| 50-60 | thighs | 2 | separated by a 2 px gap | full depth | T/S |

Back view (view 10): no chest plates. The yoke continues as a full-width collar, then a smooth grey tapered drum (rows 28-42, 14 px wide) with faint horizontal bands, a smooth rounded hip plate with the same V below. The pecs/abdomen ribbing is FRONT-ONLY.

### What is stable across views, what is not

- Stable (views 0, 2, 3, 8 sprite and HD agree): two sloped chest plates; narrow tapered stacked abdomen (4-5 horizontal bands); belt; one convex hip plate with a V lower edge; centre groove.
- Sprite only: the groove count is limited by 1 px resolution (grooves at ~2 px spacing).
- HD only, IGNORED: bevelled gold/red edge highlights, rivets on the thigh tops, a second little V under the yoke (single frame), curved rib lines inside the chest plates.
- The repair bay image (`vs_front/katana.png`) is a low quality 6x scramble: confirms the same stack (chest plate pair, narrow waist, wide hip plate with V) but its thin vertical "pills" in two rows at ~y 25-32 and ~y 60 are cage bars / palette-mapping streaks of the BK sprite, NOT ribs: the 8 + 6 pills of step B came from it and are wrong.
- Side profile (view 5, 19 px wide edge-on strip): chest bulges forward rows 20-27 (~4 px), abdomen is a constant ~10 px drum, small bump at belt row 40, hip plate ~13 px.

### ASCII sketch

```
 front (rows)                        side profile, facing left
15  ====[yoke]=======                  |>>|      15-21 shelf
19   \_____V_____/                     |>>>>|    22-27 chest bulge
22   /=====\ /=====\    chest         |>>|      28-33 taper
26  /  ===  V  ===  \   plates        |>|       33-39 abdomen drum
30  \_____ | _____/    (2, V join)    |>|       (bump at 40 = belt)
33     [==|==]          abdomen        |>|>
35     [==|==]          4-5 bands      |>>|      43-52 hip plate
37     [==|==]
39     [==|==]
41     =======  belt
44   /=========\        hip plate
48   \_________/        (1 plate, grooves)
52       \V/            V tip
```

### Next step (not done): what to build

Replace `rib_up*`, `rib_lo*`, pill blocks and the teardrop `pec` by: 2 sloped chest plates (V at sternum, 2 groove lines each) on the P channel; a stacked abdomen of 4-5 horizontal segments (centre-split) on `waist_core`; one belt band; one convex hip skirt plate with a V lower edge and one groove. Keep the existing silhouette (IoU gate unchanged).

### Torso decorations: status after tuning (step 3)

Rebuilt in 7ccf006, tuned here against the luminance reading. Measured on the SILHOUETTE rows of the sprite (MECHLAB frame rows, front view 0 and side view 5) vs the model projected with the turntable camera (`parts_overlay` projection); colour from the Blender render. Review image (local): `~/.hermes/cache/scratch/review/katana_torso_rebuilt.png`.

Fixed in this step: the cores/fins stayed 12-13 px too wide at rows 31-41 (the sprite's rib cage ends at row 30, the abdomen below is 15 -> 13 px); the back of the abdomen was 1.5 px too deep and the chest plates/hip plate ~3 px too deep in front.

| Element | Rows | Sprite | Model now | Status |
|---|---|---|---|---|
| yoke shelf + V notch | 15-21 | flat shelf, small V | same | matches |
| rib cage (silhouette) | 22-30 | 47 -> 27 px | 51 -> 29 px | differs +2..4 px (fins/collar) |
| step rib cage -> abdomen | 30-31 | 27 -> 17 px | 29 -> 19 px | differs +2 px |
| chest plates, lips/grooves | 22-33 | top lip 22-24, grooves ~25 and ~30, lower lip 30-31 | present, same rows | matches (rows); front now 7.3-5.6 px at rows 30-33 like the side profile |
| sternum groove | 22-41 | 1-2 px | 1.2 px | matches |
| abdomen segments | 33-41 | 5 bands, 15 -> 13 px | 5 segments, 15 -> 13 px (rows 32-38 exact) | matches; segment halves 14.4 -> 13 px with 2 px groove |
| belt | 40-41 | 14-15 px | 17-19 px | differs +3-4 px (belt + hip top overlap in projection) |
| hip plate | 43-52 | 21 -> 25 px, groove ~46, V tip 52 | 21 -> 25 px, groove 46, tip 52 | matches (width within 1-2 px) |
| hip side blocks (P) | 43-48 | the sprite has P at the hip sides in views 0 and 2 | kept, depth cut from 11.6 to 10 px | matches (NOT removed: not leftovers) |
| back | all | smooth | smooth | matches |
| side: chest bulge | 22-27 | 16-18 px | 16-18 px | matches |
| side: abdomen drum | 32-39 | 11 -> 9 px | 12 -> 10 px | differs +1 px; bump at belt row 40 present (12 vs 11) |
| side: hip plate | 49-53 | 12 px | 12 px | matches |

Metrics (e3c7aa1 -> now): turntable colour mismatch views 0/3/5/10 21.5/21.6/30.0/15.3 % -> 22.3/23.7/32.2/16.9 % (worse by 0.8-2.2 points: the torso is now narrower and the P segments are thinner than the earlier fat blocks); silhouette IoU .752/.758/.869/.748 -> .764/.779/.889/.761 (all up). Connectivity: floating 0, rest gaps 0 (worst 0.07 px). 195 unit tests, 0 failures, 0 SCRIPT ERROR. In-game idle strip (pose_strip m11, palette): torso reads as plates + segments + hip plate, no shards or gaps.

Open: the pure-python channel metric buries the thin P segments under the T cores, the Blender render shows them; chest plate P region in the sprite has a T centre/sternum wider than ours.

## Clipping audit of 2148a01: round joints kept, buried connectors
2148a01 stretched the visible shoulder ball into a capsule (hl 3.2 -> 5.3) and pushed the upper-arm, shin, foot and hilt ends into their neighbours. Rendered at 8x (20 mechlab views) that changed 100409 px vs the same file with those edits reverted (shoulder balls fat/capsule-shaped, shin/boot tops wider). Now the shoulder ball, upper arm, shin, foot and hilt are the pre-2148a01 shapes again and the overlaps are four buried connector cylinders (`CONNECTORS` in katana_parts.py, r 1.05-1.6, on the host bone: chest/thigh/shin/hand; every vertex >= 0.6 px below the host/joint surface, except the 1.8 px stub across the rest gap between shoulder ball and chest, which stays visible as a short pin). Pixel diff vs the reverted shapes: 6412 px (only the shoulder pin and ~100 px at the arm). Audit (`har_connectivity.py --hars katana`): floating 0, rest gaps 0, bad posed states 0, worst gap 0.08 px. torso_core/waist_core (solid fills) are unchanged.

## Belt and rib widths (fix 'katana belt and ribs match the sprite widths')
Torso-only row widths, front view 0 (MECHLAB rows, cols 130-180, swords excluded), sprite vs model before -> after: rows 25-30 +3..+2 -> 0..-1 (rib cores/fins/chest-plate cores 1.5 px narrower per side, fin inner edge 1 px in; pill ribs, plates and depth profile unchanged); rows 31-34 were -4..-2 after the first edits, now -2 (torso_core got a 33.0 ring 15.8 px wide); abdomen rows 35-39 +1 -> 0 (segment half-widths -0.5 px); belt rows 40-41 +3/+2 -> +0/+2 (belt ring 12.6 px wide, waist_core/pelvis tops narrower); rows 42 still +2 (hip block top, moved to row 43.3). Side view 5: abdomen +1 unchanged (+1 rows 36-39, within 1 px).
P visibility: cores in the hip/waist area (waist_core rows 43.8-47.5, pelvis top) are 0.7-0.9 px shallower in depth so the hip-plate P shows (view 0 P count rows 45-46: 5-6 -> 21 vs sprite 10-14: now too much red there); connectors unchanged, no visible round joint touched.
Metrics (HEAD -> now): channel mismatch views 0/3/5/10 21.9/23.6/32.3/16.5 -> 20.3/22.8/31.7/15.6 %; IoU .761/.780/.889/.758 -> .763/.784/.892/.760. Connectivity floating 0, rest gaps 0, bad posed 0 (worst 0.08 px). 218 unit tests 0 failures, 0 SCRIPT ERROR. In-game strips m11/10/41/42/48 viewed: no shards or gaps.
Does not match: chest P region reads as one red mass in the metric (sprite alternates red V strips with cream), belt rows 41-42 +2 px, rows 31-34 -2 px, hip P now too large at rows 45-46. Review image: `~/.hermes/cache/scratch/review/katana_belt.png`.

## R table redo with the clean bay
Method: clean bay `reference/local/vs_front/katana.png` (head/arms/legs; the gantry bars band chest, waist and head, so torso/hip verdicts come from the MECHLAB turntable rows/channels), repair numbers from the production repair pose (`--arm 65 --fore --fout -50 --blade 15`, a throwaway copy of `hangar_overlay.py`, deleted; HANGAR_OVERLAY.md restored) and the REPAIR_PART_ADJ of har 5. Deltas are model minus sprite in px (region report, calibrated scale), bay IoU 0.456 -> 0.466 (a different, stricter mask than the 0.61 of stage 3: the clean sprite has the cage bars as holes, so model-only is 41 %).

| # | Claim | Re-test (model minus sprite) | Verdict |
|---|---|---|---|
| R1 | arms pose | bay arms region top +0.8, bottom +0.2, width +2.5, centre +1.0; hands bottom -3.2. Pose matches; the elbow/forearm shape still gives 21 % of the bay mismatch | SETTLED (pose); elbow/forearm shape STILL OPEN (> 2 px, pose work) |
| R2 | blades angle | blend: both blades lie on the sprite's lower-hip spikes at the same angle; hands region width +10.5 = blade length/tip, not angle | SETTLED (angle); length STILL OPEN (~5 px/side) |
| R3 | blade root/length | root at the belt line after the repair adj (blend) | SETTLED |
| R4 | head crest | bay head top +0.2, width 0 (repair pose matches); turntable view 0 head top -2.75, width +4.0, view 3 width +8, view 10 +4.5 (T-pose model crest higher/wider) | SETTLED in the bay; turntable crest STILL OPEN (earlier test cost IoU 0.02-0.03) |
| R5 | face visor | bay head mismatch 5.4 % of total, shape not isolated (bars cover the face) | STILL OPEN, not re-checked per pixel |
| R6 | shoulder/chest spikes | blend shows both the upper-arm pair and the horizontal chest pair near the shoulder, sprite only the horizontal pair | STILL OPEN (as stage 3) |
| R7 | chest/belt bands | settled by the torso re-reading (e3c7aa1, 00d1d62, 83b9093) | SETTLED |
| R8 | shoulder pads | shoulders region width 0.0, top 0.0 in the bay and in views 0/10 | CONFIRMED fixed |
| R9 | hands/hilts | bay hands bottom -3.2 (model hands 3 px higher; the sprite hands sit lower on the hip) | STILL OPEN (pose, > 2 px) |
| R10 | thighs 2-3 px wider outside | model thighs are NARROWER: turntable view 0 -2.0, 5 -3.0, 10 -2.0; bay -4.5 | WRONG |
| R11 | right shin 4 px outside, left wider | shins narrower: view 0 -4.0, 10 -2.0, bay -3.2 (centre offset -1.0 .. +0.4) | WRONG (direction) |
| R12 | feet too big/white | feet narrower: view 0 -2.0, 5 -1.0, 10 -2.0, bay -3.5; the 0.8 repair scale was widening the gap | WRONG |
| R13 | channel mismatch 34 % | turntable chan 20.3/22.8/31.7/15.6 % (views 0/3/5/10) before, 19.5/22.5/32.0/15.6 after | PARTLY (torso is the remainder: bands 13-45 are 28-55 %) |

3 of 13 claims WRONG (R10-R12, all in the direction of the fix), R5 not provable from the bay.

Fixes (cheap, one or two parts):
- Repair pose (`REPAIR_PART_ADJ[5]` in har_stage_3d.gd): removed the 0.8 depth scale on thigh_r, shin_r, foot_r and foot_l (offsets kept; zero offsets gave 0.430). Bay IoU 0.456 -> 0.466, thighs width -4.5 -> -2.5, shins -3.2 -> -2.0, feet -3.5 -> -1.0.
- Hips rows 45-46 (the leftover red excess): the P count in view 0 rows 45-46 was 42 vs sprite 24, and the pattern was inverted: the sprite is P at both sides (hip blocks, 5-7 px each) and T in the centre (the plate groove). Raising the `waist_core` front depth (3.8 -> 4.6) gave 23 px but the wrong layout (P centre, T sides, band 45-73 mismatch 10 -> 15 %), so the core stays at 3.8 (0.4 px alone gave 35 px) and a thin T paint band `hip_groove` (0.2 px proud of the hip plate, rows 45.2-46.8, 10 -> 7 px wide) sits in the centre of the plate: rows 45-46 P 42 -> 26 (sprite 24), layout now like the sprite (rows 45/46 identical to the sprite columns). Band 45-73 mismatch view 0 10 -> 7 %.
- Belt rows 41-42: `waist_core` row 42.4 narrowed 1 px per side: row 41 width +2 -> 0. Row 42 stays +2 (hip blocks/pelvis top), rows 31-34 stay -1..-2 (the chest-plate edge moved 1 px did not change the silhouette: the limit is the fins/cores, not the plates; reverted).
- Turntable (python projection, views 0/3/5/10): IoU .763/.784/.892/.760 -> .764/.784/.882/.760 (no drop > 0.02), channel mismatch 20.3/22.8/31.7/15.6 -> 19.5/22.5/32.0/15.6 %. Connectivity floating 0, rest gaps 0, weak 0, posed bad 0 (worst 0.08 px). 218 unit tests, 0 failures, 0 SCRIPT ERROR. Strips of moves 11, 41, 42, 48 all viewed: no gaps or clipping.
Open: elbow/forearm shape and hands 3 px high (bay), blade length, turntable crest, double shoulder spikes, belt row 42 +2 px, rows 31-34 -2 px, P segments, bay torso (bars). Not checked: other colour schemes of the groove band, the HD bay, forearm/hand shape per pixel. Review image: `~/.hermes/cache/scratch/review/r_katana.png`.
