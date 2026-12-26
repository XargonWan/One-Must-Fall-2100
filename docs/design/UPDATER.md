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
