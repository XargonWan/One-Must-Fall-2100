# Auto-updater (rolling builds)

Only CI-built `rolling`/`official` builds contain it: `data/build_info.json` (git-ignored, written by
`tools/build/write_build_info.sh`) carries `{rev, version, kind, platform, built_at}`. Local builds
(`kind=local`: `omf2100-appimage`, editor, no stamp) have no UPDATES rows, no check, no overlay
(`UpdateLogic.available`). Opt-outs: `--no-update`, `OMF_NO_UPDATE=1`, headless.

- Check: `GET api.github.com/repos/XargonWan/One-Must-Fall-2100/releases/tags/rolling`, async, 8 s timeout, silent
  offline/rate-limited. Asset by platform suffix (`-linux-x86_64.AppImage`, `-windows-x86_64.exe`, `-android.apk`).
  Newer = higher SemVer, or same SemVer + other rev published after this build (VERSIONING.md).
- Download: only `https://github.com/XargonWan/One-Must-Fall-2100/releases/download/...` into `user://updates/`
  (`.part`, then rename). Size must equal the API size and the SHA256 must match `SHA256SUMS` (published by
  release.yml); otherwise the file is deleted. Old downloads are cleaned.
- Apply: CONFIGURATION > GAMEPLAY > UPDATES = AUTO (default; download, then 5 s cancellable countdown in the idle
  main menu) / ASK (prompt) / OFF; CHECK NOW. Never during a match/round/save (only the idle main menu applies).
  Not applied at quit (not implemented). `last_attempt.json` stops re-installing a rev already tried from the same
  running rev (no crash/relaunch loop).
- Linux: `$APPIMAGE` replaced atomically (`.new` -> rename, one `.bak`), relaunch. No `$APPIMAGE`/not writable:
  saved to Downloads and the path shown.
- Windows: `apply_update.bat` (detached `cmd /c`) waits for the PID, keeps `.bak`, moves the new exe, relaunches
  (`embed_pck=true`: one file). Not verified on Windows.
- Android: no silent updates. The verified APK goes to the system installer by `JavaClassWrapper` (ACTION_VIEW);
  the user confirms and must allow "install unknown apps" once. Needs the same signing key: CI signs with the
  persistent debug keystore from secret `ANDROID_DEBUG_KEYSTORE_B64` (per-run fallback if absent). Older APKs
  must be uninstalled once. `version/code` = `GITHUB_RUN_NUMBER + 1000`, `version/name` = SemVer.
  See 'Android install path' below (the old `file://` + StrictMode route was the cause of the endless INSTALLING).
- Test override (dev/local only, never CI builds): `--update-url=http://127.0.0.1:PORT/ --allow-insecure-update-url
  [--update-fake-rev=r] [--update-target=<file>]`; `tools/dev/fake_update_server.py` serves a fake release.

## Current updater (code map)

- Files: `src/updater/update_logic.gd` (pure rules), `src/updater/updater.gd` (Control node added once by the
  main menu; settings.gd holds `gameplay/updates` AUTO/ASK/OFF, config_menu.gd has the rows + CHECK NOW),
  `src/updater/update_progress.gd` (pure progress state machine).
- Base URL: `UpdateLogic.API_URL` (GitHub releases/tags/) + `channel_tag(kind)`: `rolling` for kind=rolling,
  empty (no check) otherwise; official channel = `latest` later. Downloads must start with `DOWNLOAD_PREFIX`.
  Dev override: `--update-url=` + `--allow-insecure-update-url` (only non-CI builds) reads `<url>/release.json`.
- Asset per platform: `UpdateLogic.SUFFIX[OS.get_name()]` (Linux AppImage, Windows exe, Android apk).
- Updater states (`Updater.St`): IDLE, CHECKING, DOWNLOADING, READY, COUNTDOWN, INSTALLING, DONE. Failures are
  silent (`_fail` -> IDLE, `note` only after CHECK NOW).
- Network: non-blocking `HTTPRequest` (threads) for release JSON, SHA256SUMS and the asset (`download_file` to
  `user://updates/<name>.part`, then verify size + sha256, rename).
- Signals: `progress_changed(prog: UpdateProgress)` (new). Install per platform: Linux atomic replace of
  `$APPIMAGE` + relaunch (else copy to Downloads); Windows detached .bat helper; Android system installer.

## Progress state machine (UpdateProgress)

States CHECKING, UP_TO_DATE, AVAILABLE, DOWNLOADING, VERIFYING, INSTALLING, ERROR, CANCELLED, DISABLED_LOCAL.
`on_progress(downloaded, total, now_msec)` returns percent (-1 = indeterminate); speed is an EMA with
tau 3 s; `eta_seconds()` = remaining / speed. `Updater._process` polls `get_downloaded_bytes()` /
`get_body_size()` each frame (`download_chunk_size` 64 KiB) and emits `progress_changed`; `Updater.cancel()`
aborts and deletes the `.part` file. Throttled test server: `tools/dev/fake_update_server2.py PORT DIR REV
[VER] --rate=2MB/s --fail-at=50% --size=40MB`.

## Update screen (step B)

`scenes/ui/update_screen.gd` (+ `.tscn`, class `UpdateScreen`) is a full-screen green holo overlay bound to the
`UpdateProgress` of the `Updater`. Pure texts, button sets, notes excerpt, focus movement and the fake data live in
`src/updater/update_view.gd` (`UpdateView`, tested by `tests/unit/test_update_view.gd`).

| State | Shows | Buttons (first = default focus) | B / ESC |
|---|---|---|---|
| CHECKING | animated scan line | CLOSE | close |
| UP_TO_DATE | installed version, channel | CLOSE | close |
| AVAILABLE | installed -> new version, channel, size, release-notes excerpt | UPDATE NOW, LATER | LATER |
| DOWNLOADING | smooth bar + %, `x.x MB / y.y MB`, speed, ETA (indeterminate shimmer when the size is unknown) | CANCEL | cancel, deletes the `.part` file |
| VERIFYING / INSTALLING | full bar, no buttons | none | ignored |
| READY (file verified) | "UPDATE READY" or "RESTARTING IN n" (AUTO countdown) | INSTALL NOW, LATER | LATER |
| ERROR / CANCELLED | friendly message (amber) | RETRY, CLOSE | close |
| DISABLED_LOCAL | UPDATER DISABLED IN LOCAL BUILDS | CLOSE | close |

Buttons are at least 48 px tall (scaled), drawn through `HoloUi`, texts through `TextFit`; mouse/touch hover+click,
arrows/stick move focus, ENTER/A activates. The screen consumes all keys while open.

Entry points:
- Launch: the `Updater` is created with `hold = true`. In ASK mode a found update waits in `St.OFFER`; the main
  menu opens the screen once it is idle (never over the intro, never blocking the menu itself). LATER (or
  CLOSE) is remembered for the session (`Updater.declined`, `_upd_later`). In AUTO mode the download starts by
  itself without the screen (old behaviour); startup failures stay silent (no screen).
- CONFIGURATION > CHECK FOR UPDATE opens the same screen and starts a manual check (`Updater.check_now`);
  errors and "up to date" are then shown on the screen instead of the old one-line note.
- New `Updater` API: `accept_update()`, `decline()`, `retry()`, `install_now()`, `countdown_left()`, state `St.OFFER`.

Dev flags (any build): `--update-screen=checking|uptodate|available|downloading|verifying|installing|error|cancelled|local`
with `--progress=0.42` opens the screen with fake data (no network), on the main menu or standalone:
`godot --path . res://scenes/ui/update_screen.tscn -- --update-screen=downloading --progress=0.42 --shot=/abs.png`.
Real flow against the fake server (non-CI builds only): `python3 tools/dev/fake_update_server2.py 8731 /tmp/fake abc1234
0.4.0-alpha.99 --rate=2MB/s [--fail-at=50%]`, then `godot --path . -- --no-intro --update-url=http://127.0.0.1:8731/
--allow-insecure-update-url --update-fake-rev=0000001 [--update-fake-version=0.4.0-alpha.1] --update-mode=ask`
(`--update-mode=auto|ask|off` only works together with the override URL).

### Verified vs not (step B)
Verified here (Linux, Wayland screenshots, Godot 4.7.1):
- All states at 1366x768 and 2400x1080 rendered with fake data and looked at (text fits, no overlap); unit tests green (211, 0 failures, no SCRIPT ERROR).
- Real flow against the throttled fake server (2 MB/s, 40 MB): launch prompt AVAILABLE -> UPDATE NOW -> DOWNLOADING bar moving (13 %, 28 %, 49 % frames; speed/ETA update) -> sha256 check -> UPDATE READY (INSTALL NOW / LATER).
- `--fail-at=50%`: ERROR screen, RETRY restarts the download (28 % frame after retry).
Not verified: a real GitHub download, the install step on AppImage/Windows/Android (INSTALL NOW was not pressed against a real target), gamepad focus on hardware (keys only), touch on a real phone (the on-screen touch pad of the touch overlay can overlap the panel on phones), cancel via B on a pad, CANCEL deleting the `.part` file was not inspected on disk in this run (code path unchanged from step A).

## Visible check at start, channels, rolling compare (owner bug: "no screen that looks for updates")
Root causes found (Android rolling): (1) default `gameplay/updates` was AUTO and AUTO never opens the screen, startup failures were
silent (`_fail` only noted when manual) -> nothing ever appeared; (2) `export_presets.cfg` Android preset had no `permissions/internet`
(no INTERNET -> HTTPRequest cannot connect, silent) and no REQUEST_INSTALL_PACKAGES; (3) an empty release (no asset for this OS) was
treated as UP TO DATE. CI embeds `kind=rolling` correctly (release.yml: OMF_BUILD_KIND for develop, `write_build_info.sh android`).
Now: default mode ASK; setting `CHECK FOR UPDATES AT START` ON/OFF (default ON, rows only in CI builds); the main menu opens the update
screen as soon as it is idle: CHECKING (any tap/key skips it, the check goes on silently) -> UP TO DATE (closes after 2 s) / UPDATE
AVAILABLE / ERROR with the reason (`COULD NOT REACH GITHUB: <reason>`, `NO ASSET FOR <OS> IN THE <CHANNEL> RELEASE`, HTTP 403/404).
AUTO still downloads by itself but shows the progress screen. Channels: rolling = `releases/tags/rolling`, official =
`releases/latest` (newest non-prerelease). Rolling is deleted and recreated per push (same tag): "newer" = higher SemVer in the asset
name (`OMF2100-<semver>-<sha>-<suffix>`), equal SemVer + other sha only when published after this build's `built_at`.

## Startup rules and session state (owner bug: "every time I go back to the menu the updater starts")
Root cause: `main_menu.tscn` is a scene, rebuilt on EVERY return from a fight/hangar/settings. Since 2528667 its `_ready`
created a new `Updater` (whose `_ready` calls `_check.call_deferred()`) and set `_upd_startup = true` (CHECKING screen once the
menu is idle), so each return re-ran the check and reopened the screen, and a download in progress died with the old menu.
Now (`src/updater/update_session.gd`, static `UpdateSession`, tests `tests/unit/test_update_session.gd`):
- The ONE `Updater` is a child of the root (`/root/Updater`), created by the first menu; later menus only rebind `idle_check`
  and the `progress_changed` signal (disconnected/cleared in `_exit_tree`, so nothing installs while a fight runs). A download
  continues across menu visits; a READY update is offered again only at the next app start.
- The automatic startup check (and its visible CHECKING screen) belongs to the first main menu of the process:
  `UpdateSession.begin_startup(now)` returns true once; every later call (menu reload, return from fight) is false.
- Rate limit: no automatic check within 30 min (`RATE_LIMIT_S` = 1800) of the last check of any kind; the time is persisted in
  `user://update_state.cfg` (`[updater] last_check_unix`; NOT in pilot saves, and a separate file because `Settings.save_to`
  rewrites `settings.cfg` from its own schema and would drop the key). A restart inside the window skips the check and the screen.
- AVAILABLE versions already shown (`mark_shown`: auto-opened or dismissed with LATER/CLOSE) are not auto-shown again this
  session (`seen_versions`); a newer version is. `Updater.declined` keeps the ASK-mode per-rev memory.
- CONFIGURATION > CHECK FOR UPDATE (`check_now`) ignores the session flag, the window and `seen_versions`, and refreshes the time.
- Dev override (`--update-url=...`) ignores the rate limit (not the once-per-session rule). Dev flag `--dev-menu-reloads=N`
  reloads the main menu scene N times (2 s apart) to simulate returns.
Evidence run (fake server, 4 menu visits = start + 3 reloads): `GET /release.json` exactly once.

## Android install path (owner bug: stuck on "INSTALLING / RESTARTING")

**Root cause** (`src/updater/updater.gd`, old `_install_android`): the APK stayed in `user://updates` (the app's private
dir) and was handed over as a `file://` URI (`Uri.fromFile`) with a StrictMode relaxation. The package installer cannot
read the private dir and API 24+ forbids `file://` exposure, so `startActivity` failed or the installer closed at once.
Nothing noticed: Godot's JNI wrapper swallows Java exceptions, the code then set `Updater.state = DONE` but never touched
`UpdateProgress` (still `INSTALLING`), the screen has no buttons in that state, and no timeout existed. In addition the
`canRequestPackageInstalls()` check was missing (the `REQUEST_INSTALL_PACKAGES` permission itself came with 2528667), so
without "Install unknown apps" for the game the installer never opened. Same hang class on Linux/Windows: an install error
or the "saved to Downloads" outcome set `Updater.state` but left the screen on INSTALLING.

**Template evidence**: `~/.local/share/godot/export_templates/4.7.2.stable/android_source.zip` -> `src/main/AndroidManifest.xml`
has no `<provider>` and `grep -ri fileprovider` over the whole source finds nothing; `export_presets.cfg` has
`gradle_build/use_gradle_build=false` and the repo has no `android/build`. A FileProvider would need a gradle build with a
custom manifest + `file_paths.xml` (the whole gradle template, JDK/SDK-driven build in CI) or a Godot plugin.

**Decision: MediaStore.Downloads (no FileProvider, no manifest change beyond REQUEST_INSTALL_PACKAGES).**
The bridge (`android_install_bridge.gd`, JNI via `AndroidRuntime` + `JavaClassWrapper`) inserts a row into
`content://media/external/downloads` (`Download/OMF2100/<apk>`, mime `application/vnd.android.package-archive`), copies the
bytes through `openOutputStream` in 256 KB chunks (API 29+ needs no storage permission for rows the app creates), then fires
`ACTION_VIEW` with that `content://` URI, `FLAG_GRANT_READ_URI_PERMISSION | FLAG_ACTIVITY_NEW_TASK`. The file also stays in
Downloads so the player can tap it by hand. Below Android 10 (API < 29) the in-game install reports an error (minSdk is 24;
those devices would need the FileProvider route). Options rejected: gradle build (big template in the repo, longer CI),
plugin (native build), PackageInstaller sessions (need a BroadcastReceiver, not possible from GDScript).

**Flow** (`src/updater/android_install.gd`, state machine with an injectable bridge; tests `test_android_install.gd`):
1. `can_install()` = `PackageManager.canRequestPackageInstalls()` (API 26+). False -> **NEED_INSTALL_PERMISSION**
   ("ALLOW INSTALLING APPS FROM THIS GAME", OPEN SETTINGS / CANCEL). OPEN SETTINGS fires
   `Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES` with `package:<id>`.
2. On `NOTIFICATION_APPLICATION_RESUMED` the permission is checked again; granted -> continues by itself.
3. **PREPARING** (copy to Downloads, a few frames after the screen shows it; the copy is synchronous on the main thread),
   then the intent fires -> **LAUNCHED**.
4. The app pause (`NOTIFICATION_APPLICATION_PAUSED`) means the installer opened -> **CONFIRM_ANDROID**
   ("CONFIRM THE INSTALL IN THE ANDROID DIALOG", CANCEL always available). Resume while still running = the user cancelled
   -> ERROR "THE INSTALL WAS NOT CONFIRMED" with RETRY. (On a real update the process is replaced by the new APK.)
5. No pause within **20 s** of the intent -> ERROR "COULD NOT START THE INSTALLER: IT DID NOT OPEN WITHIN 20 s". Any bridge
   error -> ERROR "COULD NOT START THE INSTALLER: <reason>". Android errors offer RETRY (re-installs the verified file),
   OPEN DOWNLOAD FOLDER (`ACTION_VIEW_DOWNLOADS`) and CLOSE. Every step prints `[updater] ...` (`adb logcat -s godot`).

**No hang on any platform**: every install failure goes through `Updater._fail_install` -> `UpdateProgress.fail_install`
(ERROR + RETRY); Linux/Windows additionally time out after 20 s in INSTALLING (the quit/relaunch did not happen), and a
saved-not-replaced result (no `$APPIMAGE`) is shown as a message, not INSTALLING.

**Not verified**: no Android device/emulator here (`adb devices` empty), so the JNI calls (overload resolution of
`ContentValues.put`, `OutputStream.write(byte[])`, `JavaClassWrapper.get_exception`, SDK_INT read), the real
installer hand-off and the pause/resume timing are untested; only the state machine and the UI states are.
Dev preview: `--update-screen=permission|confirm|androiderror`.
