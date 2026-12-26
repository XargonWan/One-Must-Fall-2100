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
| src/game/protos/object.c, player.c | object tick, animation player and tag effects | src/simulation/sim_object.gd | done except palette/video tags (presentation); `s` sound tag emits upstream sound_opts (l, sb, sf, sp, sc, sd, sa, sl/se) |
| src/game/protos/intersect.c | hit pixels vs sprite pixels | src/combat/intersect.gd | done |
| src/game/objects/har.c | HAR state machine, input buffer, move matching, damage/stun/block, throws, wall hits, stun recovery | src/har/har.gd | done; cosmetic spawns (scrap/oil/dust/trail) and palette fades emitted as events only |
| src/game/objects/projectile.c | HAR projectiles | src/combat/projectile.gd | done |
| src/game/objects/{scrap,hazard}.c | scrap debris, arena hazards | — | planned (hazards off in this demo) |
| src/game/scenes/arena.c | round flow (90-tick start, ending, best of N), push_players, wall slam, defeat hook | src/modes/match_sim.gd | partial (BK announcements READY/ROUND/number/FIGHT/YOU WIN/YOU LOSE + tick timer done in match_sim.gd + src/combat/announcement.gd, HD own-art frames drawn by src/presentation/announcement_hd.gd; no score/hazards/screencaps) |
| src/controller/keyboard.c, controller.c | held keys → action per tick, punch/kick debounce | src/input/input_controller.gd | done |
| src/controller/ai_controller.c | CPU | src/ai/basic_ai.gd | planned (basic placeholder AI, not a port) |
| src/formats/sounds.c, resources/sounds_loader.c | SOUNDS.DAT (u8 PCM, freq = 1000000/(256-key)) | src/audio/sound_bank.gd | done (unit-tested) |
| src/audio/audio.c, backends/sdl/sdl_backend.c, sound_opts.h | 3 channels, priority eviction, skip/stop duplicate, forced channel, volume, Mix_SetPanning, pitched_samplerate, pan sweep | src/audio/sfx.gd (autoload Sfx) | done except object-follow panning |
| src/game/gui/menu.c, button.c (sounds) | menu move 19 / activate 20 | scenes/ui/main_menu.gd | done |
| src/formats/language.c | ENGLISH.DAT strings | src/presentation/omf_language.gd | done |
| src/resources/pilots.c, game/common_defines.c | pilot stats/colours, pilot/HAR names | src/modes/match_setup.gd | done |
| src/game/scenes/melee.c | pilot + HAR selection (MELEE.BK), 1P CPU pick, Nova cheat (2D only; HD lists Nova as a normal cell) | scenes/modes/melee_select.gd | partial (palette-range fade approximated, stat cheat and colour hotkeys not ported) |
| src/formats/bk.c (soundtable) | BK sound translation table, used as the announcement objects' STL | src/presentation/bk_file.gd, src/simulation/sim_object.gd (`stl`) | done |
| src/game/scenes/vs.c | VS screen, 2P arena selection, 1P insults, 1P arena cycling | scenes/modes/vs_screen.gd | partial (no scientist/welder ambient objects, no tournament plug screen) |
| src/game/scenes/vs.c (plug branch: scientist/welder/gantry, cb_vs_spawn_object) + protos/player.c (d, m, x=/y=, r, br) | tournament plug report gantry crew | scenes/tournament/plug_report.gd, src/presentation/bk_ambient.gd | ported (spark crackle SOUNDS.DAT 14 is an OMF:2100 addition; upstream plays none) |
| src/game/scenes/arena.c (ARENA0-4) | arena per gs->arena, arena music | scenes/modes/versus_proto.gd | done for background/music; hazards planned |
