# Versioning

GitVersion (`GitVersion.yml`, job `version` in release.yml) gives ONE SemVer for all platforms.
- Major stays 0 until the owner publishes 1.0 by hand: `major-version-bump-message` never matches; CI fails if
  the result does not start with `0.`. `feat:`/`+semver: minor` bumps minor, other conventional types patch,
  `+semver: none` no bump. develop = `0.X.Y-alpha.N`, main = plain `0.X.Y`, tag `v<MajorMinorPatch>`.
- Used for: `config/version` in project.godot (CI rewrite), `build_info.json`, asset names
  `OMF2100-<semver>-<rev>-<platform>.<ext>` + `SHA256SUMS`, Android `version/name`, Windows file/product
  version (`MAJOR.MINOR.PATCH.0`, best effort via wine+rcedit), rolling title/notes.
- Android `version/code` = `GITHUB_RUN_NUMBER + 1000`: strictly increasing across develop and main runs
  (a SemVer-derived code would not order alpha.N against the release). The updater compares SemVer then rev, never the code.
- Local builds: `tools/dev/version.sh` -> `<project version>-local.<commit count>` (kind=local, no updater).
