# CONFIGURATION menu / settings

Main menu → CONFIGURATION opens a green holo panel (`scenes/ui/config_menu.gd`, MenuHud style)
over the 3D city (or the 2D MAIN.BK fallback). Pages: VIDEO / GRAPHICS / AUDIO / GAMEPLAY (tab row on top). The main-menu GAMEPLAY entry opens
the same panel on the GAMEPLAY tab.

Controls: ↑↓ move the highlight, ←→ change the value (on the tab row: switch page), ENTER steps
the value or activates APPLY/BACK, ESC = BACK. Mouse hover highlights, click/tap on the left or
right half of the value box steps down/up, tabs are clickable.

Every change is applied live as a preview. **APPLY** saves to `user://settings.cfg`;
**BACK**/ESC restores the values from when the menu was opened.

Implementation: autoload `Settings` (`src/core/settings.gd`, first autoload) loads the file and
applies it at boot. `Settings.OPTIONS` is the schema (labels, values, active flag); class_name
scripts reach it through `SettingsRef.node()` (autoload identifiers are unknown in `-s` test runs).
Dev flag: `--config-menu[=video|graphics|audio|gameplay]` opens the menu directly.

Reference: OpenOMF `src/game/gui/menu_video.c`, `menu_audio.c` (2097 options: music/sound
volume, stereo reversed, vsync, fullscreen/resolution, screen shakes).

## VIDEO

| Option | Values | Status |
|---|---|---|
| Display mode | WINDOWED / FULLSCREEN (exclusive) / BORDERLESS | active (desktop only; ignored on mobile/web) |
| Resolution | common 16:9/16:10 sizes ≤ screen + native | active, windowed only (greyed otherwise) |
| VSync | OFF / ON | active (desktop) |
| Max FPS | 30 / 60 / 120 / 144 / UNLIMITED | active (`Engine.max_fps`) |
| 3D render scale | 50–100 % | active: root viewport + every 3D SubViewport (`scaling_3d_scale`) |
| Pixel filter | SHARP / SMOOTH | active: root `canvas_item_default_texture_filter`; screens that set their own filter (2D original menus) keep it |
| UI scale | AUTO | COMING SOON (HUD scales with window height) |

## GRAPHICS

Quality preset LOW / MEDIUM / HIGH / CUSTOM sets shadows, glow, glow intensity, MSAA, FXAA, fog,
background detail, effects and anisotropic filtering; editing any of them switches to CUSTOM (or
back to the matching preset). Defaults: HIGH on desktop, LOW (+75 % render scale) on
Android/iOS/Web and Steam Deck (`SteamDeck=1`).

| Option | Values | Status / where |
|---|---|---|
| Shadows | OFF / LOW (orthogonal, 2048 atlas) / HIGH (PSSM 2 splits, 4096) | active: menu city moon light and HarStage3D key light. HAR materials are unshaded (palette ramp shader), so fighters themselves do not receive shadows yet |
| Glow / bloom | OFF / ON | active: menu city + HarStage3D environments |
| Glow intensity | 50–150 % of each scene's base value | active (greyed when glow is off) |
| MSAA | OFF / 2X / 4X | active: root + fight/stage SubViewports (previously hardcoded 4X) |
| FXAA | OFF / ON | active (`screen_space_aa`) |
| Ambient occlusion | — | COMING SOON: SSAO is not available in the gl_compatibility renderer |
| City fog | OFF / ON | active: menu city |
| Background detail | LOW / MEDIUM / HIGH | active: menu city (LOW hides foreground crowd, string lights, half the mid-ring towers; MEDIUM hides rooftop watchers) |
| Effects / sparks | OFF / LOW / HIGH | active: fight hit/block sparks (HIGH adds ring + streaks) |
| Screen shakes | OFF / ON | active: fight screen shake (original 2097 option) |
| Fighters | ORIGINAL SPRITES / 3D MODELS | active: default fight view; F2 still cycles in the fight |
| Anisotropic filter | OFF / 2X–16X | active: root + 3D SubViewports |
| Brightness | 70–130 % | active: 3D environments (`adjustment_brightness`); 2D sprites/HUD unaffected |

## AUDIO

Buses `Music` and `SFX` are created at runtime (send to Master). Music autoload → Music;
Sfx autoload channels and the plug-report welder → SFX.

| Option | Values | Status |
|---|---|---|
| Master / Music / Effects volume | 0–100 (steps of 10; 0 = mute) | active (bus volume, linear → dB) |
| Crowd cheer volume | 0–100 (default 30 ≈ −10.5 dB; old files without the key get the default) | active: `Crowd` bus (child of Master), applied live; with the 12 dB player trim the cheer sits ~12 dB under the music |
| Stereo reversed | OFF / ON | active: Sfx panning mirrored (original option) |
| Mute when unfocused | OFF / ON | active: Master muted on application focus loss |

## Tests

`tests/unit/test_settings.gd`: defaults (desktop/low-end), presets/CUSTOM, value stepping,
resolution list, save/load round trip with type fallback, bus/environment/viewport/light apply.
Uses its own instance and `user://test_settings_tmp.cfg`, never the player's file.

## GAMEPLAY

Original OMF:2097 options (OpenOMF `menu_gameplay.c`, defaults from `settings.c`, names from
`common_defines.c`) plus OMF:2100 presentation options. Applied to every non-tournament fight in
`versus_proto._start_fight` via `Settings.match_settings()`; tournaments keep their own rules.

| Option | Values | Status / where |
|---|---|---|
| Speed | 0–10 (default 5) | active: `MatchSim.speed = speed + 5` (game_state_create) |
| Fight mode | NORMAL / HYPER | active: `match_settings.fight_mode` (har.c extra move strings) |
| Power 1 / Power 2 | 0–10 (default 5) | active: `match_settings.power1/2` (har.c hit power) |
| Hazards | OFF / ON (default ON) | COMING SOON: saved, passed to the sim, no arena hazards ported yet |
| CPU | PUNCHING BAG … ULTIMATE (default ROOKIE) | active: `MatchSetup.ai_difficulty` |
| Rounds | ONE ROUND / BEST 2 OF 3 / 3 OF 5 / 4 OF 7 (default 2 of 3) | active: `match_settings.rounds` |
| Dynamic camera | OFF / ON (default ON) | active: `src/presentation/dyn_camera.gd` |
| Crowd cheering | OFF / ON (default ON) | active: `src/audio/crowd.gd` + `crowd_state.gd` (own `Crowd` bus; toggle is live: OFF stops the players and mutes the bus, ON restarts them) |
| Camera speed | CALM / NORMAL / LIVELY (default CALM) | active: smoothing time 2.0 / 1.5 / 1.0 s; greyed when the camera is OFF |

Dynamic camera (presentation only): one logical transform over the world layer (BK, 3D view,
sprites, shadows, effects); the 3D camera renders only the visible rect (`HarView3D.set_view`) so
3D stays sharp and aligned. Zoom 1.0–1.25 by HAR distance, 1.4 on the winner after the KO
(~2.5 s ease). Owner (motion sickness): critically damped smoothing, no overshoot, speed caps
(0.12 zoom/s, 40 px/s), 24 px dead zone, small hops/knockback ignored. The visible rect is clamped
inside the BK; pillarbox bars are repainted black. HUD and announcements stay fixed; newsroom
screencap frames use the unzoomed view.

Crowd: bed quiet at fight start, swell on the first hit, +surge on hits >= 10 % of max health,
rhythmic chant crossfades in when a HAR is below 25 % health, loudest on KO, linear ramps,
fades out over the scene change. `--log-sounds` prints `[crowd]` state changes.
