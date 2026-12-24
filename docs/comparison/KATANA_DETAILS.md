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
| Upper arm | ribbed blue rings | plain loft | FIXED: 4 armour rings |
| Horns | thick crescent horns, curling tips | flat V crown | OPEN (silhouette already matches; curl not modelled) |
| Forearm | red cone tapering to the sword mount | straight box | OPEN |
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
| Ribbed blue upper arms | upperarm + arm_rib0-3 (T) | yes |
| Cream forearm cones, blue hand guard, cream hilt | forearm, hand, hilt | yes |
| Swords: vertical cream lozenges, upper tip row 0, lower tip leaning in to row 42 | blade (S) | front yes; 54-deg view the blades sit ~2 px off |

Channel mismatch per view (P S T %), before -> after: f00 34/21/10 -> 15/8/15, f03 42/20/18 -> 31/11/21,
f05 58/20/25 -> 45/19/24, f10 79/22/22 -> 36/13/6, f15 59/22/23 -> 45/20/23. Silhouette sprite-only/model-only
f00 5%/10%, f10 6%/11%. The side views stay highest because arm, sword and body overlap there and the 1-px paint
borders differ.
In game: 0 sprite fallbacks in 2 CPU matches, pose strips clean, melee HAR page clean for both colour schemes.
