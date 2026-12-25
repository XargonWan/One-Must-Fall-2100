#!/bin/bash
# headless_godot.sh "<godot args>": run OUR game inside a throw-away virtual KWin (movie writer needs a display, but
# nothing is shown on the owner's desktop). Example: see capture_ours.sh.
S=${OMF_SCRATCH:-$HOME/.hermes/cache/scratch/openomf}
REPO=$(cd "$(dirname "$0")/../../.." && pwd)
mkdir -p "$S"
printf '#!/bin/bash\ncd "%s"\neval nice -n 19 godot %s > "%s/gd.log" 2>&1\n' "$REPO" "$*" "$S" > "$S/gd_inner.sh"; chmod +x "$S/gd_inner.sh"
exec env -u DISPLAY timeout ${GD_TIMEOUT:-600} kwin_wayland --virtual --width 1280 --height 800 --no-lockscreen --socket omfg "$S/gd_inner.sh" > /dev/null 2>&1
