# Known issues and deviations from OpenOMF

Versus demo with all 11 HARs (v0.2.0). Upstream = OpenOMF @ 16f10739.

## Simulation
- Arena hazards, scrap/oil debris objects, landing dust and motion trails are not simulated as objects. Upstream draws them from the *global* `rand_int` (not `gs->rand`), so gameplay state is unaffected; we emit events instead.
- HAR palette effects (`pd/pe/ptd/ptp/ptr/pa`, `bp*` tags) and positional lighting are not implemented (visual only).
- `ma` tag (spawn angle) uses float cos/sin instead of fixedptc trig. Jaguar does not use `ma`.
- Pilot stats come from OpenOMF's `pilot_get_info` for the pilots picked on the melee screen (default Crystal/Steffan with dev autostart). Tournament-mode code paths (`is_tournament`) are not ported.
- `push_players` stops when both HARs are pinned against the same wall (upstream loops; cannot happen in practice).
- Score/combo counters (`chr_score`) are not ported.
- No REC (`rectests/*.REC`) comparison yet: the parser and assertion runner are planned, so fidelity is backed by code review against upstream plus behaviour tests, not by per-tick oracle data.
- Fire/ice moves (`POS_FIRE_ICE_*`) are always disallowed (no Fire Pit fire/ice in versus).
- Scrap/destruction finishers are reachable by input only after the final KO, as upstream; the CPU never attempts them.

## Presentation
- Sound effects: object-follow panning (`sa` tag, sound ids < 10 follow the emitting object) is not implemented; the pan stays at the start value. Pan/volume are baked into a stereo copy of the sample instead of SDL_mixer channel effects (same gains). Arena music plays when the local OGG exists.
- 3D fighters (F2: sprites / 3D / overlay) are posed from a fitted pose library (one pose per original sprite frame, screen-plane bone angles, see docs/comparison/POSE_LIBRARY.md). Poses are fitted to silhouettes automatically, not hand keyed: frames where the sprite turns the torso towards the camera, rolls or uses foreshortening reach only IoU 0.4-0.7 and can look odd (limbs folded flat). Frames without a pose (corrupt sprite headers, vertical flip, scaled sprites) fall back to the original sprite for that frame.
- No interpolation between pose frames: the models switch pose with the sprite frame, as the original does.
- 3D projectiles, effects, shadows and hit sparks are still the 2D sprites/primitives; HAR shadows stay the flattened sprite.
- Recolour shader uses the player palette ranges with banded lambert shading; fixed (non-paint) parts use a neutral metal ramp, not the arena palette.
- Round timer shows elapsed seconds: OMF:2097 has no round time limit.
- Announcer: READY / ROUND + number / FIGHT / YOU WIN / YOU LOSE are the arena BK animations (ids 11, 6+7, 10, 9, 8) with their voice samples, as in arena.c. Upstream has no KO, winner-name, 1P/2P or scrap/destruction announcer animations in the arena BKs (DESTRUCTION/SCRAP are `chr_score` texts, not ported); text banners remain only as fallback when ARENA*.BK is missing. Like upstream, 2P matches always show YOU WIN and demo always YOU LOSE. Animation `x` tags are ignored (upstream only scales by `y`). The graphics are drawn from own-art HD frames (assets/ui/announcements/bk<anim>_<sprite>.png, tools/art/announcements/build_announcements.py) at the BK sprite's rect/blend; `--announce-original` draws the 2097 sprites, which also remain the fallback. HD lettering is Russo One emboldened, not a copy of the 2097 letterforms; the small dark ornament shards the originals show inside letter counters are not reproduced.
- Shadows are a darkened, flattened copy of the sprite (upstream uses remap tables).
- The CPU opponent (`src/ai/basic_ai.gd`) is a simple placeholder, not a port of `ai_controller.c`.

## Selection screens
- Melee (melee.c): the page fade darkens the whole screen; upstream darkens only palette range 0x00-0x5F. Nova is a normal 11th cell on the HD HAR page (6 + 5 grid, no cheat); the 2D fallback (`--menu-2d`/F4) keeps the original hidden Nova cheat because its BK grid has only 10 cells. Pilot-stat cheat (kick + direction after visiting all pilots) and the 1-6 player colour hotkeys are not ported. Menu scenes run at a fixed 10 ms tick.
- 1-player mode picks a random CPU pilot (not the player's) and HAR as upstream, but the single-player progression (`sp_wins`, Kreissack/Nova unlock) is not ported. Punch+kick (undo) needs the other button held when pressing.
- VS screen (vs.c): scientist, welder and gantry ambient animations and the tournament plug report are not shown. After a 1P/2P match the game returns to the melee HAR page (no scoreboard/newsroom).
- CPU vs CPU demo picks random pilots, HARs and arena with Godot's RNG (upstream uses `rand_int`).

## Owner design notes (OMF:2100 changes, to apply after the faithful 2097 port)
- Dr. Lynn Yarr replaces the original professor/scientist who repairs the robots (VS screen / repair role). She is NOT a rival pilot: never add her to opponent lists.
- New owner-made pilot portraits replace the originals in the melee screen (big portrait and grid thumbnails; F3 toggles back to the originals).
