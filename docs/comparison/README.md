# HAR model comparisons (generator v1)

Silhouette IoU of the Blender render (8x, ortho, sprite framing) against the original OMF:2097 frame, rest pose = idle, punch/kick poses fitted automatically in the screen plane (`har_model.fit_pose`). All 11 HARs are validated blockouts / first models, not yet signed off as faithful: human review of the local overlays (`build/<har>/compare_*.png`, not committed because they contain original sprites) decides. Punch/kick scores are limited by torso turns the sprites draw (screen-plane rig pose cannot reproduce them) and will be re-measured when hand-keyed animations exist.

| HAR | idle | punch | kick | log |
|---|---|---|---|---|
| jaguar | 0.898 | 0.741 | 0.612 | [JAGUAR.md](JAGUAR.md) |
| shadow | 0.892 | 0.785 | 0.633 | [SHADOW.md](SHADOW.md) |
| thorn | 0.826 | 0.625 | 0.524 | [THORN.md](THORN.md) |
| pyros | 0.929 | 0.747 | 0.686 | [PYROS.md](PYROS.md) |
| electra | 0.836 | 0.599 | 0.602 | [ELECTRA.md](ELECTRA.md) |
| katana | 0.896 | 0.689 | 0.659 | [KATANA.md](KATANA.md) |
| shredder | 0.895 | 0.803 | 0.675 | [SHREDDER.md](SHREDDER.md) |
| flail | 0.819 | 0.542 | 0.513 | [FLAIL.md](FLAIL.md) |
| gargoyle | 0.862 | 0.626 | 0.555 | [GARGOYLE.md](GARGOYLE.md) |
| chronos | 0.899 | 0.824 | 0.569 | [CHRONOS.md](CHRONOS.md) |
| nova | 0.907 | 0.674 | 0.561 | [NOVA.md](NOVA.md) |

Reproduce: `tools/blender/build_and_compare.sh <har>` (needs the local original data).

In-game posing (one fitted pose per sprite frame, all 11 HARs, coverage and IoU): [POSE_LIBRARY.md](POSE_LIBRARY.md).
