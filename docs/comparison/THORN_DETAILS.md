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
