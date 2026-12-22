# Thorn comparison log

Reference: FIGHTR2.AF (local original data). Reproduce: `tools/blender/build_and_compare.sh thorn`. Overlays (build/thorn/compare_*.png) contain original sprites and stay local. IoU is a guide; human review decides.

| Date | Asset | Reference | Silhouette IoU (render 8x / 2D) | Notes |
|---|---|---|---|---|
| 2026-12-22 | thorn v1 (template + beak, back spike x_thorn_spike, forearm blade x_thorn_blade_r, talons) | m11 f0 (idle) | 0.826 / 0.862 | Hunched raptor stance, beak head, long back spike, near forearm blade and claw, talon feet. Paint now 5x5-majority sampled on subdivided plates (all HARs rebuilt); chest red triangle only partly reproduced. Thin ribs not modelled. |
| 2026-12-22 | thorn v1 (template + beak, back spike x_thorn_spike, forearm blade x_thorn_blade_r, talons) | m42 f2 (punch) | 0.625 / 0.631 | Auto-fitted; reach OK, blade/claw orientation approximate. |
| 2026-12-22 | thorn v1 (template + beak, back spike x_thorn_spike, forearm blade x_thorn_blade_r, talons) | m41 f2 (kick) | 0.524 / 0.528 | Auto-fitted; turned torso and leg tuck not reproducible with screen-plane pose. |
