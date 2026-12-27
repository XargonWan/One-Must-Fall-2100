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
  **Not verified on a device**: the prebuilt template has no FileProvider, so `file://` + a StrictMode
  relaxation is used and may fail on some Android versions; REQUEST_INSTALL_PACKAGES is not yet in the preset.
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
