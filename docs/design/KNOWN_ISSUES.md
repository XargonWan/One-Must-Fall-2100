# Known issues

## Quit: leaked GL textures and menu.ogg load error (non-fatal)
- Exiting prints `Texture with GL ID ...: leaked 349524 bytes` (two textures held by static caches) and
  `Failed loading resource: res://assets/audio/unlicensed/original/menu.ogg` when that original-data file is absent. Exit code is 0.

## Fixed: SIGABRT 'double free or corruption (!prev)' at quit (exported build)
- Cause: `MenuCity3D.shared()` is a static Node detached from the menu in `main_menu._exit_tree`; nothing freed it
  at shutdown, so its meshes/shaders were still alive when the GLES3 renderer was torn down. The Fedora editor
  binary only logged leaks; the exported release binary aborted in the allocator (reproduced with
  `--display-driver wayland -- --no-intro --shot-frames=60`; headless and 2D menu never crashed).
- Fix: `root.tree_exiting` frees the shared instance (`MenuCity3D._free_shared`).

## HAR jumps (3D view) — fixed
- `AfFile` shifts the jump move (anim 1) sprites up by `JUMP_COORD_ADJUSTMENT` (60 px, af_move.h); the pose
  library was fitted on the unshifted rows, so the model sat 53–62 px too low through every jump (feet 34–62 px
  below the floor line, hidden by the arena floor = "vanishes / sinks"). `HarView3D.update` now lifts anim-1 frames
  by 60 px (flipped somersault frames mirror about that pivot; the old caller-side `-120` is gone). Nova's jump
  poses had been partly compensated (14 px low) and were re-shifted in `data/hars/nova/poses.json` (move 1).
- Every jump sprite of all 11 HARs has a pose (no hidden frames). Jump timing is the upstream-identical sim
  (stride 7 for forward/back jumps is original behaviour); neutral jump ticks are pinned in
  `tests/unit/test_jump_frames.gd`. `tools/dev/jump_probe.gd` prints per-tick data (`-- --har=<name> --moves=1`).
- Unverified: no real play; somersault (flipped) frames still deviate up to ~50 px from the sprite silhouette (pose-fit
  quality, not placement); the original's real-time pacing was not measured, only the sim ticks.
