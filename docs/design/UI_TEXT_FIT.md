# UI text fit (overflow audit)

Owner request: no menu text may overflow, clip or touch its frame at any resolution.
Trigger: mechlab description bar ("PRACTICE AGAINST ANY ENEMY PILOT OR PLAYER IN A COMPUTER
SIMULATION") filled its frame edge to edge, 'TRAINING COURSES' wrapped tight, stat labels near the
console edge.

## Shared helper: `TextFit` (src/presentation/text_fit.gd)
All menu text is custom-drawn (`draw_string`, bitmap fonts), so there is no Control layout to
rely on. `TextFit` is the one place that measures and fits:

| call | use |
|---|---|
| `fit_px(font, s, px, avail, min)` | largest size <= px at which s fits `avail` (never below `MIN_PX` = 9) |
| `ellipsize(font, s, px, avail)` | cut + "…" |
| `wrap_lines(font, s, px, avail)` | word wrap, explicit `\n` kept, empty paragraphs add no row |
| `fit_block(font, s, px, w, h, min, lh)` | wrap + shrink until the block fits w x h; `ok=false` + ellipsized last row if even `MIN_PX` does not fit |
| `draw(ci, font, pos, s, px, col, align, w)` | `draw_string` that shrinks (4 % padding, `PAD_FRAC` 0.96), then ellipsizes, then reports |
| `hint_px(...)` | size for a row of key chips so it does not run into the left note |
| `clamp_chars(s, w, adv)` | bitmap-font strings (fight HUD names) |

Routed through it: `HoloLayout.text_line/text_box/button`, `HoloUi.text/paragraph/hint_bar/header/quote_fields`,
`MenuHud._text` (main menu), `ConfigMenu._text`, story player (header + page text), intro credits,
fight HUD name plates.

Typewriter text (VS pre-fight, mechlab dialogue) lays out and sizes from the FULL string and only
draws the revealed prefix (`paragraph(..., reveal)`, `text_box(..., reveal)`), so the font never
jumps while typing.

## Overflow detector (dev)
`--text-audit[=ctx]` (any scene) prints `text-fit: [ctx] clip|offscreen|tiny: 'text' needs X of Y px`
for every string that still does not fit after fitting (clip), runs past the viewport
(offscreen) or was shrunk below ~4.5 logical px (tiny). Unique per context. It sees only text
drawn through TextFit, i.e. everything above.

Harness: `tools/dev/text_audit.sh [out_dir] [name-filter]` (needs the Wayland session) renders
about 35 screens (main, CONFIGURATION x4 tabs, story, melee x2, VS, fight HUD, pause, training HUD,
training options, move list, plug report, newsroom, every mechlab console) at 1920x1080,
1366x768, 1024x768, 1280x800 (`RES=...` overrides) into PNGs and prints the detector lines.
Last run: 140 shots (35 screens x 4 sizes), zero detector lines after the fixes. Odd aspect checks
(1920x800, 1280x1024, 800x600) were done for the mechlab main screen.

Regression test: `tests/unit/test_text_fit.gd` (fit/ellipsize/wrap/block, audit dedupe, every pilot
and HAR name fits a 150 px column).

## Found and fixed, per screen
- **Mechlab description bar** (all consoles): 2 wrapped rows (67 chars) in a 13-px-high bar spilled
  out of the frame. `text_box` now re-wraps by measured width, shrinks to the bar height with
  0.75 px free above/below and 1.5 px padding at the sides, centred (a trailing `\n` in the text
  used to add an empty row and push the text up).
- **Mechlab buttons** ('TRAINING COURSES', 'MODE: BUY', 'SAVE PRESET'): one line shrunk by at most
  20 % is preferred over a two-row wrap; two rows are shrunk to leave a gap to the frame.
- **Mechlab pilot panel / stat labels**: HD font was 1.12x the row pitch, rows touched; now 1.0x
  (`HoloLayout.px`). This also gives every HD label ~11 % more width room.
- **Tournament select, hangar, trade-in, tuning, paint, difficulty, new/load/delete, SIM**: audited, no
  clipping after the text_box fix (two-row price/fee lines in the description bar were touching).
- **VS screen PRE-FIGHT**: boxes were 27 s high but text started 14 s down (under the name tab)
  and was clipped at 1024x768; tab_h 11 s, text starts below the tab, sized from the full line.
- **Fight HUD**: pilot/HAR names (bitmap font) are cut to the 100 px bar width instead of running
  into the portrait.
- **Config panel**: labels limited to the value column, values to the space between the arrows,
  hint chips shrink before touching the left note.
- **Main menu**: row labels limited before the LOCKED/[ENTER] column, title limited.
- **Hint bars** (HoloUi, MenuHud, Config): chip row shrinks instead of overlapping the NOTE.
- **Story player**: page text shrinks to the box height (long pages), header limited to the box.
- **Intro credits**: lines wider than the screen shrink.

## Checked, no change needed
Melee pilot grid/bios/HAR page, VS names, pause menu, training HUD side panels, TRAINING OPTIONS,
MOVE LIST, newsroom ticker, story pages (visual pass on 1024x768 shots).

## Not verified / open
- Plug report: its statistics panel title ('FIGHT STATISTICS') wraps to two rows; the file is being
  edited by another agent (Lynn's dialogue box) so it was left alone.
- Original-2D (F4/--menu-2d/headless) bitmap paths were not audited (not user-facing in OMF:2100).
- The detector cannot see overlaps between two separately drawn strings or text over art; those
  were judged on the screenshots only (1024x768 and 1366x768 for every screen, 1920x1080 for the mechlab).
- Real saves with very long pilot names, and 21:9 for screens other than the mechlab main one.
