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
