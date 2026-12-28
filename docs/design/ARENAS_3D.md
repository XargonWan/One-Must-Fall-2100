# 3D arenas (plan, camera constraints, first prototype)

Owner request (ROADMAP "Next after materials: 3D ARENAS"): redraw the arenas in 3D with the same mood,
colours and details as the 2D originals, extended laterally beyond the playfield. The playable field,
floor line, bounds and the 2097-replica camera framing stay exactly as they are. One arena at a time.

## 1. Current pipeline (inventory)

- **No 3D arena exists yet.** All fights draw the original `ARENA<n>.BK` background (320x200, one 8-bit
  image + palette) as a 2D texture (`versus_proto.gd` `_draw`, `bg_tex`), with BK animation sprites
  (ambient/hazards, announcer) on top via the sim (`sim.attach_bk(bk.anims, ...)`).
  The only 3D "stages" are the menu city (`menu_city_3d.gd`, perspective, menu only) and `HarStage3D`.
- The fighters are 3D (`HarView3D`): one SubViewport (1280x800 = 4x logical), **orthographic** camera,
  `size = 200 * 0.05 m`, i.e. 1 logical px = 0.05 m, camera at z = 40 looking down -z, play plane z = 0,
  floor line (y 190) at world y = 0.5 m, x = (px - 160) * 0.05. Its texture is drawn over the BK.
- Dynamic camera (`src/presentation/dyn_camera.gd`, presentation only): zoom 1.0..1.25 (1.4 winner close-up),
  pan, critically damped (1.0-2.0 s), always clamped inside the BK (0,0)-(320,200). One transform applies
  to BK + 3D HAR texture + sprites + effects; the HUD stays fixed. There is **no parallax** in 2D: the BK
  is one flat layer.
- Sim constants (`ArenaConst`): walls x = 20 / 300, floor y = 190, start x = 110 / 210, logical 320x200.

### The five arenas (ARENA0-4.BK, all 320x200, background layer = one image)

| id | look (BK background) | palettes | BK anims (ids: sprites) |
|----|----------------------|----------|--------------------------|
| 0 | grey stone-tile room, blue pool/ceiling grid, two ceiling lamps | 1 | 24-27 (shared), 6-11 announcer |
| 1 | dark blue industrial tunnel/corridor, brick walls, tiled floor, pipes | 1 | 1-5 (5 spr, hazard 30), 24-27 |
| 2 | blue steel scaffolding/ladders, rails, night sky, tiled deck | 1 | 1-5, 12, 20-22 (hazard 20), 24-27 |
| 3 | brown-red stone hall, red columns, wall niches, red-dotted floor | 3 | 1-4 (15 spr), 15-18 (hazard 50), 24-27 |
| 4 | desert sunset: orange sky, dark cloud band, sun glow at the horizon, dunes, two chains | 4 | 12-21 (dust/atmosphere, hazard 4), 24-27 |

(ids 6-11 and 24-27 are announcer/round sprites present in every BK and already replaced by HD
announcements. Names of the arenas are not stored in the BK; we refer to them by id.)
Row/pixel numbers for each arena are measured when that arena is built (checklist below).

## 2. Constraints (non-negotiable)

1. **Playfield identical**: wall x 20 / 300, floor row 190, width 280 px, 320x200 default frame, HAR
   size and position unchanged. The sim, hit boxes and HarView3D are untouched.
2. **Camera framing**: at the default frame the play plane (z = 0) of the 3D arena projects 1:1 onto the
   same screen pixels as the BK. Checked by the overlay tool (below): worst offset must be <= 1 px.
3. **Dynamic camera keeps working**: same visible rect `vis` drives HarView3D and the arena camera; the
   3D arena adds real parallax for everything behind z = 0.
4. **Lateral extension only visible beyond the field**: default framing is unchanged; geometry past
   x = 0 / 320 appears when the camera is allowed to see it (wide frame / pan past the edge).
5. **No original pixels committed**: art is procedural/modelled. Only palette numbers (hex values
   sampled from the original palette: sky row averages, sand light/dark) are committed as constants in the
   arena script. Textures are generated at runtime (noise/gradients) or, when needed, baked at build time from
   the user's local data and kept git-ignored. Original screenshots used for comparison stay in
   `~/.hermes/cache/scratch` / `reference/local/`.
6. Default **OFF** (`--arena3d=on|off`), 2D path untouched, 2D fallback for arenas without a 3D scene.
7. No Godot physics; presentation only.

## 3. Proposed approach

- One scene per arena: `scenes/arenas/arena_<id>_3d.tscn` (+ script building geometry procedurally, own
  materials/shaders). Loaded by `ArenaView3D` (`src/presentation/arena_view_3d.gd`) into its own SubViewport
  (own World3D, 4x logical = 1280x800, same quality settings as HarView3D via `configure_viewport`).
- **Camera rig** (the key piece): a *perspective frustum* camera (`PROJECTION_FRUSTUM`) at distance
  `DIST = 40 m` from the play plane, eye height = the horizon row of the original (arena 4: row 92).
  `size` (height at near plane) = `vis.h * 0.05 * NEAR / DIST`, `frustum_offset.y = (cy - eye) * NEAR / DIST`
  (a shear, so the eye height stays fixed while the frame centre moves), camera x = centre x. With this the
  plane z = 0 maps onto `vis` exactly like the orthographic HAR camera, objects at depth z < 0 scale by
  `DIST/(DIST - z)` and slide less when the camera pans (parallax), and the horizon sits at the
  original's row. Verified numerically (`tests/unit/test_arena_3d.gd`) and by pixels (below).
- Content layout (z): floor plane at y = 0.5 m (row 190 at z = 0); anything standing in the field at
  z ~ 0 (chains, columns) so it aligns with the BK; walls/backdrops behind (z < 0); sky at infinity as a
  screen-space-equivalent shader (rows computed as if seen at the default frame, so colours match row by row).
- Lateral extension: floor/walls/sky/props continue to x = +-700 m; props that run off the 320 frame
  (the chains) keep going.
- Colour grading: albedo from sampled palette numbers; the original sprites are pre-lit, so most
  surfaces are unshaded/lightly lit with a baked-look gradient; haze toward the horizon colour.
  Add `Environment` glow only where the original has glow (lamps, sun).
- Animated elements: arena BK anims (ambient/hazards) are separate sim sprites and keep running in 2D
  until their 3D equivalents exist (lamps, fans, crowd, dust, steam): list per arena in the checklist.
  Prototype animates only the slow cloud drift.
- Dynamic camera changes needed (done, defaults keep the 2D behaviour bit-identical):
  `DynCamera.extra_x` (lateral pan limit) and `DynCamera.min_zoom` (wide frames < 1.0). The shipping
  camera should stay at zoom >= 1.0 by default; the extension shows at the edges/wide frames and in the
  victory pan. Whether the far-zoom end should go below 1.0 (e.g. 0.9) is a **design decision for the
  owner** since it changes framing; not done.
- Settings row later: GRAPHICS > "3D ARENAS" OFF/ON (maps to the same flag); not added yet.

## 4. Performance budget (mobile)

- Viewport 1280x800 at `render_scale` from settings (Settings already scales 3D). Target <= 150 draw
  calls, <= 60k triangles, 3 textures <= 512 px or procedural shaders only, no dynamic shadows from the
  arena, 1 directional light, no SSAO. Prototype: ground 180x120 quads (43k tris) with a vertex-displacement
  shader + sky quad + 30 spheres; Low quality preset should drop the subdivision to 90x60 and disable
  per-fragment normals (planned: `graphics/city_detail`).
- Second 3D viewport costs one extra full-res pass; for low-end devices render it at 1/2 scale
  (it is a soft background) and upsample.

## 5. Overlay / verification tooling

- `--arena-guides` (2D magenta 1 px guides at wall x 20/300, floor row 190, corner squares) and
  `--arena3d-markers` (same rects as cyan unshaded boxes at z = 0), `--arena3d-zoom=Z` (fixed frame;
  < 1 = wide frame), `--touch-controls=off`.
- `tools/dev/arena_overlay.py ref2d.png shot3d.png out.png` computes per-guide offsets in logical px
  and PASS/FAIL (<= 1 px). Prototype result: **all guides 0.00 px**.

## 6. Per-arena checklist

1. Measure the BK: horizon/eye row, floor rows, wall/side structure, palette rows (numbers only).
2. Decide the depth layers (z) and which props are in the field plane.
3. Build the scene (`arena_<id>_3d.tscn/.gd`), palette constants, procedural materials.
4. Run the overlay (guides 0 px, <= 1 px allowed), default frame vs original side by side, 50% blend.
5. Wide frame + pan to both edges: extension reads as the same place, no seams/holes/black.
6. Animated elements ported or noted; lighting/colour grade compared by eye.
7. Perf: draw calls / triangles at High and Low; Android check.
8. Unit test additions (scene exists, palette constants), screenshot in docs only if own art.

## 7. Status

| id | state |
|----|-------|
| 4  | **prototype polished: measured colours, awaiting owner approval.** Colours measured against a 1280x800 frame of the 2D original (default frame, no HUD): every region mean within 6/255 per channel (table below, `data/arenas/arena4_region_colours.json`, checked by `test_arena_3d.gd`). Camera match re-verified: 7 guides 0.00 px at the default frame. |
| 0-3 | not started |

Estimates for the rest (one arena, incl. review loop): arena 0 ~ 1 day (box room, tiles, lamps: simplest
geometry, big textured walls), arena 1 ~ 1.5 days (tunnel, pipes, light), arena 3 ~ 1.5 days (hall, columns,
dotted floor, 3 palettes), arena 2 ~ 2 days (scaffolding, ladders, rails, many thin props, night sky).
Arena 4 polish (dune relief, cloud streaks, chain shading, dust animation) ~ 0.5 day.

### Arena 4 measured colours (default frame, 1280x800, fighter-free columns, hex = region mean)

Measured with the dev measure script M (not committed: it reads the original frame; the committed result is the
hex table in `data/arenas/arena4_region_colours.json`). Frames: `--arena3d=off|on --arena3d-zoom=1.0 --no-hud`
(`--no-hud` hides the fight HUD for measurement and for inspecting the cloud band).

| region (logical rows) | 2D original | 3D | delta R/G/B |
|---|---|---|---|
| sky top (0-24) | #fb8734 | #fa8533 | -0.6 -2.1 -1.4 |
| cloud band (36-60) | #db511e | #dd4f19 | +2.4 -2.0 -5.1 |
| sky horizon (72-88, outer columns) | #f17636 | #f37b34 | +1.3 +5.0 -2.4 |
| sun (84-96, x 135-185) | #fff7da | #fef5d8 | -0.3 -2.3 -2.5 |
| dune 1 (93-108) | #d4b057 | #d3b056 | -0.8 -0.8 -0.8 |
| dune 2 (109-122) | #dbb553 | #d9b352 | -2.4 -2.4 -1.4 |
| dune 3 (123-139) | #ba963a | #b89539 | -1.5 -0.9 -1.0 |
| dune 4 (140-149) | #d9b24b | #dbb34c | +1.8 +1.4 +0.8 |
| sand floor (150-199) | #caa443 | #c8a243 | -1.7 -1.4 -0.7 |
| chains (dark pixels) | #333433 | #373736 | +4.1 +3.1 +3.6 |

First measurement (before the fix) was off by up to 139/255 (sun), 57 (cloud band), 38 (sand floor: the guessed
sand tones were ~35 too bright, the cloud band ~57 too dark, horizon rows ~20 off). Fix: the scene now reads
colour tables of hex numbers sampled from the original (sky rows 0-103, ground rows 93-198, every 3rd row)
instead of guessed constants; the dune bands are depth bands read from the ground table, edge falloff ratios
for the sky sides, sun glow tuned, relief reduced so the skyline sits at the original row 91-92.

Still different (honest list): per-row luminance mean |3D - 2D| 4.3/255 (hard dune/cloud edges 1-3 rows off,
max 40 at row 140 where the original's darkest band is only ~2 rows tall); dunes have no ridge shading (flat bands,
no sweeping highlights), cloud streak detail is smoother, chains are separate toon spheres (the original is a
spiral sprite), chain dark-pixel area is 15% smaller, the sand ripple pattern near the chains is missing, dust
is new (36 CPUParticles3D, ~0 cost; visible but faint). Wide frame 0.72: no seams or tiling at x < 0 or x > 320;
the chains continue outward; the sky edge falloff is held constant beyond the field.
