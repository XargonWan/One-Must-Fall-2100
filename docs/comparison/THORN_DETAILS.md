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

## Head = blue helmet shell with the red head and eyes inside (owner correction v3, replaces the cheek-guard text)

Owner: imagine a KNIGHT'S HELMET; the red part is the HEAD UNDERNEATH; the eyes are attached to the red part.
8x nearest crops of sprite turntable views 0/3/5/8/10/15 (local sheet `thorn_head_sprite8x.png`). Measurements (native px, front view):
- Blue shell: dome, rows 0-2 = 9/14/18 cols, straight sides rows 3-10 about 19 cols front, 13 deep (side). Back view (10, 15): plain blue dome, no opening.
- Opening: a vertical keyhole slot at the front. Red shows as a small patch at the top between the eyes (rows 2-3, ~5 cols), then
  the two cream eyes (rows 3-7, each ~6 cols, spanning ~14 cols, overlapping the blue rim), then a red stem under them,
  rows 8-10, ~6 cols wide (wider than the 2-col red between the eyes), ending at the chin line.
- The red is recessed behind the rim; the eyes sit on the red piece and stand proud (in side view 5 only a cream sliver in front of the shell is seen, in the 3/4 view the eyes project past the front edge with a thin red line next to them).
- No cheek plates, no brow band, no nasal bar.
Model: `head` = C-ring loft (outer + inner arc, open at the front, slot half-width per ring 0 at the crown, 4.4 behind the eyes, 2.5-3.3 at the stem; wall 0.9 px), `mouth` (name kept for CARRIER/paint P) = red inner head, a lofted ellipsoid recessed ~0.6 px behind the rim and wider than the slot, `eye` = cream spheres r 2.7 attached to it. Cheek/brow removed. Bones unchanged.
Remaining differences: the stem reads narrower/pointier than the sprite's 6 cols; the red in the in-game unlit renders is darker than the sprite red (shading); the sheet's head crops are bbox-scaled, not a true same-scale overlay.

## Head v4 (owner: top must be closed, red lower part straighter)
- Slot half-width is now 0 from the eye line (row ~3) up: the dome is closed over the eyes and crown (v3 left it open to row ~0.7).
- Red inner head: stem half-width constant ~3.2 px (6.4 cols) from the chin up to the eyes instead of tapering 2.5-3.3; widens to ~5 only behind the eyes (hidden by the rim). Eyes stay on the red piece.
- Checked on MECHLAB model renders (front/3-4/side, 5x crops) by eye. NOT done: true 8x sprite|model|blend crops of each view, in-game screenshot.

## Pose lint (tools/blender/thorn_pose_lint.py) and idle limb-through-face fix

Bug seen in game (training, wide crouch): a clawed limb crosses the torso into the face. Cause: **move 11 (idle) frames 0-4**: the fit swapped limb roles, the left LEG (foot_l, rolled 144-179 deg against the shin) was folded up to chest/head height to cover the sprite's belly arm, while the left ARM stood on the ground in place of the leg. Fixed with IK (`thorn_kick_overrides.py`, targets `11:0`..`11:4` in `thorn_kick_targets.json`, new `level_foot` flag levels the foot): legs planted, back arm raised, belly arm hanging forward; lint reports 0 violations for move 11 afterwards, in-game strip viewed.

Lint (head sphere / torso capsule penetration by forearm, hand, shin, foot points, wrist/ankle roll > 75 deg; moves 12, 14, 56 ignored). Before: 187 violating (move, frame); after: 182 violating (move, frame); worst: m13f14, m13f12, m13f13, m13f24, m7f0, m13f15, m7f1, m13f22

Moves with violations before: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 16, 17, 18, 19, 20, 24, 29, 30, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 48, 49, 50, 55, 57]. Moves with violations after: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 13, 15, 16, 17, 18, 19, 20, 24, 29, 30, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 48, 49, 50, 55, 57]. Full per-frame list: run the tool. NOT fixed: all frames other than m11 f0-4 (mostly foot roll from the same limb-role confusion; worst m13, m7, m44, m43, m49).

Owner bugs 3-5 (chest ornament decal, knee/joint overlaps, foot ground contact) are NOT done yet.

## Ground contact per frame (tools/blender/fit_thorn_ground.py)
Measured with `tools/dev/pose_ground.gd --har=thorn` (lowest opaque model row in the game camera) against the sprite's lowest row (y+h, AF har 2). Before: wide-stance idle m11 f0-4 sat 1-4.5 px BELOW the sprite floor (claws dug under the floor line, the other foot looked off); other frames up to 12 px off. All 200 frames within +-12 px shifted vertically (all bones' y offset) and re-measured: residual 0.00 px on almost every move, max 0.25 px (m15-17, 23, 24, 41-43, 55, 57), m1 up to 2 px (4 frames). Frames beyond +-12 px (airborne/tumbling/flipped: m7, 9, 12, 14, 34, 36, 37, 39, 41, 50, 56; ~60 frames) are NOT touched.
NOT done: the measurement is the lowest point of the whole model, not per foot; the idle per-foot height difference (left vs right, >2 px in the sprite) was not measured nor IK-adjusted. In-game wide-stance idle viewed before/after: both claws now at the floor edge, the left claws no longer below it.

## Kick limb stretch (m41/m42)
`"stretch": true` on the kick-leg targets (thorn_kick_overrides.py). IoU old -> new: m41 f2 0.639 -> 0.638 (reach already enough, no scale), m41 f3 0.428 -> 0.454
(thigh/shin_l x1.175, foot closer to the sprite foot; kept, only frame changed in poses.json). m42 f0/f2: legs+arms read targets applied with stretch
scored 0.494 -> 0.444 and 0.553 -> 0.424 (limb roles still ambiguous), so they stay on the solver frames; m42 f1/f3 have no targets (0.505, 0.513 unchanged).

## Head v5: helmet opening follows the eye circumference (owner: "eyes clip through the helmet edges")
Measured before: the straight keyhole slot (half-width 4.4) ended in the middle of each lens (lens y 1.05..6.45), so the rim cut through both lenses in front and 3/4 views (11 of 144 lens vertices inside the shell wall) and the lens tip stood 1.3 px proud of the shell, poking past it in the side view. Only Thorn has this helmet-with-eyes construction; no other HAR was changed.
- `head` rings: the slot half-width now traces a circle of radius 3.1 px (lens r 2.7 + 0.4 margin) concentric with each lens (15-degree ring steps, outer and inner arc end at the same |y| so the edge is the same circle on both wall surfaces); below the eyes a plain slot (red stem), above them the dome is closed. Ring vertices sit on a fixed angle grid so the quick width change does not shear the dome.
- `eye_r/_l`: round lens (radius 2.7, depth 0.45 r), front 0.1 px behind the shell surface, attached to the red head; the helmet has a plain circular opening of radius 3.9 (lens + 1.2 px margin) around each lens, no bezel/ring/lip (owner: glasses look).
- Measured (point-to-triangle script over the parts): 0 of 144 lens vertices inside the shell, min lens-to-shell distance 0.85 px (needs >= 0.7). Checked by eye: front, 3/4, side, back at 8x, in-game training and pose strips in two colour schemes. Review image: thorn_eyes2.png.
- Remaining: the red between the eyes at the crown is a small notch above the lens centres (sprite shows a red patch there too).

## Helmet opening, minimal (owner: 77d66c2 'exaggerated, a few pixels were enough')
Opening radius is now `THORN_RH` (default 3.1) for lens radius 2.7: only ~0.4 px of shell margin, so the helmet hugs each eye like the sprite. No bezel, no extra parts; shallow lens dome (0.45 r), front 0.1 px behind the shell surface.
Variants rendered at 8x (front + 3/4), measured lens-to-shell distance (BVH, eye islands vs shell, 0 vertices inside the wall): r=3.1 min 0.37 px, r=3.3 min 0.57 px, r=3.5 min 0.76 px. All clear (>= 0.25); smallest chosen (3.1), checked by eye in the 8x views, in the training fight and the idle strip in two colour schemes. Measure script: build, then BVH on the `thorn_head` islands (eyes = islands < 0.4 m extent).

- Helmet bridge between the eyes (owner: "between the two eyes it is TOO OPEN"): the C-shell slot spanned |y| < outer hole edge, so the two holes merged into one keyhole. Sprite (MECHLAB view 0, rows 3-7): the two cream eye clusters (cols 68-79) are separated by only 2 px of red at rows 4 and 7 (0 px where the cream touches at row 5); rows 0-2 are closed blue crown, the red stem under the eyes is 4-6 px (rows 8-10). Fix in `thorn_parts.py`: new closed `bridge` strip (|y| < |ey| - sqrt(RH^2 - dz^2)) fills the inner half of the slot, so the shell keeps two separate round holes (RH 3.1, unchanged) with a solid 1.3 px bridge at lens height, the crown is closed, and the stem slot below the eyes is only 2.1 px half-width (4.2 px, sprite 4-6). No bezel, no extra visible parts. Measured: 0 of 144 lens vertices in the shell walls, min lens-to-shell distance 0.37 px (needs >= 0.25). Checked front/3-4/side at 8x and in-game idle in two colour schemes. Review image: thorn_eyes4.png.

## Helmet status (note)
The helmet was reverted to the d7511c0 open-eyes version (b99b5c8). The "bridge between the eyes" text of fdf732a above no longer applies.

## Chest is ONE solid block under the emblem (owner: "inner body shell still perforated")
Seen at 8x (front, 3/4, side, back, flat-shaded mechlab render): the shell (`chest_shell`) was narrower than the struts' outer edge, so a diagonal slit of ~1-2 px ran on each side of the V between V plate/shell and strut (front), a light see-through sliver along the V's lower edge (3/4), and the back view showed a dark hollow triangle under the yoke between the X-shaped struts (side: ~2 px dark notch below the yoke). Waist/yoke joints were closed.
Fix (`thorn_parts.py`): new `chest_core` (T, chest bone), a closed loft whose outer edge follows the struts' outer edge (half-width 19.5 / 12.5 / 8.5 / 6.5 px at rows 22 / 28 / 33 / 36.5), front below the shell/V, back at the shell back; it overlaps the yoke (rows 16-21), the shell and the waist (rows 33-37) by >= 3 px. The thin V plate (0.9 px above the shell, cd185bf) and rib spikes stay on top. Bones unchanged, watertight, outward normals.
Connectivity (thorn, `har_connectivity.py --hars thorn`, no crash): spine>chest overlap 2.38 -> 3.07 px, 0 bad posed states, worst posed gap 0.07 px. Still open (pre-existing, not chest): two floating shin islands (0.74 px gap), chest>head overlap 1.0 px. The audit measures part contacts, not slits: the slits were verified by eye. Review image: thorn_chest_solid.png.
