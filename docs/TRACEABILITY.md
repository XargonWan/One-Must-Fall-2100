# OpenOMF → OMF:2100 traceability

Status: `planned` / `partial` / `done`. Upstream paths relative to `reference/openomf-upstream/`.

| OpenOMF | Purpose | OMF:2100 | Status |
|---|---|---|---|
| src/utils/fixedpt.h, vendored/fixedptc | 24.8 fixed-point | src/simulation/fixedpt.gd | done for used ops (mul/div/toint truncation/sqrt); trig (`ma` tag) uses float, see KNOWN_ISSUES |
| src/utils/random.c | LCG RNG | src/simulation/omf_random.gd | done (unit-tested) |
| src/engine.c, game_state.c (ticks) | tick scheduling, ms/dyntick, hit pause, slowdown, object order, collide pairs | src/simulation/sim_clock.gd, src/modes/match_sim.gd | done (arena scenes) |
| src/formats/{af,move,animation,sprite}.c, resources/{af,af_move,animation}.c | AF fighter files, sprite decode, jump coord fixup | src/har/af_file.gd (+ tools/extraction Python) | done |
| src/formats/{bk,palette,altpal}.c | arena background + palettes, player colours | src/presentation/bk_file.gd, sprite_cache.gd | partial (background, palette 0, ALTPALS colours; BK animations/hazards not used) |
| src/formats/{script,script_reader,tag_list,tag_list_helpers}.c | animation strings | src/simulation/anim_script.gd, script_tag.gd (generated) | done (unit-tested) |
| src/formats/rec.c, rec_assertion.c | replays + assertions | — | planned |
| src/game/protos/object.c, player.c | object tick, animation player and tag effects | src/simulation/sim_object.gd | done except palette/video tags (presentation) and sound playback |
| src/game/protos/intersect.c | hit pixels vs sprite pixels | src/combat/intersect.gd | done |
| src/game/objects/har.c | HAR state machine, input buffer, move matching, damage/stun/block, throws, wall hits, stun recovery | src/har/har.gd | done; cosmetic spawns (scrap/oil/dust/trail) and palette fades emitted as events only |
| src/game/objects/projectile.c | HAR projectiles | src/combat/projectile.gd | done |
| src/game/objects/{scrap,hazard}.c | scrap debris, arena hazards | — | planned (hazards off in this demo) |
| src/game/scenes/arena.c | round flow (90-tick start, ending, best of N), push_players, wall slam, defeat hook | src/modes/match_sim.gd | partial (no score, no BK announcements/hazards/screencaps) |
| src/controller/keyboard.c, controller.c | held keys → action per tick, punch/kick debounce | src/input/input_controller.gd | done |
| src/controller/ai_controller.c | CPU | src/ai/basic_ai.gd | planned (basic placeholder AI, not a port) |
