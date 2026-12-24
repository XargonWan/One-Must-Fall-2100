# Pyros: rebuilt to match the sprites (owner method, Jaguar quality bar)

Model: `tools/blender/hars/pyros_parts.py` (rounded superellipse lofts and cylinders, resampled into dense
watertight grids) + `tools/blender/sculpt_paint.py` (painted markings: every surface quad of head/chest/waist/robe
takes the channel the 20 MECHLAB turntable sprites show there, voted by the views that face it, with a point
z-buffer; flames and eyes are colour regions, not geometry). The old model (box yoke, rod-streamer hands, flame
slabs and back streaks as geometry, red hem shell) was replaced entirely; `pyros_tune.json` is no longer read.
Skeleton (BONES) unchanged, so the traced pose library stays valid.

Acceptance sheet: `tools/comparison/region_diff.py pyros build/pyros/mech out.png 0,3,5,10,15` (HD | model |
50% blend | chromaticity diff; model rendered in the default-scheme preview colours from `pyros.json`
preview_colors). Final sheet `~/.hermes/cache/scratch/pyros_final_sheet.png` (local only, contains HD art).
Channels (default scheme = sprite): T = blue body/robe, S = red rods and eyes, P = gold hands, caps, flames, belt.

| View | Sprite feature | Model part | Matches by eye |
|---|---|---|---|
| front/back | hooded head, wide at rows 2-5, narrowing to the chin rows 8-11 | `head` superellipse loft | yes |
| front/back | two cat-ear points on the outer top corners (rows 0-1) | `ear_r/l` tapered lofts | yes (a bit smaller than HD) |
| front | red slanted eye slits (S rows 5-8) | painted on `head` | yes |
| front/3-4 | flat yoke with square shoulder corners, hw 22.5 rows 13-16 | `chest` top sections (p 6) | yes |
| front | torso tapering in a V to the waist (rows 17-38) | `chest` loft | yes |
| 3-4/back | vertical pleats on the torso | fluted `chest` rings | partly (HD pleats deeper) |
| front/back | gold flame tongues rising on the chest | painted on `chest` | yes in place; edges stepped at sprite pixels |
| all | gold belt with blue drips (rows 39-46) | `waist` loft, painted | yes |
| all | three stacked red rods per arm (rows 16-22) | `upper_rod0-2`, `fore_rod0-2` cylinders | yes |
| all | gold claw hand: cuff + pointed claws (rows 14-24 cols 0-28) | `cuff`, `palm`, `claw0-5` | yes |
| all | lower red staff through the waist (rows 35-38) | `lower_rod` cylinder | yes |
| all | flared gold end caps (rows 33-40 cols 37-41) | `lower_cap` | yes |
| front/side/back | robe narrow under the belt, bulge rows 53-58, flare to the flat hem row 79 | `robe` loft (24 sides, fluted) | yes |
| all | blue robe with gold flames licking up from the hem | painted on `robe` | yes in place; HD tongues are smoother |
| all | scalloped hem edge | none (flat hem) | no (only readable in HD) |

Same-scale silhouette IoU f00/f03/f05/f10/f15: 0.88 / 0.78 / 0.85 / 0.90 / 0.83 (guide only, not evidence).
In game: 0 sprite fallbacks in 2 CPU matches; strips m11/1/42/41/18/35/4/10 clean (poses unchanged, traced on the
same skeleton); melee HAR page clean for Crystal and Jean-Paul colours.
Known gaps: painted flames follow the sprite pixels, so their edges are stepped at 1 MECHLAB px; the 3/4 view
(f03) still reads slightly wide at the yoke; head ears a little small; the pose library is the previous trace
(some arm poses, e.g. m42 f0, only roughly follow the sprite).
