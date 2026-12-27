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

## Detail check against the original hangar model (stage A)

Method: repair bay first (VS.BK anim 5 front sprite vs `HarStage3D.set_repair_pose`, sprite | model | diff at 4x, full/head/arms/legs
crops), then all 20 MECHLAB turntable views with the calibrated perspective (D=500) in 5 sheets of 4 views (top and low halves).
Scripts (local): `~/.hermes/cache/scratch/sh/` (run.sh, ev.py, sheet.py, tsheet.py).

### Repair bay (R)

| # | Part | Sprite vs model | Sev | px | Status |
|---|---|---|---|---|---|
| R1 | arms | pose angle: model arms 48 deg were too flat/wide (model bbox 28..190 vs sprite 48..171) | H | ~19 each side | FIXED: `REPAIR_ARM_DEG[4] = 62` (IoU 0.575 -> 0.628; 55-66 deg scan, 62 best, forearm-down variants worse) |
| R2 | hand star | sprite hands are small and merge with the cage; model star spikes read ~12 px wider | M | 12 | not fixed (turntable shows the star, turntable wins) |
| R3 | head | sprite head is a small dark egg ~19 px (scale artefact included); model dome is pale and larger in the repair crop | L | 3 | not fixed (turntable shape wins) |
| R4 | legs | sprite legs are wider, right leg shifted ~2 px; model legs slim and parallel | M | 2-3 | not fixed (no repair-only adj; turntable legs fit) |
| R5 | torso studs/detail | sprite chest is dark and cluttered (VS art lighting); model reads cleaner | L | - | accepted |

### Turntable (T), perspective, 20 views

| # | Part | View(s) | Sprite vs model | Sev | px | Status |
|---|---|---|---|---|---|---|
| T1 | hood side recess (F) | 4-7, 13-17 | flat round disc standing off the head | H | 1 | FIXED: shallow oval, low and forward, end at the shell |
| T2 | gold flank bands | 1-3, 12-19 | thin plates on the steep flank edge looked scratchy, V visible at the front | M | 1 | FIXED: 4 wider plates, path 66-114 deg, flush (lift +0.3, base -1.0) |
| T3 | toe tip | 0, 4-7 | cone too thick/short vs the sprite's thin white spike | M | 1 | FIXED: r 2.3 -> 1.9 (a longer tip and an outward-splayed 2nd toe both lowered side-view IoU 0.01-0.03: reverted) |
| T4 | head size | 8-15 | sprite egg ~1.5 px taller/wider | M | 1.5 | tried x1.07 + 0.5 px up: IoU -0.01..-0.03 on 12 views: reverted |
| T5 | arms height | 0, 10 | calibrated report says arms 1.5 px low | M | 1.5 | tried +1.4: front IoU 0.817 -> 0.798 and back 0.831 -> 0.796: reverted (scale artefact) |
| T6 | torso depth | 1-3, 9-19 | sprite chest offset 2-3 px (red left/green right) | L | 2-3 | not fixed (shading/volume, no clean depth fix) |
| T7 | toe claws from behind | 8-12 | sprite shows forked claws spreading sideways | L | 2 | not fixed (see T3) |
| T8 | knee ring | 2-4, 12-14 | ring 1 px wider than the sprite leg | L | 1 | not fixed |

Turntable IoU (perspective, calibrated) before -> after: mean unchanged (0 .817 -> .817, 5 .757 -> .764, 10 .832 -> .831, 15 .764 -> .763,
others within 0.01-0.03 noise except 17 .654 -> .638). Repair IoU 0.575 -> 0.628. Channel mismatch unchanged (no channel changes).
Unit tests: 187, 0 failures, 0 SCRIPT ERROR.
