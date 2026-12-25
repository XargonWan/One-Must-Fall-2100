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

## Joint colour (fixed steel)
- Joint balls (shoulder, elbow, wrist, hip, knee, ankle) and the waist/neck drums use paint channel 8 = STEEL (`sculpt_clean.STEEL`, vertex colour 0.62 grey): `har_recolor.gdshader` draws it light grey (bright half of the metal ramp + fresnel rim) for every colour scheme, like the original/HD grey rings. Before, they took paint channel P (red).
- Verified: melee HAR page (blue scheme) joints grey/white, armour blue, balls touch both limb parts; pose strips idle/walk/punch/kick/cannon show no floating balls; CPU match `--log-3d-fallbacks`: 0 fallbacks. Note: pose_strip uses an empty palette, so it cannot show colour; colour checked on the melee page only (one scheme). Not done: per-joint HD zoom comparison sheets and a P2 mirrored colour check beyond the strip's mirrored row.
