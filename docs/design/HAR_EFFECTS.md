# HAR special-move effects (inventory + 3D presets)

Source: the user's local FIGHTR<n>.AF, parsed by `tools/extraction/har_effects_inventory.py` (AnimScript tokeniser, `m<n>` spawn tags); runtime-only spawns found with `versus_proto.tscn -- --fx-test=<har>,<anim> --fx-log` (prints `FX_UNMAPPED` for effect objects still drawn as sprites).

Two kinds of effects exist in OMF:2097:

1. **Effect objects**: AF animations spawned by an `m<n>` tag of a move (projectiles: Electra's ball lightning, Jaguar's concussion beam, Nova's missiles, Chronos' stasis bolts...). They are sim objects (`Projectile`) with their own position/lifetime; HarFx follows them exactly.
2. **Body effects**: most HARs paint their special effects into the HAR's own body sprites (Pyros' flames, Electra's arcs on rolling thunder/electric shards, Katana's rising blade glint, Thorn's dash). The 3D model replaces those sprites, so HarFx draws a preset over the HAR's current sprite rect while the move animation plays.

`pcol` = fraction of the effect sprite in the player-colour palette range 0..47 (recoloured by the HAR colours in the original; HarFx presets use `p1..p3` for these).

## Spawned effect objects (AF data)

| HAR | move anim | input | spawns anim | frames | max size | pcol | 3D preset |
|---|---|---|---|---|---|---|---|
| jaguar | 21 | `P41` | 38 | 1 | 40x5 | 0.0 | laser_beam |
| shadow | 16 | `P252` | 37 | 1 | 70x108 | 1.0 | shadow_wisps |
| shadow | 21 | `K41` | 22 | 2 | 101x74 | 1.0 | shadow_wisps |
| shadow | 24 | `P41` | 25 | 3 | 102x92 | 1.0 | shadow_wisps |
| shadow | 44 | `P632` | 34 | 5 | 120x93 | 1.0 | shadow_wisps |
| shadow | 61 | `P4789654` | 62 | 17 | 110x93 | 1.0 | shadow_wisps |
| shadow | 62 | `!` | 63 | 17 | 110x93 | 0.0 | (sprite fallback) |
| shadow | 64 | `P25252` | 65 | 4 | 184x157 | 1.0 | (sprite fallback) |
| shadow | 66 | `P252525` | 67 | 4 | 184x157 | 0.0 | (sprite fallback) |
| shadow | 67 | `!` | 55 | 6 | 45x45 | 0.0 | explosion |
| pyros | 40 | `P25258` | 55 | 6 | 45x45 | 0.0 | explosion |
| electra | 22 | `P41` | 33 | 4 | 28x27 | 0.0 | electric_ball |
| electra | 23 | `P63` | 38 | 4 | 34x7 | 0.0 | electric_shock |
| electra | 28 | `P23698` | 29 | 2 | 171x192 | 0.0 | electric_storm |
| electra | 30 | `P236` | 29 | 2 | 171x192 | 0.0 | electric_storm |
| electra | 57 | `!` | 58 | 2 | 140x122 | 0.0 | electric_storm |
| katana | 51 | `K63214` | 55 | 6 | 45x45 | 0.0 | explosion |
| shredder | 21 | `P412` | 38 | 5 | 31x13 | 1.0 | spin_trail |
| shredder | 29 | `K21478` | 55 | 6 | 45x45 | 0.0 | explosion |
| flail | 40 | `K41236` | 55 | 6 | 45x45 | 0.0 | explosion |
| gargoyle | 33 | `P5252` | 55 | 6 | 45x45 | 0.0 | explosion |
| chronos | 18 | `P4123` | 39 | 3 | 18x23 | 0.0 | stasis_orb |
| chronos | 23 | `P41` | 38 | 3 | 18x23 | 0.0 | stasis_orb |
| nova | 22 | `P632` | 35 | 3 | 62x11 | 0.0 | missile_trail |
| nova | 31 | `P41` | 38 | 1 | 12x12 | 0.0 | grenade |
| nova | 40 | `P632` | 36 | 3 | 54x29 | 0.0 | missile_trail |
| nova | 47 | `n` | 12 | 25 | 17x14 | 1.0 | (sprite fallback) |
| nova | 47 | `n` | 25 | 10 | 47x46 | 1.0 | (sprite fallback) |
| nova | 47 | `n` | 27 | 11 | 31x26 | 1.0 | (sprite fallback) |
| nova | 47 | `n` | 29 | 10 | 58x19 | 1.0 | (sprite fallback) |

Runtime-observed (not via a plain `m<n>` tag of the move): chronos 37 (stasis burst when the bolt hits; preset stasis_burst). Anim 55 is the shared scrap/destruction explosion spawned by finishers (preset explosion). Nova 12/25/27/29 (defeat debris) stay sprites.

## Body effects (move anims with effects painted into the HAR sprite)

| HAR | move anims -> preset |
|---|---|
| jaguar | 21: energy_charge, 39: leap_trail |
| electra | 22: electric_hand, 23: electric_hand, 34: electric_body, 35: electric_body, 36: electric_body, 37: electric_body, 40: electric_body |
| pyros | 20: flame_jet, 22: flame_body, 23: flame_jet, 25: flame_jet, 34: flame_body, 35: flame_body, 37: flame_body, 38: flame_body, 39: flame_body, 40: flame_body |
| chronos | 18: energy_charge, 20: teleport_shimmer, 23: energy_charge, 25: teleport_shimmer |
| thorn | 34: spike_dash, 39: spike_dash |
| katana | 22: blade_rise, 23: blade_rise, 24: blade_rise |
| gargoyle | 22: air_rush, 24: air_rush, 35: air_rush |
| flail | 26: metal_sparks, 27: metal_sparks, 31: metal_sparks, 39: metal_sparks |
| shredder | 22: spin_trail |
| shadow | 21: shadow_wisps, 24: shadow_wisps, 44: shadow_wisps |

Victim effect: a HAR with `in_stasis_ticks > 0` (Chronos stasis) gets `stasis_field` in the attacker's colours/style.

## Presets (data/hars/effects.json)

Components (all optional, combined per preset): `glow` (soft quads fitted to the sprite rect or a fixed size, optional slow pulse), `particles`/`particles2` (CPUParticles3D in world space, so moving objects leave trails; region = part of the sprite rect, x from the front), `arcs` (crackling jagged lightning, rebuilt every `refresh` s: radial / span / body), `rings` (expanding ellipses: stasis, teleport), `streak` (rising vertical shimmer lines). `hide_sprite` (default true) hides the original sprite; solid objects without a 3D model yet (Nova missile/grenade, Shredder's head, Shadow's shadow images) keep the sprite and only add trails. Graphics > EFFECTS / SPARKS: OFF = original sprites only, LOW = half the particles/arcs.

Rendering: HarFx lives in HarView3D's SubViewport (ortho side camera), effects sit 1 unit in front of their owner's model depth so they sort with the 3D fighters; shader `src/presentation/har_fx.gdshader` (premultiplied alpha, unshaded) so the glow survives compositing the transparent viewport over the BK arena. Presentation only: reads sim positions/anim ids, never writes sim state. Calm by design: arcs refresh at ~12 Hz, pulses <= 4 Hz at low amplitude, no full-screen flashes.

## Second pass: bone-attached, victim, impact and KO effects

New components (all presentation only, read from the 3D skeletons of HarView3D via `HarFx.view`):

- `particles*.bones`: one emitter per named bone of the target model (`name` matches `name`, `name_l`, `name_r`), `along` px along the bone, `dir`, or `dir_out` (x pointing away from the body centre), `pick: rear` (only the nozzle furthest behind fires). `shape: flame` + `length` = tongue flames: quads stretched along the particle velocity, narrow flickering tip, hot core (har_fx.gdshader shape 1).
- `trail`: fading ribbon following bone tips (blades, spikes, wings, chains, Shredder's head).
- `ghosts`: translucent unshaded copies of the model in its current pose, dropped every `interval` s.
- `bone_arcs`: jagged lightning between bones of the target (victim crackling).
- `clone`: Shadow's shadow images. The spawned object (anims 22/25/34/37/62/63/65/67) is drawn as a copy of Shadow's own model posed from his pose library at the object's (anim, frame), mirrored by facing, with a near-black see-through fresnel shader with a faint blue rim (har_shadow.gdshader). It peels off his ground shadow: starts flat at his feet and rises into the pose in 0.3 s while moving to the object's position; while any clone lives his blob shadow fades out (`HarView3D.blob_hide`) and returns after the last one ends. Sprite hidden.

| Effect | Trigger | Preset |
|---|---|---|
| Pyros tube flames | body anims 20/22/23/25/34/37/38/39 (rear nozzle fires backwards), 35/40 (both lower nozzles fire down/out), from the AF frames (fire only out of the lower staff tube ends `x_pyros_lowerhand_l/r`) | pyros_thrust, pyros_jets. No always-on body flames (owner). |
| Electra shock on the victim | victim loses health while Electra plays 22/23/28/30/34-37/40/57 or her bolt/storm objects (33/38/29/58) live; lasts while the victim recoils (0.7-2.5 s) | shock_victim (arcs over the victim's bones + sparks) |
| Electra hands | 22/23/28/30 | electra_sparks |
| Burning victim | same rule for Pyros' fire moves | burn_victim |
| Stunned HAR | `STATE_STUNNED` | stun_tears (spark fountain from the head dripping down, small crackle) |
| KO | loser in DEFEAT/SCRAP/DESTRUCTION with 0 health | ko_wreck (sparks + smoke from chest/head) |
| Impact sparks | sim `hit`/`block` events at the hit point | impact_hit (scaled by damage), impact_block (smaller, bluish); replaces the 2D spark circles in 3D view |
| Block scrape (anim 8), scrap metal/bolt/screw (12-14), burning oil (7) | spawned objects | block_scrape (sprite hidden), scrap_sparks, burning_oil (sprites kept) |
| Shadow afterimages | 21/24/44/61/64 | shadow_afterimage (dark ghosts) |
| Thorn / Katana / Gargoyle / Flail / Shredder / Jaguar leap | existing body anims | trails + p2 ghosts added (spike_dash, blade_rise, air_rush, metal_sparks, spin_trail, leap_trail) |

Low-health damage smoke: the original has none, so none was added.

## Status

- Done (screenshotted): Electra ball lightning/shock/body arcs, Pyros flame jets + burning body, Jaguar concussion beam + charge glow, Chronos stasis bolt/burst/field + teleport shimmer, Nova missile flame + smoke trail.
- First pass, not reviewed in screenshots: Thorn spike dash, Katana rising blade, Gargoyle air rush, Flail chain sparks, Shredder head spin trail, Shadow shadow wisps, finisher explosions.
- Missing: own 3D meshes for solid projectiles (missiles, grenade, Shredder head, Shadow images) — they still use the sprite.

## Pyros v3 fire audit (every AF anim, read from the original sprites + HD remaster frames)

Fire pixels = fixed-colour `#` region of the channel map, confirmed by eye on the HD frames. The original/Remastered
game itself could NOT be run here (OpenOMF needs libxmp/argtable/confuse/opusfile/enet devel packages, not installed; the
Remastered repo only ships HD sprites, no binaries), so the comparison is sprite-by-sprite from the AF + HD atlas.

| AF anim | what it is | fire in the sprites | preset (nozzle/position) |
|---|---|---|---|
| 1 | jump start | small `#` block at the body (no distinct flame) | none (not a flame) |
| 7 | burning oil (victim) | whole-body flames f0-f2 | burning_oil (existing) |
| 8 | scrape/hit | grey streaks, no fire | none |
| 17, 22 | `P525` thrust | f1-f5 both tube nozzles stream flames outwards/down | pyros_jets (both lower tubes) |
| 18, 19, 33 | `K3`/`K2`/`K1` flame-hand kicks/pokes | f2-f3 (18/19), f1-f3 (33): sheet of flame from the fist | pyros_hand_flame (front gauntlet) |
| 20, 23, 25 | `P65656`/`P656` dash thrusts | f0-f2 rear tube nozzle only | pyros_thrust (rear nozzle) |
| 24 | `K4` | f1-f3 flame from the leading fist | pyros_hand_flame |
| 26 | `P6` fire burst (throw_duration 37) | f2-f4 fireball burst at the fist | pyros_hand_flame |
| 34 | flying kick | f1-f6 tube nozzles (rear) | pyros_thrust |
| 35 | `P52525656` | f1-f2 both tubes down/out | pyros_jets |
| 36 | being thrown (victim) | none | none |
| 37, 38, 39 | the THROW (39 has throw_duration 136; same sprites as 22) | all frames both tube nozzles fire | pyros_jets (was rear-only: owner's missing fire) |
| 40 | `P25258` | f0 both tubes down | pyros_jets |
| 41 | `K` flame kick | f1-f3 flame forward from the fist | pyros_hand_flame |
| 43 | `K` flying kick | f0-f2 both tubes down | pyros_jets |
| 48 | victory | f1-f2 tube flames | pyros_jets |
| 55-57 | blast objects (fireball + crescent) | fully fire objects | explosion/objects table (existing) |
| 9-14, 2-6, 10, 11, 16, 21, 27, 30, 42, 44, 49 | walk, idle, hits, falls, scrap | none | none |

Limits: presets run for the whole move, not per sprite frame (frame gating does not exist in HarFx yet), so e.g. m24/m41 also
emit during the wind-up frame. `pick: "front"` (new) = only the forward-most emitter bone fires. Verified with `--fx-test`
screenshots: m18 (fist flame OK), m24/m41 (flame from the leading hand), m39 throw (tube flames); m26 not caught in a shot.

Other HARs (report only, not implemented): Electra's electric_body/hand/ball already exist; Nova's missile/grenade; Jaguar charge.
Not audited frame by frame: Flail spark moves 26/27/31/39, Thorn 34/39 dash, Katana 22-24 blade glint.

## Projectile launch point (Nova missiles)

The sim spawns a projectile at the ORIGINAL object offset of the move (Nova m22 anim 35: `mx+34 my-57`; m40 anim 36: `mx+37 my-56`), which on the sprite is the muzzle of the extended arm cannon (the forearm/hand, not a shoulder or back pod). Gameplay is unchanged. The visual is anchored to the model: a preset's `launch` = `{bones, along, flash}` makes `HarFx.launch_offset` shift the projectile sprite and its effects by (launcher bone tip - sim spawn point), live for the first 12 ticks and fading to zero, so the missile leaves the 3D arm cannon and slides onto the simulated path; `flash` (preset `nova_muzzle`) fires once at the bone tip on the missile’s first visible frame, independent of the distance to the simulated projectile. Presentation only (no sim state). `HarFx.launch_point` picks the forward-most of the named bones. Dev: `--fx-test=nova,22 [--fx-p2] --fx-log` (prints FX_LAUNCH), `--fx-no-launch` shows the old spawn point. Cause of the wrong-point report was also a pose gap: Nova (22,1) had its arms hanging down, fixed with hand-authored arm targets (`nova_kick_targets.json` 22:1 via `nova_pose_overrides.py --only 22:1`). Move 40 (leap) arm poses are not yet re-traced.

## Incandescence and floor shadows (FX pass step 2)
- `heat` (effects.json): per HAR `parts` (authoring part ids), `idle {base,pulse,rate}`, `peak`, `up`, `down`; drives shader uniform `glow` in har_recolor.gdshader (HarView3D._update_heat). Pyros nozzles only. `--har-heat=off` disables (dev).
- HAR SHADOWS (`graphics/har_shadows`, `--har-shadows=on|off`): har_floor_shadow.gdshader on a flattened/sheared copy of each fighter's mesh; replaces the 2D sprite shadow for 3D-drawn HARs and covered effect objects.
