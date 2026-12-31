# ASSAULT mode

Side-scrolling beat-'em-up on top of the unchanged OMF fight rules ("Streets of Rage" style). Not in the main
menu yet: for now it is the always-available, repeatable **test mission** on the Campaign MISSIONS page.

## Test mission: Assault on Mining Spot 2034 VF9

Location: the mining spot on the near-Earth asteroid **2034 VF9** (nav location `vf9`) (an invented provisional designation in
the style of the ESA/NASA minor-planet lists). Data: `data/assault/2034vf9.json`.

- The map is a very long asteroid (6400 px, ~20 screens) in space: Earth and the Sun on the sky, mining
  derricks, habitat domes, tank farms, conveyors, flood-lights, regolith with craters and rails.
- The player walks **left / right / up / down** (depth lanes, 40 px band; lane 0 = far edge).
- Enemy HARs enter from **both sides** in waves (2-4 per wave, at most `max_alive` = 4 at once). A wave locks
  the screen until it is cleared (`lock_waves`), then a flashing GO >> cue appears.
- Win: reach the far right end of the map, where a green holo sign shows

  ```
  GO
  >>
  ```

  in the style of the menus (MenuHud green, cut corners, glow). Lose: the player's HAR is KO'd.
- Reaching the sign needs no kill count; defeated enemies are only shown as "HOSTILES DOWN n / total".

## Mission flow in the Campaign (generic for every mission)

1. **MISSIONS** tab: ACCEPT makes the mission active (`state.mission`). It does not start anything: it plots the
   route. NAVIGATION opens with the new route selected and the chart shows the mission place with an amber ring.
2. Mission places and their routes (`nav.json`: location field `mission`) exist only while the mission is active, or
   while the ship is docked there (so it can always fly back): `CampaignNav.visible_location/visible_route`.
   Here: asteroid 2034 VF9 near Earth, route "Mining run" (14 LY, 45 min, $12).
3. Fly the route like any other flight. Docked at the place, NAVIGATION lists **BEGIN: Assault on Mining Spot 2034 VF9**
   as its first row; that starts the scene.
4. Winning completes the mission (accept it again to repeat); a KO keeps it active for a retry. ABANDON removes the route.
   Like every Campaign fight, the HAR enters with its CURRENT integrity and keeps the damage (CampaignFight.outcome); a KO with no other ready HAR tows the ship to the nearest port and opens repairs. No money or reputation changes.

## Enemies

- Every enemy is a pilot with a HAR; the HAR is painted with the **pilot's colours**.
- **Generic pilots** (pirates, HYDRA, WAR; colours/HAR pools in the mission file) can appear any number of times.
  **Named pilots** (the 10 original pilots, Imani, Akari) appear **at most once per run**.
- **Scaled enemies**: pilot stats (power, agility, endurance) are divided by `stat_divisor` (3, integer, min 1)
  and so is their HP (`vitality_percent` = 33). Damage/stun are not scaled directly: they follow the
  (reduced) power through the normal OMF formulas.
- The enemy brain (`AssaultAi`) walks into the player's lane, attacks only with the closest
  `ATTACK_TOKENS` (2) enemies at a time and adapts its reach after a miss; dizzy enemies mash buttons.

## Hits: one attack touches everyone

OMF keeps one `damage_done` flag per attacker (one victim per hit window). `AssaultSim._collide_pair` keeps a
victim set per attacker and hit window, so a kick/punch/charge/leap/flight damages **every** enemy its hit pixels
touch (also overlapping ones, also while moving through a crowd). **Grabs stay single**: a CAT_CLOSE move that
connected, or a HAR holding a victim (`throw_duration`), cannot touch anyone else. Projectiles stay one victim each.
This is the same rule as Ikemen GO (`HitDef.hitonce`: 0 = hits every target in range, default 1 only for throws, which
drop all other targets on connect; src/char.go hitDetection/hitPrecheck). `AssaultSim.multi_hit = false` restores plain
OMF. Dev matrix of every move of every HAR vs three enemies: `tools/dev/assault_multihit_probe.gd`. Moves that still
touch fewer than three are geometry (a flip kick or Gargoyle's flight arcs over the third enemy) or grab-like.

## Controls

| Action | Keyboard P1 | Pad |
|---|---|---|
| Walk / change lane | arrows (up/down = depth) | d-pad / left stick |
| Punch / kick | A / S | X,Y / A,B |
| **Jump** (own button: up is lane walking) | **D** | **shoulder buttons / right trigger** |
| Pause | ESC | Start |

P2 has `p2_jump` (U) for later co-op. Touch controls have no jump button yet.

## Architecture

- `AssaultSim` (`src/modes/assault_sim.gd`) extends `MatchSim` with N fighters. `Har.enemy` is retargeted every
  tick and swapped to the real attacker around each collision pair (OMF damage/throw maths read `enemy_har()` as
  "the other fighter"); collisions only happen between the two teams and within `LANE_TOL` (10) depth px;
  walls are the whole map (`MatchSim.wall_left/right`, used by `Har`, `SimObject`, `Projectile`). Jump input is
  fed as `ACT_UP` via `InputSetup.held_assault`. Deterministic (integer maths, seeded `OmfRandom`).
- `AssaultMission` builds the roster/waves from the mission JSON and the player's pilot from the Campaign
  profile (HAR, upgrades, colours, current integrity; damage is written back on leaving).
- `scenes/modes/assault.gd`: procedural parallax space/asteroid background, one shared `HarView3D` (new
  `add_fighter` / `remove_fighter` slots, per-fighter floor line and depth), HUD in the holo style.
- `AssaultRun`: hand-over from the Campaign cockpit (and back).

Dev: `godot --path . res://scenes/modes/assault.tscn -- --assault-bot --assault-seed=3 --assault-x=6190
--assault-hp=2`, headless probe `tools/dev/assault_probe.gd`, cockpit probe `tools/dev/campaign_missions_probe.tscn`.

## Known gaps

- Special-move 3D effects (`HarFx`) are not hooked up (projectiles fall back to nothing); sprite fallbacks are off.
- No boss, no pickups, no co-op, no touch jump button, no dedicated music (plays the Campaign theme).
- Enemy balance is a first pass (scripted bots lose to waves 2-3; a human dodging in lanes does much better).
