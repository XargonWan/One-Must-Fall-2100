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
- [ ] Phase 2 Jaguar visuals
- [ ] Phase 3 Combat simulation
- [ ] Phase 4 First playable match
- [ ] Phase 5 Validation

## Owner decision 2026-12-22
After Jaguar, implement all original HARs: movesets first (from original AF data, HAR-agnostic sim), then 3D models. Goal: working Versus with every HAR. This overrides the brief rule "no HAR other than Jaguar in the first milestone".
