# OMF:2100 design: HANGAR and TUNING (deliberate deviations from OMF:2097)

Owner request. The 2097 mechlab lets the pilot own exactly one HAR: BUY/SELL change upgrade
levels, TRADE ROBOT (BUY menu, `lab_menu_trade.c`) swaps the HAR for one of up to five random
affordable ones and resets all upgrades. OMF:2100 replaces this with a garage.

## HANGAR (main mechlab, slot of the original SELL button)
- The pilot owns a list of HARs (`pilot.hangar`, entries: `har_id`, the six upgrade levels,
  `color_1..3`, `damage`) and `pilot.hangar_active` (index). The active entry is mirrored in the
  pilot's own fields, so the whole 2097 economy/fight/enemy code is unchanged; `TournamentRun.save()`
  syncs it back (`HarEconomy.sync_active`).
- SWITCH: the highlighted owned HAR becomes active (each HAR keeps its own levels and colours).
- SELL: any owned HAR while at least one other is owned; selling the active one switches to another
  first. Price = original total value (`har_economy.c`): 85 % of the HAR price (trade value) + 85 %
  of the paid upgrade levels.
- BUY ROBOT: factory list of all 11 HARs at the original `HAR_PRICES`, stock (no upgrades), the
  pilot's colours; the random 5-HAR trade offer (`har_trades`) is not used by the hangar.
- Damage is stored per HAR for the format; the 2097 flow repairs after every fight (repair cost),
  so it is always 0 for now.
- Save migration: a save without `hangar` gets one entry = its current HAR (`HarEconomy.ensure_hangar`,
  called on load and tournament start).
- Screen: owned list (left), the highlighted HAR turning in T-pose on the platform in its colours
  (3D), value + levels (right), SWITCH/SELL/BUY ROBOT/DONE in the console. Highlight selection by
  keys/gamepad/hover/touch like every holo mechlab screen. Dev: `--dev-hangar` (DEV PILOT only,
  adds money and two HARs) and `--mechlab-menu=hangar|shop|tuning`.

## TUNING (main mechlab, slot of the original BUY button)
- Same grid as the 2097 BUY menu (colours, six upgrades, DONE at the original positions); the
  TRADE ROBOT button slot becomes the `MODE: BUY / MODE: SELL` switch.
- BUY raises a level at the original price; SELL lowers it and refunds 70 % of the level price,
  the upstream SELL rule (`lab_menu_customize.c`).

## 2D original fallback (F4 / `--menu-2d`)
The 2D screen is the untouched 2097 mechlab: BUY, SELL and TRADE ROBOT as in the original. Hangar
and Tuning are HD only; trading in 2D replaces the active hangar entry (the traded HAR leaves the
garage), so both paths share one save format.
