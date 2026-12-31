# Animated sprite-vs-model video comparison (`tools/dev/har_anim_video.*`)

Static strips hide what the owner sees in motion. This tool renders **one image per sim tick** with a **fixed camera**
(no dynamic camera, same ortho side view, same 3 px per logical px, same floor line in every panel) and encodes mp4:
left = original sprite, middle = our 3D model, right = silhouette overlay (sprite orange, model grey, both light) with the
per-tick silhouette IoU. Header: HAR, move id/name, tick, time, sprite index, IoU. Videos contain original-game sprites:
**never committed** (kept in `~/.hermes/cache/scratch/review/anim_videos/`).

## What is "the original" here
- **Used: the project's own faithful 2D sprite player**, i.e. the real `MatchSim` + AF loader (`AfFile`, `AnimScript`, original
  per-frame tick durations, jump physics, flips/`y` squash, the same `_sprite_rect` geometry as the 2D renderer). It is
  data-identical to 2097 animations. **OpenOMF was NOT run** for this step: no `openomf` binary is installed and building it from
  source is documented as a dead end here (RUNNING_ORIGINAL.md route: prebuilt AppImage + nested display + xdotool), which is
  more than the 20 min budget. Unverified: pixel/timing identity with a running OpenOMF (expected identical logic, not captured).
- The model panel goes through the real `HarView3D.update` path (pose lookup by (anim, sprite) incl. jump shift, flips, contact
  planting). The 50 ms pose blend is wall-clock in the game; the tool emulates it deterministically (elapsed = 28 ms x ticks
  since the sprite changed + 14 ms). Ground blob/floor shadows are hidden (they would pollute the silhouette); effects not drawn.
- Tick = 28 ms (speed 10, `MatchSim.ms_per_tick`) = 35.7 ticks/s; videos play at 30 fps = 0.84x real time.

## Run
```
# 1) frames+meta (needs the wayland session), 2) labels+mp4+poster+stats
XDG_RUNTIME_DIR=/run/user/$(id -u) WAYLAND_DISPLAY=wayland-1 \
env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with pillow python tools/dev/har_anim_video.py \
    render --har jaguar --moves idle,walk_fwd,walk_back,jump,punch,kick,throw,throw2,hit,victory [--mirror] [--colors 0,1,2] --keep-raw
... analyze --har jaguar --top 10      # per-bone rotation jumps of the transitions played in the recorded clips (poses.json)
... scale                              # fight-view scale table, all 11 HARs -> <out>/scale.json
godot --path . --display-driver wayland -s tools/dev/har_anim_video.gd -- --har=jaguar --moves=idle,42 --out=/abs --min-s=3 --max-s=6
```
Moves: `idle walk_fwd walk_back jump punch kick crouch block` are driven by controller actions through the sim (like the fight);
`throw throw2 hit victory defeat` are aliases of Jaguar AF animation ids 20, 22, 9, 48, 49; any number plays that AF animation directly.
Jaguar AF table: 9 damage, 10 walking, 11 idle, 1 jumping, 41 = `K` kick (what the kick button plays from idle), 42 = `P` jab,
20 = `P6` close move with throw_duration 21 (the throw), 22 = `!` close move dmg 50 with throw_duration 11 (second throw / follow-up),
48 victory, 49 defeat. Throw/hit victims are not shown (the opponent object is not drawn). In the sim `walk_back` plays the same
walking animation as `walk_fwd` (identical stats), so it is one video twice.

## Scale check (fight view, all 11 HARs, idle frames)
Sprite = opaque bbox of the AF idle sprites (logical px; OpenOMF draws the same sprite data 1:1 in its 320x200 logic, so its size is
the same). Model = alpha bbox of the 3D silhouette rendered by the fight camera (ortho, `HarView3D.PX`, 4x viewport / 4), mean over every
distinct idle sprite. `ratio` = model / sprite. The last column is the standing frame 0 alone.

| har | sprite h x w | model h x w | h ratio | w ratio | frame0 h / w | flag (outside 0.97-1.03) |
|---|---|---|---|---|---|---|
| jaguar | 81.2 x 50.6 | 84.2 x 48.2 | 1.037 | 0.954 | 1.030 / 0.959 | H,W |
| shadow | 77.6 x 82.8 | 77.2 x 79.4 | 0.995 | 0.959 | 1.022 / 0.935 | W |
| thorn | 78.6 x 112.4 | 78.1 x 114.2 | 0.994 | 1.016 | 0.976 / 1.076 | ok |
| pyros | 87.0 x 62.4 | 82.8 x 60.5 | 0.952 | 0.969 | 0.940 / 0.969 | H,W |
| electra | 82.0 x 67.5 | 82.0 x 57.1 | 1.000 | 0.847 | 1.033 / 0.918 | W |
| katana | 82.2 x 64.5 | 75.2 x 57.8 | 0.915 | 0.895 | 0.905 / 0.863 | H,W |
| shredder | 81.9 x 62.1 | 76.6 x 52.5 | 0.936 | 0.845 | 0.933 / 0.827 | H,W |
| flail | 81.4 x 80.1 | 82.2 x 69.4 | 1.010 | 0.866 | 1.028 / 0.596 | W |
| gargoyle | 81.6 x 99.0 | 85.7 x 85.9 | 1.050 | 0.868 | 1.043 / 0.919 | H,W |
| chronos | 81.0 x 58.5 | 80.0 x 54.4 | 0.987 | 0.930 | 1.027 / 0.915 | W |
| nova | 92.2 x 103.2 | 80.2 x 88.0 | 0.869 | 0.852 | 0.809 / 0.883 | H,W |

Reading: heights average 0.977 (sd 0.054) and widths 0.909 (sd 0.059); the offsets are **not common to all robots** (Thorn/Shadow/Electra/
Flail/Chronos heights are within 3 %), so **no global scale constant was changed**. Per-robot height offsets (not changed):
Nova 0.87 (too short, ~12 px), Katana 0.915, Shredder 0.936, Pyros 0.952, Gargoyle 1.050, Jaguar 1.037. Widths are systematically
narrower (0.85-0.87 for Electra, Shredder, Flail, Gargoyle, Nova, Katana 0.895): the model is a 45 deg yawed true-3D body (foreshortens)
and thin arms/effect pixels in the sprite count in the bbox, so width is a weaker scale signal than height; Flail frame 0 (0.60) is a
spiked-ball-chain frame. This is the FIGHT view; HANGAR_OVERLAY.md `game_scale_ratio` is the hangar only.

## Jaguar findings (videos jaguar_<move>.mp4 + _poster.png)
Per video (seam ticks where the clip loops are excluded; chg = fraction of silhouette pixels that change between consecutive ticks,
XOR/union; gap = max |model chg - sprite chg|):

| move | ticks | IoU mean | IoU min | max sprite chg | max model chg | max gap (tick) |
|---|---|---|---|---|---|---|
| idle | 214 | 0.72 | 0.58 | 0.22 | 0.31 | 0.31 (t213) |
| walk_fwd (= walk_back) | 214 | 0.66 | 0.50 | 0.52 | 0.45 | 0.45 (t206) |
| jump | 214 | 0.69 | 0.54 | 0.69 | 0.61 | 0.43 (t212) |
| punch (42) | 110 | 0.70 | 0.59 | 0.33 | 0.32 | 0.32 (t99) |
| kick (41) | 115 | 0.65 | 0.37 | 0.50 | 0.56 | 0.56 (t58) |
| throw (20) | 120 | 0.58 | 0.25 | 0.69 | 0.71 | 0.71 (t117) |
| throw2 (22) | 112 | 0.52 | 0.00 | 0.86 | 1.00 | 0.69 (t106) |
| hit (9) | 112 | 0.42 | 0.13 | 0.97 | 0.63 | 0.40 (t88) |
| victory (48) | 214 | 0.75 | 0.56 | 0.40 | 0.36 | 0.36 (t24) |

Seen in the videos / posters (kick, throw2, hit, jump, walk viewed; others only by stats):
- **hit (9)**: from sprite 6 on the sprite crouches/collapses and finally lies flat; the model stays upright/leaning with legs
  down (IoU 0.13-0.36 at sprites 6-15): the pose library did not follow the fall, the model "stays standing" while the sprite drops.
- **throw2 (22)**: the sprite is the lying/airborne body (sprite 4, horizontal); tick 0 model sits ~its own height under the sprite and
  below the floor line (IoU 0.0), then catches up. Anim 22 ends with two jerks (6->7, 7->8 upperarm up to 173 deg).
- **jump**: the model keeps its idle-like torso while the sprite curls; peak IoU 0.54, limbs of the far side hidden behind the body.
- **walk**: model strides are shorter/stiffer than the sprite's (IoU 0.50-0.75), far arm/leg often hidden by the 45 deg yaw, so
  part of the cycle shows a single leg.
- **kick (41)**: matches the sprite in the first frames (knee raise) but the torso/arm silhouette differs (IoU 0.37 min).
- idle loop shows a slow IoU wobble 0.58-0.75 (pose set changes sprite to sprite more than the sprite's own breathing).

### Worst 10 per-bone rotation jumps between consecutive played frames (parent-relative, from poses.json, deg)
Rest-independent: angle of `q_a^-1 q_pa q_pb^-1 q_b` (bone b, parent p). Transitions = those actually played in the recorded clips
(61 transitions, 1281 bone rows). Per-move worst: 1 jumping 180, 22 -> 173, 9 -> 172, 41 -> 168, 11 idle -> 158, 20 -> 110, 48 -> 109, 42 -> 100, 10 walk -> 94.

| deg | move | sprite a->b | bone |
|---|---|---|---|
| 180 | 1 (jump) | 0->1 | shin_r |
| 176 | 1 (jump) | 0->1 | forearm_r |
| 173 | 22 | 7->8 | upperarm_r |
| 172 | 9 (hit) | 14->15 | upperarm_l |
| 168 | 41 (kick) | 1->0 | foot_r |
| 168 | 41 (kick) | 1->0 | shin_r |
| 163 | 9 (hit) | 5->6 | shin_r |
| 163 | 22 | 6->7 | upperarm_l |
| 160 | 9 (hit) | 8->9 | shin_r |
| 158 | 11 (idle) | 4->3 | forearm_r |

Even the **idle** loop has a 158 deg forearm_r flip between two sprites that differ by a few pixels in the original: the solver
picked different limb basins, and `HarView3D.blend_globals` slerps the local rotation along the shortest arc over 50 ms, so a ~180
deg change is a visible snap (near 180 deg the shortest arc is also ambiguous: it can swing either way).

## Proposal (data-driven, nothing changed in this step)
1. **Rotation continuity repair pass** on `poses.json` (offline): walk each move in PLAYED order (not sorted id: the AF strings
   repeat/reverse sprites), per bone pick between q and a roll/twist-equivalent solution (twist about the bone axis, q vs -q,
   and for near-symmetric limbs the mirror basin) that minimises the parent-relative jump to the previous played frame, subject to the
   existing silhouette IoU not dropping by more than ~0.02; then a loop-closure pass for cyclic moves (10, 11, 4). Use the worst-jump
   table above as the work list; target < 60 deg per played transition except flagged intentional whips.
2. **Extra in-between keys** where the sprite really moves a lot between two frames (idle->kick start, hit 5->6 collapse, jump 0->1):
   insert 1-2 synthesized poses (slerp in parent space) so the 50 ms blend is not the only smoothing; the in-game blend is wall-clock
   50 ms (~1.8 ticks) while most sprite frames last 1-4 ticks, so blends are cut short and long arcs read as pops.
3. **Hidden-part placement**: for limbs occluded by the 45 deg yaw (far arm/leg in walk/jump) the fitter has no silhouette signal, so
   they wander; constrain them to follow the near limb with a phase offset (walk) or the parent's swing, and add per-bone rate limits
   in the solver (like the neck/head limits already there) instead of free per-frame fits.
4. **Hit/fall frames (9, 22, 12-14)**: re-fit with a lying-body start (`start`/`prerot` pelvis ~90 deg) as the hit video shows the
   model upright against a collapsed sprite.
5. Re-run this tool after each change; acceptance = no per-bone jump above the threshold in the worst-N table and the overlay panel
   without the grey-only/orange-only slabs, judged by eye (IoU alone is not acceptance).
6. Scale: Nova (-13 % height) and Katana (-8.5 %) models are visibly too small in the fight view; fix per HAR (model/`height_px`), not
   with a global constant.
