# One Must Fall: 2100

Unofficial fan-made sequel to One Must Fall 2097 (Diversions Entertainment, 1994): a 2D fighting game rendered in 3D, built in Godot 4 as a logical port of [OpenOMF](https://github.com/omf2097/openomf). Not affiliated with the original authors.

> [!IMPORTANT]
> **AI-generated media are placeholders.** All media assets generated or assisted by AI in this repository (3D HAR models, announcement graphics, UI art, procedural scenes and any other AI-produced images, models or audio) are temporary placeholders and are **not final**. They will be replaced by human-made work. **Volunteer contributions from the community are warmly requested**: artists, 3D modelers, animators, musicians and sound designers are welcome to open an issue or a pull request. Contributions must be original work under a licence compatible with free redistribution (see `ASSET_LICENSES.md`).

Status: v0.4 prototype, not final (source builds need your own OMF:2097 data; the rolling prerelease bundles it, see below). Playable: Tournament mode with the 2100 circuit, Mechlab (hangar, tuning, paint job), Dr. Lynn Yarr and the WRDE newsroom, One Player and Two Player versus, THE STORY SO FAR, CODEX (every robot in 3D with story and description, see docs/design/CODEX.md), CONFIGURATION, all 11 HARs in 3D (several still being refined). See `ROADMAP.md`, `docs/ARCHITECTURE.md`, `docs/KNOWN_ISSUES.md`.

## Screenshots

<!-- showcase:start -->

| | |
|---|---|
| <a href="docs/showcase/01_main_menu.png"><img src="docs/showcase/01_main_menu.png" width="480" alt="Main menu: the Jaguar in Crystal's colours"></a><br>Main menu: the Jaguar in Crystal's colours | <a href="docs/showcase/02_har_select.png"><img src="docs/showcase/02_har_select.png" width="480" alt="HAR select (Crystal, Jaguar)"></a><br>HAR select (Crystal, Jaguar) |
| <a href="docs/showcase/03_vs_screen.png"><img src="docs/showcase/03_vs_screen.png" width="480" alt="VS screen with pilot quotes"></a><br>VS screen with pilot quotes | <a href="docs/showcase/04_fight.png"><img src="docs/showcase/04_fight.png" width="480" alt="A fight: Jaguar in Crystal's colours"></a><br>A fight: Jaguar in Crystal's colours |
| <a href="docs/showcase/05_tournament.png"><img src="docs/showcase/05_tournament.png" width="480" alt="Tournament select"></a><br>Tournament select | <a href="docs/showcase/06_sim_hub.png"><img src="docs/showcase/06_sim_hub.png" width="480" alt="SIM / mechlab hub"></a><br>SIM / mechlab hub |
| <a href="docs/showcase/07_hangar_paint.png"><img src="docs/showcase/07_hangar_paint.png" width="480" alt="Hangar tuning and paint job"></a><br>Hangar tuning and paint job | <a href="docs/showcase/08_newsroom.png"><img src="docs/showcase/08_newsroom.png" width="480" alt="WRDE newsroom"></a><br>WRDE newsroom |
| <a href="docs/showcase/09_plug_report.png"><img src="docs/showcase/09_plug_report.png" width="480" alt="Plug report with Dr. Lynn Yarr"></a><br>Plug report with Dr. Lynn Yarr | <a href="docs/showcase/10_training.png"><img src="docs/showcase/10_training.png" width="480" alt="Training mode"></a><br>Training mode |
| <a href="docs/showcase/11_pause_movelist.png"><img src="docs/showcase/11_pause_movelist.png" width="480" alt="Pause menu with the move list"></a><br>Pause menu with the move list | <a href="docs/showcase/12_story.png"><img src="docs/showcase/12_story.png" width="480" alt="The story so far"></a><br>The story so far |
| <a href="docs/showcase/13_configuration.png"><img src="docs/showcase/13_configuration.png" width="480" alt="Configuration"></a><br>Configuration | <a href="docs/showcase/14_touch_fight.png"><img src="docs/showcase/14_touch_fight.png" width="480" alt="Fight with on-screen touch controls"></a><br>Fight with on-screen touch controls |
| <a href="docs/showcase/15_codex.png"><img src="docs/showcase/15_codex.png" width="480" alt="Codex: every robot in 3D with story and description"></a><br>Codex: every robot in 3D with story and description |  |

**Work in progress: screenshots are not final and may differ from the game.**

<!-- showcase:end -->

## Android and touch controls
The Android APK (rolling prerelease / releases) ships on-screen touch controls: D-PAD, PUNCH/KICK, PAUSE, and OK/BACK in menus. They appear on their own when no gamepad is connected on a touch device, and hide when a controller or keyboard is used. Options in CONFIGURATION > TOUCH; see docs/design/TOUCH_CONTROLS.md. Not yet tested on a real phone.

## Play
Put the original game files in `reference/omf2097-data/_raw/` and run `python3 tools/extraction/extract_local.py` (copies FIGHTR*.AF, ARENA*.BK, ALTPALS.DAT and the other originals into git-ignored `assets/original/unlicensed/`); they are temporary fallbacks until our own assets replace them. Linux build: `tools/build/build_appimage.sh` produces an AppImage in `build/`.

Main menu: ARCADE MODE, VERSUS MODE, TRAINING MODE, TOURNAMENT PLAY, THE STORY SO FAR, CONFIGURATION (video, graphics, audio, gameplay), QUIT. ESC (or Start) during a fight opens the pause menu. It has a MOVE LIST of the HARs (inputs, grouped) in every mode; TRAINING MODE adds a dummy (stand, crouch, jump, block, CPU, record/playback), input display and hit info, see docs/design/TRAINING.md.

| | Player 1 | Player 2 |
|---|---|---|
| Move / jump / crouch | arrow keys | I J K L |
| Punch | A | O |
| Kick | S | P |
| Gamepad | pad 1: d-pad/left stick, X/Y punch, A/B kick | pad 2 (same layout) |

Directions are relative to facing as in OMF (hold back to block, down-back to crouch-block). F1 debug overlay (hit pixels, anim/frame/state) in debug builds; ESC/Start pauses the fight.

## Save files and settings

The game keeps everything in Godot's user data folder named `One Must Fall- 2100`:

- `saves/<PILOT>.json`: tournament pilots, one file per pilot
- `tournament.cfg`: the last tournament pilot that was loaded
- `settings.cfg`: CONFIGURATION (video, graphics, audio, gameplay)
- `menu_har.cfg`: the robot and colours shown in the main menu
- `logs/`: game logs, useful for bug reports

Where it is:

- Linux, AppImage or editor: `~/.local/share/godot/app_userdata/One Must Fall- 2100/`
- Windows: `%APPDATA%\Godot\app_userdata\One Must Fall- 2100\`
- macOS: `~/Library/Application Support/Godot/app_userdata/One Must Fall- 2100/`

Copy the `saves` folder to back up or move your pilots. Delete `settings.cfg` to reset the configuration.

## Develop (Linux)
```
git clone --recurse-submodules <repo> && cd omf2100
git lfs install
godot --headless --path . --import
godot --headless --path . -s tests/unit/test_runner.gd
```
Pinned: Godot 4.7.2-stable. Local AppImage: `tools/build/build_appimage.sh`; CI builds AppImage, Windows exe and Android apk as artifacts. The git repository never contains original game data (see `reference/README.md`), but the unstable rolling prerelease builds (and CI release builds) bundle the original OMF 2097 files, fetched from a private repo, until our own assets replace them: see `docs/design/ORIGINAL_DATA_IN_BUILDS.md`.

## Rights holders and takedown
This is a work-in-progress fan project. Everything here, including placeholder assets, is **not final** and may be replaced.
If you believe your work has been used improperly, please open an issue on this repository: we will remove it or discuss it with you. Asset provenance is tracked in `ASSET_LICENSES.md`.

## License
Code: GPL-3.0 (see `LICENSE`). OpenOMF-derived parts keep their MIT notice (`THIRD_PARTY_NOTICES.md`). Assets have their own licenses (`ASSET_LICENSES.md`).

## Distribution
The finished game will be distributed for free (non-commercial). Non-commercial asset licenses (e.g. CC BY-NC-SA) are therefore compatible, as long as attribution and share-alike are respected.

## Updates

Rolling/official builds from GitHub check for a newer rolling build once per app start (at most every 30 min, never when you return to the menu) and update themselves (CONFIGURATION > GAMEPLAY > UPDATES: AUTO / ASK / OFF). Locally built binaries have no updater. An UPDATE screen with a progress bar shows the update (UPDATE NOW / LATER, CANCEL with B/ESC, RETRY after an error); CONFIGURATION > CHECK FOR UPDATE opens it too (arrows or stick to move, ENTER/A to select, ESC/B = later/cancel). See `docs/design/UPDATER.md`; Android users with an older APK must uninstall once (signing key changed).
