# Running the ORIGINAL (OpenOMF 0.8.6) and comparing frame by frame

Use this for ANY HAR/animation/effect question: play the original and OMF:2100 with the same inputs, capture both,
compare side by side. Nothing here is committed output: captures contain original art and stay in the scratch dir.
Verified on Fedora 45 / KDE Wayland with the owner's session untouched (no window ever shows on his desktop).

## 1. One-time setup
```
tools/comparison/original/setup_original.sh        # scratch: $OMF_SCRATCH (default ~/.hermes/cache/scratch/openomf)
```
Downloads the PREBUILT `OpenOMF-0.8.6-x86_64.AppImage` (29 MB, `gh release download 0.8.6 --repo omf2097/openomf`;
never compile it), extracts it (`--appimage-extract`) and links the owner's data (`reference/omf2097-data/_raw/*`,
the same files `tools/extraction` reads) into a throw-away `xdg/data/openomf`. Pitfall: the extracted binary looks
for `resources/`, `shaders/`, `mods/` next to itself and exits silently (status 1, no output) without them:
the script symlinks them from `usr/share/games/openomf`.

## 2. Running it invisibly
`headless_original.sh steps.json outdir` starts a throw-away virtual compositor (`kwin_wayland --virtual --xwayland`),
inside it Xephyr (`:77`, 640x400: the game's own X server, so `ffmpeg -f x11grab` really sees the frames; grabbing
Xwayland's root gives a black image) and OpenOMF at `nice -n 19`, then plays `steps.json`:
`key K [hold]`, `keys [..]`, `down/up K` (held directions), `sleep S`, `shot name` (PNG), `rec name` / `stop`
(30 fps x264 mkv), `log text` (timestamps in `outdir/log.txt`, relative to the driver start; video time = log - time of `rec`).
Keys are xdotool names (`Control_L`, `Shift_R`, not "Left Ctrl"). OpenOMF defaults: P1 arrows + Return (punch) +
Shift_R (kick); P2 WASD/QE/ZXC + Control_L (punch) + Shift_L (kick). `SDL_AUDIODRIVER=dummy`.
`make_steps.py moves|fire out.json` builds the menu route (TWO PLAYER, P1/P2 pilot, P1 Pyros, P2 Pyros, Stadium) and
the move list. Always leave 1.5-3.5 s between moves. Moves with directions use the AF move strings
(`P656` = forward, release, forward+punch; `P525` = down, release, down+punch...): see `reference/local/hars/<id>/animations.json`.
Stray `openomf` processes after a failed run: `pkill -x openomf` (the driver also kills it in `finally`).

## 3. Capturing OUR game with the same inputs
`capture_ours.sh out.avi [frames] [har ids]` runs `versus_proto.tscn -- --training --versus-hars=3,3 --versus-arena=0
--dev-keys=...` with Godot's movie writer (`--write-movie out.avi --fixed-fps 30 --quit-after N`) inside a virtual KWin
(`headless_godot.sh`). `--dev-keys=F:action:H,...` (DevScreenshot autoload) holds each InputMap action H frames from
frame F; `dev_keys.py` turns the same timeline as `make_steps.py moves` into frames (30 fps, start frame 300).
Delete the MJPEG .avi (200 MB) after extracting frames. Effects: `--fx-test=pyros,<anim>` + the same movie flags.

## 4. Compare
`ORIGV=orig.mkv OURSV=ours.avi tools/comparison/original/cmp_strips.sh name orig_t0 ours_t0 dur fps cols [origcrop oursc]`
writes `$OMF_P4/cmp_<name>.png` (original row on top, ours below). Crops differ because the original is a 2D sprite
view (534x400 inside 640x400) and ours a 3D camera. Sync by log time, then check by eye: pose, arm/hand shape,
timing, effects. Judge with vision at >= 2x zoom; whole-arena frames hide hands and flames.

## What the original shows for Pyros (OpenOMF 0.8.6, Stadium)
- Idle: torso nearly front-on; the yoke's centre drifts ~8 px to the left over the 5 idle frames while the head stays
  put (widths constant 41-44 px: a sway, not a big yaw); both gauntlets lie horizontal at belt height crossing the
  belly, tan upper-arm tubes drop from the shoulders, the two flame tubes hang crossed in an X below the belt.
- Hands: HD turntable and sprites agree: red rods enter a thin wrist ring, the gold gauntlet is a CONE (narrow at the
  wrist, widest at the far end) cut into a fan of 4-5 pointed flat blades.
- Flames (P525/P656/P25258/K): short tongues (about a third of the body height) leave the tube mouths along the tube axis,
  orange outside / yellow-white core; hit victims flash solid orange then fade to normal (burn flash).
