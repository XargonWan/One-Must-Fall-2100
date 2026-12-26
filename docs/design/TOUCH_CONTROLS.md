# On-screen touch controls

One overlay for every scene: autoload `TouchOverlay` (`scenes/ui/touch_controls.tscn`, script `src/input/touch_controls.gd`, CanvasLayer 100). No scene has touch-pad code of its own.

## Input path
The overlay sends `InputEventAction` through `Input.parse_input_event`, with the same action names the keyboard and gamepads use (`InputSetup`): `p1_up/down/left/right/punch/kick` and the built-in `ui_*` actions that the menus read. Nothing is mapped twice.

| Control | Fight | Menus / pause menu |
|---|---|---|
| D-PAD (left, 8-way) | `p1_<dir>` + `ui_<dir>` (diagonals = jump, specials) | same |
| A (right, lower) | PUNCH = `p1_punch` | OK = `ui_accept` + `p1_punch` |
| B (right, upper) | KICK = `p1_kick` | BACK = `ui_cancel` |
| PAUSE (right edge) | `ui_cancel` (opens the pause menu; training options are inside it) | hidden |

Fight vs menu is decided by the current scene: it has `is_paused()` and is not paused (versus_proto: versus, arcade, training, tournament fights). Every finger owns one control until it lifts or the touch is cancelled (multi-touch: stick + PUNCH + KICK at once). Focus loss, a pad connecting or the overlay hiding release everything.
While the overlay is visible `Input.emulate_mouse_from_touch` is off so a tap on a button does not also click the menu below; menus that read `InputEventScreenTouch` (main menu, config, story, mechlab) still take direct taps, those reading only mouse clicks (melee/VS) are driven through the D-PAD/OK/BACK.

## When it shows (`TouchControls.should_show`, pure)
- `--touch-controls=on|off|auto` (dev flag) or the CONFIGURATION > TOUCH option `ON-SCREEN CONTROLS` (AUTO / ALWAYS / OFF).
- AUTO: only on a touch device (`DisplayServer.is_touchscreen_available()`, Android or mobile feature), with `Input.get_connected_joypads()` empty. `Input.joy_connection_changed` hides/shows it live. A keyboard or gamepad event hides it at once, the next touch shows it again. Desktop without touchscreen: never in AUTO.

## Settings (persisted in `user://settings.cfg`, section `touch`)
`touch/mode`, `touch/opacity` (20-80 %, default 45), `touch/size` (70-140 %), `touch/left_handed` (mirrors pad and buttons). Size also scales with `min(viewport)` and the screen DPI (never under ~7 mm per unit).

## Look
Holographic green (MenuHud colours, `HoloUi.text` + `TextFit.fit_px` so labels never overflow), semi-transparent, controls kept at the screen sides; OK/BACK are smaller in menus. Screenshots: `docs/screenshots/touch_*.png` (1366x768 and 2400x1080).

## Android export
`export_presets.cfg` (Android): immersive mode on, all screen sizes. `project.godot`: `display/window/handheld/orientation=4` (sensor landscape; manifest `screenOrientation=11`). Same project build as desktop: no separate flavour, no original data.

## Pipeline
`.github/workflows/release.yml` (rolling and official use the same `build` job): the step "Touch controls gate" runs `tests/unit/test_touch_controls.gd` before the APK export; after the export the job fails if the APK is missing, under 15 MB, or lacks the overlay scene/script.

## Verified / not verified
Unit tests, screenshots with `--touch-controls=on`, a local debug-APK export (Godot 4.7.2 + SDK). Not tested on a real phone: touch feel, DPI scaling and Android immersive mode need a device.
