# Campaign navigation

`CampaignNav` follows [the campaign contract](CAMPAIGN.md). Call `init` once for a new profile, never on restore. Persist the entire dictionary including `destination`, `route`, `credit`, `seed`, NPC order, `travel` and `encounter`. UI calls `options` for `navigation` or `reputation`, passes back the action token to `apply`, then saves. Rejected tokens cannot purchase arbitrary quantities. `capacity(s)` returns the tank limit. Time is minutes; stop advancing during blocking menus. An advance stops on interception or docking, discarding unused minutes. Fleet owns timed jobs, emergency repairs and loot contents; the fight bridge owns combat, not its economic effects.

## Balance and recovery

All `data/campaign/nav.json` numbers and economic assignments are provisional, not canon. Bidirectional routes share one geometry. Positive local price indicates both pump and dock work. Jupiter is scenery. The `requires` dictionary specifies minimum standings; never gate the last exit or a storage site. Departure debits the leg once, reserving the cheapest unconditional path from a dry waypoint to a pump. Engine efficiency reduces fuel by percentage points (round up), power increases speed, tank levels add capacity. A dry waypoint has no store or work.

Credit covers only the shortfall for the cheapest direct pump-to-pump journey and locks until repayment. Dock shifts below the recovery threshold cost time, pay into the signed balance and require no HAR. No fuel resale or interest. Pirates take at most 10% of positive funds, capped by faction data. No deployable HAR means automatic retreat with normal loss economics, not a blocking encounter. No equipment is liquidated.

## Traffic

NPC phase derives from saved offset, minute and faction speed (percent of baseline); ships reverse at endpoints. Detection uses integer thousandths along the same route, not screen distance at crossing lines. Activity counts determine density; absent factions have zero traffic. On first contact per ship per leg, `OmfRandom` rolls faction chance. Absolute cooldown survives arrival. HYDRA can be disabled by removing its activity; its hostility ignores standing. Estimates use the authored security label, not a guaranteed outcome. Only presentation samples floating-point curves. Keep route IDs and NPC order stable across saves. Future missions, fixer content, orbital physics and cross-route pursuits are out of scope.

Run `godot --headless --path . -s tests/unit/test_runner.gd -- --only=test_campaign_nav` after editor import. Tests cover reserves, emergency debt, paid fuel, stale actions, upgrades, deterministic movement across JSON, reputation, interceptions, damage, theft, single-use rewards and loot.
