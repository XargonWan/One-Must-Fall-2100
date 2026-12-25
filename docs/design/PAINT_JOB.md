# PAINT JOB (OMF:2100 design change)

Owner decision. In the Tournament mechlab TUNING menu (HD), the three colour-wheel buttons of the
original BUY screen (upstream `lab_menu_customize_color_*`, each cycling `(color + 1) % 17`, free)
are replaced by ONE holo button **PAINT JOB** at the same place. The 2D original (F4) and the 2097
BUY screen keep the three buttons and the original free cycling.

## Menu (`scenes/tournament/mechlab.gd` `_open_paint`, dev flag `--mechlab-menu=paint`)
- Centre: the active HAR on the turntable pedestal; highlighting a swatch previews it live.
- Left: PRIMARY / SECONDARY / TERTIARY channel rows (current colour ramp), then 8 preset slots.
- Right: swatch grid of every visible colour for the selected channel, each drawn as its 16-shade
  ramp. Amber outline = current colour, dimmed with `$` = unlocked but not bought. Hidden locked
  colours are counted as `? x N LOCKED`.
- Console: SAVE PRESET / LOAD PRESET / DELETE (act on the highlighted slot) / DONE.
- **Preset hover preview**: moving the highlight onto a preset slot (keyboard, gamepad, mouse hover,
  touch) shows that preset's three colours on the 3D HAR (`_paint_preview_preset`, same `view` +
  `_update_palette` path as the swatch preview). Moving to any other button, ESC or DONE restores
  the applied scheme. Nothing is written: `PaintJob.preset_preview` is read-only (returns colours,
  non-owned `blocked` ids and the `$K` cost of the for-sale ones); only ENTER/LOAD PRESET applies
  (`load_preset`, which still skips colours the pilot does not own). A preset holding a locked or
  unbought colour still previews, shows an amber `$` on its slot and says so in the hint.
  Empty slot = current paint. Dev: `--paint-dev-presets --paint-hover=N` (DEV PILOT, in memory),
  shots in `docs/screenshots/paint_preset_*.png`.
- Keyboard, gamepad, mouse and touch use the normal highlight navigation. ESC restores the colours
  the pilot had on entry (bought colours stay owned).

## Colours and ownership (`src/tournament/paint_job.gd`, `data/tournaments/paint_unlocks.json`)
- Ids 0-15: ALTPALS colours. 16: the pilot's own colours (tournament photo palette). 17+: signature
  colours, defined as a dark/mid/light ramp in the JSON.
- Owned from the start: all base colours (except ids listed in `locked_base`, empty for now) and the
  player character's own colours (id 16, plus any signature colour whose `starter_photos` lists the
  pilot photo).
- Signature colours belong to tournament champions and secret characters (Jack, Imani, Raven,
  Jaqouline, Nicoli, Ian Tavares, ICEMAN, Jazzy, Christian, Steel Claw, Angel, Selenna, Devan Shell,
  Eva Earlong, Bethany, Killian; Rekku/Zero/Rei for future story fights). States:
  LOCKED (hidden) -> beating an owner in Tournament mode (`TournamentRun.record_result`) makes it
  FOR SALE -> bought once at its provisional price ($K) -> OWNED (can be applied).
- Painting itself stays free, as in upstream.

## Save data (per pilot, `user://saves/<PILOT>.json`)
- `paint_unlocked`, `paint_owned`: arrays of colour ids. `paint_presets`: 8 slots, `null` or
  `{name, colors: [c1, c2, c3]}`.
- Presets are per pilot only (no global file): unlocks and purchases are per pilot, so a global
  preset would leak colours. Loading a preset skips colours the pilot does not own.
- Old saves migrate in `TournamentRun._read` via `PaintJob.ensure` (empty sets, 8 empty slots).
- The colours live in `color_1..3`, so the hangar entry of the active HAR follows them
  (`HarEconomy.sync_active`).

## Fights and other screens
- `TournamentRun.sim_pilot` passes signature ids (17+) through; 16 keeps the old `% 16` fallback.
  `SpriteCache.setup`, `HarStage3D`, `MenuCity3D`, plug report and mechlab resolve 17+ via
  `PaintJob.ramp`.
