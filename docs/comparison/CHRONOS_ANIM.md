# Chronos — existing rig playback QA

Godot 4.7.1, local FIGHTR9, pose revision `722c6ba`. Static review outside Git: `~/.hermes/cache/scratch/chronos_anim_review.png`. Local AF channels | raw right | raw left | difference (red AF, green rig, yellow shared). Same scale and pivot, no floor registration or effects in the sheet. No pose or asset edits.

## Renderer corrections

- The sprite path interpolated BS/BF but the 3D fighter stayed opaque between hidden frames. Both now use `HarView3D.frame_opacity`, including holds on the same sprite. The shader dithers coverage rather than enabling transparent depth sorting. In a Wayland/OpenGL probe of move 20 at a fixed pivot, sampled opaque pixels on right/left fell from 6591/6590 to 1558/1556 at tick 6, zero on null tick 7, 780/779 at tick 9 and 5947/5953 at tick 17. Reappearance pulses follow the existing sprite timer, not a smoothed ramp. This measures the fighter, not particle brightness or shadow opacity.
- Victim-owned object 57 lacked a mapping. `take_damage` with attacker 9 move 35 spawned it at tick 31; `HarFx.covers` changed from false to true with the existing explosion preset, also verified for attacker/move 5/34 and 10/51. No new effect art.
- Both regressions failed before; `godot --headless -s tests/unit/test_runner.gd` now reports 325 tests, zero failures, no script or shader errors. Shutdown resource warnings remain.

## Playback evidence

- 34 body tracks, 11 objects (7, 8, 12–14, 37–39, 55–57). 277 visible primary body occurrences, 159 distinct keys, none missing. B in 5/6 and Z in 20/36 are null. Forced `set_ani`/`dynamic_tick` through `runtime_ground._show` accepted 3216 visible body updates across sides. Move 34 redirects to walk: separately replayed via training with scrap enabled, both sides reached 34:10 at relative tick 98. CPU mirror seed 18, difficulty 4, AI seeds 10/16 finished in 2551 steps, 5101 visible updates, no fighter fallback.
- Mirrored contact inputs: 25P → 20:0 / hidden / 20:0; 14K → 24:0–3 then 25:3–6 (both 20 and 25 map to shimmer); 6P → grip 22. 14P → 23 spawned orb 38 and burst 37, victim stasis peaked at 69 ticks. 3214P → 18 spawned 39 then 37 but did not freeze at this spacing. Both launches map to charge. No claim of particle parity or original executable timing.
- Wide `pose_strip` checked all 202 body keys and numeric midpoint rows for blank renders. Worst reflected mask difference 1.82% of union (48:4, rounded up); 1:0–1 touch crop boundary. No primary playback credit for 9:16–23, 20:1–9, 24:4–6, 25:0–2, 29:4–6, 35:0–6, 36:1–9, 44:3. Forced tracks are not proof of natural activation.
- Both skeletons, stored keys and 194 adjacent distinct primary transitions at half blend: non-root/non-pelvis local pivot displacement under 0.006 px, including crystal, wrists and ankles. Attachment does not establish mesh overlap. Normalized quaternion absolute-dot checks flag near-180° world changes at 27:2↔3 (right foot) and 2:0→1 (spine and shoulders). Not proof of a local joint flip.

## Full arena FX check

`~/.hermes/cache/scratch/chronos_fx_live.png` (local only). Arena 0, OpenGL, 1280×800, seed 5, one-round MatchSim with Chronos at 1% starting HP. Both attacker slots reached KO and finished through controller inputs, not forced spawns. Shadow walked 35 ticks then kicked and entered 61 → 64 at JF/JF2; Pyros punched from x=139/181 then entered 35 and up/down punch at JN, reaching 39. All three blast IDs were owned by Chronos.

At live emitter sample 4, changing only emitter visibility at the same sim tick gave the following approximate changed pixel counts (RGB absolute difference converted to luma >15, outer victim-side strip from y to bottom; P1/P2 attacker). Ambient animation can contribute noise.

| Blast | Camera | Strip width, y | P1 / P2 |
|---|---|---|---|
| 56 | winner, clipped to edge | 70, 340 | 3299 / 3136 |
| 55 | winner | 320, 630 | 0 / 0 |
| 55 | same tick at 1× | 320, 630 | 15899 / 17972 |
| 57 | winner | 450, 310 | 24919 / 26373 |

55 sits low at the fallen victim, outside winner framing, not missing from playback. Camera stepped at 14 ms per sim step; not a wall-clock replay. No framing changes.

Separate 25P input runs with Chronos attacking: hiding only the model in the composite at move 20 ticks 1/6/7/9/17 changed 29628/8193/0/4202/30221 pixels for P1 and 28704/7628/0/3603/27255 for P2 (same threshold, whole screen). The blank tick coincides with relocation x=110→250 or 210→70. The shimmer is not part of this model-only toggle. These checks do not establish original executable parity.

## Ground and open visual issues

`godot --headless -s tools/dev/runtime_ground.gd -- --har=chronos --moves=11,10,41,42,30,31,15,18,23,49` (both facings, positive down). Idle 390 samples per side, +2…+3 px including seam, zero residual drift. Stance exit to 42 went +2.951 to +1.890 over 50 ms. 18, 23 and 42 also passed. Walk 10 travelled 4.050 px without a stable band. Other unscored probes: 1–4, 9, 17, 19, 21, 22, 24–27, 33, 41, 43, 44, 48. Move 20 interrupted the ground probe at disappearance; not a contact pass.

Both sides fail 30/31 (−0.236 px versus +2…+3 at 190/274 ms), and 15 (+0.736 minimum versus +3…+4). Prone 49 reports −2.933 versus +5; soles are not reliable support there. No global ground threshold change. In the static review 25:5 loses the extended leg and arm, 30:3 falls short at the fist, 22:1 crosses the arm over the torso, and 49:0 lies higher with a different limb spread. These are unresolved pose discrepancies, not corrected by the renderer fixes.
