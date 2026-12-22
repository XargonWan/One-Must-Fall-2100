# OpenOMF → OMF:2100 traceability

Status: `planned` / `partial` / `done`. Upstream paths relative to `reference/openomf-upstream/`.

| OpenOMF | Purpose | OMF:2100 | Status |
|---|---|---|---|
| src/utils/fixedpt.h | 24.8 fixed-point | src/simulation/fixedpt.gd | partial (mul/div/conv) |
| src/utils/random.c | LCG RNG | src/simulation/omf_random.gd | done (unit-tested) |
| src/engine.c, game_state.c (ticks) | tick scheduling | src/simulation/sim_clock.gd | partial |
| src/formats/{af,bk,animation,script,move,tag_list}.c | original data parsers | tools/extraction (Python) | planned |
| src/formats/rec.c, rec_assertion.c | replays + assertions | src/simulation replay + tests/regression | planned |
| src/game/protos/player.c | input → HAR actions | src/input, src/combat | planned |
| src/game/objects/har.c (3020 lines) | fighter state machine, hits | src/har, src/combat | planned |
| src/game/protos/object.c, intersect.c | movement, collision | src/combat | planned |
| src/game/objects/{projectile,scrap,hazard}.c | projectiles, scrap, hazards | src/combat | planned |
| src/game/scenes/arena.c | round flow | src/modes | planned |
| src/controller/ai* | CPU | src/ai | planned |
