# 3D arenas (plan, camera constraints, first prototype)

Owner request (ROADMAP "Next after materials: 3D ARENAS"): redraw the arenas in 3D with the same mood,
colours and details as the 2D originals, extended laterally beyond the playfield. The playable field,
floor line, bounds and the 2097-replica camera framing stay exactly as they are. One arena at a time.

## 1. Original pipeline (pre-3D inventory)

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
6. Default **ON** (`--arena3d=on|off`, Settings row ARENA 3D; old settings files get ON once via the `meta/arena3d_default_on` marker), 2D path untouched, 2D fallback for arenas without a 3D scene.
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

## 4b. Viewport model: the 3D arena fills the whole window (owner request)

Before: the arena SubViewport was 1280x800 (4 px per logical px) drawn into the centred 320x200 box, so any
window wider than 1.6:1 showed black pillarbars (20:9 phone: arena only in x 336..2064 of 2400). Now:

- Scale = `ArenaView3D.fit_scale(win) = min(W/320, H/200)`: **height-defined for every window at or wider than
  1.6:1**, so the playfield (floor row 190 = 95 % of the height, walls x 20/300, fighter size) has the same size
  and position relative to the screen height at every aspect. Narrower windows (4:3, square, portrait) scale
  by width so the 320 columns always fit; they gain rows above/below (arena content continues, centred).
- `ArenaView3D.window_rect(win, world_xf)` = the whole window expressed in logical px (320x200 centred), mapped back
  through the dynamic camera transform. Both 3D layers (arena frustum camera and the HAR ortho camera, both
  KEEP_HEIGHT with `size = rect.height`) render exactly that rect into SubViewports of **window size**, and
  `versus_proto` draws the textures over it. Width follows the aspect; nothing else changes, so HARs and arena share
  one mapping (unit test: arena vs HAR screen position < 0.01 px at 16:10..32:9, zoom 0.72/1/1.25).
- Dynamic camera: with a 3D arena `DynCamera.extra_x = 400` and `DynCamera.win_half_x` (half the visible width at
  zoom 1) let the *window* travel until its edge reaches x = -400 / 720; the centre follows the fighters (who stay
  inside walls 20..300), so the camera can reach the walls at any aspect. 2D arenas keep the BK-only clamp and the
  320x200 letterbox exactly as before (the pillarbox is only drawn on that path).
- HUD (fight + training INPUT / HIT INFO) is unchanged and draws over the lateral arena; the two training panels got
  a darker backing (alpha 0.82) so they read over bright walls.

| window | aspect | visible logical width at zoom 1 | lateral extension per side | overlay worst offset (arena 0 / 1) |
|--------|--------|---------------------------------|----------------------------|------------------------------------|
| 1280x800 | 16:10 | 320 | 0 | 0.00 px |
| 1024x768 | 4:3 | 320 (visible height 240 rows) | 0 (+20 rows above/below) | 0.16 px |
| 1920x1080 | 16:9 | 355 | 17 | (unit test only) |
| 2400x1080 | 20:9 | 444 | 62 | 0.09 px |
| 2560x1080 | 21:9 | 473 | 76 | 0.09 px |
| 3840x1080 | 32:9 | 711 | 195 | 0.09 px (arenas 0-4 all PASS) |

(0.09 px = the 1 px rounding of the 3D marker on the cyan mask; all numbers PASS <= 1 px.) Overlay at other
sizes: `arena_overlay.py ref.png shot.png out.png WxH`.

### Required lateral content (every arena, per side, logical px beyond x 0..320)
Widest game view: 32:9 (+195 px) at zoom 1.0; zoom-out dev flag 0.72 -> +195 / 0.72 + 80 camera travel (~+350).
Rule: **>= 400 px per side** (window may travel to -400 / 720). Each `arena_N_3d.gd` declares `LATERAL_PX` (880) and a
unit test checks it. Verified by eye at 48:9 (5760x1080) zoom 0.6 = +-890 px: arenas 2, 3, 4 continue to the frame
edge; arena 0 got 6 fins per side with the near end at z = 39 (was 3 fins ending at z 30, a step at ~+480 px) and arena 1
walls/floor now run to z = 39 (they ended at z 30/38, black beyond ~+530 px). Arena 1 stays a dark tunnel by design:
its black is the original's wall tone, not a void. Looked at: 5 arenas at 21:9 and 32:9 with HUD (zoom 1.0), at 32:9 without HUD at zoom 1.0 and 0.72,
at 48:9 zoom 0.6 (arena 0 + 1 re-checked after the fix); 20:9 only arena 0 (training, phone size) and 4:3 only arena 0.
No seams or repeats noticed beyond the original's own tiling.

### Pixel budget (phones)
The old viewport was 1280x800 = 1.02 Mpx. Now both 3D viewports are window-sized (2400x1080 = 2.6 Mpx; two of them:
arena + fighters). On mobile (`OS.has_feature("mobile")`, or `--arena3d-budget` for desktop tests) a window above
1.5x the old pixel count shrinks the viewports (aspect kept) so `pixels * render_scale^2 <= 1.2 x 1280x800`
(`ArenaView3D.viewport_size`). Android LOW keeps render scale 75 % and MSAA off: 2400x1080 -> 2204x992 viewports
(2.19 Mpx) -> 1.23 Mpx rendered per layer (= 1.2x the old frame). Desktop renders the native window size (1920x1080 = 2x the old pixels; the scene is
unshaded, so it is fill-rate only). **Frame time on a phone is NOT measured** (no device here).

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
| 4  | **Prototype: technical pass reviewed, awaiting owner approval.** Seven guides at 0.00 logical px offset (1280×800, zoom 1). Two colour mask exceptions; see below. |
| 0  | **Prototype: technical pass reviewed, awaiting owner approval.** Seven guides 0.00 px, nine region means within 3/255 per channel. See Arena 0 below. |
| 1  | **prototype: measured colours, awaiting owner approval.** Vault pass: 7 guides 0.00 px; 9 fighter-free regions within 6/255 (worst 4.51). See Arena 1 below. |
| 2  | **Prototype: two technical passes, awaiting owner approval.** Seven guides 0.00 px. All 13 arena-only means within 6/255 of stored targets. Live cosmetic lightning and glow verified; no gameplay hazards. |
| 3  | **prototype: measured colours, awaiting owner approval.** `scenes/arenas/arena_3_3d.tscn/.gd`; region means against the unzoomed in-game frame (table `data/arenas/arena3_region_colours.json`, exceptions listed in \"Arena 3\" below), element list + differences in \"Arena 3\" below. 7 guides 0.00 px. |

Estimates for the rest (one arena, incl. review loop): arena 0 ~ 1 day (box room, tiles, lamps: simplest
geometry, big textured walls), arena 1 ~ 1.5 days (tunnel, pipes, light), arena 3 ~ 1.5 days (hall, columns,
dotted floor, 3 palettes), arena 2 ~ 2 days (scaffolding, ladders, rails, many thin props, night sky).
Arena 4 polish (dune relief, cloud streaks, chain shading, dust animation) ~ 0.5 day.

### Arena 4 technical pass

The ground now ends inside the far clip plane and blends into the same haze and projected sun as the sky.
Only the illumination shares sky coordinates; the dunes and chains retain their own depth. The chains no
longer end in view at zoom 0.6. No change to the shared camera, playfield or simulation. Static desktop
checks: 1280×800 at 1, 2560×1080 at 0.72, 5760×1080 at 0.6. No uncovered sides seen.

At 2560×720, scripted feet positions drove `DynCamera.step` and `ArenaView3D.set_view` through
centre → left → right → left (x 160 → 45 → 275 → 45, settled zoom 1.25). No black pixels
(all channels <5) in 48 samples. The far chain showed gaps on pans; a continuous core now joins
the beads. The initial haze blend made dune 1 too bright (+11.7 red); sky and ground now share
the sand gradient and fade only the surface detail. This was an isolated viewport, not a match.

Fighter-free 1280×800 arena viewport, maximum absolute RGB differences /255 from the existing
`arena4_region_colours.json` hex2d means (inclusive rows, sun x 135–185, sand x 52–78 and 241–267):
sky top 2.1, cloud 4.8, sun 5.3, dunes 0.4 / 2.3 / 1.9 / 1.9, floor 0.4. Two exceptions: horizon
11.5 green and chains 6.7 blue (outer 52 columns each side; chains rows 150–199, red <100).
The original mask widths and dark threshold aren't recorded. With these same masks the pre-pass
render had the same horizon mean and a 9.3 blue chain difference; no palette change inferred.

Hazard timing is not testable: local metadata lists damage on ids 0 and 14, but `MatchSim` has no
arena hazard scheduler and the configuration row is inactive. Dust is cosmetic. Mobile performance
and owner acceptance remain open.

### Arena 4 colour follow-up

The two exceptions above compared different masks. Re-measured both paths in Versus at
1280×800, zoom 1, HUD and touch controls off. Use x 0–51 and 268–319 (clear of fighters,
shadows and announcements), y 72–88 for sky and 150–199 for chains, inclusive. For chains
select red <100 independently in each frame to exclude sand and highlights despite the
different silhouettes. Pool native pixels before rounding. These masks supersede the two
historical entries below; the JSON now records them.

| Mean RGB difference /255 vs 2D | Before | After |
|---|---|---|
| Horizon | +3.6 +18.3 +3.9 | −0.2 +0.3 −0.2 |
| Chain bodies | +6.8 +5.5 +5.8 | +0.9 −0.4 −0.1 |

Only edge colours and chain body tone changed. Each side separately stays within 6;
the right chain remains brighter under the existing directional shading. This checks means,
not spiral shape or painted streaks. Seven guides at 0.00 px; repeated the wide checks
above and 48 isolated pan samples without uncovered black pixels.

### Arena 4 measured colours before the technical pass (default frame, 1280x800, fighter-free columns, hex = region mean)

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

## Arena 0 (stone room)

### Elements of the 2D original (ARENA0.BK: one 320x200 background layer, 1 palette, extracted locally with dump_arenas.py)

All rows/columns are logical px of the default frame. The original is a painted box seen from slightly below; its
corner lines are slanted (the back-wall corners run from x 50 at row 72 to x 36 at row 180), which a true
perspective box cannot reproduce, so the 3D room uses vertical corners at x 43 / 277.

| # | element | position (default frame) | notes |
|---|---------|--------------------------|-------|
| 1 | ceiling | rows 0-29 (centre), narrowing over the side walls | teal (#135667 mean) square grid with horizontal lighter water-caustic streaks and a few thin reddish lines |
| 2 | gallery / crowd band | rows 30-72 between the walls, slanted wedges at x 0-50 and 270-320 | dark grey fine grid (#272728 mean) with sparse red / yellow / purple / blue spectator dots |
| 3 | lamp banks | left x 40-91, rows 34-55; right x 232-285, rows 34-54 | 18 white oval lights per bank (3x2 px, larger ones 4x3) in two diagonal clusters, converging towards the centre; static in the BK picture |
| 4 | back wall | x 43-277, rows 72-180 | light marble blocks: 5 courses of ~22 rows, vertical joints every ~38 px offset by half a block on alternate courses, fine diagonal grain, dark vein/star stains, small rivet dots at the joints; lit brighter towards the floor (#4c565f at row 80 to #8595a1 at row 160) |
| 5 | side walls | x 0-43 / 277-320, rows 48-198 | same marble in perspective, two vertical joints each, slightly darker (#454e57) |
| 6 | floor | rows 181-199 | flat saturated blue (#000078), no tiles, only the fighters' shadows |
| 7 | pillars / windows / pipes | none | the arena has no pillars, windows or pipes; the "pool/ceiling grid" of the first inventory is the teal ceiling |
| 8 | animated parts | BK anim 0 only: 2 sprites (70x23 at x 250, y 0; 83x18 at x 0, y 0), string `A1-B1-A1-B1`, prob 1, no hazard | the shimmer of the ceiling's water pattern in the two top corners; anims 6-11 and 24-27 are the announcer / round sprites, replaced by the HD announcements |

### 3D implementation (`scenes/arenas/arena_0_3d.gd`)

- Camera: same frustum rig as arena 4 with the eye at the room's vanishing row 151.4 (derived from the back wall rows 72 / 180 at depth
  -14 m, plane scale 0.741). Guides: 7 / 7 at 0.00 px, default frame.
- Depth layers: back wall + gallery plane z = -14 m; side-wall fins at x = +-8 m (and +-24, +-40: the hall repeats every 16 m) from
  the back wall to z = +39 m with a top edge sloping towards the camera (the side cove); flat ceiling grid at y 10.7 m;
  floor plane at 0.5 m from z = -14 to +38 m; 36 lamp ovals suspended at z = -9 m.
- Colour: each surface reads a hex table (row means of the original, every 2-3 rows) at the row the point has on the default frame, times
  procedural zero-mean stone detail (courses, running-bond joints, grain, veins, stains), grid lines and crowd cells; per-surface
  gains tuned against the measurement (wall gain drifts 0.99 -> 1.07 over the rows, ceiling 1.06, gallery 1.07, side 1.03).
- Animation: ceiling water streaks drift slowly, the two corner patches flip A/B 3 times a second (BK anim 0), lamps flicker +-3%.
- No original pixel is stored: shapes, shaders and hex numbers only.

### Arena 0 technical pass

The outer lamps intersected the side walls. Both banks now fit inside the room and move separately from
the gallery on pans. Beyond z = 0 the side lighting follows world height rather than projected row:
the teal ceiling band no longer runs across foreground stone. The ceiling shimmer masks have feathered
edges, course joints use ordered smoothstep bounds and the floor no longer has grid lines.
Shared camera and playfield unchanged; seven guides at 1280×800 zoom 1 had zero measured offset.

Desktop arena-only viewport: 3840×1080 at 1, 2560×1080 at .72 and 5760×1080 at .6; no exposed
edges seen. Scripted feet drove DynCamera at 2560×720 through x 160 → 45 → 275 → 45 (settled zoom
1.25). No pixels with all channels below 5 in the three wide views or 48 pan samples. Not a match
or phone performance test. Fighter-free 1280×800 maximum absolute channel differences /255 from
`arena0_region_colours.json` hex2d using the masks below (lamps: all channels >220): ceiling 2.91,
gallery 1.94, wall 1.38 / 0.96 / 0.98, floor 0.95, sides 0.50 / 0.53, lamps 2.33. Row errors and
animation timing below are historical, not remeasured.

### Arena 0 measured colours before the technical pass (default frame 1280x800, no HUD, hex = region mean)

| region (logical rows / columns) | 2D original | 3D | delta R/G/B |
|---|---|---|---|
| ceiling (0-27, all) | #135667 | #105566 | -2.7 -0.6 -1.0 |
| gallery (31-70, all) | #272728 | #292527 | +1.9 -2.2 -1.4 |
| wall top (76-105, clean) | #4c565f | #4b555e | -1.0 -0.9 -1.1 |
| wall mid (106-140, clean) | #6e7c88 | #6f7d89 | +0.5 +0.7 +0.7 |
| wall low (141-176, clean) | #8595a1 | #8494a0 | -0.8 -1.0 -1.0 |
| floor (184-199, clean) | #000078 | #000079 | +0.0 +0.0 +0.4 |
| side wall left (60-175, x 0-24) | #454e57 | #464e57 | +0.1 +0.2 +0.5 |
| side wall right (60-175, x 295-319) | #474f58 | #474f59 | -0.1 -0.0 +0.3 |
| lamps (bright pixels, rows 30-60) | #f8f8f8 | #f6f5f5 | -2.4 -2.4 -2.4 |

Clean columns = 56-79 and 242-267 (no fighters at the start positions). Per-row luminance profile (all rows, clean columns): mean
|3D - 2D| 5.8/255 (rows 75-125 within 2.6, the gallery/lamp rows 25-75 and the courses 150-175 are 7-10 because
detail positions differ), max 46 at row 179 (wall foot). First measurement before the colour tables/gains: wall low -15/-17,
ceiling -5, lamps -9 (worse than 6/255), after: all < 3.

Animation check (frames 300 / 306 / 312, mean |diff|): ceiling corner patches 5.4 / 3.6 between the A and B state (0.03 between equal states),
lamps 0.4, centre ceiling 0.2, wall 0.00. Wide frame 0.72 (`--arena3d-zoom=0.72 --no-hud`): no black or void at x < 0 / x > 320, the wall courses,
gallery, ceiling and floor continue; the fin faces fill the lateral view.

Still different from the original (honest list):
- Corner lines are vertical, the original's slant outwards; the side walls' top (cove) edge reaches row 15 at x = 0, the original's row ~48 at the gallery edge.
- Marble grain, veins and stains are procedural noise, not the painted blocks: block-by-block luminance differs (row profile 5.8/255 on clean columns).
- Gallery spectators are random 0.12 m cells, not the painted pattern; the lamps' sizes are within 15% of the original's bright area (2957 vs 2880 px).
- The wall foot (row 179-180) is about 1 row off (max row error 46/255 on that single row); no rivet dots.
- Corner-patch shimmer still switches noise phase at 3 Hz; only the spatial transition was softened.
- Lateral extension is an invention (owner brief): fins every 16 m, the room continues; the original has nothing outside x 0-320.

## Arena 1 (dark tunnel)

### Elements of the 2D original (ARENA1.BK: one 320x200 background layer, 1 palette, extracted locally with dump_arenas.py / a1_anim.py / a1_spr.py)

All rows/columns are logical px of the default frame. The in-game picture is not the raw BK image: it is dimmer in the sky (blue 0x24 vs 0x4d mean over the top centre) and brighter on the floor, so every table is sampled from the 1280x800 in-game frame (no HUD), not from the BK.

| # | element | position (default frame) | notes |
|---|---------|--------------------------|-------|
| 1 | blue vault ribs (left) | cols 0-85, rows 20-95 | 9 lit blue pilasters on the left wall, the nearest at col 7 and the farthest at col 83; the spacing shrinks with distance exactly as equal 5.4 m steps along a wall at x = -8.6 m (derived: z = -4.9, -10.1, -16.4, -24.5, -30.5, -34.8, -40, -45, -49.3) |
| 2 | vault drapes (top left) | cols 0-110, rows 0-65 | dark navy curved bands, blue mean #0c0f42 |
| 3 | far end / sky | cols 91-229, rows 0-62 | blue sky with faint lighter horizontal streaks; a black rim with 5 spikes pointing up (apex rows 33, base row 62, spacing ~21 px at col 115 / 137 / 157 / 178 / 200) |
| 4 | tunnel mouth | cols 90-250, rows 56-130 | black (mean #000001): no lights, no pipes, no haze other than the dark itself |
| 5 | brick side walls | left: cols 0-85, lit edge from (0,77) to (83,143); right: cols 233-320, lit edge from (319,47) to (271,128) | dark brown bricks (#27211c mean), courses ~14 rows apart near the camera (0.8 m), running bond; the lit area is cut by slanted lines that are lighting falloff (asymmetric: the left edge is shallower than the right) |
| 6 | wall-floor lines | (0,182) to (83,143) and (319,183) to (233,137) | meet at the vanishing row ~100: eye at row 100, walls at x = +-8.6 m |
| 7 | tiled floor | rows 130-199 | stone tiles 29.5 px wide at row 190 / 31.7 at row 197 (1.5 m), joints at rows 196, 190, 184, 178, 172, 166, 160, 155...; brightness fades from #79695c at the bottom to black at row ~130 |
| 8 | lights / pipes / windows | none | the arena has no lights, pipes or windows (only the blue glow on the left ribs); nothing was invented |
| 9 | animated parts | BK anim 0: 2 floor sprites (94x19 at x 226, y 181; 90x17 at x 0, y 183), string `A2-B2-A2-B2`, prob 1, no hazard | floor corner patches shimmering A/B (mean colour #77675a, same as the floor around them) |
| 10 | hazard anims | 1-5: five claws/spikes (5 sprites each, hazard damage 30, prob 1000, strings `E10-s20sb-100l60D10-C10-B10-A14-B10-C10-D10-E10`, x velocity -100 / 100 / -50 / 50 / 0, sound 0x14/0x15) | dark pointed claws sweeping in from the ceiling at x 35-117 / 201-290 / 93-140 / 176-223 / 152-164; sim hazards: they stay 2D sprites over the 3D backdrop |
| 11 | sparks | anims 24-27 (7 / 7 / 4 / 2 sprites), 6-11 announcer | impact sparks (orange rings) and a red/grey light; announcer anims replaced by the HD announcements |

### 3D implementation (`scenes/arenas/arena_1_3d.gd`)

- Camera: same frustum rig as arenas 0 and 4, eye at the vanishing row 100. Guides: 7 / 7 at 0.00 px, default frame.
- Floor and walls run from z = +39 to -60. At zoom 0.6 the top ray hits the end plane at y = 25.83 m, above the old 18 m cap. Walls and end plane now reach 27 m. Floor joints continue past row 200, with the corner shimmer fading out. Left ribs overlap the wall instead of floating 5 mm off it, extend to z = 32.9 and shade by face orientation (gain 1.09). Vault and sky fade toward their junction; near brickwork no longer picks up the full floor brightness.
- Colour: each surface reads a hex table (row means of the original frame, every 2-3 rows) at the row the point has on the default frame (`data/arenas/arena1_region_colours.json`), times zero-mean brick / tile / rib structure; lit area of the walls = depth falloff (left h = 6.9 + 0.15 z, right h = 7.9 + 0.27 (z + 3.3)); gains 1.04 (left wall), 1.02 (right wall).
- Animation: the two floor corner patches flip A/B 5 times a second (+-2%, soft edges: no seam in the wide frame), sky streaks drift slowly.
- No original pixel is stored: shapes, shaders and hex numbers only.

### Arena 1 vaulted opening

One swept profile replaces the box pilasters and curves over the tunnel. The last arch extends to the roof above its inner edge. The left spring stays blue, fading to black across the crown. Only the sky behind the narrower opening gets a 1.28 gain. Camera, floor and playfield unchanged.

Desktop Compatibility: seven guides at 0.00 logical px, no exposed magenta in the three wide views or 48 scripted pan samples described below. Fighter-free 1280×800 maximum absolute channel differences against the stored hex2d means in table order: 2.72, 4.51, 3.61, 0.33, 1.76, 1.00, 0.82, 0.54, 0.55 / 255. One shimmer phase; not a new row comparison, hazard check or mobile test.

### Arena 1 historical coverage and colour baseline before the vault pass

Desktop Compatibility renderer: no exposed magenta clear colour at 3840×1080 (1), 2560×1080 (0.72), 5760×1080 (0.6) or in 48 samples of live DynCamera following synthetic targets at 2560×720 (centre → left → right → left, zoom settling at 1.25). The shared frustum and playfield are unchanged. The deep black right vault is shaded geometry. The far opening still reads as rectangular; no mobile or hazard playback check in this pass.

New 1280×800 arena-only capture (no fighters or shadows) vs `arena1_region_colours.json` hex2d, maximum absolute RGB channel deltas in table order: 3.18, 4.44, 3.84, 0.33, 1.76, 1.00, 0.82, 0.54, 0.55 / 255. Single shimmer phase. The JSON hex3d, table, row and animation measurements below are the earlier baseline, not a new pixel-match claim.

| region (logical rows) | 2D original | 3D | delta R/G/B |
|---|---|---|---|
| top centre (0-55, cols 105-215) | #040424 | #010221 | -2.8 -2.8 -3.2 |
| top left (0-60, cols 25-99) | #0c0f42 | #080c46 | -3.9 -3.0 +3.9 |
| ribs left (20-76, cols 0-24) | #0d103c | #090d3a | -3.8 -3.3 -1.8 |
| wall left (78-175, cols 0-24) | #27211c | #27211c | +0.4 -0.2 -0.7 |
| wall right (60-175, cols 295-319) | #26211c | #261f1a | -0.8 -1.3 -1.7 |
| tunnel dark (64-95, cols 110-250) | #000001 | #000000 | -0.0 -0.0 -0.9 |
| floor far (132-149, cols 135-172) | #3a312b | #3b312a | +0.4 -0.2 -0.7 |
| floor (150-175, cols 135-172) | #756558 | #746558 | -0.8 -0.4 -0.3 |
| floor near (176-199, cols 36-62 + 258-290) | #79695c | #7a695c | +0.7 +0.6 +0.4 |

Per-row luminance mean |3D - 2D|/255: floor columns 135-172 3.1, right wall 3.9 (both under 5), left wall 6.4, centre columns 7.8. Exceptions: left wall rows 0-24 (-10: the original's vault above the ribs is brighter than our dark gaps) and the brick rows 100-175 (6-9: course/joint positions are procedural, 2D has painted per-brick shading); centre columns include the fighters of the 2D frame (rows 100-175) and the fighters' shadows on the floor rows 176-199 (max 25 at row 177), so those two are not a colour error. First render before the table was sampled from the in-game frame (the raw BK is dimmer on the floor and brighter in the sky): sky +32 blue, floor -6.

Animation check (frames 300 / 306 / 312, no fighters moved in centre region): sky 0.01-0.02, wall 0.00, centre floor 0.05-0.12, floor corner patches 0.9-5.2 (fighter movement included).
Wide frame 0.72 (`--arena3d-zoom=0.72 --no-hud`): no black void at x < 0 / x > 320: walls, ribs and floor continue; at the far end (inside the frame) the sky is the same rectangle as in the default frame.

Still different from the original (honest list):
- Walls are mirror-symmetric geometry; the original is asymmetric (the lit edge on the left is shallower, left ribs lit blue, the right wall has no ribs). The lit edges are linear fits in depth, not the painted shapes.
- Bricks, tile grain and rib shading are procedural; the vault drapes top left are flat blue with the ribs in front, the original's curved bands have more structure (8x crop in the review image).
- The 5 spikes are a regular tooth row (period 2.6 m), the original's are slightly irregular; the sky streaks are noise.
- The floor's horizontal joints are at the measured rows only up to row ~132; beyond that the pattern is black anyway.
- Floor corner shimmer amplitude (+-2%) is estimated, the BK sprites are the same mean colour as the floor. Hazard anims 1-5 remain 2D sprites.
- Lateral extension is an invention (owner brief): the wall planes simply continue, the ribs repeat every 5.4 m.

## Arena 2 (blue scaffolding)

### Elements of the 2D original (ARENA2.BK: one 320x200 background layer, 1 palette, extracted locally with dump_arenas.py / a2_list.py / a2_spr.py)

All rows/columns are logical px of the UNZOOMED default frame (`--arena3d-zoom=1.0 --no-hud`). Colour tables are sampled from the 1280x800 in-game frame, not from the BK. The fighters of this arena are blue/silver on a blue scene, so the fighter mask is two rectangles (cols 78-146 / 170-246) in both frames, not a colour test.

| # | element | position (default frame) | notes |
|---|---------|--------------------------|-------|
| 1 | night sky | rows 0-123, all columns | near-black navy (#000024) with wavy lighter blue streaks (up to #00044c), darker towards the top centre |
| 2 | horizon rocks | rows 85-123 behind the end wall | blue rocky ground, lighter flecks (cyan-white sparkles at cols 105-115 / 160 / 285 rows 70-120 are painted highlights), mean #0e1d4d |
| 3 | blue poles, side rows | left feet (22,190) (44,178) (59,168) (73,160) (81,154) (89,150) (95,148); right (295,190) (273,178) (258,167) (245,160) ... | slender poles with a bright core (#002c86) and dark edge (#000c4e), flared foot; they converge on the eye row 111; derived: x = +-6.9 m, equal steps of 8.25 m in depth (z = 0, -8.25 ... -41.25), tops beyond the frame |
| 4 | end wall posts | cols 121 / 146 / 171 / 197 at row 150, tops at row ~42 | four posts between the two corner poles (x = -3.95 / -1.42 / +1.11 / +3.65 m at z = -41.25) |
| 5 | rope swags | between neighbouring poles of every row, several levels | dark blue (#00135c) catenary ropes, the lowest visible swags at rows 130-165 near the camera, stacked swags between the end wall posts (rows ~55-100) |
| 6 | grey cross beam | cols 97-220, rows 38-41 | grey steel (#414d65) across the end wall posts (y 11.6 m) |
| 7 | grey rail | cols 28-290, row 116 (3 rows thick) | thin horizontal rail behind the fighters (derived z ~ -2, y 4.2 m) |
| 8 | grey A-frame ladders | three small ones behind the end wall (apex rows ~42, cols ~164 +- ...), 2-3 larger ones each side (left apex col ~55 row 42, right col ~275) | grey ladders with rungs, drawn behind the poles; the left and right groups are not mirror images (checked separately) |
| 9 | heavy diagonal beams | top left cols 62-120, rows 0-45 | long grey sloped beams from the top towards the end wall (NOT modelled, see differences) |
| 10 | floor | rows 124-199 | grey-blue tiles (#41516c) with dark joint lines (#242c38) converging on the eye row; left part darker (#213056) than the right (#2b3650); wall-to-wall |
| 11 | animated parts | BK 0 floor corners, 1–5 lightning, 12 glow, 20/21 electric wall strips, 22 arc, 24–27 sparks, 6–11 announcer | Source inventory only. See forced phase check below; lightning and glow are not passive loops. |

### 3D implementation (`scenes/arenas/arena_2_3d.gd`)

- Camera: same frustum rig as the other arenas, eye at the vanishing row 111 (the pole feet lines meet there). Guides: 7 / 7 at 0.00 px, default frame.
- Depth layers: floor plane y 0.5 m from z = +39.5 to -203 (the visible floor edge is row 124); two pole rows at x = +-6.9 m (r 0.09 + flared foot, 12 sides) every 8.25 m from z = +33 to the end wall z = -41.25, six end-wall posts up to the cross beam (y 11.6); two more pole rows at x = +-24 / +-36 m (outside the default frame, they appear when the camera zooms out); 5 rope levels of catenary swags (y 1.9-11.4, sag 0.75 m) between all neighbouring poles; grey boxes: cross beam, rail (z -2, y 4.2), A-frames (3 behind the end wall at z -47.25, 3 per side at x = +-9.4, z = -16 / -30 / -44); night sky plane at z = -210.
- Colour: sky and floor read hex row tables (3 column bands each: left / centre / right, plus the right edge cols 295-319 for the sky) at the row the point has on the default frame (`data/arenas/arena2_region_colours.json`), times procedural streaks (sky) and joint lines (floor, 3 m spacing parallel to the corridor); props use a dark-edge / bright-core shading with the measured pole, rope and steel colours. The tables were corrected in a closed loop (3D frame vs 2D frame, same masks) so the rendered band means equal the measured ones.
- No original pixel is stored: shapes, shaders and hex numbers only.

### Arena 2 technical passes

1. Rope segments share end rings. Steel has flat normals and capped ends, the rail returns to the front posts instead of floating behind them, and pole shafts no longer duplicate the corner posts or extend inside the flares.
2. The right scaffold dims with world x, independent of pan. Outer sky streaks bend with procedural noise instead of extending each colour band straight across the wings. Camera, floor and simulation unchanged.

Desktop Compatibility renderer: seven guide offsets 0.00 logical px at 1280×800. No exposed magenta clear colour at 3840×1080/1, 2560×1080/.72, 5760×1080/.6 or across 48 samples at 2560×720. Synthetic feet drove live DynCamera centre → left → right → left; near posts moved faster than the rear beam and the two settled left captures at 1.25 were identical. Not a match or a phone test.

Bare 1280×800 viewport (no fighters or shadows), inclusive regions below versus `arena2_region_colours.json` hex2d: 12/13 → 13/13 within 6/255, worst 5.89 on left edge. Right edge RGB delta (+5.9,+6.1,+7.1) → (+5.0,+4.7,+4.9). Not a new matched-mask or per-row test. Three stationary samples six frames apart were identical: no procedural animation. No BK lightning, glow or hazard trigger verified; `MatchSim` has no arena hazard scheduler. The sprite inventory describes source data, not verified playback.

### Arena 2 live cosmetic effects

`versus_proto` draws the existing local BK overlays behind fighters, using the same `BkAmbient.indexed_frame` as the probe. `arena2_fx.gd` samples fighting-state ticks only: first cue at 80, then every 160 (320 on LOW), cycling 3, 12, 4, 1, 5, 2. This deliberately replaces the upstream random roll for visuals only. No sim RNG, collision, damage, sound or whole-scene palette changes. Either match or global HAZARDS off, or EFFECTS / SPARKS off, suppresses playback. GLOW off skips ID 12. The inactive HAZARDS menu row is unchanged. No playback during announcements before fighting or after KO; each new fighting state starts at zero.

Two-player Versus, 1280×800 at fixed 60 fps with normal camera and HUD, no forced FX: bolt 3 at fighting ticks 80/83/86, glow at 241/244, both clear by 89/247 respectively. Compared with HAZARDS off, the top 330 screen rows changed by 8,840 pixels at 83, 13,348 at 241 and zero at 77/89/239/247. Some glow is behind the HUD. HP held at 212/206. Pausing for 30 rendered frames held fighting tick 83, then playback resumed. Round reset checked by unit test, not a second live round.

### Arena 2 forced phase check (before live integration)

The stationary arena is static by design. Upstream `scene.c` bootstraps only tracks selected by `arena_startup` in `arena.c`; Arena 2 does not opt in. Track 0 (floor corners, probability 1, repeat 0) is not evidence of automatic playback. IDs 1–5 and 12 have zero damage but probability 1000: `arena_spawn_hazard` rolls them only during fighting with hazards enabled. IDs 20/21 (damage 20) and 22 have probability 0, not random startup tracks. No hazards were enabled or added to MatchSim.

With local data, `godot --path . -s tools/dev/arena2_phases.gd -- --out=/absolute/existing/scratch` forces one track at a time through `BkAmbient` and `SpriteCache` over the 3D viewport. Keep screenshots local. At 1280×800 without fighters:

- All five bolts advanced A/B/C at ticks 0/3/6 and cleared at 8. ID 1 changed 2496/2256/1776 pixels versus idle.
- ID 12 is hidden at tick 0, then reuses one sprite with different palette tags. Ignoring tint made ticks 1 and 4 identical. Applying the constant `bz` tint to the indexed range changes 43,600 pixels between them (mean absolute channel difference 71.81/255 on changed pixels); tick 6 equals idle.
- Forced floor 0 changed 28,154 / 17,952 / 0 pixels at ticks 0/2/4. It overlays rectangular floor patches; not used on the shipping 3D deck.

These are forced sprite phases, not live fight triggers, whole-scene palette changes, sound or damage tests. No schedule or timing parity claimed.

### Arena 2 historical measured colours before these passes (including JSON hex3d and exception)

| region (logical rows, columns) | 2D original | 3D | delta R/G/B |
|---|---|---|---|
| scaffold left edge (0-100, cols 0-25) | #000d48 | #061149 | +5.9 +4.1 +1.6 |
| left mid (0-100, cols 40-95) | #091646 | #061149 | -3.3 -4.2 +2.2 |
| centre top (0-34, cols 100-220) | #04092c | #00072d | -3.6 -2.1 +1.0 |
| centre mid (42-104, cols 100-220) | #0b133d | #070e3d | -4.4 -4.8 +0.0 |
| right mid (0-100, cols 225-280) | #08143b | #06103e | -2.2 -4.0 +2.6 |
| scaffold right edge (0-100, cols 295-319) | #000728 | #060d2f | +5.8 +5.9 **+7.4 (exception)** |
| horizon (106-124, cols 150-170) | #0e1d4d | #121c4e | +3.9 -0.8 +0.8 |
| floor far (126-150, cols 146-172) | #35405a | #35405a | +0.4 +0.4 +0.3 |
| floor (152-170, cols 146-172) | #3c495e | #3c485d | -0.5 -0.5 -0.7 |
| floor left (140-170, cols 0-70) | #213056 | #223157 | +1.0 +1.3 +0.7 |
| floor right (140-170, cols 250-319) | #2b3650 | #2b3753 | +0.4 +1.0 +2.9 |
| floor near left (176-199, cols 24-76) | #39475f | #3a4760 | +0.5 +0.6 +0.8 |
| floor near right (176-199, cols 258-296) | #394561 | #394560 | -0.3 -0.2 -0.5 |

12 of 13 regions are within 6/255 per channel. Exception: the right edge (cols 295-319), B +7.4: the original has thinner, darker poles there than our regular pole rows, and the sky table cannot go below the measured dark navy. First render (before the tables were calibrated, pole r 0.17): up to +22 B on that edge and -12 on the top centre.

Per-row luminance mean |3D - 2D|/255 (all rows, fighters masked): floor left 4.7, centre floor 5.1, left mid 5.8, centre 6.2, right mid 6.4, floor right 6.2, left edge 7.3, right edge 9.5. **The target of < 5 is NOT met** for the scaffold columns: the rows depend on where individual poles, ropes and A-frame legs fall, which is procedural here (max 56 at row 38 on the cross beam row, 40-50 at rows 106-115 where the grey rail / horizon highlights are). Floor rows are near 5.

Animation check (frames 300 / 306 / 312, masked fighters, mean |diff| between frames): 2D sky / left / right 0.00, floor centre 0.42-0.47; 3D sky / left / right 0.00, floor centre 0.15-0.37 (fighter shadows). None of the BK anims (lightning, glow, electric strips) fires in these frames and they were not forced, so there is nothing to compare: they stay 2D sprites, to be checked once a hazard trigger is exercised. The 3D scene has no own animation yet (the original's sky is static in the BK picture).
Wide frames (`--arena3d-zoom=0.72` and `0.6`, `--no-hud`, viewed after the last change): the pole rows, ropes, end wall, A-frames and floor continue; no black void, no seam at x < 0 or x > 320.

Still different from the original (honest list):
- The heavy blue horizontal rails / ladder lattice at the far left and right (cols 0-35 and 285-320, rows 0-100) and the thick near poles at cols 2-8 are not modelled; our edges show only the regular pole rows (this is the right-edge exception).
- The sky streaks are noise bands, not the painted wavy clouds; the horizon rocks and their cyan highlights are only a colour band (the table); no painted sparkles.
- The heavy diagonal grey beams at the top left (cols 62-120, rows 0-45) are missing; A-frame count, size and positions are estimates (3 behind the end wall, 3 per side), the original's are irregular, partly mirrored differently left and right.
- Rope levels are regular (5 levels, equal sag); the original's swags differ in height and sag from bay to bay; our ropes also run at the upper levels near the camera where the original shows square rails.
- Floor joints are only lines parallel to the corridor every 3 m (+ faint cross lines every 9 m); the original's tile pattern has a few extra diagonals near the poles.
- Per-row luminance exceeds 5/255 on the scaffold columns (see above).
- Lateral extension is an invention (owner brief): the corridor continues towards the camera (poles every 8.25 m up to z = +33), two further pole rows stand outside it, the floor and the sky continue.

## Arena 3 (red-brown hall)

### Elements of the 2D original (ARENA3.BK: one 320x200 background layer, 3 palettes, extracted locally with dump_arenas.py / a3_spr.py)

All rows/columns are logical px of the UNZOOMED default frame (`--arena3d-zoom=1.0 --no-hud`; a first reference taken with the dynamic camera was zoomed ~1.1x and was discarded). Colour tables are sampled from the 1280x800 in-game frame, not from the BK.

| # | element | position (default frame) | notes |
|---|---------|--------------------------|-------|
| 1 | ceiling | rows 0-36, cols 90-230 (narrowing to the sides) | dark red-brown (#3e1616 mean) dome with faint lighter scallops; meets the wall tops at the V of the back wall (row 28 at the sides, row 36 at the centre pillar) |
| 2 | back wall (V) | cols 62-258, rows 28-150 | two marble panel walls folding towards the centre pillar (apex 12 m behind the side pillars): 2 vertical seams per half (cols 101, 130 / 190, 219) and two horizontal ledges (rows ~72 and ~112) |
| 3 | side walls | left cols 0-62, right cols 258-320 | marble panels with a diagonal ledge, parallel walls at +-8.43 m; vertical seams every ~10 m; the wall foot runs from (0, 186) to (62, 157) and (320, 186) to (258, 157) |
| 4 | three red pillars | left col 70 (width ~15), centre col 158 (~16), right col 248; tops rows 18 / 33 / 18, feet rows 157 / 150 / 157 | red lacquer cylinders with orange highlight, flared base ring and a capital |
| 5 | alcoves | four dark triangles apex down: side cols 31-49 rows 81-102 (left), cols 271-287 (right); back cols 108-123 / 194-209 rows 91-105 | solid dark (#271311); in BK anims 1-4 flames burn in them |
| 6 | pale stone rim | back strip rows 146-163, side strips 2.2 m wide along both walls | beige (#7c564c left / #886155 right at rows 188-199) |
| 7 | lava grate | cols 12-308 at the bottom, far edge row 162, edges parallel to the walls (|x| < 6.2 m) | near-black mesh (#3a0909) with staggered glowing dots, red far, orange mid, yellow in the last rows; dot rows ~5 px apart near the camera |
| 8 | animated parts | BK anim 0 (4 sprites 6x5..16x14, `Z3-mx+152my+160mp-1m15...`, hazard damage 1, prob 150): small expanding rings; anims 1-4 (15 sprites each at (32,42), (266,42), (104,59), (194,59), prob 1): alcove flames and falling stone fragments; anims 15/16/17/18: a red 25x20 object, a 23x82 fire column (hazard 50) and a 6-frame fireball; anim 5 (three 240-320 px strips) | all are 2D sprites drawn over the backdrop when triggered: they stay 2D (hazard sprites, listed); none was visible in the 3 compared frames |

### 3D implementation (`scenes/arenas/arena_3_3d.gd`)

- Camera: same frustum rig as arenas 0, 1 and 4, eye at the vanishing row 111 (the parallel wall-floor lines of the default frame meet there). Guides: 7 / 7 at 0.00 px, default frame.
- Side walls x = ±8.43 m run from z = -28.7 to +39.5; the back V ends at z = -41. Ceiling y = 12.4, floor y = 0.5, grate |x| < 6.2 and z > -21.9. Pillars now stand at (±7.7, -28.4) and (0, -38.9) so their rings clear the V and side walls.
- Colour: each surface reads a row table (hex numbers sampled from the in-game frame, `data/arenas/arena3_region_colours.json`) at the row the point has on the default frame, times procedural marble streaks, seams at the measured columns / heights, alcoves, and the dot lattice. The tables were corrected in a closed loop (3D frame vs 2D frame, same masks) so the rendered row means equal the measured ones; the horizontal ledges of the back wall live in the table only.
- No original pixel is stored: shapes, shaders and hex numbers only.

### Arena 3 technical pass — prototype, awaiting owner approval

- Matched rim, grate and wall vertices to remove T-junctions; removed hidden outside floor strips. Near-wall lighting now follows physical height instead of flattening into horizontal stripes. No change to camera or playfield; seven guides at 0.00 logical px.
- Desktop Compatibility renderer: no magenta clear pixels detected before or after at 3840×1080/1, 2560×1080/0.72, 5760×1080/0.6 or in 48 sampled 2560×720 live DynCamera frames (synthetic targets centre → left → right → left). At 1.25 zoom the centre shaft moved 524 screen pixels between extremes versus about 606 for the nearer shafts; all returned to their first left positions.
- Bare arena viewport at 1280×800 (no fighters or shadows), inclusive JSON regions versus stored `hex2d` means: 15/16 → 16/16 within 6/255, worst channel 4.43. Lowering the grate base G/B changed rows 173–182 from (+1.9, +9.1, +8.5) to (+1.9, −2.4, −3.0). This is not a fresh matched-mask or per-row comparison. Hazard timing and phone performance not tested.

### Arena 3 historical measured colours before the technical pass (including JSON `hex3d` and exceptions)

| region (logical rows) | 2D original | 3D | delta R/G/B |
|---|---|---|---|
| ceiling (0-26, cols 100-220) | #3e1616 | #3e1515 | +0.0 -0.2 -0.2 |
| wall left top (0-100, cols 0-55) | #714941 | #714941 | -0.0 -0.0 -0.1 |
| wall left low (101-150) | #643a35 | #643a35 | -0.0 +0.1 -0.0 |
| wall right top (0-100, cols 265-319) | #754d44 | #754d44 | -0.0 -0.0 -0.0 |
| wall right low (101-150) | #663c37 | #663c37 | -0.0 -0.1 -0.0 |
| back wall left (0-140, cols 80-148) | #633a34 | #633a34 | +0.6 +0.2 +0.2 |
| back wall right (0-140, cols 168-238) | #623933 | #623933 | +0.3 +0.0 +0.0 |
| pillar left (25-150) | #6c0f00 | #6d0f00 | +0.3 -0.0 +0.0 |
| pillar centre (45-145) | #741300 | #741300 | +0.1 -0.2 +0.0 |
| pillar right (25-150) | #630b00 | #630b00 | +0.1 -0.1 +0.0 |
| back rim (146-158) | #69473f | #6d4941 | +3.4 +1.8 +1.7 |
| lava far (163-172) | #381010 | #370e0d | -0.2 -2.4 -2.6 |
| lava (173-182) | #3c0909 | #3b1211 | -0.9 **+8.5 +8.5** (exception) |
| lava near (183-199) | #39160b | #3a1107 | +1.1 -4.7 -3.6 |
| side rim left (188-199, cols 2-30) | #7c564c | #7b554a | -0.3 -1.1 -2.0 |
| side rim right (188-199, cols 290-317) | #886155 | #8b6356 | +3.3 +2.2 +0.8 |

15 of 16 regions are within 6/255 per channel (worst 4.9 apart from the exception). The exception is the lava band rows 173-182: our dots carry some G/B (+8.5) that the original's pure red dots do not, the dot lattice is procedural and its rows only roughly line up, and the table base cannot go lower without losing the grate tone. (The back-rim band measured +9 in an earlier run: only about a fifth of its columns are free of fighters, so it moves with the fighters' positions between runs; in the last run it is +3.4.)

Per-row luminance mean |3D - 2D|/255 (fighter pixels masked, all rows of the region): ceiling 0.7, left wall 2.1, right wall 1.9, back left 1.9, back right 2.6, pillars 1.0 / 1.1 / 0.7 (all under 5). Exceptions: floor columns 7.9 (the dot rows of the lava differ by 1-3 rows, max 42 at row 197), and single rows where a ledge is 1-2 rows off (wall max 22 at row 112, back max 17 at row 114).

Animation check (frames 300 / 306 / 312, masked fighters): walls, back wall and pillars 0.00 in both the 2D and the 3D frames, floor 0.05-0.10 (2D) / 0.01-0.10 (3D, fighter shadows). None of the BK sprite anims (flames, rings, fireball) fires in these frames, so there is nothing to compare; they stay 2D sprites.
Wide frames (`--arena3d-zoom=0.72` and `0.6`, `--no-hud`, viewed after the last change): walls, V back wall, ceiling, rim and grate continue; no black void, no seam, no tiling at x < 0 or x > 320; the lowest corners show a dark ground outside the walls.

Still different from the original (honest list):
- The marble is procedural noise (streaks, running seams at the measured columns), not the painted blocks; per-block lighting differs.
- The ceiling is a flat dark slab with soft noise, the original is a scalloped dome rising from the wall tops (rows 0-36).
- The alcove flames, rings and the fire column / fireball hazards (BK anims 0-4, 15-18, hazard damage 1 and 50) are 2D sprites over the 3D backdrop and were not re-modelled.
- The lava dot lattice is regular (1.5 x 2.6 m, staggered); the original's dots vary in size and have a dark mesh pattern in between; near rows 195-199 our yellow dots are a row off.
- Pillars are plain cylinders with a ring base and capital, the original has a flared foot and a rounder capital; their highlight is a measured horizontal profile, not a painted one.
- Left and right walls share the geometry; the measured colours differ slightly per side (right wall +4 R on the top band, tables are separate), no other asymmetry was found (checked left / right separately).
- Lateral extension is procedural: the side walls, rim, ceiling and grate continue towards the camera.

## Camera: the player's robot is never hidden (hard framing)

Owner rule: *the dynamic camera must never hide my robot.* `DynCamera.enforce()` runs after the smooth
damping every fight frame (not during the winner close-up):

- **Safe area** = window minus 6 % each side, minus 8 px at the bottom, below the 32 px HUD band
  (`safe_rect`). The HAR box is 60 x 105 logical px at its feet (`har_box`).
- **Hard constraints**: both HARs when they fit; otherwise only the local player(s) (`DynCamera.locals`,
  set from `sim.player_is_ai`). The smoothed zoom is capped to the largest zoom that fits (down to
  `HARD_MIN_ZOOM` 0.7 in 3D arenas, 1.0 in 2D) and the centre moves the minimum needed. The cap is a continuous
  function of the HAR positions, so there is no snapping; the smooth zoom/pan limits still apply otherwise.
- Failure cases before the fix: HAR at the wall at 16:10 (box off-screen at zoom 1), fast knockback / separation
  outrunning the 0.12 zoom/s and 40 px/s caps, the 24 px dead zone, jumps below 30 px ignored, HAR under the
  top HUD at zoom 1.25.
- **Foreground occluders**: the HARs are drawn by a separate transparent `HarView3D` viewport composited above
  the arena viewport, so arena objects can never cover them. HUD panels are drawn after the world (hence the
  HUD band in the safe area).
- Test: `tests/unit/test_camera_never_hides_har.gd` (9 scripted fights x 3 camera speeds x 900 frames per
  aspect). Violating frames before -> after: 16:10 8036 -> 0, 16:9 7232 -> 0, 21:9 2013 -> 0, 32:9 1999 -> 0
  (of 24300 each).

## Live Versus integration check — 6367dcc

All five prototypes ran in `versus_proto.tscn` with the default 3D setting, dynamic camera and
screen shake on. Godot 4.7.1, Wayland, OpenGL Compatibility, Intel Iris Xe. Each cell below is a
separate two-player match, not an isolated arena render. The budget switch exercises the desktop
pixel cap only; no phone, mobile driver or performance claim.

| Window | Arena and HAR viewport sizes | Arenas reaching round 2 fighting |
| --- | --- | --- |
| 1280×720 | 1280×720 | 0–4 |
| 1920×540 | 1920×540 | 0–4 |
| 2560×720 `--arena3d-budget` | 2090×588 | 0–4 |

Reproduce with `--fixed-fps 12 --resolution WxH` before the scene and these user arguments
(replace `N` and `WxH`; append the budget flag for the last row):

```text
-- --window-size=WxH --versus-autostart --versus-mode=1 --versus-hars=0,0 --versus-arena=N --versus-hp=1 --dev-keys=2:p2_left:42,44:p2_right:23,68:p2_left:40,95:p2_punch:2,103:p2_kick:2,111:p2_punch:2,122:p2_kick:2
```

- **Border regression:** before the fix, all five 1920×540 matches exposed five full black bottom
  rows on frame 108, two on 111 and four on 117. The canvas moved on impact but the inverse camera
  calculation omitted shake. `ArenaView3D.window_rect` now includes the post-zoom offset; both layers
  use the same rect. `test_hit_shake_keeps_the_whole_window_covered` failed before and passed after.
- **After:** a local post-draw observer logged 180 frames per match. All 15 went from fighting to
  ending, round 2 starting and fighting again, with HARs back at x=110/210. Camera centre x ranged
  83.59–172.07 and zoom 0.70–1.20. Projecting the nine z=0 points at x=20/160/300 and y=10/100/190
  through both live cameras gave a maximum difference below 0.00018 viewport px (24,300 pairs).
- Scanned 525 screenshots, including every frame from 97 through 119, for solid black rows or
  columns: none. Visual review found no open joins or floor drift; the tunnel mouth is intentionally
  black. Local sheet `arenas_live_review.png`: rows 0–4, normal / ultrawide approach and KO /
  budget retreat and round 2. Prototype art still awaits owner approval.
- No script, shader or renderer errors in the 15 final runs. Logs were not silent: the optional
  `original/menu.ogg` preload failed and Godot reported ObjectDB/resources in use on exit. The
  separate headless suite passed 364 tests with zero failures or script errors; it also printed
  dummy-renderer cleanup diagnostics at shutdown.
