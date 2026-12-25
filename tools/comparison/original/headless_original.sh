#!/bin/bash
# headless_original.sh steps.json outdir [timeout_s]
# Runs run_original.py (Xephyr :77 + OpenOMF + xdotool + ffmpeg x11grab) INSIDE a throw-away virtual KWin
# (kwin_wayland --virtual), so no window ever appears on the owner's desktop. Needs setup_original.sh first.
S=${OMF_SCRATCH:-$HOME/.hermes/cache/scratch/openomf}
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$S"
export OMF_STEPS="$(realpath "$1")" OMF_OUT="$2" OMF_DRIVER="$HERE/run_original.py"
printf '#!/bin/bash\ncd "%s"\npython3 "$OMF_DRIVER" "$OMF_STEPS" "$OMF_OUT" > drv.log 2>&1\n' "$S" > drv.sh; chmod +x drv.sh
exec env -u DISPLAY timeout ${3:-300} kwin_wayland --virtual --width 1280 --height 800 --no-lockscreen --xwayland --socket omfk ./drv.sh > kw.log 2>&1
