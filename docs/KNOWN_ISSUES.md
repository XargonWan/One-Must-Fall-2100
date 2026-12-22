# Known issues and deviations from OpenOMF

Jaguar vs Jaguar demo (v0.1.0). Upstream = OpenOMF @ 16f10739.

## Simulation
- Arena hazards, scrap/oil debris objects, landing dust, motion trails and the "you win/you lose" announcement objects are not simulated as objects. Upstream draws them from the *global* `rand_int` (not `gs->rand`), so gameplay state is unaffected; we emit events instead.
- HAR palette effects (`pd/pe/ptd/ptp/ptr/pa`, `bp*` tags) and positional lighting are not implemented (visual only).
- `ma` tag (spawn angle) uses float cos/sin instead of fixedptc trig. Jaguar does not use `ma`.
- Pilot stats: versus uses OpenOMF's `pilot_get_info` values for Crystal (P1) and Steffan (P2); no pilot select yet. Tournament-mode code paths (`is_tournament`) are not ported.
- `push_players` stops when both HARs are pinned against the same wall (upstream loops; cannot happen in practice).
- Score/combo counters (`chr_score`) are not ported.
- No REC (`rectests/*.REC`) comparison yet: the parser and assertion runner are planned, so fidelity is backed by code review against upstream plus behaviour tests, not by per-tick oracle data.
- Fire/ice moves (`POS_FIRE_ICE_*`) are always disallowed (no Fire Pit fire/ice in versus).
- Scrap/destruction finishers are reachable by input only after the final KO, as upstream; the CPU never attempts them.

## Presentation
- No sound effects yet (SOUNDS.DAT not decoded); sim emits sound events with upstream ids. Arena music plays when the local OGG exists.
- Round timer shows elapsed seconds: OMF:2097 has no round time limit.
- READY/ROUND/FIGHT/KO are text banners, not the BK announcement animations.
- Shadows are a darkened, flattened copy of the sprite (upstream uses remap tables).
- 3D blockout (F2) is the static rest pose placed at the HAR position; it is not animated.
- The CPU opponent (`src/ai/basic_ai.gd`) is a simple placeholder, not a port of `ai_controller.c`.
