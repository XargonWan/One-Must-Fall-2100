# Jaguar: HD-reference detail pass

Reference: HD MECHLAB turntable frames from OMF-2097-Remastered (AI-redrawn art, LOCAL REFERENCE ONLY, never
committed), extracted with `tools/extraction/extract_hd_reference.py` into git-ignored `reference/local/hd/`.
Close-ups: `tools/comparison/hd_detail.py jaguar build/jaguar/mech out.png 0,3,5,10 --zoom r0,r1 --halfw W --px P`
(HD | Blender model | 50% blend, same 4x scale, no rescale). Saved as `~/.hermes/cache/scratch/jaguar_detail_<part>.png`.
Colours in the Blender render are the generic channel palette (T grey-blue, P red, S cream); the HD art uses the
MECHLAB palette (blue / gold joints / red emblem), so only shape and channel layout are compared.

Bones are unchanged by this pass (pivots stay where they were), so the traced pose library stays valid.
Turntable mean IoU 0.815 -> 0.812 (native silhouettes); same-scale overlay 0/54/90/180: 0.89 / 0.86 / 0.90 / 0.86.

| Part | HD reference | Model before | Status |
|---|---|---|---|
| Eyes | wide slanted red diamonds, outer end high, recessed in the visor | 1-px slits, mostly buried | FIXED: wide slanted slabs, proud of the visor |
| Neck | wide gold ring (cylinder) | small red block | FIXED: 8-sided ring r 3.8 |
| Helmet back | faceted point (triangle facet, apex down) | flat | FIXED: low pyramid wedge |
| Helmet shape | straight-sided inverted pyramid, flared top rim | rounded lower prow | FIXED (pass 2): straight sides + flared rim |
| Chest emblem | cat mask ends in a chin point | 1-px stem down to the belt | FIXED: chin point |
| Chest back | V facet (triangle apex down) | flat back plate | FIXED: low pyramid wedge |
| Chest side | stepped plates (upper box + two horizontal bands) | single block | FIXED (pass 2): 3 bevelled flank plates |
| Waist / hip joints | vertical metal drums | hex balls across y | FIXED: vertical 8-sided drums |
| Knee | metal cylinder across the leg in the thigh/shin gap, shin top has a small lip | flat pad | FIXED: cylinder; lip FIXED (pass 2) |
| Ankle | flared metal ring round the leg | flat band | FIXED: 8-sided ring |
| Heel spur | small cone under the ankle ring (back view) | none | FIXED (pass 2): spur behind the heel block, visible from back/side |
| Abdomen / pelvis | trapezoid blocks with chamfer facets | similar | OK |
| Arms, claws, shoulder spikes | match at this scale | | OK |

In game (melee HAR page, pilots Crystal and Shirro): both colour schemes clean, no shards or floating parts.

## Pass 2 (owner: "same treatment as Katana/Shadow/Thorn, it isn't finished")

Close-ups (HD | Blender model | blend, local only): `~/.hermes/cache/scratch/jaguar_cl_{before,v3}_{head,chest,waist,legs,arms,flank,back}.png`;
native-turntable head overlays `jaguar_native_head_{before,after}.png`. Bones unchanged, so no full re-trace.

- Helmet: front outline is now a straight line from the rim (row 0.9, hw 9.3) to the chin (row 8.5, hw 4.5) under a
  flared rim (rows -0.5..0.9, hw 10); side profile box-like (front x 5.0, back -5.5, chamfered top corners), prow
  flattened (x 4.9 - 0.3|y|). Checked on the native turntable too (per-row masks: at most 1 px off at rows 1/4/9).
- Chest flank: three bevelled plates (rows 12.4-20, 20.6-23.4, 24-26.8) following the slanted flank, carried by the
  chest's full fit (`FULL` in jaguar_parts.py).
- Knee: drum narrowed (hl 1.9) with a flared lip on top of the shin (rows 59.7-60.7). Heel spur: P cone under the
  ankle ring, 1.1 px behind the heel block.
- Eyes: owner wants white, not grey: new fixed-white paint channel W=5 (vertex colour 1,1,1; har_recolor.gdshader
  draws it white, shaded 0.78-1.0; Blender preview too). Checked in game for both colour schemes.
- Arms, claws, shoulders, spikes, emblem regions, back V facets: match at this scale, unchanged (arm size unchanged).

Same-scale native turntable IoU (views 0/54/90/180, region mean), before -> after:
full 0.875 -> 0.871, head 0.830 -> 0.824, chest 0.889 -> 0.890, waist 0.899 -> 0.899, legs 0.861 -> 0.849.
The small drops are the HD details (heel spur, shin lip, rim) that the 1-px native silhouette does not draw.

Poses (hand-authored overrides, `pose_overrides.json`, new tracer key `lock` keeps prerotated bones fixed while
the limbs are re-traced):
- crouch punch m30, all frames: torso turned to profile (prerot spine z 20, chest z 25, locked), arm targets for
  f2; f1/f3 skip the continuity solve (`start: none`), which otherwise pulled them back to the frontal basin.
  Sheet IoU 0.63/0.60/0.55/0.55 -> 0.61/0.51/0.56/0.56; the torso now shows its side like the sprite (emblem hidden)
  and the punching arm reaches the sprite's fist. Sheet `~/.hermes/cache/scratch/jaguar_pose_m30_{before,after}.png`.
- hard punch m32 f1: torso to profile (spine z 20 + lean 10, chest z 25, locked): IoU 0.46 -> 0.58.
  Sheet `jaguar_pose_m32_{before,after}.png`.
In game: pose strips m10/11/30/32/41/42/48/49 clean, 0 sprite fallbacks in 2 CPU matches (228/255 flipped frames
drawn in 3D), melee HAR page clean for Crystal and Jean-Paul colours.

## Crotch artifact (owner: "a useless artifact between its legs")
The pelvis block ran down to row 51.6, overlapping the thigh tops by ~10 rows; in the guard stance, walk and
kicks the thighs swing apart and its lower half showed as a dark plate hanging between the legs. The pelvis now
ends just under the hip drums (row 45.6, chamfered underside); the thighs alone fill rows 42-52 like the sprite.
Turntable mean IoU 0.812 -> 0.810; pose strips m4/10/11/41/42/48/49 clean, 0 sprite fallbacks in a CPU match.

## Crotch artifact, pass 2 (owner: "there's still a bit of artifact")
The strip still bridging the thigh tops between the lower hip drums was the trimmed pelvis plate itself (rows
42.3-45.6, |y| up to 8): the drums sit at |y| 1.7-6.7, so the plate showed in the gap between them. The pelvis part
is removed; the abdomen ends on the hip drums and the thighs hang from the drums, so the crotch gap shows the
background like the sprite. Turntable mean IoU 0.810 -> 0.809; melee page (Rekku) crop clean, pose strips
m4/10/11/41/42/48/49 keep the thighs on the drums, 0 sprite fallbacks in a CPU match, 78 tests green.

## Owner review of the menu victory pose: back to the ORIGINAL sprites
Rule: the native MECHLAB turntable is the reference; the HD remaster only to read detail, never to add parts.
- Face: "the original has only two plates". Helmet rebuilt as a plain inverted trapezoid (row 0 hw 10 -> chin hw
  4.5, no flared rim) whose front is two flat slanted plates meeting in a centre ridge (depth linear across y),
  eye slits flush on them. The HD-only V facets/rim are gone (back point kept).
- Shoulder spikes (owner correction, VS screen): they belong to the CHEST piece, not the arms: chest bone, root
  buried in the chest's upper outer corners (hw 15 at row 13), blade along the native line (cols 38-46 rows 6-11),
  so they never move with the arms and never float.
- Logo: emblem + eye cutouts take the chest's whole fit (FULL) and the chin stops at row 27.6, so the logo stays
  inside the chest face at every angle (it used to keep its measured outline while the chest was scaled down).
- Removed the stepped chest flank plates, the knee drum and the shin lip; knee = the original flat red pad.
- Emblem retraced on the native f00 pixels (vertical outer ear edge col 53, cheeks 1 col/row to the chin point,
  1-px ear tips, forehead point, almond eye cutouts).
Turntable mean IoU 0.809 -> 0.802 (native silhouettes); same-scale overlay 0/54/90/180: 0.863/0.836/0.887/0.814.
Melee page clean, 0 sprite fallbacks in a CPU match, 80 tests green.

## Spikes grow out of the chest's top outer corners (owner menu close-up, circled spot)
The blades rose from mid-depth at front row ~14, under the fitted chest top, so in the victory pose they read as
rising beside the chest near the shoulder ball. Now each blade's centre line passes through the chest's top outer
corner (top ring y 13.6, z Z_NECK-0.6), its base is buried 3 px inside the chest, it sits towards the front face
(x 2.0-5.6) and takes the chest's whole fit (CARRIER/FULL), so the root stays on the fitted corner; the tip stays
on the native line (authored in pre-fit space). The circled "stub" was the shoulder joint ball (arm joint, kept);
the spike base now covers that corner. Turntable mean IoU 0.802 -> 0.808; 0/54/90/180 overlays yellow on the
spikes; VS screen and menu close-up checked; 80 tests green.

## Joint colour (palette tertiary, corrected)
- CORRECTION of the earlier STEEL pass (64e46a9): the original sprite paints every joint ball with palette range 0-15 = the TERTIARY colour (gold on Raven, grey/silver only on the default pilot), see 'Colour audit (Raven)'. Joint balls and waist/hip drums are on paint channel P (R, 0-15) again; the neck ring stays on T (sprite 82% navy). Claws stay on T (moving claw_v to P raised the mismatch). The STEEL channel (8) remains in sculpt_clean/har_recolor.gdshader for other HARs, the Jaguar no longer uses it.
- Verified in Godot (pose_strip `--colors`): Raven (9,10,4) joints gold; Crystal (5,11,8) grey; Steffan (10,15,7) checked via the strip. Channel mismatch with joints now counted (before/after, views 0/3/5/10): 7.5/7.8/4.6/3.4% (joints ignored) -> 8.8/11.0/7.2/6.1% (joints counted, mean 8.3%).

## Proportions: original vs model (measurement, no model change)

Method: MECHLAB turntable view 0 (front, T-pose, calibrated camera, same pixel scale; `reference/local/turntable/jaguar/f00.json`
sprite mask, HD `f00.png`, model `build/jaguar/mech/m00.png`), masks at 4x, all values in native px of the 83 px tall figure
(`/83` = normalised to height). The in-game fight idle (3/4 yaw) was NOT measured here: it needs a Godot render; do it as the
next step. Joint crops (8x nearest, sprite | HD | ours) are local only (scratch `jp/joints.png`).

| Measure (row/col) | Sprite | HD | Ours | Ours/sprite |
|---|---|---|---|---|
| Figure height | 83 | 83 | 83 | 1.00 |
| Head width (row 5 / row 1) | 14 / 19 (.17 / .23) | 13.8 / 19.8 | 14.8 / 19.2 | 1.06 / 1.01 |
| Shoulder spike to spike (row 10) | 36 | 36 | 36.6 | 1.0 |
| Chest width at arm level (row 22) | 22 (.27) | 22 | 21.5 | 0.98 |
| Chest/waist (row 25 / 30 / 36) | 20 / 19 / 17 | 19.8 / 19 / 16.8 | 19 / 18 / 16.2 | 0.95 |
| Hip span, both legs (row 42 / 48) | 17 / 15 | 16.8 / 14.5 | 14.8 / 13.6 (split by a gap) | 0.88-0.9 |
| Thigh, each (row 55 / 62) | 6 / 5-6 | 6 / 5.5 | 5.5 / 4.9 | 0.92 / 0.9 |
| Shin, each (row 70 / 78) | 4-5 / 5-6 | 4.8 / 6.3 | 4.5-4.8 / 5 | 0.95 |
| Upper arm thickness (col 34 / 30) | 8 / 6 (.10) | 7 / 6.2 | 7.2 / 6.8 | 0.9 / 1.1 |
| Forearm thickness (col 15 / 100) | 6 | 5.5 / 6 | 6.5 / 7 | 1.1 |
| Elbow joint (col 25) | 3 (limb 6-8: 0.4-0.5x) | 3.5 | 5.8 (ball, ~1.0x limb) | 1.9 |
| Wrist hub (col 5) | 9 tall cross, hub ~3 | 9.2 | 5.5 ball (no cross) | ball 1.8x hub |
| Shoulder joint (col 43) | 3 red band in a 6 tall arm root | 3.5 | ball 11 tall incl. spike root, ~1.8x | ~1.8 |

Result: in the T-pose front the silhouette is within ~1 px nearly everywhere (head, spikes, chest, arms, legs); limbs are
not thicker than the sprite (thigh/shin 5-10% thinner, hip span 10% narrower). What reads 'bulky' is the JOINTS:
- Elbow, wrist, shoulder are 1.8-1.9x the sprite's joint, balls as wide as the limb or wider; the original joint is a
  short thin pin/collar, 0.4-0.5x the limb thickness at the elbow.
- Hip: drums are wider than the thigh (red ~7 px balls) against the sprite's small red pads ~4 px wide x 2 high.
- Knee/ankle rings stick out sideways beyond the leg (sprite: leg-wide red pad/band, 5-6 px).
- Hips: our two legs are separated by a gap from row 42, the sprite's thighs touch down to row ~52 (merged 17 px).

### Original joints in words (8x crops)
- Shoulder: no ball; a short red band (~3 px wide) between arm root and chest side, arm root a flat-ended block; the
  spike sweeps up from the chest corner. HD: small gold collar ring.
- Elbow: a narrow red pin/collar (3 px wide, half the limb height) between two tapered blocks; upper arm tapers to it,
  forearm widens away from it. HD: small gold ring, limbs visibly pinched toward it.
- Wrist: small red hub (~3 px) with a thin cross (claw bars: long vertical, short horizontal); the forearm tapers
  toward it. No ball larger than the forearm end.
- Hip: two small red pads/drums, flat, ~4 px wide, under the abdomen at the thigh tops; thighs start right below, the
  two thighs touching. HD: small gold drums.
- Knee: red pad ~4 px wide on the leg front, leg-width at most, small lip below; HD: gold ring flush with the leg.
- Ankle: red band at the leg bottom, leg-width (slightly wider than shin), sitting on the foot; no protruding ring.

### Recommended numeric changes (scale factors on `tools/blender/hars/jaguar_parts.py`, nothing applied)
| Part | Change |
|---|---|
| `elbow` | 0.55x diameter, keep at least 1 px overlap into both limbs; make it a short collar along the arm axis |
| `wrist` | 0.55x ball diameter, add/keep the cross (`claw_v` 9 px, `claw_h`) as the dominant element |
| `shoulder_ball` | 0.55-0.6x; keep root buried in the chest side |
| hip joint drums | 0.6x diameter, flatten (height 2 px), thighs 1.1x width (5.5 -> 6) and pulled together so they touch |
| `knee` | ring 0.8x radius, never wider than the leg |
| `ankle` | ring 0.85x radius, flush with shin width |
| `thigh` / `shin` | thigh 1.08x, shin 1.03x width (silhouette is 5-10% thin) |
| `upperarm` | 1.1x thickness at the root, taper to 0.75x at the elbow; `forearm` 0.9x at the elbow end, 1.0x at the wrist |
| chest, head, spikes | unchanged (within 1-5%) |
Then re-measure with the same script and check the fight idle (yaw view) before re-tracing poses.

## Slim joints (step 2, per the measured table)
Joints rebuilt in `jaguar_parts.py`, still STEEL, overlapping both limb parts. Before -> after (radius px, MECHLAB front):
- Shoulder: ball r3.4 -> short band (drum r2.4, 3.4 long, ~0.7x); upper arm root 1.1x taller (7.7 -> 8.5 rows), tapering to the elbow (half-width 4.4 -> 3.9).
- Elbow: ball r2.9 (5.8 wide) -> pin drum r1.6 x 3.4 long (3.2 tall, 0.55x), upper arm/forearm taper into it.
- Wrist: ball r2.3 -> hub r1.4 (0.6x); claw cross unchanged (9 tall).
- Hip: ball r3.3 -> flat drum r2.0 x 2.2 tall (0.6x), pads moved 4.2 -> 3.6 off-axis; thigh gap closed (inner edge -0.55 -> -0.05, thighs touch).
- Knee ring r3.1 -> 2.5 (0.8x); ankle ring r2.9 -> 2.45 (0.85x).
- Thigh x1.08, shin x1.03.
Verified by eye: HD | ours | blend 3x crops (arm, hips, knees/ankles) and idle m11 / punch m42 / kick m41 pose strips with palette: joints attached, no gaps; unit tests green; CPU match 3D_FALLBACK_TOTAL 0. Remaining: hip pads sit slightly lower/darker than HD's gold pads; ankle ring slightly narrower than the HD band; shoulder collar a bit smaller than HD. Poses.json untouched, no re-solve yet.

## Pose library re-fitted to the slim model (joints smaller, thighs/shins thicker)
Proxy re-exported from the slim blend; `trace_pose_3d.py jaguar --from <old poses>` (4 jobs, ~25 min, hand overrides kept),
then per frame the better of old/new by silhouette IoU on the slim proxy (43 of 305 frames kept old), then ground
contact (`fit_jaguar_ground.py` + `tools/dev/pose_ground.gd`: 191 frames shifted, max 12 px, re-measure: 2 frames 2 px left).
Mean silhouette IoU (old poses scored on the slim model -> merged): all 305 frames 0.476 -> 0.487;
body frames (h>=40, 189) 0.665 -> 0.678. Sheet IoU: idle m11 0.74, walk m10 0.72, punch m42 0.66, kick m41 0.64, cannon m21 0.54
(sprite-channel reference, not HD). In-game strips (m11/10/42/41/21) show no flips or clipping; CPU match 0 sprite fallbacks;
unit tests 166/0 failures.

## Colour audit (Raven)
Owner: on RAVEN the GOLD is missing. Raven = `PILOT_INFO[9]` colours 9,10,4 (primary, secondary, tertiary ALTPALS ids). SpriteCache
maps primary -> palette 32-47, secondary -> 16-31, tertiary -> 0-15; the model shader rows are the same (paint R = 0-15, G = 16-31,
B = 32-47; model P/S/T = 1/2/3). So on Raven: range 0-15 (tertiary id 4) = **GOLD** (dark brown -> gold -> cream), 16-31 (id 10) =
silver/white, 32-47 (id 9) = near-black navy. The Jaguar sprite uses only these three ranges in views 0/3/5/10 (no indices >= 48).
Tools: `tools/comparison/har_colour_audit.py jaguar 9,10,4 out.png` (per-part table), `har_colour_sidebyside.py` -> `img/jaguar_raven_colours.png`
(4x, views 0 and 3: left sprite recoloured with Raven's palette, right flat proxy of the model on the same palette; Godot needs a display
and crashed here, so no real shader render and no idle fight frame yet).

| region | sprite range -> colour on Raven | model channel -> colour on Raven | match? |
|---|---|---|---|
| helmet, eyes, chest, abdomen, spikes, thighs, shins, upper arms, forearms, feet | 32-47 -> navy (id 9) | T -> navy | yes |
| cat emblem | 16-31 (76%) -> silver | S -> silver | yes (emblem eyes are T, sprite S/T) |
| shoulder balls | 0-15 (88-100%) -> GOLD | P -> GOLD | fixed (was STEEL) |
| waist balls | 0-15 (59-83%) -> GOLD | STEEL -> grey | **NO** |
| hip balls | 0-15 (47-64%) / 32-47 -> GOLD/navy | STEEL -> grey | **NO** |
| ankles | 0-15 (75-85%) -> GOLD | STEEL -> grey | **NO** |
| wrists | 0-15 (54-85%) -> GOLD | STEEL -> grey | **NO** |
| neck joint | 32-47 (82%), 0-15 17% -> navy | STEEL -> grey | partly (sprite mostly navy, model grey) |
| knees, elbows | 0-15 (33-46%) / 32-47 -> GOLD / navy | STEEL -> grey | **NO** (about half gold in sprite) |
| claws (vertical/horizontal) | 32-47 50-100%, 0-15 up to 50% -> navy/GOLD | T -> navy | partly (right vertical claw 50% gold) |
| heel spurs | no sprite pixels under them (hidden) | P -> GOLD | n/a |
| boots (foot) | 32-47 (82%), 0-15 16% -> navy | T -> navy | mostly |

Wrong regions: every joint (shoulder, elbow, wrist, waist, hip, knee, ankle) is on STEEL (fixed grey, channel 8), but the sprite paints
joint balls with range 0-15 = the tertiary colour = GOLD on Raven (the sprite 'P' mask). They must move to channel P (R, 0-15), not STEEL;
heel spurs are already P. Everything else is on the right channel. Channel mismatch per view (`har_chan_metric.py jaguar`):
view 0 7.5%, view 3 7.8%, view 5 4.6%, view 10 3.4% (mean 5.8%, IoU 0.85); the metric ignores STEEL parts (they count as fixed pixels).

## Owner colour pass: neck = joint colour, logo = eye colour

Owner (hangar screenshot): "the NECK colour should be the JOINT colour; the LOGO colour should be the colour of the EYES".
- `neck_joint` moved T -> **P** (same channel as every joint ball/drum). Sprite (views 0/3/5/10): neck pixels are 59% range 32-47 (body) and 40% range 0-15 (joint), so this is an owner override of the sprite's majority.
- `emblem` (chest logo) moved S -> **W** (fixed white, vertex colour 1,1,1), the channel of the eye slits. Sprite: the logo is 73% range 16-31 (secondary), the eyes are painted body-range (32-47); again an owner override. The almond cutouts inside the logo stay T (they show body colour, as in the sprite).
- Geometry unchanged (connectivity audit: floating/restgap/badstates/worst 5/5/28/1.43, same as before). Colour audit (`har_colour_audit.py`, default and Raven palettes): neck `T(32-47)` -> `P(0-15)`, emblem `S(16-31)` -> `W`.
- Tests: `tests/unit/test_jaguar_paint_channels.gd`.

## Connectivity pass (owner: joints looked disconnected)
Audit (`har_connectivity.py --hars jaguar`) before -> after: floating groups 5 -> 0, rest gaps/weak joints 11 -> 0, posed bad states 28 -> 0, worst posed gap 1.43 -> 0.18 px, rest components 6 -> 1. Turntable IoU views 0/3/5/10 = .84/.81/.89/.84 before and after (mean .811).
- Joint pieces are stretched INTO their neighbours after the blueprint fit (`_ext` in jaguar_parts.py; buried, no silhouette change): hip drum up into the abdomen (+2.4) and down into the thigh (+2.4), waist drum up into the chest (+2.0), shoulder ball 2.6 px into the chest, elbow drum +2.6 into the upper arm / +1.6 into the forearm, wrist ball +3.0 into the forearm, knee ball +2.0 into the thigh, ankle ball +2.6 into the shin (closes the m42/f1 shin>foot 1.43 px posed gap).
- New buried part `neck_pin` (channel P, bone neck, z 40.1-47.9): core from the chest top through the neck drum into the helmet (neck>head was 0.66 px, 1.15 px posed in m48). neck=P and logo=W untouched.
- Known: the upperarm slab and chest slab (islands) can separate 1.2-1.55 px in m41/m42 punch frames; the shoulder ball still overlaps the chest, so the joint gap is 0.
- Test: `tests/unit/test_jaguar_connectivity.gd`.

## Clipping fix: round joints restored, buried connectors (supersedes the `_ext` stretch above)
Owner review of 3414382: a pin poked out of the elbow ring / forearm cone, a red cylinder showed through the wrist ball, and joint balls ("TONDO DEVE ESSERE") were stretched into capsules/blocks. Cause: `_ext` moved vertices of the visible joint pieces.
- `_ext` no longer runs in the default build (only `JAG_MODE=ext` rebuilds 3414382 for comparison, `JAG_MODE=old` the state before it). Hip/waist drums, shoulder ball, elbow ring, wrist ball, knee/ankle balls are vertex-identical to the pre-3414382 shapes (`har_clip_check.py --check`: `joints_identical True`).
- Connectivity now comes from 16 separate connector cylinders (`CONNECTORS` in jaguar_parts.py, solved by `har_clip_check.py --solve`): each sits on the HOST bone (the neighbour: abdomen, thigh, chest, upper arm, forearm, shin) and runs from inside the host to inside the joint piece. Every vertex is >= 0.6 px below the surface of host/joint (min measured 0.63), radius <= host/joint half-width - 0.6 (`data/hars/jaguar/connector_margins.json`, unit test). `neck_pin` (P) stays.
- Limits: elbow/wrist/shoulder/hip>abdomen have a real 0.5-0.9 px rest gap between joint piece and neighbour, so the pin crosses the gap there (red P pin, radius 0.35-1.2, visible at 8x as a stub 0.5-0.9 px long). A hip drum is only 2.2 px thick, so its overlap tops out at ~1.1 px (>= the audit's 1.0 weak threshold, < 1.5).
- Audit (`har_connectivity.py --hars jaguar`): before 3414382 floating 5 / rest gaps+weak 11 / posed bad 28; now floating 0, rest gaps 0, weak joints 0, posed bad states 0, worst posed gap 0.21 px.
- Clip check (`har_clip_check.py --pixels <old mech8> <new mech8>`, 20 mechlab views at 8x vs the pre-3414382 render): 3414382 = 21272 differing px, fixed = 1397 px (the gap pins).
- Review image: ~/.hermes/cache/scratch/review/jaguar_clip_fix.png. Tests: `tests/unit/test_jaguar_connectivity.gd`.

## Neighbours reach the joints (no visible connector pins)
The four rest gaps (elbow 0.50, wrist 0.52, shoulder 0.88, hip>abdomen 0.86 px) showed the buried connector as a 0.5-0.9 px red stub. The joint pieces are untouched (`joints_identical True`); the NEIGHBOUR ends now reach them:
- upper arm end -32.52 -> -34.00 and forearm end -52.00 -> -53.52 (`REACH_END` in jaguar_parts.py; only the 8 end-ring vertices move, 1.48/1.52 px): gap 0, overlap with the elbow ring 1.00 px, with the wrist ball 1.02 px.
- chest side (shoulder) and abdomen bottom (hip) cannot move as a slab (it would widen the torso / the abdomen has two drums), so `REACH` adds armour-coloured collar cones on the host bone (`reach_shoulder_chest_*`, `reach_hip_abdomen_*`): start >= 0.6 px inside the host, tip >= 0.6 px inside the joint piece. Overlap: shoulder 1.10 px, hip 1.12 px (a hip drum is 2.2 px thick: 1.5 would put the tip at the drum's bottom, 1.1 is the practical limit with 0.6 px margin).
- `har_clip_check.py --check` now also verifies gap 0 / overlap per joint and that every connector is buried in joint + host + collar (min depth 0.63 px).
- Audit: floating 0, rest gaps 0, weak joints 0, posed bad 0 (worst 0.18 px); turntable IoU views 0/3/5/10 unchanged (0.84/0.81/0.89/0.84).
- `--pixels` vs the pre-3414382 render: 1397 -> 70627 differing px. The target < 200 is not reachable by definition: closing a gap changes the pixels of the gap, and a 1 px overlap hides part of the 2.8 px wrist ball / 3.2 px elbow ring behind the neighbour. The pins are gone; the visible ring/ball are smaller, not reshaped. `JAG_NOREACH=1` rebuilds the previous state for comparison.
- Review image: ~/.hermes/cache/scratch/review/jaguar_pins.png.

## Elbow ring lowered (owner: "abbassa leggermente")
The red elbow ring hugged the top of the forearm cone. Sprite view 0 (turntable f00.json): ring rows 14-16 (centre 15.0), forearm 13-18 (15.5), upper-arm end ~15.9, so the ring was 0.55-0.9 px high in the model (ring z 38.8 = Z_SHO, forearm start centre 38.3, upper-arm end ~37.9). `ELB_DZ = 0.9`: the elbow drum and its two connectors (z 38.823 -> 37.923) moved down; radius, length and the neighbours' end rings are unchanged. Wrist NOT changed: the ball already sits 0.9 below Z_SHO (forearm end centre 15.75, sprite wrist 16.0). Checks: `har_clip_check.py --check` min depth 0.70 (elbow), overlaps 1.00, `joints_identical True` (the baseline JAG_MODE=old uses the same elbow position, so connector_margins.json is unchanged); connectivity floating 0 / rest gaps 0 / bad 0; turntable IoU views 0/3/5/10 61b7170 -> lowered: 0.8819->0.8824, 0.8616->0.8616, 0.8856->0.8856, 0.8513->0.8532.


## Pose continuity pilot (parent-relative jumps, falls)
Tools: `tools/blender/pose_continuity.py jaguar [--vs-bak]` (played order from the AF animation strings, cyclic 10/11 wrap; per-bone max
parent-relative rotation between consecutive played frames, before = `poses.json.bak`) and `tools/blender/pose_continuity_refit.py`
(refit selected frames with the normal silhouette fit + a continuity penalty vs both played neighbours; `--mode fall --tumble` adds
lying-body starts, `--mode gain --roll` frees spine/chest curl).
- Step 1 result (honest): the representation/twist freedom does NOT help. q vs -q is already ignored by the jump metric (|w|) and a twist
  about the bone axis that keeps every proxy point within 0.05 px was found for 0 bone-frames: the 160-180 deg jumps are real rotation differences
  between independently fitted frames (silhouette depth ambiguity), not representation flips. Fix = continuity-regularised refit
  (accept per frame if max jump drops >5 deg with IoU loss <= 0.03, or IoU +0.02). Moves 21 and 24 got worse and were restored from the .bak.
- Frame durations: hit (9) plays 16 sprites of 1 tick each; throw2 (22) starts at sprite 4 (frames 0-3 are not played); jump (1) frames last 10-120 ticks,
  so the 50 ms blend covers its jumps; 1-tick jumps over 100 deg in the other moves remain (marked unresolved, not 'real': sprites are also fast there).
- Falls: m9 frames 6-15 and m22 f4 refit from lying starts (pelvis rolled +-60..120 deg): accepted 16 frames only where IoU rose; m9 mean fit IoU
  0.629 -> 0.652, m22 0.643 -> 0.649 (fit-mask IoU, not the video IoU). Video: lying frames now lie (review image). m22 f0 sink: the played
  tick-0 frame is sprite 4; unchanged floor mapping (no pose offset change), not re-verified in the video.
- Jump curl / walk: accepted 3 of 13 (m1 f5, m10 f0, f3); m1 mean fit IoU 0.693 -> 0.695, walk 0.713 -> 0.729; jump torso still idle-like, stride not longer.
- Sub-frame keys: not added (poses.json has one pose per (anim, sprite); HarView3D only blends 50 ms between them).
- Video IoU mean before -> after (jaguar, ANIM_VIDEO.md commands): hit 0.415 -> 0.398, jump 0.692 -> 0.688, kick 0.649 -> 0.639, walk_fwd 0.663 -> 0.660,
  idle 0.715 -> 0.724, throw2 0.521 -> 0.505. Silhouette IoU did not improve (the penalty trades it for continuity); judge by eye.
- Audit: har_connectivity floating 0 / rest gaps 0 / posed bad 0; unit tests 373, 0 failures.

Max parent-relative jump per move (deg), before -> after (worst bone):

| move | before | after |
|---|---|---|
| 1 | 179 | 171 |
| 2 | 178 | 103 |
| 3 | 107 | 50 |
| 7 | 180 | 60 |
| 8 | 13 | 13 |
| 9 | 172 | 142 |
| 10 | 94 | 64 |
| 11 | 158 | 98 |
| 12 | 16 | 16 |
| 13 | 131 | 93 |
| 14 | 90 | 90 |
| 15 | 149 | 96 |
| 16 | 149 | 118 |
| 17 | 149 | 118 |
| 18 | 133 | 74 |
| 19 | 133 | 74 |
| 20 | 110 | 72 |
| 21 | 156 | 156 |
| 22 | 173 | 114 |
| 23 | 39 | 39 |
| 24 | 155 | 155 |
| 25 | 179 | 179 |
| 26 | 179 | 137 |
| 27 | 158 | 109 |
| 28 | 179 | 105 |
| 30 | 148 | 101 |
| 32 | 140 | 140 |
| 33 | 180 | 136 |
| 37 | 38 | 38 |
| 39 | 165 | 123 |
| 41 | 168 | 153 |
| 42 | 100 | 53 |
| 43 | 170 | 51 |
| 44 | 76 | 76 |
| 48 | 109 | 80 |
| 49 | 166 | 77 |
| 55 | 162 | 99 |
| 56 | 22 | 22 |
| 57 | 162 | 99 |


## Sequence fit (pilot: moves 9 hit, 1 jump, 10 walk, 41 kick)

`tools/blender/fit_pose_sequence.py jaguar --moves 9,1,10,41 --lams ... [--apply 9:2e-4,1:1e-4,10:4e-4,41:2e-4]`.
The per-frame fit (fit_pose_library_3d.py) and the neighbour penalty (pose_continuity_refit.py) leave rotation snaps because many
skeletons share a silhouette. The sequence fit solves a move as a whole, in played order (walk wraps):
1. candidates per frame (stored pose, every other frame's pose, one limb chain from another frame's pose, near/far limb swaps plain and
   mirrored; offset re-aligned; best 40 by the fitter's score = IoU - depth penalty, same mask/projection);
2. Viterbi on `W*t*(1-score) + lam*sum_bones(d + d^2/90)` (d = parent-relative rotation, deg; `t` = time-on-screen weight 0.5..4 so a
   240-tick hold is not sacrificed; quadratic term spreads a snap over several ticks; extra cost beyond 60 deg/bone/tick of the sprite duration,
   waived for 1-tick sprites whose silhouette changes abruptly, IoU < 0.6);
3. Gauss-Seidel refinement (2 rounds, hill climb on all bone angles, limb/bone copy or midpoint of the played neighbours so hidden
   limbs follow their neighbours), then a second candidate/Viterbi/refine pass seeded by the result.
Trade-off sweep (mean IoU of the move's sprites, max parent-relative jump over played transitions; chosen row per move in bold in the commit: 9:2e-4, 1:1e-4, 10:4e-4, 41:2e-4):

| move | lam | mean IoU | max jump deg |
|---|---|---|---|
| 9 hit | 0.0001 | 0.695 -> 0.720 | 142 -> 141 |
| 9 hit | 0.0004 | 0.695 -> 0.701 | 142 -> 144 |
| 9 hit | 0.0002 | 0.695 -> 0.714 | 142 -> 128 |
| 9 hit | 0.0008 | 0.695 -> 0.688 | 142 -> 128 |
| 1 jump | 0.0004 | 0.695 -> 0.660 | 171 -> 78 |
| 1 jump | 0.0001 | 0.695 -> 0.719 | 171 -> 101 |
| 1 jump | 0.0008 | 0.695 -> 0.531 | 171 -> 18 |
| 1 jump | 0.0002 | 0.695 -> 0.690 | 171 -> 104 |
| 10 walk | 0.0001 | 0.729 -> 0.757 | 64 -> 31 |
| 10 walk | 0.0002 | 0.729 -> 0.748 | 64 -> 51 |
| 10 walk | 0.0004 | 0.729 -> 0.728 | 64 -> 19 |
| 10 walk | 0.0008 | 0.729 -> 0.724 | 64 -> 18 |
| 41 kick | 0.0001 | 0.688 -> 0.707 | 153 -> 54 |
| 41 kick | 0.0008 | 0.688 -> 0.608 | 153 -> 18 |
| 41 kick | 0.0002 | 0.688 -> 0.693 | 153 -> 51 |
| 41 kick | 0.0004 | 0.688 -> 0.617 | 153 -> 21 |

Higher lam (>= 1e-3) collapses walk/kick to near-identical poses (jump 1-5 deg, IoU -0.1): not usable.

Result (video tool, per tick, `har_anim_video.py`): mean IoU before -> after: hit 0.398 -> 0.397, jump 0.662 -> 0.680, walk 0.673 -> 0.683,
kick 0.600 -> 0.630. Max jump: walk 64 -> 19, kick 153 -> 51 (target < 70 met); jump 171 -> 101 and hit 142 -> 128 (target NOT met).
Per-tick motion of the silhouette extremes (head = top, foot = bottom, hand = rightmost / leftmost point; logical px, measured from the
rendered panels, not true joint landmarks) vs the sprite's: walk head 0.89 (sprite) vs 3.90 -> 1.60 (model before -> after), walk foot
2.08 vs 4.98 -> 3.00, kick foot 1.93 vs 9.54 -> 2.75 (correlation with the sprite's motion 0.43 -> 0.95); hit and jump are unchanged (the model
moves differently from the sprite there, correlation 0.1-0.6 before and after).
Honest limits: hit (9): the sprite is turned away from the camera in the first half while the model faces front; 1-tick sprites really
change a lot between ticks (shin 47 -> -102 deg between sprites 5 and 6), closing it costs ~0.1 IoU per frame, so a 128 deg snap remains
(5->6 shin_l, 14->15 pelvis). Jump (1): the tumble frames still snap (101 deg). The walk model strides less than the sprite. The silhouette
is weak evidence for hidden limbs: smoothness there is chosen by the DP, not measured. Other moves/HARs are untouched.


## Idle smoothing and front kick (sequence fit, second pass)

Which move is which (AF move table, `match_move_prefix` takes the first `K...` move whose input suffix matches; forward+kick has no `K6`, so it plays plain `K`):
**41 `K` = the front kick (maigeri)**, plain kick and forward+kick; **24 `K4` (back+kick) = the spinning/back kick**; 19 `K2`, 33 `K1`, 18 `K3` low/crouch kicks; 43 `K` jump kick.

**Idle (move 11)**: the sprite is a ping-pong 0-1-2-3-4-3-2-1-0 breathing loop (2 ticks per frame). Poses were independent fits (98 deg jump).
`fit_pose_sequence.py jaguar --moves 11 --apply 11:4e-4` (cyclic): mean IoU 0.738 -> 0.761, max parent-relative jump 98 -> 9 deg (lam sweep:
1e-4 .781/48, 2e-4 .765/15, 4e-4 .761/9, 1e-3 .717/4, >=3e-3 .680/1). In-game path checked (`har_view_3d.gd update`): key `anim:sprite`, blend restarts
only when the sprite changes (every 2 ticks), blends from the current globals, no jitter source; the spastic look was the poses.
Per-tick silhouette motion of the animated video (logical px, mean/max over ticks, loop seam skipped):

| | sprite | model before | model after |
|---|---|---|---|
| head top | 0.55 / 2.0 | 1.75 / 6.0 | 0.15 / 0.67 |
| forward extreme (x max) | 1.45 / 4.0 | 0.97 / 3.3 | 1.27 / 3.3 |
| centroid y | 0.32 / 0.99 | 0.78 / 2.61 | 0.11 / 0.40 |
Model idle video IoU mean 0.715 -> 0.762 (min 0.585 -> 0.707). The model is now calmer than the sprite (0.15 vs 0.55 px head), no longer 3x busier.

**Front kick (41)**: before, sprite 3 (full extension) had the foot 38 px short (the model leg hung bent, torso falling backward at sprite 2). New options of
`fit_pose_sequence.py --knee 1`: knee hyperextension / over-fold penalty (flexion measured in the model's sagittal plane, +X front), penalty when the most
forward silhouette point differs from the sprite's by > 2 px, and a grid of in-plane thigh/shin candidates for each leg (no stored frame had an extended leg).
`--moves 41 --apply 41:1e-4 --knee 1`: IoU 0.693 -> 0.696, tip within 2 px on all four sprites, knees 0..15 deg flexion. The fit also changed the chamber
sprites 0 and 1 (knee up) to a leg hanging down, visibly worse, so those two keep their old poses (hybrid). Video: IoU mean 0.615 -> 0.609 (min 0.374 -> 0.481),
largest model change per tick 0.564 -> 0.403 (sprite 0.499), forward-extent correlation sprite/model 0.79 -> 0.87, head-top correlation -0.23 -> 0.85.
Not fully there: during the extension the torso turns side-on / leans back, the foot is lower than the sprite's hip-height kick. Move 24 (back kick) was fitted
the same way (IoU .645 -> .681, jump 155 -> 88) but looked no better in the video, so its poses are unchanged; move 19 got worse (IoU -0.06): unchanged.
Audit: `har_connectivity.py --hars jaguar` 0/0/0 (worst gap 0.21 px), unit tests 373, 0 failures.

## Arms thinned (owner: "the arms should be thinner, check the sprites")
Measured against the native turntable (front view 0 / back view 10, per-column z thickness over the forearm, rows 8-26):
sprite forearm 5-6 px, model 6-7 px (ratio 1.15-1.2, flagged > 1.10); upper arm and fist ratio ~1.0 (not touched).
The forearm was also 7.6 px deep (x) at the elbow vs a 3.2 px elbow ring, and 6.4 px at the wrist: the side-on
"thick blue block" of the in-game punch. The sprites only constrain depth through the silhouette, so depth follows the
height (about 6.4 / 5.2 px, corner radius 1.6 / 1.3).

| Part | Sprite z (px) | Model before | Model after | Ratio before -> after |
|---|---|---|---|---|
| Upper arm (elbow end) | 4.8 | 4.8 | 4.8 | 1.0 (unchanged) |
| Forearm, elbow end | 5-6 | 6.3 (z 5.9 rendered 6-7) | 5.3 | 1.17 -> ~1.0 |
| Forearm, wrist end | 5 | 4.5 | 4.4 | ~1.0 |
| Forearm depth x, elbow / wrist | n/a | 7.6 / 6.4 | 6.4 / 5.2 | 0.84 / 0.81 |
| Fist / claws | 5-6 | | unchanged | ~1.0 |

Forearm lower edge stays on the sprite row (an earlier try thinning from the middle lifted the arm 0.8 px and cost IoU).
Same-scale turntable IoU (arm band rows 8-26) views 0/3/5/10: 0.875/0.791/0.914/0.860 -> 0.884/0.801/0.914/0.884.
Connectivity (jaguar): 0 floating, 0 rest gaps, 0 bad posed states. Unit suite: 380 tests, 0 failures.
Bones, names, pivots, channels unchanged. Review: `~/.hermes/cache/scratch/review/jaguar_arms_m42.png` (move 42, before | after).
