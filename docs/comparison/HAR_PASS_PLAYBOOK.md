# HAR pass playbook (one robot = these steps, each its own short job and commit)

Lessons from the Thorn/Jaguar/Chronos passes: agents finish SMALL steps and quit on big ones. Give one step per job, commit and push after each, verify `git log origin/develop`.

Rules: sprites are ground truth (HD only where several frames agree, it may have AI artifacts); one robot per agent; nice -n 19, max 4 threads; delete temp renders; never commit original art.

1. AUDIT: sprite | 3D | 50% blend sheets (idle m11, walk m10, punch m42, kick m41 + sample), in-game training shot, mechlab views at 8x, hangar overlay (`tools/comparison/hangar_overlay.py`), `tools/blender/<har>_pose_lint.py`; write the problem table (limb swaps, clipping, head, hands, joints, ground, smooth armour vs applique ornaments, proportions, colours) in docs/comparison/<HAR>_DETAILS.md.
2. POSES: IK overrides from sprite readings (adapt `thorn_kick_overrides.py` + targets json), lint clean on core moves, ground contact (`fit_<har>_ground.py`), commit poses.
3. MODEL: head, hands, joints overlapping both limb parts (Jaguar/Thorn passes), smooth shells with ornaments as thin plates/decals, proportions, STEEL/fixed channels; rebuild glb/blend/components.json; hangar overlay again.
4. RE-FIT if pivots/lengths changed (best-of-per-frame vs old), ground contact again.
5. VERIFY: in-game strips with palette (`pose_strip.gd --colors`), 0 fallbacks (`--log-3d-fallbacks`), tests with the pass line, final sheet in ~/.hermes/cache/scratch/<har>_final_sheet.png, line in har_builds.log.

Final pass for all HARs: scale check of every pair (ROADMAP).
