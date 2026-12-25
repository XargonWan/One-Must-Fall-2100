# Gargoyle: rebuilt to match the sprites (owner: "mostly garbage, redo like the Jaguar")

Reference: native MECHLAB turntable (anim 23, `reference/local/turntable/gargoyle`) = shape authority; HD
remaster (local only) read for detail. Parts: `tools/blender/hars/gargoyle_parts.py` (new clean build, replaces
the old visual-hull model in main), hook `gargoyle_sculpt.py` (sculpt_clean writer, hull only for scale).

Projection used for measuring (exact `sculpt_hull.project`, camera 15 deg down):
front row = 60 - z cos15 + x sin15, back row = 60 - z cos15 - x sin15, side row = 60 - z cos15 + y sin15.
The wings sweep far back, so they sit ~10 rows higher in the front view than in the back view: every wing
point is solved from its front + back rows (x from the difference, z from the mean), y from the columns.

Acceptance sheet per view (orig colourised with the default scheme | model recoloured the same way | 50% blend |
channel diff): `~/.hermes/cache/scratch/gargoyle_final_sheet.png` (local, contains original art).
Same-scale silhouette IoU / channel agreement: f00 0.72/0.66, f03 0.70/0.65, f05 0.78/0.63, f10 0.73/0.66,
f15 0.71/0.63. IoU is a guide only; the wings' thin ribs and membranes keep it lower than on solid HARs.

Default scheme: T = blue, P = gold (wing membranes, head side panel), S = red.

| View | Feature (sprite) | Model part | Matches by eye |
|---|---|---|---|
| side | long blue hood pointing forward (side cols 0-20, rows 11-21) | `head` (loft along x, elliptic rings) | yes |
| side/front | red beak/jaw under the hood front; from the front: red flanks either side of a blue ridge | `beak` | yes |
| side | thin red crest blade along the top, running down the back of the head | `crest` | yes |
| side | gold panel on the side of the head | `cheek` | mostly (a little small) |
| back | head blue from behind (no red rim) | (no rim part) | yes |
| front | narrow blue chest tapering to a thin waist | `neck`, `chest`, `abdomen` | mostly: chest still ~1-2 px wide at rows 25-30 |
| front/side | red ribbed grille under each arm (diagonal slats) | `grille` (red) + `slat0-5` (blue, thin flush plates = painted-style gill ribs) | yes (6 fine slats like the sprite) |
| front | thin straight blue arm rods, red disc at the elbow and near the shoulder | `upperarm`, `forearm`, `elbow`, `sho_disc` | yes |
| front/back | red C-shaped pincers (the red bits beside the wing tips in the back view are these, not wing claws) | `pincer` | yes |
| all | bat wings rooted on the back, up-out and swept back, gold membranes on blue spars | `membrane_out/mid/in` (3 sectors), `spar0/1`, `edge*`, `finger_a/b/c`, `rib0-6`, `root` | mostly: membrane reaches the frame edge, trailing edge SCALLOPED with three finger tips (back cols ~110/90/75) and two notches; 7 thin ribs fan across the gold. The front view wants the outer edge ~4 px further in than the back view (turntable perspective): outer edge set between the two |
| front/side | red curved claw on the top wing joint | `top_claw*` | yes |
| front | red 'thumb' horn rising from the wing root past the head | `thumb*` | yes |
| front | thin legs in an A stance | `hip`, `thigh`, `knee`, `shin` | yes |
| front | red discs either side of each knee | `knee_out`, `knee_in` | yes |
| front/side | feet = red talons fanned forward/sideways + heel spur (front: crescent with hooks) | `talon*`, `spur*`, `ankle` | mostly: from the front the sprite reads as a solid crescent, ours as three separate talons |

Still different (honest list): the sprite membranes are mostly blue with gold patches between many 1-px ribs, ours gold with 7 ribs; outer wing edge is a front/back compromise (green in f00 diff, red in f10); feet less crescent-like from
the front; chest slightly wide.
