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
- TRADE IN (rule of `lab_menu_trade.c` / `har_economy.c`): any owned HAR can be part-exchanged for
  a different model: `money += trade_value - new_price` with `trade_value = 85 % of the traded
  HAR's base price`. Upgrade levels are NOT counted (2097 resets them; SELL is the way to cash
  them in). The new HAR is stock, takes the traded HAR's hangar slot (an active HAR stays active),
  the traded HAR is gone. Blocked when the money after the trade would be negative or for the same
  model; the hangar size never changes, so the pilot always keeps a HAR. Flow: TRADE IN in the
  console -> factory list showing the price after trade-in per HAR -> confirmation (HAR given, its
  value, HAR got, price, price after trade-in, money, money left, "upgrades are lost"). Save
  format unchanged (`hangar` entries, slim version 2). Dev: `--mechlab-menu=trade-in|trade-in-confirm`.
  Maths: `HarEconomy.trade_in/can_trade_in`, tests `tests/unit/test_trade_in.gd`.
- Layout: side panels are narrow (84/90 logical px) so the turntable HAR fills the centre
  (`HAR_ZOOM`, hangar and paint job); every label is shrunk to its frame (`text_line` width), owned
  rows draw the name plus a small ACTIVE tag instead of wrapping text.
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

## Turntable auto-fit (no clipping)
`HarStage3D.turntable_metrics` measures the skinned rest-pose vertices of the model (arms, spikes,
wings, chains): minimum enclosing circle = spin axis, farthest point = worst-case horizontal radius
over a full turn, plus the projected top/bottom at the 15 deg pitch. The square viewport always holds
`max(span, 2*radius) * 1.05`, and `turntable_fit_rect(PAINT_GAP)` picks the largest scale where
radius and height both fit between the side panels (hangar and paint). No fixed zoom. Dev: `--tt-yaw=DEG`
freezes the spin. Test: tests/unit/test_turntable_fit.gd (all 11 GLBs).

## Nova
Nova is a normal HAR everywhere: 11th BUY ROBOT entry (34000 x 1.30 without trade-in, `HAR_PRICES[10]`), hangar, trade-in, paint, Training/Versus/Arcade pick. Melee HAR page (HD): 6 + 5 grid (`MatchSetup.HAR_COLS`, `grid_move`), Nova last with a bust crop of its FIGHTR10 idle sprite. Rules kept from the original: arcade/CPU-random opponent HARs are 0..9 and Nova only appears as Kreissack's final HAR (melee.c sp_wins branch); the starting random HAR (`purchase_random_har`) stays 0..9. Screenshots: `docs/screenshots/har_select_nova_*.png`.
