# Tournament economy: OMF 2097 vs OMF 2100
Money is in $K. Sources: `reference/openomf-upstream/src/game/scenes/mechlab/` (`har_economy.h` L24 prices, `har_economy.c`, `lab_menu_trade.c`, `lab_menu_customize.c`). Implementation: `src/tournament/har_economy.gd` (`HarEconomy`).

| Item | 2097 formula (upstream) | 2100 implementation |
|---|---|---|
| HAR price table | `har_prices[11]` (har_economy.h:24) = 20000, 36000, 26000, 28000, 29000, 32000, 25000, 30000, 24000, 22000, 75000 (Nova) | `HAR_PRICES`; Nova 34000 (see below) |
| Plain purchase (no trade-in) | `har_prices[i]` | **`har_price(h)` = (price x 130 + 50) / 100** (+30 %, round half up; exact since prices are multiples of 1000) |
| Trade-in value | `(har_prices[id] * 85) / 100` (har_economy.c:165) | same, `calculate_trade_value` / `trade_in_value` |
| Trade-in price paid | `money += trade_value - har_prices[new]` (lab_menu_trade.c:34/67), upgrades lost | **`har_price(h, true)`** = unmodified 2097 table; `price_after_trade_in`, `money_after_trade_in`, `trade_in` |
| Upgrade price | `upgrade_price[har] * level_mult[lvl] * {2 arm/leg, 3 stun, 5 armor}` | unchanged (`upgrade_price`) |
| Sell level | 70 % of current-level price | unchanged (`sell`, `sell_refund`) |
| Sell upgrades on trade value | `(sum of level prices * 85) / 100` | unchanged (`calculate_upgrades_value`) |
| Training | `TRAINING_PRICES[stat]` | unchanged |
| Repair | `int((w/37 + 0.77) * repair_mult[har] * damage*0.55)` | unchanged formula; Nova mult 1.42 -> 1.20 |
| Winnings | `calculate_winnings` (har_economy.c:209) | unchanged (still uses `har_prices[0]`, 2097 table) |
| Enemy / random start HAR | `har_prices` | unchanged, 2097 table (not player purchases) |

Decision: the owner's +30 % is the penalty for NOT trading in, so only plain purchases (BUY ROBOT shop, hangar buy confirmation, list hint, price panel) use +30 %. Every trade-in screen uses the 2097 table. All UI reads `HarEconomy.har_price`. Campaign `fleet.gd` has its own market and is untouched.

## Prices (2097 / buy +30 % / trade-in)
Jaguar 20000/26000, Shadow 36000/46800, Thorn 26000/33800, Pyros 28000/36400, Electra 29000/37700, Katana 32000/41600, Shredder 25000/32500, Flail 30000/39000, Gargoyle 24000/31200, Chronos 22000/28600, Nova 34000/44200 (trade-in = 2nd number's base).

## Nova (no longer special)
| | before | after |
|---|---|---|
| price | 75000 | 34000 (top tier: Shadow 36000, Electra 32000) |
| upgrade base price | 700 | 400 (range of others 330-500) |
| repair multiplier | 1.42 | 1.20 (range 1.0-1.27) |
| max levels (arm spd/leg spd/arm pow/leg pow/stun/armor) | 6/6/7/7/6/7 | unchanged, already within the others' range |

Nova stays purchasable; arcade-only roles (Kreissack final HAR, not random opponent) are unchanged. Not verified: AF-file combat stats (health/speed in the .AF data) and AI behaviour were not changed.
