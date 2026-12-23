# Three-quarter view (feat/three-quarter)

Owner decision: 3D fighters are shown turned toward the camera like the original pre-rendered sprites,
not in pure side profile. Presentation only; the sim is untouched.

## 1. Fight yaw per HAR (data/hars/<har>/view.json)

`fight_turntable_deg` = MECHLAB turntable angle (0 = frontal, 90 = side) that matches the idle fight
sprite's torso/pelvis/head orientation; `yaw_deg = 90 - fight_turntable_deg` is the in-game rotation from
side profile toward the camera.

| HAR | turntable deg | yaw_deg |
|---|---|---|
| jaguar | 45 | 45 |
| shadow | 45 | 45 |
| thorn | 54 | 36 |
| pyros | 30 | 60 |
| electra | 30 | 60 |
| katana | 45 | 45 |
| shredder | 45 | 45 |
| flail | 54 | 36 |
| gargoyle | 45 | 45 |
| chronos | 25 | 65 |
| nova | 40 | 50 |

Method and honesty: automatic silhouette matching (`tools/comparison/measure_fight_yaw.py`, whole body,
band-limited and channel-aware variants) is NOT reliable: the MECHLAB frames are a T-pose while the
fight idle is a guard stance, so per-angle scores are nearly flat (spread 0.05-0.1) and the best frame
jumps between variants. The table is a visual estimate (idle sprite next to turntable frames 0-90 deg,
`build/yaw_one.py`-style sheets, ~±15 deg). Camera elevation: sprites look roughly level; elev 0 for now.
`fit_pose_library_3d.py --yaw-search` can refine the yaw, but only on true-3D models: on the current
side-built Jaguar it prefers the smallest yaw (idle IoU 0.761 @15, 0.756 @45, 0.729 @75), as expected,
because that model was shaped so that its SIDE view equals the 3/4 sprite.

## 2. Runtime (src/presentation/har_view_3d.gd)

The pose library file now decides the view: format 1 (old screen-plane fits) keeps the side profile;
format 2 (`fit_pose_library_3d.py`) stores `yaw_deg` and full 3D bone transforms
`[qx,qy,qz,qw,dx,dy,dz]`. The model node is rotated about the ground point by `view_basis(yaw, facing)`
(left-facing = mirrored, same near side toward the camera), so feet stay on the ground line and overlay
mode stays aligned once a HAR's library is refitted with its yaw. HARs switch to the 3/4 view one by one,
when their true-3D model + 3D pose library land.

## 3. 3D pose fitter

`blender -b art_source/blender/<har>.blend -P tools/blender/export_pose_proxy.py -- build/<har>/proxy.json`
(surface point proxy of the real mesh, per bone), then
`uv run -q --no-project --with numpy python tools/blender/fit_pose_library_3d.py <har> [--yaw-search]`.
Per bone 3 local rotation axes (view axis + two depth axes, lightly regularised), root screen offset,
IoU vs sprite of the splatted mesh silhouette in the yawed view. Jaguar idle at yaw 0 (sanity check vs the
2D fitter, which scored its 2D outline, not the mesh): 0.812 mean (old 2D library 0.848).
