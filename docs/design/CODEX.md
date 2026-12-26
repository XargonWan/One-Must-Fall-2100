# CODEX (main menu)

Main menu entry CODEX (after THE STORY SO FAR, before the disabled HELP). HD only: in the 2D fallback menu (`--menu-2d`, F4) the entry is greyed out, like other unimplemented items. Scene `scenes/ui/codex.tscn` + `scenes/ui/codex.gd` (class `Codex`, opened as an overlay child of the main menu; the repo keeps scene scripts next to their scenes, not under `scripts/`).

## What it shows
Left: robot list. Centre: the selected HAR in 3D on the holographic pedestal (`HarStage3D` turntable: `turntable_metrics` / `rest_points` framing, driven by `HarStage3D.set_view`). Right: tabs STORY / DESCRIPTION / STATS. STATS is the select screen's ROBOT DATA text (`OmfLanguage` 492+har: the special moves; no invented numbers), plus the class and known pilots. Pilots and events tabs show a greyed NOT DISCOVERED YET placeholder with the note "CODEX: robots only for now. Pilots and events will be added as you progress".

Default colours: the pilot row of the same index (`MatchSetup.pilot_info(har_id)`), a neutral scheme; the pages claim no pilot association except `known_pilots` from `robots_en.json`.

## Controls (also in the in-game HELP overlay, H / ? / F1 / HELP button; the hint bar is always visible)
| | |
|---|---|
| Keyboard | LEFT/RIGHT or A/D rotate, UP/DOWN or W/S tilt (clamped), + - or PAGE UP/DOWN zoom (clamped), Q/E or [ ] previous/next robot (wraps), R/HOME reset, SPACE auto-rotation, TAB next page, H help, ESC back |
| Mouse | left drag rotate/tilt, wheel zoom, double click reset, click a name or tab |
| Gamepad | sticks rotate/tilt, triggers zoom, D-pad left/right or shoulders cycle, A page, Y reset, X auto, START help, B back |
| Touch | one finger rotate/tilt, pinch zoom (also trackpad magnify), double tap reset, tap names/tabs, BACK button |

The touch overlay is hidden while the codex is open (`TouchOverlay.set_suppressed`), the codex reads `InputEventScreenTouch/Drag` itself. Touch-emulated mouse events are ignored to avoid double handling.

Logic lives in `src/codex/`: `CodexView` (yaw/pitch/zoom, inertia, clamps `PITCH_MIN/MAX`, `ZOOM_MIN/MAX`, cycle, reset, auto-rotation), `CodexLayout` (rects for any screen size), `CodexData` (pages + unlock state). Zoom 1 is the auto-fit: `HarStage3D.view_extent(radius, span, aspect)` holds the whole spin at any aspect ratio.

## Page schema: `data/codex/pages.json`
```json
{"categories": [
  {"id": "robots", "title": "ROBOTS", "unlocked_by": null, "kind": "har",
   "pages": [{"id": "jaguar", "har_id": 0}]},
  {"id": "pilots", "title": "PILOTS", "unlocked_by": null, "kind": "pilot", "pages": []}
]}
```
- A category with no unlocked page shows the placeholder. `unlocked_by` is `null` (always open) or `{ "type": "pilot_met" | "event", "id": "..." }`; unknown types stay locked.
- Robot texts: `data/codex/robots_en.json`, `robots.<page id>` = `role`, `story` (80-120 words), `description` (50-80 words), optional `known_pilots`. They are agent-written DRAFTS for the owner to edit; `tests/unit/test_codex.gd` enforces generous limits (story 60-140 words, description 40-100).

## Adding pilots or events later
1. Add the category pages in `pages.json`, e.g. `{"id": "rekku", "unlocked_by": {"type": "pilot_met", "id": "rekku"}}` under `pilots`, and a text file (`pilots_en.json`) with the same shape as the robot one.
2. Teach `CodexData` a `pilot_page`/`event_page` model (like `robot_page`) and let `codex.gd` draw it in the same info panel (the list and tabs are page-model driven).
3. Call `CodexData.discover("pilot_met", "rekku")` or `CodexData.discover("event", "<id>")` when the player meets the pilot / the event happens. State is stored in `user://codex.cfg` (`[codex] pilots_met, events`), next to `menu_har.cfg`; it holds discoveries only, no texts. Robots are unlocked from the start.

## Dev flags
`-- --codex` (open), `--codex-har=<name>` (open on a robot, auto-rotation off for stable screenshots), `--codex-help` (help overlay open). Screenshots: `docs/screenshots/codex_*` (1366x768 and 2400x1080) and showcase image 15 (`tools/dev/regen_showcase.sh`).
