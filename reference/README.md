# Reference material

## OpenOMF upstream (unmodified)
- Repo: https://github.com/omf2097/openomf (MIT)
- Pinned commit: `16f10739e8a11cc216106c19fa280dd59062df7b` (2026-12-21, "rec: Make it possible to assert rng seed")
- Checked out as git submodule at `reference/openomf-upstream/`. Never edit it; bump the pin only in a dedicated commit that re-runs the regression suite.
- Build for regression: see `docs/REGRESSION.md`.

## Original OMF:2097 data
Not redistributed. Developers supply it locally in `reference/omf2097-data/` (git-ignored; same files OpenOMF needs: `*.AF`, `*.BK`, `*.PIC`, `*.SET`, `*.CHR`, ...). OMF:2097 is freeware since 1999 but redistribution permission is not established for this repo.
