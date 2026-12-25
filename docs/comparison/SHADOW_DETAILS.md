# Shadow: rounded rebuild (v2)

The owner's review (front f00 and back views, HD | model) said v1 was a different robot that only matched the silhouette.
v1 had box head, flat cross rivets, blade spikes and stacked-box legs. v2 rebuilds every part in
`tools/blender/hars/shadow_parts.py` as a rounded low-poly solid: superellipse lofts, cylinders, domes and cones.
Every number is authored by hand and there is no `parts_fit` tune (`shadow_tune.json` was removed).
Bones/pivots are unchanged from v1, so the traced pose library was kept. The in-game strips show no broken frames.

Review sheet (local only, contains HD art): `~/.hermes/cache/scratch/shadow_rev/shadow_hd_model_v2.png`. Rows are
views f00, f03, f05, f10 and f15. Columns: HD | model | 50% blend | |HD - model| heat map, with the mean colour error
for each region. The model is rendered with MECHLAB-like flat colours (T blue, S red, P gold, F dark) by
`shadow_rev/hdcol_render.py` and laid out by `shadow_rev/sheet.py`.

Paint channels follow the MECHLAB sprite: T = body (blue), S = studs/spikes/eyes/belt/hand balls (red),
P = crescent, elbow cuffs, flank bands and leg segments (gold), F = hood interior. In game these are the pilot colours,
like the original palette remap. With Crystal they are blue body and cream studs; with Jean-Paul they are red/orange.

## Checklist: sprite feature -> model part -> matches by eye

| Sprite / HD feature | Model part | Match by eye |
|---|---|---|
| Small round helmet that sweeps back into a ridge down the upper back | `head` (16-sided superellipse loft, crown behind centre, tail to row 12.6) | yes (front/back); 3/4 hood a bit smaller than HD |
| Hood open on the sides, dark interior | `hood_gap` (F, pass 2: larger, higher, set back) | yes |
| Red eyes under the brim, lower corners | `eye` domes | yes |
| Thin dark neck | `neck` cylinder | yes |
| Inverted-triangle chest, rounded surface | `chest` (9 superellipse rings, hw 23.6 -> 8) | yes (f00/f10); HD front face is flatter |
| ~20 red domed studs (chest, shoulders, flanks, back) | `studf*`, `studb*`, `studs*`, `stud_belly`, `stud_back`, `sho_stud` | yes (domes, positions from the sprite S clusters) |
| Gold crescent with horns, red stud in the notch | `crescent` (quad ribbon on the chest surface) + `stud_belly` | yes |
| Gold segmented bands up the flanks (HD f03) | `band0-5` (pass 2: 3.4 px wide, 44-116 deg path) | yes (at 30 deg they showed as a V on the front, HD f00 has none) |
| Red belt | `belt` | yes |
| Pelvis with front V flap, hip studs | `pelvis`, `flap`, `studh*` | yes |
| Slim cylindrical upper arms, gold elbow cuff | `upperarm`, `cuff` (ribbed P) | yes |
| Red cone fins on the forearm (up/down) | `fin_up`, `fin_dn` | yes |
| Hand: red ball with a star of blue spikes | `hand` + `hspike0-6` cones | yes |
| Slim rounded thighs, blue front, gold segmented back | `thigh_core` (ribbed P), `thigh_shell_o/i` | yes |
| Blue knee guard | `knee` | yes (HD guard is more pointed) |
| Gold segmented shins with a pointed blue front plate | `shin_core` (ribbed P), `greave` | yes |
| Blue ankle cuff | `ankle` | yes |
| Foot: red spike forward and red spike behind | `toe_spike`, `heel_spike` cones + `toe_spike2` | yes |
| Helmet size at 54 deg / side | `head` rings widened (pass 2) | yes |

Pass 2 closed the open lines. The blend still shows soft doubling at f03 and the side views, where the HD chest is deeper
and more sculpted than the low-poly superellipse. That doubling is about shading and volume, not missing parts.
The colour-error metric stays at ~40-70/255 per region for all views (v1: 55-78). Most of the remaining error is
the HD's glossy pre-rendered shading against flat Blender colours, so judge the heat map together with the blend.

Numbers (front f00 head/chest/pelvis/legs mean |HD - model|): v1 58/65/62/78 -> v2 55/54/49/62.
Native MECHLAB silhouette turntable mean IoU: 0.722 -> 0.712. IoU is not acceptance evidence. The small drop comes
from the slimmer limbs and the round cross-sections.
Faces 4.4k, GLB 0.97 MB.

In game: 0 sprite fallbacks in 2 CPU matches. Pose strips m11/10/42/41/48/49 have no broken frames. The melee HAR page
is clean for both colour schemes (Crystal, Jean-Paul).
