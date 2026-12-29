# Roadmap

- [ ] **Campaign — engine range per jump.** Engine tier limits the distance (light-years) covered in a single jump, independently of fuel capacity. Lower-tier engines must stop at intermediate POIs on longer journeys. Show reachable legs and required stops in the route preview.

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

## Done: Android on-screen touch controls (2026-12-26)
Overlay autoload shown automatically without a gamepad, CONFIGURATION > TOUCH, APK gate in release.yml: docs/design/TOUCH_CONTROLS.md. Open: test on a real phone.

## Owner decision 2026-12-22
After Jaguar, implement all original HARs: movesets first (from original AF data, HAR-agnostic sim), then 3D models. Goal: working Versus with every HAR. This overrides the brief rule "no HAR other than Jaguar in the first milestone".

## Owner requests 2026-12-22
- Menu transitions are slow: profile and fix (BK parsing / texture builds on scene change).
- After the 3D HAR models are refined: rebuild the menus in 3D.
- 3D main menu target look: night 3D city (lit windows, blue glowing skyline, rooftop crowd silhouettes), the 3D HAR (Jaguar, victory pose arm raised) standing on a rooftop on the LEFT like the original MAIN.BK, menu frame on the right. Visual reference: Sidnify OMF 2097 remix video (youtube K3Jf4i4jG4U, 3D by Attila "Dey" Deák, CC BY-NC-SA); inspiration only, build our own assets. Local copy of the frame: reference/local/art_direction/menu3d_ref_sidnify.jpg (not committed).
- 3D menu shows MenuHarPreference.current() (HAR owned in the latest Tournament save > last HAR used by a human > Jaguar) in victory pose with its colours.
- Menu UI style: cyberpunk HUD like Cyberpunk 2077 menus but GREEN: dark translucent panels, thin glowing outlines with angled/cut corners, left category column + right item rows with right-aligned values, selected row highlighted, bottom hint bar with key glyphs (e.g. [ENTER] SELECT, [ESC] BACK), small version/hotkey labels in corners. Accent green on near-black; cyan/white for selection.
- After the model refinement: glowing eyes/visors on every HAR like the reference frame (reference/local/art_direction/menu3d_ref_sidnify.jpg: bright emissive eye slits with soft bloom). Separate emissive eye material/vertex channel, colour configurable, in fight and menu.

- Owner: OMF:2100 has NO 2D mode. Original 2097 assets (sprites, BK screens, F4 2D menus, music) are temporary fallbacks only and will be removed once our own assets cover them; no user-facing option to pick them.

## Next: HAR materials (owner, after the model rebuild)
Robots must not look like plain plastic: per-part materials inside the recolour shader (src/presentation/har_recolor.gdshader). Painted armour = metallic paint (medium metallic, low-medium roughness, clear-coat sheen); joints, pistons and bolts = bare steel/chrome; dark parts = rubber/carbon; eyes and lights = emissive; subtle edge wear, scratches and panel lines via small tiling detail normal/roughness maps; baked AO for depth. The recolour channels keep driving the paint colour. Apply after every HAR is rebuilt and approved.

Owner, 2026-12-27: when ALL robots are finished, the next job is the robots' MATERIALS and SPECIAL EFFECTS (materials above, plus the per-robot FX: Chronos head/grip, Electra jump/discharge, Pyros idle/incandescence, Shadow real shadow), before anything else.

## Next after materials: 3D ARENAS (owner, 2026-12-27)
Once robot materials and FX are finished, REDRAW THE ARENAS IN 3D keeping the SAME MOOD, COLOURS and DETAILS as the 2D originals, but EXTENDING them LATERALLY beyond the playfield. The playable field stays EXACTLY the same size (same width, floor line, bounds, camera framing of the 2097 replica). Work one arena at a time, compare with the original backgrounds (local reference only), and keep dynamic camera/parallax working.
Status: arena 4 polished (dunes/clouds/chains/dust, Settings row ARENA 3D, default OFF); done, needs owner approval. Newsroom screencap path left on 2D.

## Later: location-based HAR damage (owner, after materials)
Show damage on the 3D HAR where it was hit: dents, scratches, scorch marks, cracked/chipped paint exposing bare metal, sparks/smoke from heavily damaged parts. Hit location from the sim hit point mapped to the nearest bone/part; per-part damage accumulates during the match (presentation only, sim untouched) via shader damage masks (dent normal + scorch/scratch decals) per part. In tournament mode it can persist between fights and be cleared by the Mechlab repair (links with the HAR damage value).

## Queue (owner, one HAR at a time)
1. Jaguar joints: the grey joint pieces (shoulders, elbows, wrists, waist/hips, knees, ankles) must be like the original: BALLS or SPRING/coil-like segments, and ATTACHED (touching both limb parts, no gaps), see owner screenshot with arrows at shoulders, elbows, belt, hips, knees, ankles. Compare with sprites and HD.
2. Chronos: arms/hands rebuilt from the sprites (elbow bend, fists in front), idle/punch/kick poses, kick leg, and HEAD POSITION wrong in some frames (owner). Use the original-game capture method (docs/comparison/RUNNING_ORIGINAL.md) to compare.
   Reference for item 1: OMF Remastered (Jared-woodruff) models the Jaguar from sprites in tools/blender/originals/models/jaguar.ts (fetch with `gh api repos/Jared-woodruff/OMF-2097-Remastered/contents/<path>`; local clone is partial): gold BALL joints (shoulder r3.2, elbow r2.5, wrist r1.9, hip r3, knee r2.9, ankle r2.6), two gold CYLINDERS as waist, tapered box limbs, wedge fins behind the shoulders. Use only as measurements/cross-check, no copying of code.
   Shredder: the HANDS must be DETACHABLE (separate objects/bones) because several moves throw them as projectiles; build the model with hands as independent parts that can leave the arm, and have the throw projectile render the 3D hand (check which Shredder AF moves/objects fly the hands).
   Thorn: some animation frames confuse an ARM with a LEG (owner): re-check every pose frame by frame (sprite|3D|blend), limb assignment per frame, then re-solve.
   Thorn (owner, 12-26): (1) a LEG seems to go into the MOUTH in some frames (leg chain posed up to the head: limb swap, see THORN_DETAILS.md limb swaps; check m16/m17/m20 and kicks); (2) the HEAD is malformed: it has protrusions/spikes that the original does not have: re-measure the head against sprite/HD at 8x and rebuild thorn_parts.py head to the original silhouette (no extra bumps). Queue after the Jaguar: Thorn kicks (hand IK overrides), then these two.
   Thorn animation bug (owner screenshot, training mode, crouched/spread pose with the spiked arm across the torso): a LEG/limb clips through the FACE/torso (circled) and a HAND is bent crooked (arrow on the right foot/hand block). Screenshot kept local: ~/.hermes/cache/scratch/thorn_bug_leg_in_face.jpg. To fix after the head pass: identify the move/frame, fix limb placement + hand orientation.

## Order of work (owner, 2026-12-26)
1. Redo the ROBOTS (all 11, one at a time), the ARENAS and the PARTICLE EFFECTS.
2. THEN build the 2100 ARCADE mode (separate chapter after 2097: stage 9 Rekku, stage 10 Chimera).
3. Rekku/Rei/Zero stay selectable only in TEST builds for now; the decision to lock them behind an Arcade clear applies to the later release builds (not now).
Codex pages for pilots/Plug/Kreissack/arenas wait for the owner's lore decisions (docs/design/LORE_CONFLICTS.md).

Kreissack lines (owner, 2026-12-26): the live-Kreissack prefight lines in data/pilots/prefight_lines.json and the Arcade ending on Kreissack belong to the 2097-replica Arcade. For 2100 (Kreissack dead, 3 years later) they must be EXAMINED AND REWRITTEN when the 2100 Arcade is built; the 2100 Arcade does not include him. Not now.

## Final pass after models and animations: SCALE CHECK (owner, 2026-12-26)
Put the HARs in correct relative SCALE. For every pair (Jaguar+Pyros, Jaguar+Thorn, Pyros+Thorn, Gargoyle+Jaguar, ... all 55 pairs, grouped in contact sheets): render both 3D models with a FIXED camera (the old fixed one, not the dynamic camera) overlaid on their original SPRITES at the same scale and positions (standing idle, both facings), and check heights/widths/feet line/head line against the sprites; fix scale factors per HAR (single scale constant per HAR in data) until all pairs match. Also check in-game against the sprite fallback. Tool: tools/comparison/scale_pairs.py (to write), report sheets in ~/.hermes/cache/scratch/scale/.

HAR queue (owner, 2 at a time until 07:00, then 1; follow docs/comparison/HAR_PASS_PLAYBOOK.md): Electra (step 2 poses running), Nova (audit running), Gargoyle, Flail, Shadow v2, Katana, Chronos, Pyros, Shredder (detachable hands), Jaguar and Thorn (re-verify with the hangar overlay).

Owner status review (2026-12-27): Nova still has wrong animations, missing/wrong eyes and details; Gargoyle model needs drastic rework; Katana (katana) too; Flail and Shadow partly. Queue order after Electra/Nova: Gargoyle, Katana, Flail, Shadow, Chronos, Pyros, Shredder, then Jaguar/Thorn re-verify.

## Owner bug list (2026-12-27), per robot, to fix in the HAR passes / FX pass
- Chronos: head animation problems; grab (presa) effect missing.
- Electra: jump animation wrong; victory pose lacks the electric discharge.
- Pyros: idle wrong; fire should tint the opponent red (incandescence glow on the victim), maybe particles.
- Nova: win animation wrong; missiles launch from the wrong point (spawn at the real launcher/cannon bone).
- Shadow: still shows the SPRITES of the shadows instead of really sending his own shadow (3D shadow copies must be the effect, not sprite shadows).

- Katana (owner, 2026-12-27): the "muscular" decorations (chest/pec plates, rib blocks on the chest band and belt) are ROUNDED in the original, not boxy: model them with rounded forms (capsules/lofts with rounded sections), check the sprite first.

- Shredder (owner, 2026-12-27): the RED chest part is connected to the BACK and includes part of the SHOULDERS (re-check the sprites, turntable views 0/3/10): it reads like an open 1970s V-neck SHIRT wrapping the torso (a garment shell with a V opening), not a flat triangle plate on the chest.
  Detail (owner): the red part is RECESSED (sunken) relative to the rest of the chest: the blue rest of the chest/shoulders is like an open JACKET, framing the red V-neck shirt underneath (jacket lapels/edges stand proud of the red; the red sits deeper).

- Shredder (owner, 2026-12-27, after 7d535d4): CHECK THE DETAILS: the chest has CURVATURES in the sprite that are not reproduced (the red V-neck shirt and the blue jacket edges are curved/bulging, the lower part of the V and the flanks curve; our shirt/jacket are flat plates with straight edges). Re-read the sprite channel map and shading at 8x (views 0/3/10 + repair bay) and model the curves (convex shirt surface, curved lapel edges, curved hem), then re-check every other chest/torso detail the same way (shoulder tops, back, waist).

- Gargoyle (owner, 2026-12-27): our Gargoyle does NOT look like the original, but the owner likes it more this way and may CANONISE it (our own design replaces the original look). Do not keep forcing it towards the sprite: only small adjustments (connectivity, poses, colours, readability). Wait for his explicit "canon" before dropping the sprite-match checks for Gargoyle.

- Flail (owner, 2026-12-27): the WHEELS are TWO PARALLEL WHEELS on a crooked (skewed) "T" frame, held by a SHOCK-ABSORBER ROD (strut/damper) -- re-read sprite views (turntable 0/3/5/10 luminance, fight frames) and rebuild the wheel assembly accordingly (two wheels side by side with parallel axes, T-shaped crooked mount, damper rod). Also: remove the stray grey striped slab on the face and make the muzzle protrude (see the Flail head job).

- Flail head/slab (owner annotation on turntable view 17, 2026-12-27): the WHITE (bright) part = the UPPER SHELL (a domed/bulged hull), the LIGHT BLUE part = a further SOFT RAISED RIM/SWELL on top of it, the GREEN = a SCREEN that works as the EYES, ARCED because the shell is bulged (it follows the dome). Red outline/arrows: the shell bulges upward and flares into wing plates at the sides; the pillars with ball tips stand at the slab ends. Rebuild the slab/head as a smooth domed shell with a raised soft rim and an arced eye screen (not a flat visor box, not a car front).
