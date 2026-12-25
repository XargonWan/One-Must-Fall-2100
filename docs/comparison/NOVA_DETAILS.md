# Nova: rebuilt to match the sprites (owner method, Jaguar quality bar)

Model: `tools/blender/hars/nova_parts.py` (built from scratch in main; cylinders, superellipse lofts, a bow-tie
shoulder plate prism) + `sculpt_paint.py` for the painted colour regions (red face/gold ear lenses, red chest with
the gold centre plate, gold codpiece). Hull/hook: `nova_hull.npz`, `nova_sculpt.py`.
Acceptance sheet: `tools/comparison/region_diff.py nova build/nova/mech out.png 0,3,5,10,15`; final sheet
`~/.hermes/cache/scratch/nova_final_sheet.png` (local only). Skeleton re-placed (elbow at the gold ring, legs and
upper body moved forward as both side views show), pose library re-fitted and re-traced on it.
Channels (default scheme = sprite): T blue, S red (upper arms, thighs, ankle cuffs, chest), P gold (blade rods,
elbow rings, fists, knee pads, chest plate, codpiece).

| View | Sprite feature | Model part | Matches by eye |
|---|---|---|---|
| front/back | round helmet with crest | `head`, `crest` | partly (head reads a bit large and soft) |
| front | two V horns up-out to row 0 | `horn_r/l` | yes |
| front | red face, gold ear lenses | painted on `head` | yes in place, blocky at 1 px |
| all | two long round gold blade rods rising up-out behind the shoulders | `fin_r/l` (x_nova_fin bones) | yes |
| front/back | wide bow-tie shoulder plate (straight top, V lower edge) | `sho_plate` prism | yes |
| all | red upper-arm tubes, gold elbow rings | `upper`, `elbow` | yes |
| all | long bevelled blue forearm boxes, gold fists | `forearm`, `fist` | yes |
| front | red chest with gold centre plate | `torso`, painted | yes |
| front/back | blue waist, gold codpiece strip | `abdomen`, painted | yes |
| front/3-4 | angled blue hip skirts over the thighs | `skirt_r/l` | partly (HD skirts are two-faceted wings; ours boxier) |
| all | slim red thighs, gold knee pads, blue shins | `thigh`, `knee`, `shin` | yes |
| all | red winged ankle cuffs | `cuff` | partly (HD cuffs are angular wings) |
| all | big blue boots, toe forward | `boot` | yes |

Same-scale silhouette IoU f00/f03/f05/f10/f15: 0.85 / 0.82 / 0.79 / 0.78 / 0.80 (guide only).
Known gaps: helmet detail (crest/visor) only as paint; skirts and ankle cuffs simpler than the HD wings; side
views still a little thin at the shoulders.
