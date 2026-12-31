# CODEX (main menu)

Main menu entry CODEX (after THE STORY SO FAR, before the disabled HELP). HD only: in the 2D fallback menu (`--menu-2d`, F4) the entry is greyed out, like other unimplemented items. Scene `scenes/ui/codex.tscn` + `scenes/ui/codex.gd` (class `Codex`, opened as an overlay child of the main menu; the repo keeps scene scripts next to their scenes, not under `scripts/`).

## What it shows
Left: robot list. Centre: the selected HAR in 3D on the holographic pedestal (`HarStage3D` turntable: `turntable_metrics` / `rest_points` framing, driven by `HarStage3D.set_view`). Right: tabs STORY / STATS. STORY = the story text followed by the description (`CodexData.story_block`, no duplicate). STATS = the class, the stats table = the select screen's ROBOT DATA text, `OmfLanguage` 492+har: the special moves, no invented numbers, known pilots, then the details (`CodexData.stats_block`). Gargoyle and Nova are MKII (see their story). Pilots and events tabs show a greyed NOT DISCOVERED YET placeholder with the note "CODEX: robots only for now. Pilots and events will be added as you progress".

### Cards (STORY / STATS content)
The info panel body is a scrollable column of CARDS (`src/codex/codex_cards.gd`, drawn by `Codex._paint_card` in a clipped child control): bordered block, header bar (UPPERCASE title + chip UNLOCKED bright / LOCKED with padlock, dim), thin separator, body (wrapped, 1.25 line spacing). STORY tab: STORY + DESCRIPTION cards. STATS tab: ROBOT DATA card (CLASS, special moves; a `LABEL: n` line would get a segmented bar scaled to 10, the data has no numbers today), KNOWN PILOT, then one card per detail. Locked detail: real title, 2 dashed redacted bars and a hint built from its rule in `unlocks.json` (`CodexCards.hint_for`, e.g. `> WIN A TOURNAMENT WITH THIS HAR`, else `NOT DISCOVERED`). Masonry `CodexCards.place`: 2 columns at aspect >= 1.6 (and column >= 180 scaled px), else 1; wide screens also get a broader info panel (36%, max 760). Portrait (aspect < 0.9): `CodexLayout` drops the side list (use < >), 3D view on top, info panel full width below, scale from the width. Scroll: wheel / mouse drag / touch drag over the cards, gamepad D-pad up/down, thin scrollbar; resets on tab or robot change.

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

## Unlock rules (`data/codex/unlocks.json`)
Game points call `CodexEvents.emit(event, params)` (`src/codex/codex_events.gd`). The PURE `CodexEvents.evaluate(rules, event, params, counters, known)` returns `{unlocked, counters}`; `emit` loads the rules, saves new ids as `events` in `user://codex.cfg` (cumulative counters in `[counters]`) and queues a toast title. Re-emitting never unlocks twice.

```json
{"rules": [
  {"id": "jaguar_pilot_notes",
   "when": {"event": "match_won", "mode": "arcade", "difficulty": ">=2", "opponent_har": "jaguar"},
   "unlocks": ["jaguar_pilot_notes"]},
  {"id": "shadow_veteran_log", "when": {"event": "har_used", "har": "shadow", "count": {"n": 3}}, "unlocks": ["shadow_veteran_log"]},
  {"id": "x_flawless", "when": {"event": "match_won", "har": "thorn", "perfect_streak": ">=3"}, "unlocks": ["thorn_flawless"]}
]}
```
- `when.event`: `match_won match_lost arcade_stage_cleared arcade_completed tournament_won tournament_round_won pilot_met arena_visited har_used perfect_streak secret_fight`.
- Every other `when` key is a filter on the param of the same name: `pilot opponent har opponent_har mode (arcade|versus|tournament|training) difficulty tournament stage arena rounds perfect perfect_streak`. Value forms: scalar (`==`, case-insensitive), `">=2"` / `"<=2"` / `">"` / `"<"` / `"==2"`, list or `"in:a,b"` (in), `{"op": ">=", "value": 2}`. A missing param never matches.
- `count: {"n": N}`: cumulative, fires on the Nth matching event (counter per rule id).
- `unlocks`: ids matching a page's or detail's `unlocked_by: {"type": "event", "id": ...}`. Pages may carry `details: [{id, title, text, unlocked_by}]`; the robot page STATS tab ends with locked ones as `??? NOT DISCOVERED`.
- `perfect_streak` is a persistent counter: `match_won` with `perfect` = +1, `match_lost` or a non-perfect win resets it; a perfect win also emits the `perfect_streak` event.

### Hooks (what emits)
| Event | Where |
|---|---|
| `match_won` / `match_lost` (human sides only; pilot, har, opponent, opponent_har, mode, difficulty, rounds, arena, perfect) | `versus_proto._handle_events` `match_over` -> `CodexEvents.emit_match` |
| `har_used`, `arena_visited`, `secret_fight` (tournament enemy with `secret`) | `versus_proto._start_fight` -> `emit_fight_start` |
| `pilot_met` (also `CodexData.discover("pilot_met")`) | `vs_screen._ready` -> `emit_pilot_met` |
| `arcade_stage_cleared`, `arcade_completed`, `tournament_round_won`, `tournament_won` | `versus_proto._leave_arena` after `ArcadeRun/TournamentRun.record_result` -> `emit_run_result` |
Not hooked: forfeits (no result), training and demo (nothing emitted), simulated tournament fights, `perfect` is approximated as "winner's health full at match end".

### Toast
`CodexToast.show_pending(parent)` shows `CODEX UPDATED: <title>` (HoloUi panel + TextFit, slide/hold/fade, queue `CodexEvents.pending`). Called from the main menu, melee select and mechlab `_ready` only, never during a fight.

### Dev flags (main menu)
`--codex-emit=match_won,har=jaguar,difficulty=2,perfect=true` (repeatable; numbers and true/false are typed), `--codex-unlock-all`. Tests: `tests/unit/test_codex_events.gd`.
