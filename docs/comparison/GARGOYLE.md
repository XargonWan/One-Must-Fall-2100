# Gargoyle comparison log

Reference: FIGHTR8.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh gargoyle`. Overlays (build/gargoyle/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | gargoyle v1 (template, two wings x_gargoyle_wing_l/r as equipment_wing_* with wing claws, snout head) | m11 f0 (idle) | 0.862 / 0.891 | Crouched winged demon: membrane wings behind (red/blue panels from palette), snout head, reaching claws, digitigrade-ish legs. Wing ribs/scalloped edge not modelled; red panel pattern blocky; ribcage stripes simplified. |
| 2026-12-22 | gargoyle v1 (template, two wings x_gargoyle_wing_l/r as equipment_wing_* with wing claws, snout head) | m42 f2 (punch) | 0.626 / 0.632 | Auto-fitted; wings stay rigid (no flap bones yet). |
| 2026-12-22 | gargoyle v1 (template, two wings x_gargoyle_wing_l/r as equipment_wing_* with wing claws, snout head) | m41 f2 (kick) | 0.555 / 0.558 | Auto-fitted. |
