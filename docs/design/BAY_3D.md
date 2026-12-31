# 3D bay (repair / plug-report bay)

Owner: "Let us redo the bay in 3D and stop hiding the robots' parts."

## 1. Hidden parts: why, and the fix (commit `fix(bay): never hide robot parts`)

Cause: `HarStage3D` rendered the posed robot into a **640x720** SubViewport (the turntable frame). The T-pose arms
(Jaguar, Nova, Shadow, ...) are wider than that frame, so the viewport edge sliced the forearms/hands off; the 2D
railings and panels made the cut look like "the arms end at the railing". Nothing was `visible = false`:
the only deliberate hides are Flail's `REPAIR_PART_ADJ` forearm/hand/upper-arm scale-to-zero (the sprite has the slanted
strut instead, flagged in `FLAIL_DETAILS.md`). Fix: `set_repair_pose` widens the stage to `REPAIR_VIEW_SIZE` 1920x720
(same height, so the ortho scale is unchanged), `plug_report.gd` draws it with the viewport aspect.

Per robot (contact sheet of `--plug-har=0..10` inspected after the fix; before the fix measured on ids 0, 5 and by the unit test on all):

- Jaguar (0): both hands/gauntlets cut by the 640 px frame edge (owner screenshot case) - fixed.
- Nova (5-class robots with claws) and any robot with a long T-pose span: claws/gauntlet tips beyond the frame - fixed by the wider frame.
- Shadow (3): hand bones sit at +-3.66 u, exactly on the edge of the 4.3 u wide frame (clipped); found by `test_bay_3d` and fixed by going to 1920 px (3x).
- Flail: upper arm / forearm / hand are scaled to 0 on purpose in the repair pose (`REPAIR_PART_ADJ`, the sprite has the slanted strut instead): kept.
- The other robots showed no clipped part in the contact sheet. Honest limit: I did not tabulate each of the 11 individually with before-shots
  (only the fixed state was rendered for all 11); the unit test checks all 11 (every mesh `visible`, every hand/forearm bone inside 85% of the frame).

Dev: `--plug-har=<id>` on `plug_report.tscn` (with `--plug-dev`) renders any robot; `tools/dev/bay_parts.gd` lists every
mesh part with visibility/AABB.

## 2. The 3D bay

`scenes/bay/bay_3d.tscn` + `.gd` (geometry from primitives), hosted by `BayView3D` (`src/presentation/bay_view_3d.gd`):
one SubViewport 1280x800 (4x the 320x200 logical frame), **orthographic** camera, 1 px = 0.05 m, world
x = (px-160)*0.05, y = (100-py)*0.05, so every guide of the 2D bay screen keeps its screen position. The posed
robot is moved into the same world (`HarStage3D.release_to`), scaled/placed from the sprite body rect: same
screen position and scale as the 2D bay (checked on Jaguar and Nova, head centre / tip / feet within 1-2 px by eye in
`~/.hermes/cache/scratch/review/bay_3d.png`; the numeric overlay tool was not run, see Unverified).

- Robot at z = 0, **in front of both railings** (rails at z = -1.6, wall z = -6, tool carts z = -3).
- Geometry: back wall + tilted floor (diagonal stripe textures generated at runtime), two railings (top bar, mid bar,
  posts every 8 px), gantry beam + two columns, crane trolley/cable/hook, three hanging cables, two tool carts with wheels.
- Lights: warm key (directional, 1.0/0.86/0.66), cool green fill (omni, 0.25), plus the robot's own key/rim lights.
- The viewport is transparent outside the bay rectangle (x 0-151, y 0-148) so arms may leave the picture (never clipped);
  the HD panels are drawn over it as before.
- Setting: Options row **BAY 3D** (`graphics/bay3d`, default ON, new key so no migration), `--bay3d=on|off`;
  `BayView3D.active()` is false (2D bay picture + the old stage texture) if the scene file is missing.

### v2 (fix(bay): 3D bay darker and without the frame): measured against the original

Owner review: the first 3D bay was light and saturated, with a big grey gantry frame and hard bright stripes. Causes: (1) the
gantry columns/beam were opaque grey props at the picture edges, (2) the wall/floor stripe colours were the *p90 stripe crest*
colours of the original used as the whole stripe, lit by the extra lights, (3) the 3D picture was drawn with the layout's
uniform map (3.5 px per logical px, origin 8,8) while the 2D bay picture uses the HoloLayout *cover* map (4 px per picture px,
y offset -40), so the picture was smaller and shifted. The 2D picture is also a 0.42-alpha green-tinted overlay with scanlines;
the 3D bay is drawn untinted, so its colours are the **post-tint** values measured on the 2D screenshot (nothing is tinted twice).

Fix: wall/floor are unshaded; base colour per picture row from `data/bay/bay_region_colours.json` (`rows_l`/`rows_r`: mean of the
2D screenshot at screen x 8-50 and 575-600, 148 rows), darker in the middle, with soft diagonal chevron stripes added there
(centre x 86, slope 0.4, period 27 rows; floor stripes 2.6x stronger, floor lines from row 121). The picture node (`Backdrop`)
is scaled/offset onto the 2D picture's screen area (`BayView3D.set_backdrop_from_screen`, called by `plug_report.gd`).
Gantry = a 40 % alpha near-black silhouette 5.6 m behind, columns moved in to x 17/139 (no frame). Rails: one thin dark bar
+ posts every 7.4 logical px hanging 5.7 px (measured 26 px on a 1280x720 screen), bars at logical rows 73 / 110.5 (screen
y 265 / 397). Tool carts are 35 % alpha. Lights 0.9 -> 0.55 (key), 0.25 -> 0.12 (fill).

Region means (1280x720 screenshot of `plug_report.tscn --plug-dev --plug-seed=7 --plug-tick=60 --plug-har=0`, 2D = `--bay3d=off`,
3D = `--bay3d=on`, fighter-free columns x 8-50 / 575-600 / 440-600; delta = 3D after - 2D, per channel R/G/B):

| region | original | ours before | ours after | delta |
|---|---|---|---|---|
| wall_top | #030e0a | #2c3227 | #020e0a | -1 / +0 / +0 |
| wall_mid | #04140e | #2b3428 | #04130e | +0 / -1 / +0 |
| rail_up_band | #0c1511 | #2e2f27 | #0d1612 | +1 / +1 / +1 |
| between_rails | #05160f | #252d23 | #05160f | +0 / +0 / +0 |
| rail_low_band | #08140f | #1c221a | #0b1410 | +3 / +0 / +1 |
| wall_low | #06130e | #131710 | #06130e | +0 / +0 / +0 |
| floor_left | #051a11 | #0c3d22 | #051a11 | +0 / +0 / +0 |
| wall_top_r | #051409 | #19221b | #041309 | -1 / -1 / +0 |
| wall_mid_r | #041409 | #16241c | #041409 | +0 / +0 / +0 |
| rail_up_r | #020e0a | #454827 | #010e0a | -1 / +0 / +0 |
| between_r | #04140a | #222a1a | #04140a | +0 / +0 / +0 |
| rail_low_r | #03110a | #13251c | #02110a | -1 / +0 / +0 |
| floor_right | #05190b | #082c1a | #061b0c | +1 / +2 / +1 |

13 of 13 regions within 6/255 on Jaguar (the fit run) and on Nova (independent check, worst 5.1 = `wall_mid_r` G). Per-row
luminance, wall columns x 8-50, rows y 10-440: mean |diff| 3.4/255 (target < 8). "Before" = the first 3D bay (commit 836d666),
same frame; the "before" column was measured with the first, wider right-hand column boxes (x 480-600, partly over the robot's arm), so only the left-hand rows are strictly comparable. The row tables were fitted on Jaguar's screenshot, so the per-row match is by construction; Nova validates it.
Known differences: the centre of the picture has softer, blotchier stripes than the original's crisp chevrons (the middle is
mostly behind the robot; only the edge columns are graded); the 8 px margin of the HD layout above/left of the 3D frame is not
covered by the 3D picture; there is no CRT scanline texture on the 3D picture (the table already contains the scanlines' mean).
Review image: `~/.hermes/cache/scratch/review/bay_3d_v2.png` (original | before | after; Jaguar, Nova).

Dev: `data/bay/bay_region_colours.json` is a measured table (numbers only, no pixels). Test: `tests/unit/test_bay_3d.gd`.

### First-pass measured colours (superseded by v2 above; post-tint, as the game shows the 2D bay; mean over the region, 1280x720 screenshot, x 20-60)

| region | mean | used as |
|---|---|---|
| wall top / mid | #020c08 / #03110c | `C_WALL_DARK`, `C_WALL` |
| upper rail band / lower rail band | #0f1814 / #0c1612 | `C_RAIL_BAND` |
| between rails (wall, dark stripe p10 / light p90) | #07170f (4,17,13 / 7,29,19) | wall stripes, darkened to #0b2f1d |
| floor (stripe p90 / dark p10) | #051810 (29,119,67 / 2,14,7) | `C_STRIPE` #1d7743 / `C_FLOOR` |
| rail steel | #1d1d1d | `C_RAIL` |

Raw VS.BK palette 0 (before the holo tint, `tools/dev/bay_colors.gd`): the stripes are yellow/black, wall mean #0d1605..#1b2c0b,
the game tints the picture to green with `Color(0.25, 0.75, 0.5)`.

## 3. 2D billboards that stay

Workers (white coat walking, blue welder with sparks), the grey smoke/spark sprites and the Lynn Yarr portrait stay 2D
sprites (animated BK frames, `_draw_crew`), drawn over the 3D viewport. The gantry railing sprite (anim 11) is dropped
in 3D (real railings).

## 4. Where it is used / not

Wired: the plug report / repair bay (`plug_report.gd`, the only screen with the VS.BK repair picture in the HD layout).
Not wired: Hangar / Mechlab / Melee use other originals (MECHLAB.BK, MELEE.BK pictures, not this bay); the VS screen uses
VS.BK but only as a flat holo backdrop around two turntable HARs. They keep their 2D backgrounds.

## 5. Unverified

- No numeric overlay run (tools/comparison/hangar_overlay*.py were not adapted to the 3D bay); guide match is by eye
  on the review image.
- 3D prop silhouettes (cranes, carts) are plausible, not traced from the original (the picture only shows a gantry and rails).
- Not run on a phone (mobile quality settings).
