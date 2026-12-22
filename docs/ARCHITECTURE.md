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
- Therefore **gameplay timing is defined in ticks, not milliseconds.** `SimClock` converts wall time to ticks; the sim never sees wall time. Default speed setting is 5 (settings.c), so `speed = 10` and **28 ms per tick** in arenas (~35.7 ticks/s); KO slowdown drops speed by 10 for 12 ticks (68 ms/tick). `MatchSim.ms_per_tick()` computes it, the presentation feeds it to `SimClock`.
- Max 10 ticks per rendered frame, as upstream.

## Determinism
- Arithmetic: `Fixedpt` (24.8, mirrors upstream `fixedpt`), ints only, no floats in sim.
- RNG: `OmfRandom`, the exact upstream LCG; seed part of serialized state.
- State must be fully serializable (dictionary/PackedByteArray) → replays, rollback, snapshots.

## Regression strategy
OpenOMF already ships a replay-with-assertions system: `rectests/*.REC` run by `run_rectests.sh` using `rec_assertion` (attributes: x/y pos, x/y vel, state id, animation id, health, stamina, opponent distance, direction, rng seed). OMF:2100 will parse the same `.REC` files (+ assertions) and run them through its own sim, comparing the same attributes per tick. This is a stronger oracle than inventing scenarios. Needs original game data locally.

## Native-code decision
Upstream is C with `fixedpt`, so a GDScript port with 24.8 ints is feasible. No native component for now; revisit after profiling of Phase 3.

## Combat simulation (Phase 3, Jaguar demo)
- `MatchSim` (src/modes) = game_state + arena: per tick `arena_dynamic_tick` (push_players, round state) → `har_act` per player → cleanup → advance animations → `object_move` → pairwise collide → apply frames (`har_tick` + tag effects) → `tick++`. Hit pause (4 ticks) skips whole ticks.
- `SimObject` (object.c + player.c) runs the animation strings; `Har`, `Projectile`, `FxObject` override the C callbacks (act/move/collide/finish/tick).
- Data is parsed at runtime from the original files (AF/BK/ALTPALS) found by `OriginalData` in git-ignored `assets/original/unlicensed/` (copied by `tools/extraction/extract_local.py`). Without them the Versus screen shows a fallback layout; CI builds contain no original data.
- HAR-agnostic: `OriginalData.load_af(id)` loads any FIGHTR0..10.AF; each `Har` clones the move table and applies `har_create`'s per-move animation-string selection. Only upstream's own HAR-id checks exist (Gargoyle jump stride, Nova projectiles/landing).
- Inputs: `InputController` reproduces keyboard_poll + controller_cmd (one action per tick, punch/kick edge-triggered, ACT_STOP when idle). AI and replays feed the same held-bit interface, so the sim is replayable from per-tick held bits + seed; `MatchSim.state_hash()` is used by the determinism test.
- Presentation (scenes/modes/versus_proto.gd) only reads sim state: sprites decoded per player palette, OMF object_render placement rules, HUD, F1 debug (hit pixels, sprite boxes, anim/frame/state), F2 cycles the fighter view: original sprites / posed 3D models (`src/presentation/har_view_3d.gd`, recolour `har_recolor.gdshader`, pose per (anim id, sprite id) from `data/hars/<har>/poses.json`, sprite fallback for unposed frames) / both overlaid. The 3D view is read-only: positions, facing, animation and sprite ids come from the sim.

## Open items
- Model licenses (see HAR_MODEL_RESEARCH.md).
