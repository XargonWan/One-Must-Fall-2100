# Architecture

## Layers
```
input ──► simulation (authoritative, integer-only, headless) ──► presentation (Godot 3D, interpolated)
```
- `src/simulation`, `src/combat`, `src/har`, `src/input`, `src/ai`: no Node/3D dependencies, `RefCounted` only, runnable with `godot --headless`.
- `src/presentation`: reads sim snapshots; never writes to them.
- Godot 3D physics is not used for combat. Logical space is 2D integer/fixed-point.

## Timing (from OpenOMF @ 16f10739)
- OpenOMF simulates in discrete *dynamic ticks* (`game_state_dynamic_tick`). The wall-clock length of a tick is variable: `game_state_ms_per_dyntick()` = `0x800 + 0x3c00 - speed*0x3c00/0xf00` in 24.8 fixedpt, where `speed = setting + 5`; hit-pause/slowdown stretch it. Menus use a separate static tick of 10 ms.
- Therefore **gameplay timing is defined in ticks, not milliseconds.** `SimClock` converts wall time to ticks; the sim never sees wall time. Default tick length will be pinned once the original default speed setting is confirmed (open item, see below).
- Max 10 ticks per rendered frame, as upstream.

## Determinism
- Arithmetic: `Fixedpt` (24.8, mirrors upstream `fixedpt`), ints only, no floats in sim.
- RNG: `OmfRandom`, the exact upstream LCG; seed part of serialized state.
- State must be fully serializable (dictionary/PackedByteArray) → replays, rollback, snapshots.

## Regression strategy
OpenOMF already ships a replay-with-assertions system: `rectests/*.REC` run by `run_rectests.sh` using `rec_assertion` (attributes: x/y pos, x/y vel, state id, animation id, health, stamina, opponent distance, direction, rng seed). OMF:2100 will parse the same `.REC` files (+ assertions) and run them through its own sim, comparing the same attributes per tick. This is a stronger oracle than inventing scenarios. Needs original game data locally.

## Native-code decision
Upstream is C with `fixedpt`, so a GDScript port with 24.8 ints is feasible. No native component for now; revisit after profiling of Phase 3.

## Open items
- Default speed setting → ms/tick.
- Original data not available on this machine yet (needed for Phase 1).
- Model licenses (see HAR_MODEL_RESEARCH.md).
