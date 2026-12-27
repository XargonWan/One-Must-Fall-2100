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

## Tools (implemented)

All outputs are git-ignored under `reference/local/` (original art, never commit). Run with
`nice -n 19 env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with pillow python <script>`.

```
tools/extraction/extract_turntable.py <id> <har>        # MECHLAB turntable (existing)
tools/extraction/extract_vs_front.py [har ...]          # VS.BK anim 5 -> reference/local/vs_front/<har>.png + <har>.json + index.json
tools/comparison/har_reference_sheet.py [har ...] [--views 0,3,5,10,15]   # -> reference/local/ref_sheets/<har>.png
tools/extraction/scan_bk_sprite_sizes.py [min_height]   # table of every BK anim with sprites >= min_height px
```

- **Correction (the first extraction was dirty).** The old `vs_front/<har>.png` was the raw sprite in VS.BK palette 0. Facts:
  the HAR uses only palette indices 0-47 (player-colour ramps; VS.BK palette 0 holds grey there), while 0x70-0x7f (yellow
  hazard stripes) and 0x80-0x9f (dark cage greys) are the CAGE baked into the sprite. The 'text band' is not text: three
  horizontal gantry bars (screen rows 36-45, 72-81, 108-119 of VS.BK's background) pass IN FRONT of the robot and the sprite
  keeps only the robot pixels visible through the bars' perforations (their dark teeth are drawn with the lowest ramp
  indices, so they even look like HAR pixels). The chest, abdomen and hip rows behind the bars DO NOT EXIST in the data; the
  Remastered HD scene-VS has the same cuts. Readings that took the band rows or the grey/yellow specks as robot detail
  (e.g. Katana 'rows of thin vertical pills') were wrong.
- Now: `extract_vs_front.py` keeps only indices 0-47, recolours with ALTPALS (default blue/gold/red = primary 5, secondary 13,
  tertiary 1; `_player` = 5/11/8), replaces the bar rows by filling from the HAR pixels directly above/below (lower-case in
  the json = filled, not original data), and writes `<har>.png`, `_nofill`, `_player`, `_lum`, `_dirty`. Judge only the
  rows outside the three bars (HAR rows ~31-40, 67-77, 103-114 of a 5-px-high sprite are bar rows); inside them use the
  MECHLAB turntable (view 0) and the fight sprites.
- `<har>.json` has the same convention as the turntable `fNN.json` (`rows`: `.` empty, `P/S/T` colour ranges 0-15/16-31/32-47,
  only HAR pixels, lower-case = filled).
- Sheet columns (all 4x native, bottom aligned): VS front original | HD VS front | MECHLAB views 0,3,5,10,15 original | the same HD.
  HD columns need the local Remastered clone and are tagged "AI: may have artifacts" (original wins). Sheets are ~4000-5000 px
  wide: open them at 100% or crop; the VS pair is the leftmost ~1100 px.
- Judged on Jaguar, Thorn, Nova, Chronos: all columns present and aligned, VS front shows panel/claw/skirt detail the 80 px
  turntable lacks; usable as a detail checklist source.

## How to use for modelling (angle-aligned fits)

1. Turntable views (0 front, 5 side, 10 back, 15 side) are the T-pose blueprints (see skill: parts_overlay, clean_sheet).
2. The VS front is a single high-detail view (~1.7x fight scale) with the arms lowered ~48 degrees, NOT a T-pose. To fit
   it: pose the rig like the plug report (`HarStage3D.set_repair_pose`: T-pose, upper arms lowered ~48 deg, orthographic camera on
   the sprite rect), render at the VS sprite pixel scale, and compare at the same crop (blend + per-region colour diff; the
   same "blend reads as one solid" acceptance rule). Do not rescale model and sprite independently.
3. Read features first on the sheet (original VS + turntable), use the HD columns only to read what the original already shows,
   and list ignored HD-only features in `<HAR>_DETAILS.md`.

## Extra survey checks

- `OMF-END.BIN` / `OMF_END.BIN` (4000 bytes each): not images, DOS 80x25 text-mode screens (char+attribute pairs, CP437) shown
  on exit: "Thank you for playing / How to order" (Epic MegaGames) and the v2.1 order page. No robot art.
- `scan_bk_sprite_sizes.py 100` over all `*.BK` (sprites >= 100 px tall): the only HAR renders larger than fight scale are
  VS.BK anim 5 (11 sprites, 129-139 x 119-150). Others are not larger HARs: END.BK a1 / END1.BK a1-2 (137x127 ending helmet/top
  view, unidentified, dark), INTRO.BK a11-13 (lightning bolts), a15-17/25 (logo, stars, ropes), MECHLAB a29 (63x100 item),
  WAR.BK a9 (29-39 x 120 pilot strips), ARENA2/4 scenery, and KATUSHAI/NORTH_AM/WORLD anims 10-20 and 45-47 (pilot
  portraits/tournament screens up to 320x150). Nothing shows a HAR larger than VS a5.

## Addendum: hangar / workshop / tournament screens (second pass)

Owner question: do the hangar/workshop screens show the robots larger and more detailed? Scan with `scan_bk_sprite_sizes.py 60` over every BK, contact sheets of all sprites >= 60 px per BK and 1:1 compositions of the screens (local only, `~/.hermes/cache/scratch/hires_survey/hangar/`: `sheet_<BK>.png`, `comp_mechlab.png`, `comp_vs.png`). Result: no new larger art. The original game draws everything 1:1 at 320x200, so on-screen size = sprite size.

| BK / anim | Sprites | Size | Content | Bigger/more detailed than fight sprites? |
|---|---|---|---|---|
| MECHLAB.BK 15..25 | 20 each (11 HARs) | 111-150 x 77-93, HAR 80-91 px tall | grey T-pose turntable, drawn at x=95,y=7 on the main console, 1:1 | NO (same ~80 px; already extracted) |
| MECHLAB.BK 14 | 3 | 320x63-71 | console floor/frame, no HAR | no HAR |
| MECHLAB.BK 29 | 5 | 66x99 | a pointing hand (cursor), no HAR | no HAR |
| VS.BK 5 | 11 (one per HAR) + 1 | 129-139 x 119-150 | HAR hanging in the repair cage (front, colour); slides in from x=-141 | YES, ~1.6-1.8x fight height (already extracted by `extract_vs_front.py`) |
| VS.BK 2/4/11 | 2/2/1 | 76x62, 88x69, 149x67 | pilot portraits, green HUD stat boxes with tiny green HAR silhouettes | no |
| MELEE.BK 18..27 | 5-10 | 48-120 x 76-88 | green selection silhouettes | no |
| MAIN.BK 10 | 9 | up to 126x80 | menu items, no HAR art above fight scale | no |
| NEWSROOM.BK 4/6, ARENA*.BK, KATUSHAI/WORLD/WAR/NORTH_AM | | <=121x64 or non-HAR | portraits, arena props | no HAR |

Findings:
- VS.BK contains NO engineer sprites: the "plug report" screen is the cage (anim 5) plus pilot portraits; there are no workers with a HAR on a platform in any BK.
- The hangar console HAR is the same 80-90 px turntable (1:1, not scaled up), so the owner's impression of "larger" most likely comes from the VS cage view (up to 150 px) or from the Remastered HD (scene-MECHLAB entries are up to ~610 px tall frames at x6, i.e. ~100 px original incl. padding; the same pixels upscaled).
- Not checked: runtime screenshots of our `--menu-2d` / HD mechlab (Godot not run in this pass; composition built directly from the BK data instead); upgrade/tuning screens use the same MECHLAB assets (no other BK has robot art).
- No new extractor needed: VS front and the turntable are already covered by `extract_vs_front.py` / `extract_turntable.py`.

## Third pass: hangar drawings for coherent 3D modelling (owner request)

Re-scan with `scan_bk_sprite_sizes.py 50` over every `*.BK` (HAR drawings >= 50 px). Result: the hangar/workshop screens contain exactly two HAR drawing sets, both already extracted; there is no third drawing.

| Screen | File / anim | Sprite | Frames | Pose | Different from turntable / VS front? |
|---|---|---|---|---|---|
| Hangar main console (HAR display, also used by tuning/paint/shop) | MECHLAB.BK 15+har_id | 111-150 x 77-93 | 20 | T-pose turntable, 18 deg steps | IS the turntable (1:1, not scaled up on screen) |
| Repair bay / plug report | VS.BK 5 [har_id] | 129-139 x 119-150 | 1 per HAR | front, arms lowered ~48 deg | IS the VS front |
| VS.BK 2/4/11 | pilot portraits, HUD stat boxes with tiny green HAR silhouettes | <=149x67 | | | no (not usable) |
| MELEE.BK 18..27 | green selection silhouettes | 48-120 x 76-88 | 5-10 | action poses | no detail |
| Tournament purchase/selection, shop, tuning/paint | reuse MECHLAB assets; no other BK has HAR art | | | | none |

Per-HAR hangar extraction and sheets were deliberately NOT built: there is no additional drawing to extract, so the existing `reference/local/turntable/`, `vs_front/` and `ref_sheets/` (`har_reference_sheet.py`) are the complete set. The hangar console shows the same ~80 px turntable at 1:1; the "larger" impression comes from the VS cage view (up to 150 px) or the Remastered HD upscale. No engineers/platform sprites exist in VS.BK.

Which view for which part: turntable 0/10 (front/back) and 5/15 (sides) for silhouette and proportions of every part in T-pose; VS front for panel lines, claws, shoulder/chest detail and the lower body/skirt at ~1.7x, posed with `HarStage3D.set_repair_pose`. Underside/top views do not exist in the original (END.BK top view is unidentified).
