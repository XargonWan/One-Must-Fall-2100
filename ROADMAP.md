# Roadmap

Phases follow the project brief (§23). Checked = done and verified.

- [ ] **Phase 0** Research & architecture
  - [x] Pin OpenOMF reference (submodule)
  - [x] Godot 4.7.1 project (Compatibility renderer), typed GDScript, headless test runner
  - [x] Determinism primitives (Fixedpt, OmfRandom, SimClock) + tests
  - [x] Architecture & traceability drafts
  - [ ] Verify 3D model licenses (HAR_MODEL_RESEARCH.md)
  - [ ] Obtain original OMF:2097 data locally (blocker for Phase 1)
- [ ] Phase 1 Reference tools (extraction, comparison viewer)
  - [x] AF/BK extraction (Python) + runtime AF/BK/ALTPALS parsers (GDScript)
  - [ ] REC replay parser + assertion runner
- [ ] Phase 2 Jaguar visuals
  - [x] Modular 3D blockout (rest pose)
  - [ ] Animated 3D Jaguar (sprites are used in the v0.1.0 demo)
- [ ] Phase 3 Combat simulation
  - [x] Animation strings, object/player tick, har.c state machine, move strings, collisions, damage/stun/block, throws, projectiles, round flow (headless tests)
  - [x] Deterministic replay hash test
  - [ ] Port ai_controller.c (basic placeholder AI only)
  - [ ] Hazards, scrap debris, scores
- [ ] Phase 4 First playable match
  - [x] Jaguar vs Jaguar versus demo (1P vs CPU, 2P, CPU vs CPU), best of 3, HUD, debug overlays
  - [x] Sound effects (SOUNDS.DAT, upstream pan/pitch/volume/channels) + menu sounds
  - [x] All 11 original HARs playable in Versus (headless: every input special reachable, every HAR finishes a CPU match)
  - [x] Pilot/HAR selection (melee.c, MELEE.BK), VS screen (vs.c, VS.BK), arena choice ARENA0-4 (v0.2.0)
- [ ] Phase 5 Validation

## Owner decision 2026-12-22
After Jaguar, implement all original HARs: movesets first (from original AF data, HAR-agnostic sim), then 3D models. Goal: working Versus with every HAR. This overrides the brief rule "no HAR other than Jaguar in the first milestone".

## Owner requests 2026-12-22
- Menu transitions are slow: profile and fix (BK parsing / texture builds on scene change).
- After the 3D HAR models are refined: rebuild the menus in 3D.
