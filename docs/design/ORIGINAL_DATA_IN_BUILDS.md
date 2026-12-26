# Original OMF 2097 data in the builds

**Owner decision (2026-12-26):** the unstable rolling prerelease (built from `develop`) ships the original
OMF 2097 data files the game reads, so testers need no setup. Official `main` builds use the same pipeline
(same `build` job). OMF 2097 was distributed as shareware/freeware by Epic MegaGames/Diversions; this is a
temporary measure and everything is meant to be replaced by own assets ("sooner or later everything will be replaced").
Open an issue for removal if you hold rights and object.

## Rules
- The original data is **never** committed to this public repo or its history. `reference/openomf-upstream` is untouched.
- It lives in the PRIVATE repo `XargonWan/omf2100-data` (layout mirrors this repo's git-ignored `assets/` paths).
- Only `tools/dev/original_data_manifest.json` (names, sizes, sha256) is public.
- Local reference HD sprites (`reference/local`) and the Satellaview material are NOT part of the set.

## The set (51 files, ~17 MB)
- `assets/original/unlicensed/`: FIGHTR0-10.AF, ARENA0-4.BK, END/END1/END2.BK, MELEE/MECHLAB/NEWSROOM/VS/WAR/WORLD/NORTH_AM/KATUSHAI .BK/.PIC/.TRN, PLAYERS.PIC, ALTPALS.DAT, ENGLISH.DAT, SOUNDS.DAT (read by `OriginalData.find`)
- `assets/audio/unlicensed/original/*.ogg`: music converted from the PSM files by `extract_local.py`
- `assets/ui/unlicensed/{fonts,main}`: fonts and menu colours/background extracted from GRAPHCHR/CHARSMAL/MAIN.BK
Not included: the owner's `menu_theme.ogg` remix (not original data; without it the menu music falls back, and the export filter currently excludes the original menu.ogg), `ui/unlicensed/main/frames`.

## Flow in CI (`.github/workflows/release.yml`, job `build`)
1. If secret `OMF_DATA_DEPLOY_KEY` exists (read-only deploy key of `omf2100-data`), clone the data repo with an ssh-agent (key never printed).
2. `tools/dev/original_data.py install` verifies every file against the manifest (sha256) and copies it into `assets/`.
3. The existing export presets pack `assets/original/unlicensed/*` into the pck, so AppImage, Windows exe (embedded pck) and Android apk (pck inside the apk) find it through `res://`: no setup on any OS.
4. A gate step runs `--check-data` on the exported binary (res_exists=true) and greps the exe and apk pck; it fails the job if data is expected but absent.
Without the secret (forks, PRs) the build stays data-less and the gate is skipped. The `test` job never needs data.

## Keeping it up to date
1. Update the local data (`reference/omf2097-data/_raw`), then `tools/dev/sync_original_data.sh --extract "data: reason"` (needs push access via `gh`/ssh to `omf2100-data`).
2. Commit the changed `tools/dev/original_data_manifest.json` on `develop`; the push rebuilds the rolling release. A manifest/data mismatch fails the build on purpose.
3. If the file set changes (new asset read by the game), edit `SOURCES` in `tools/dev/original_data.py`.
4. Rotate the key: `ssh-keygen -t ed25519 -N ""`, `gh repo deploy-key add key.pub -R XargonWan/omf2100-data` (read-only), `gh secret set OMF_DATA_DEPLOY_KEY < key`, then delete the key file and the old deploy key.
Files must stay < 100 MB each (largest now ~2 MB); otherwise split with `split -b 90M` and `cat` them in `install`.
