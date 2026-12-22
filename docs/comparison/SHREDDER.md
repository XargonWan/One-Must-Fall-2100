# Shredder comparison log

Reference: FIGHTR6.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh shredder`. Overlays (build/shredder/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | shredder v1 (template, head crests, claw hands) | m11 f0 (idle) | 0.895 / 0.932 | Slim boxer stance, crested head, red-striped torso and limbs, cream claw hands/feet. Red stripe pattern simplified to patches; claw fingers modelled as solid hand plates. |
| 2026-12-22 | shredder v1 (template, head crests, claw hands) | m42 f2 (punch) | 0.803 / 0.825 | Auto-fitted; extended claw matches. |
| 2026-12-22 | shredder v1 (template, head crests, claw hands) | m41 f2 (kick) | 0.675 / 0.679 | Auto-fitted. |
