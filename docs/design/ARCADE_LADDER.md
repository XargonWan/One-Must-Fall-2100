# Arcade ladder (stage list)

- Stages 1..9 (10 if the player's pilot is not one of the 10 originals): random unbeaten original pilot (0..9, never the player's own), random HAR. `ArcadeRun.remaining_regulars()`.
- Final stage: **Jester on Nova** (pilot id 25, `arcade_only`, not selectable). PLACEHOLDER for Major Kreissack until the story is written (TODO story). Prefight line (Jester): "Don't mind me, I am a placeholder... For now!" (`data/pilots/prefight_lines.json`).
- Portrait: `assets/pilots/portraits/jester_vs.png` (built by `tools/conversion/build_pilot_portraits.py` from `art_source/portraits/Jester.png`, uniform scale).
- Fixed bug: for a player pilot outside 0..9 the old picker never recognised "all beaten" and looped forever after the 10th win (freeze after the newsroom). Guarded by `test_arcade_full_ladder_never_stalls` (every roster pilot, whole ladder).
