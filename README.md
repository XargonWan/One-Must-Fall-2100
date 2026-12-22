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
Pinned: Godot 4.7.1-stable. Original game data is **not** included; see `reference/README.md`.
