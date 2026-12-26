# Thorn: HD-reference detail pass

Method as in JAGUAR_DETAILS.md (`hd_detail.py thorn build/thorn/mech out.png 0,3,5,10 --zoom r0,r1`; HD art is
local reference only). Bones unchanged by this pass. Same-scale overlay IoU 0/54/90/180/270: 0.77 / 0.70 / 0.73 / 0.75 / 0.75.

| Part | HD reference | Model before | Status |
|---|---|---|---|
| Eyes | two big round red lenses proud of the face | 3x4 px square slabs | FIXED: octagon lenses r 2.7, proud |
| Head | domed cylinder with a brim | stepped dome | OK (brim OPEN) |
| Chest V, rib spikes, shoulder blades, struts | match | | OK |
| Thin legs + gold knee blocks, claw feet | match | | OK |
| Back | narrow pyramid back with spike rows | broad flat yoke back | OPEN (silhouette matches at 180, shading differs) |

## Fix pass against the ORIGINAL sprites (owner: "very close but needs fixing")

Sheet: `tools/comparison/har_sheet.py thorn build/thorn/mech out.png 0,3,5,10,15` (sprite in channel colours | HD |
model recoloured by its paint channel | 50% blend | channel diff: grey same, red sprite only, green model only,
magenta wrong channel). Rows below are native MECHLAB rows (front f00 unless noted).

Root cause of most offsets: parts were measured with `FT(r)` (edge at depth x = 0), but the 15-deg MECHLAB camera
draws a front edge at depth x `x*tan15` rows LOWER (back edges higher), and the old `thorn_tune.json` silhouette fit
(head/yoke/chest dz -2..-2.5, depth 0.84) had papered over it by moving whole parts. New helper `FTX(r, x)` places an
edge where the camera shows it; the head/yoke/chest_v/waist/claw tunes are dropped (measured numbers rule).

| Feature (sprite) | Model part | Before | Matches by eye |
|---|---|---|---|
| Head: rounded dome, rows 0/1/2 = 9/14/18 cols wide | head loft | flat box, 15 wide, 2 rows low | yes (row 0-1 still ~2 cols wide) |
| Eyes: two cream discs rows 3-7 | eye octagons (S) | 2 rows low | yes |
| Red face strip between the eyes, widening at the chin rows 8-12 | mouth prism (P) | thin, stopped at row 10 | yes |
| Blue yoke rows 11-17, full width 52-96, no top face visible | yoke (thin top ridge) | deep plate, top face showed rows 8-10 | yes |
| Blue V tip under the yoke rows 18-21 | yoke_tip (new) | none (rectangular yoke to row 22) | yes |
| Red chest V from row 18 (corners at the shoulders) to the tip row 33 | chest_v | top rows hidden by the yoke | yes |
| Blue struts framing the V, crossing into the thighs | strut | ok | yes |
| Rib spikes, 4 per side, cream | rib0-3 (S) | doubled by a back row (8 per side through the tilt) | yes (shaded darker than the sprite) |
| Back: yoke to row 21, red band/V below, struts | yoke back ring, strut back faces | box torso T to row 30 | mostly (back V a bit wide) |
| Waist rows 33-35 cols 68-80 | waist | 3 rows low, too deep | yes |
| Shoulders/upper arms red with blue band, horns cream | upperarm, arm_band, horn | | yes (sprite shoulder slopes a little more) |
| Forearms, hands, claws | forearm, hand, finger*, thumb | | yes |
| Thighs, red knee blocks with blue centre, thin shins | thigh, knee, knee_t, shin | | yes |
| Knee spikes front/back (side view rows 52-54) | kspike_f/b (new, S) | none | partly (far-leg spike 2-3 rows high in f05) |
| Feet red wedges, 3 cream claws front + spur | foot, claw0-2, spur | claws hidden under the foot | partly (feet still wider/rounder than the sprite) |

Channel mismatch per view after / before (P S T %): f00 10/12/16 (was 13/19/29), f03 21/32/16, f05 29/46/10,
f10 16/24/13 (was 23/27/11), f15 27/34/10. Side views stay worst: the near arm and horn cover the torso and our
horn/arm paint splits differ from the sprite there.
Bones unchanged, so the traced pose library (poses.json) is kept. In game: 0 sprite fallbacks in 2 CPU matches,
strips m11/10/1/42/41/18/35/4/48 clean, melee HAR page clean for Crystal and Jean-Paul colours.

## Limb swaps (owner report)

Method: every move in data/hars/thorn/poses.json (all frames) rendered with `render_pose3d_batch.py`, contact sheets sprite | 3D | 50% blend, every sheet viewed. The 3/4 yaw makes the model hard to read, so these are candidate frames found by eye (not measured); confirm on a re-trace. No poses were changed.

| move | frame | what is wrong |
|---|---|---|
| 41 (kick) | f2, f3 | The kicking leg is extended horizontally in the sprite; in 3D the extended limb is a short arm-like piece (pink block) while both legs hang down. Kick is driven by an arm. |
| 42 (kick) | f0, f2 | Sprite raises the arms (claws high) with legs planted; 3D shows a leg-like limb bent up/forward instead. |
| 43 (kick) | f2 | Sprite bottom-left leg is bent/planted; 3D raises it horizontally with an arm-sized block. |
| 34 (jump kick/dive) | f2, f3, f4 | Long rear leg stretched down-left in the sprite; 3D shows a short horizontal arm-like limb there with the leg folded under. |
| 39 and 50 (same frames) | f4, f5 | Sprite has two long limbs reaching left (arm + leg); 3D has only one arm reaching, the leg is folded under the body. |
| 48 (victory) | f1, f2 | Sprite stands on both legs with arms raised; 3D lifts a leg off the ground (foot high on one side) while the arm is lower. |
| 15 (jump) | f2, f3 | Sprite raised arms; 3D shows a single vertical limb above the head (reads like a leg/spike) and a leg-like block on the other side. |

Judged OK or too ambiguous to call: moves 1-8, 10-14, 16-20, 23, 24, 29, 30, 32, 33, 35-38, 40, 44, 49, 55-57, and the other frames of 9.

### Limb swap pass (step 2)

Tool: `tools/blender/fit_thorn_limbs.py` re-solves chosen frames with `fit_pose_library_3d.GUARD` (arm tips above the hip line, foot tips below the shoulder line, no crossing); sheets from `tools/comparison/limb_sheet.py` (sprite | old 3D | new 3D | blend). Per frame the better of old/new by rendered silhouette IoU was kept, then judged by eye.

| move:frame | result |
|---|---|
| 43:2 | new kept (IoU 0.60 -> 0.62): bent planted leg and raised arm now read right |
| 34:2, 34:3, 34:4 | new kept (0.50->0.52, 0.51->0.54, 0.49->0.56): rear leg now stretches down-left, arm on top; still only roughly matches |
| 39:4, 39:5, 50:4, 50:5 | new kept (0.47->0.54, 0.54->0.59): leg no longer folded under the body, arm + leg both reach left |
| 48:1, 48:2 | new kept (0.60->0.60, 0.59->0.63): both feet on the ground, arms raised |
| 15:2, 15:3 | new kept (0.54->0.57, 0.49->0.50): single vertical limb above the head gone; still not exact |
| 41:2, 41:3 | hand-authored IK (tools/blender/thorn_kick_overrides.py + thorn_kick_targets.json): the kick leg (thigh_l/shin_l) is solved to the sprite ankle with the model's bone lengths, hip slid up to 20 px toward the sprite hip because the sprite leg (~50 px) is longer than the model leg (~38 px). IoU 0.67->0.64, 0.66->0.68. The arm-like pink block no longer drives the kick; the leg is still shorter than the sprite's. |
| 42:0, 42:2 | STILL WRONG, old poses kept. IK on arms (readings in the targets json under arms_read) scored IoU -0.15, legs-only changed nothing useful; the sprite's limb roles are ambiguous at this size. |

Poses.json: 12 frames changed, same 299 keys (sprite fallbacks unchanged).

Further frames seen on the "judged OK" moves (viewed 1-8, 10, 11, 16-20; 12-14 are tiny effect-like frames, unreadable at this scale): not fixed, possible limb confusion at 16 f3 and f6 and 17 f3 and f6 (sprite raises arms with a long trailing leg; 3D shows folded short limbs), 20 f0 and f4 (arm/leg tangle at the head, ambiguous). Moves 1-8, 10, 11, 18, 19 read fine.

## Head and leg proportions pass (owner: "head malformed, protrusions the original does not have")

Method: 8x nearest crops of the original sprite, HD and our MECHLAB render, front / 3-4 / side, plus 50% blend, all viewed.

Head, original: a smooth BELL helmet, straight cylinder (front rows 3-10 = ~19 cols wide, side ~13 deep) with a rounded dome top
(rows 0-2 narrowing), two round lenses on the front, a thin red strip between them. Ours before: a chamfered box slab with a flat top,
hard corner bevels and a flared base (the bevel corners read as protrusions in the 3-4 and side views), octagon plates for eyes.
Ours had that extra, the original lacks: flat top, four chamfer ridges up the sides, flared lower rim; lacks nothing (the gold
bracket between the HD lenses is HD-only, not in the sprite, not added).
Rebuilt: 24-sided elliptical loft (half width 9, half depth 6, centre x -0.5), dome sections from row 3 to the top, smooth shaded;
eyes = spheres r 2.7 proud 0.8 px (S paint), red face strip kept.

Legs, sprite (px, reading targets in thorn_kick_targets.json): kick m41 f2 thigh 26 + shin 22 (hip->ankle 46-48), f3 thigh 25 + shin ~31
(reading less certain); standing thigh 15-16, shin 19-25 (bent). Model before: thigh bone 12, shin 24 (~38 total). Now: hip ball moved up
into the V tip (Z_HIPL = row 27, Y_HIP 2.0), thigh bone ~24, shin unchanged 24, knee/ankle/foot parts and MECHLAB look unchanged,
upper thigh strut extended up inside the V.
Poses: `tools/blender/thorn_leg_rebase.py <old proxy>` re-expresses all 299 frames (hip follows pelvis, 2-bone IK with the new lengths to the
OLD ankle position, knee on the old knee's side, foot rotation kept); then `thorn_kick_overrides.py` re-solves m41 f2/f3 with slide 4
(was 20: the longer leg reaches without sliding the hip). Test frame IoU old->new: 41:2 .624->.640, 41:3 .639->.621, 11:0 .632->.652,
42:2 .520->.561, 1:2 .636->.638, 18:2 .642->.641.
Still not right: m42 f0/f2 limb roles (unchanged), 41:3 kick leg a little short/low, standing leg frames only IK-rebased, not re-traced from the
sprite (a full leg re-trace as for Chronos was not run).

## Head = knight's helmet (owner correction)

8x crops of sprite f00/f02/f03/f05/f08/f10/f15 + HD (sheet `thorn_helmet_sheet.png`, local only). Sprite measurements (native px):
crown rounded (rows 0-2 = 9/14/18 cols), straight sides rows 3-9 = 17-19 cols (front) / 13 cols (side, 15 at row 7),
rows 9-10 widen by ~1 col per side (cheek guards, 21 cols at row 10) flanking the dark/red nasal bar; two round eyes
rows 3-7 separated by the vertical bar, which widens toward the chin (Spartan/Corinthian look). No flat top, no flared rim, no side ridges.
Model: smooth bell + brow band above the lenses (`brow`), rounded lens-shaped cheek plates on both sides (`cheek`, ~1 px proud),
round proud eyes, red nasal bar (`mouth`, painted P as in the sprite). Bones unchanged.
Ignored HD features (probable AI artifacts / not in sprite): the gold bracket/bar between the lenses (sprite shows a red/dark bar),
the gold collar and rim at the helmet base, the glossy top ring/cap on the crown (seen only in some views).
Remaining differences: sprite lower cheek flare is subtler than a visible 3D plate in 3/4 and side views; side-view paint split (S/P) mismatch stays ~30-45%.
