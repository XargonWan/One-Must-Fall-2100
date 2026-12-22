# One Must Fall: 2100

Unofficial fan-made sequel to One Must Fall 2097 (Diversions Entertainment, 1994): a 2D fighting game rendered in 3D, built in Godot 4 as a logical port of [OpenOMF](https://github.com/omf2097/openomf). Not affiliated with the original authors.

Status: Phase 0 (research & architecture). See `ROADMAP.md`, `docs/ARCHITECTURE.md`.

## Develop (Linux)
```
git clone --recurse-submodules <repo> && cd omf2100
git lfs install
godot --headless --path . --import
godot --headless --path . -s tests/unit/test_runner.gd
```
Pinned: Godot 4.7.2-stable. Local AppImage: `tools/build/build_appimage.sh`; CI builds AppImage, Windows exe and Android apk as artifacts. Original game data is **not** included; see `reference/README.md`.

## Rights holders and takedown
This is a work-in-progress fan project. Everything here, including placeholder assets, is **not final** and may be replaced.
If you believe your work has been used improperly, please open an issue on this repository: we will remove it or discuss it with you. Asset provenance is tracked in `ASSET_LICENSES.md`.

## License
Code: GPL-3.0 (see `LICENSE`). OpenOMF-derived parts keep their MIT notice (`THIRD_PARTY_NOTICES.md`). Assets have their own licenses (`ASSET_LICENSES.md`).

## Distribution
The finished game will be distributed for free (non-commercial). Non-commercial asset licenses (e.g. CC BY-NC-SA) are therefore compatible, as long as attribution and share-alike are respected.
