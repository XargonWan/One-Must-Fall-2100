# Survey: high-quality robot imagery in the original game data

Question (owner): are the HARs available at higher resolution/quality than the fight sprites in the cutscenes or elsewhere in the original data? Read-only survey of `reference/omf2097-data/_raw/` (DOS OMF 2097 set), the Remastered clone under `reference/local/omf2097-remastered/public/hd/` and the root of the repo. All BK files were parsed with `tools/extraction/omf_formats.py`; contact sheets are in `~/.hermes/cache/scratch/hires_survey/` (local only, contain original art, NOT committed; scripts survey.py/sheet.py/bgs.py/s2.py/s3.py are next to them).

## Short answer

- There is NO pre-rendered robot video, no MP4/WebM cutscene and no hi-res 3D render of the HARs anywhere in the original data or the Remastered pack (`find` for mp4/webm/ogv: nothing; `videoplayback.webm` in the repo root is audio only, opus, 332 s). Intro/ending are BK sprite animations at 320x200, 8-bit.
- Every original HAR picture lives at the same pixel scale as the fight sprites (HAR ~80-90 px tall) EXCEPT one: the VS.BK repair-cage front view, ~120-150 px tall (1.5-1.8x the fight sprite).
- The best multi-angle source is the MECHLAB turntable, already used by the project (20 views); the best single high-detail source is VS.BK anim 5.
- The only "higher resolution" art is the Remastered HD atlas (5x horizontal, 6x vertical of the original 320x200, from AI upscaling of the same sprites): it adds no new views; it may have AI artifacts.

## Inventory (parsed from every *.BK; full dump in survey.txt)

| Asset | Format | Frames | Pixel size | What it shows | Use for modelling |
|---|---|---|---|---|---|
| MECHLAB.BK anims 15..25 (15+har_id) | BK sprites, grey, palette idx gives P/S/T channels | 20 per HAR (11 HARs, all) | 115-151 x 77-93 (HAR ~80 px tall) | T-pose turntable, 18 deg steps, camera ~15-18 deg down; 0 front, 5 side, 10 back, 15 side | BEST multi-angle: blueprint for 3D reconstruction, already extracted by `extract_turntable.py` into `reference/local/turntable/<har>/` |
| VS.BK anim 5 (sprite = har_id) | BK sprites, colour (cage + hazard stripes around) | 11 data frames of 12 (all 11 HARs) | 129-139 x 119-150 | frozen front view of each HAR hanging in the repair cage, arms lowered, coloured/shaded | BEST single-view detail: ~1.7x scale of fight sprites, true colours (paint channels), front only. NOT extracted by any existing tool |
| MELEE.BK anims 18..27 | BK sprites | 5-10 per HAR | 48-120 x 76-88 | flat GREEN silhouettes of the 10 HARs in action poses (selection highlight); anims 3/4 are labels/frames | useless for detail, only poses |
| INTRO.BK (a5,6,11-17,25) | BK sprites over a BLACK bg | 1-10 | logo 306x192, stars, bars, ropes | OMF logo, sparkle stars, lightning; NO robot | none |
| END.BK a1 + bg | BK | 1 sprite 137x127 + 320x200 bg | | pre-rendered shaded 3D top-down view of a HAR (red fins, two cylindrical shoulder pods, blue grid floor); I could not tell which HAR it is | maybe reference for one HAR's top view, unidentified |
| END1.BK a1 (+a2) | BK | 20 data frames | 137x127 (a few up to 320x150) | ending scene: dark helmet/dome of a robot with cockpit lattice, blue shoulder glow; HAR unidentified (very dark, mostly black) | none, too dark/occluded |
| END2.BK a11 | BK | 12 | 35-149 x 12-62 | small text/caption pieces | none |
| CREDITS.BK, KATUSHAI/WORLD/WAR/NORTH_AM.BK anims 10-20, PLAYERS.PIC, *.PIC | BK/PIC | 1-20 | up to 320x150 | pilot portraits and tournament screens, small items (a pilot per anim); no robot except one blue HAR front sprite in a MAIN/WORLD frame | none for HARs |
| FIGHTR0..10.AF extra animations | AF | per move | ~45-60 x 80 (Jaguar idle 49x84, victory 46x81) | victory/defeat are ordinary fight frames, no portraits | same as fight sprites (already used) |
| END.PSM/END1/END2/MENU.PSM etc. | module music | | | audio only | n/a |
| OMF-END.BIN / OMF_END.BIN | DOS ending text/binary | | | not parsed (looks like text/screen data, not examined in detail) | unknown |

## Remastered local pack (`reference/local/omf2097-remastered/public/hd/`)

- `index.json` (format omf2097-hd-assets v1, scale x5 y6, 3232 entries) + webp atlases per bundle; no video, no meshes.
- `scene-MECHLAB/page_0..3.webp` (4091x4093 each): coloured HD turntable of every HAR (all 20 angles, T-pose; page_0 shows several HARs at ~190-230 px tall). Same angles as the original, so no new views; colours here are the default red/blue/gold scheme.
- `scene-VS/page_0.webp` (4086x2771): the 11 repair-cage front views, ~230 px wide, full colour: the HD of VS.BK a5.
- `scene-MELEE`, `scene-END`, `scene-END1`, `scene-INTRO` atlases: HD of the sprites above (pilot faces, ending helmet, logo); END1's page is mostly dark parts + pilot faces, no extra robot art.
- `fighter-*`: HD of fight sprites (already used by `extract_hd_reference.py`).
- Caveat (owner, confirmed by eye): the HD is an upscale of the same pixels; extra detail may be invented. Where it disagrees with the original, original wins.

## Judgement (viewed contact sheets)

- Quality vs fight sprites: MECHLAB turntable has the same size as the fight sprites (HAR ~80-90 px) but is a clean, evenly lit, T-pose 3D render, so shapes are readable from 20 angles: the right shape reference, not a higher resolution one. VS a5 is the only genuinely larger render: Jaguar/Shadow/Katana/Flail/Gargoyle/Pyros/Thorn/Electra/Shredder/Chronos/Nova are all identifiable with panel detail, claws, wings and the Chronos skirt visible.
- Cutscenes: there is no animated rotation of the robots in the intro or ending. The "animated sequences" the owner remembers are most likely the MECHLAB turntable (rotating HAR in the mechlab) and the repair cage; the intro is logo + lightning, the ending is a dark close-up.
- The DOS data is complete for these: nothing else in `_raw/` (INTRO.BK, END*.BK, CREDITS.BK, MELEE.BK, MECHLAB.BK, VS.BK, MAIN.BK, NEWSROOM.BK, tournament BKs, PIC files) contains HAR art at higher res.
- I did NOT check the OpenOMF data used by `tools/comparison/original` separately: it is the same DOS files; nothing was found beyond the list above.

## Best reference per robot

| Need | Source |
|---|---|
| Overall shape, proportions, angle-aligned fits (all 11 HARs) | MECHLAB turntable, original sprites (20 views) |
| Front detail/panels/colours at the largest scale | VS.BK anim 5 (original) then HD `scene-VS` as a reading aid only |
| Detail read for hidden/colour regions | HD MECHLAB pages, only when confirmed on several views and on the original |
| Poses / animation | fight AF sprites (original) |

## Proposal

1. Add `tools/extraction/extract_vs_front.py` (new, tiny): VS.BK anim 5 sprite k -> `reference/local/vs_front/<har>.png` (+ channel json like extract_turntable). Not present today (the VS sprites are only used at runtime by the plug report).
2. Per-HAR reference sheet: VS front (original, nearest 4x) | HD VS | MECHLAB views 0/3/5/10 | HD MECHLAB same views; use it for the details checklist (`<HAR>_DETAILS.md`) before touching parts.
3. Front-view fit: scale the model so the front silhouette matches the VS a5 sprite (~1.7x of fight scale; arms are lowered ~48 deg, not T-pose: pose the rig like `HarStage3D.set_repair_pose`), IoU + blend + colour diff per region, same acceptance rules as the turntable (blend reads as one solid).
4. Do not expect more views: no other original asset rotates the HARs, so the 20-view turntable plus the VS front is the complete original reference set; back/side detail beyond that must come from the fight frames.
5. END.BK/END1.BK robot identity remains open; if the owner wants it, identify the HAR by comparing against the turntable top-down and add it as a one-off reference.
