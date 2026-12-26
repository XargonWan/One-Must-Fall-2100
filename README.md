# One Must Fall: 2100

Unofficial fan-made sequel to One Must Fall 2097 (Diversions Entertainment, 1994): a 2D fighting game rendered in 3D, built in Godot 4 as a logical port of [OpenOMF](https://github.com/omf2097/openomf). Not affiliated with the original authors.

> [!IMPORTANT]
> **AI-generated media are placeholders.** All media assets generated or assisted by AI in this repository (3D HAR models, announcement graphics, UI art, procedural scenes and any other AI-produced images, models or audio) are temporary placeholders and are **not final**. They will be replaced by human-made work. **Volunteer contributions from the community are warmly requested**: artists, 3D modelers, animators, musicians and sound designers are welcome to open an issue or a pull request. Contributions must be original work under a licence compatible with free redistribution (see `ASSET_LICENSES.md`).

Status: v0.4 prototype, not final (source builds need your own OMF:2097 data; the rolling prerelease bundles it, see below). Playable: Tournament mode with the 2100 circuit, Mechlab (hangar, tuning, paint job), Dr. Lynn Yarr and the WRDE newsroom, One Player and Two Player versus, THE STORY SO FAR, CONFIGURATION, all 11 HARs in 3D (several still being refined). See `ROADMAP.md`, `docs/ARCHITECTURE.md`, `docs/KNOWN_ISSUES.md`.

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

Rolling/official builds from GitHub check for a newer rolling build at launch and update themselves (CONFIGURATION > GAMEPLAY > UPDATES: AUTO / ASK / OFF). Locally built binaries have no updater. See `docs/design/UPDATER.md`; Android users with an older APK must uninstall once (signing key changed).
