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

### Measured colours (post-tint, as the game shows the 2D bay; mean over the region, 1280x720 screenshot, x 20-60)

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
