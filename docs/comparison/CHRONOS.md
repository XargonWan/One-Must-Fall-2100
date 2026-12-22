# Chronos comparison log

Reference: FIGHTR9.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh chronos`. Overlays (build/chronos/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | chronos v1 (template, ball fists, ball knees) | m11 f0 (idle) | 0.899 / 0.933 | Classic humanoid boxer: red shoulder/fist/knee/belt accents, cream chest triangle, slim limbs. Knee balls sit inside the thigh plates (red accent comes from paint sampling). |
| 2026-12-22 | chronos v1 (template, ball fists, ball knees) | m42 f2 (punch) | 0.824 / 0.842 | Auto-fitted; good match. |
| 2026-12-22 | chronos v1 (template, ball fists, ball knees) | m41 f2 (kick) | 0.569 / 0.572 | Auto-fitted; extended kick leg approximate. |
