#!/bin/bash
# Screenshot + overflow audit of every menu screen at 1920x1080, 1366x768, 1024x768 (and 1280x800 16:10).
# usage: tools/dev/text_audit.sh [out_dir] [name-filter]   (needs the Wayland session; see docs/design/UI_TEXT_FIT.md)
# Each run prints "text-fit: [screen] clip|tight|tiny: 'text' needs X of Y px" for strings that do not fit.
OUT=${1:-$HOME/.hermes/cache/scratch/fit/audit}; FILTER=${2:-}
RES=${RES:-"1920x1080 1366x768 1024x768 1280x800"}
mkdir -p "$OUT"; cd "$(dirname "$0")/../.."
M=res://scenes/ui/main_menu.tscn; ML=res://scenes/tournament/mechlab.tscn
D="--mechlab-dev-pilot --dev-trn=1"
SCREENS=(
"main|$M|--no-intro"
"cfg_video|$M|--no-intro --config-menu=video"
"cfg_graphics|$M|--no-intro --config-menu=graphics"
"cfg_audio|$M|--no-intro --config-menu=audio"
"cfg_gameplay|$M|--no-intro --config-menu=gameplay"
"story|$M|--no-intro --story=prologue --story-page=3|200"
"melee|res://scenes/modes/melee_select.tscn|--melee-2p"
"melee_har|res://scenes/modes/melee_select.tscn|--melee-2p --melee-har-page"
"vs|res://scenes/modes/vs_screen.tscn|--vs-pilots=0,1|200"
"fight|res://scenes/modes/versus_proto.tscn|--versus-autostart --versus-mode=2 --versus-3d|200"
"pause|res://scenes/modes/versus_proto.tscn|--versus-autostart --versus-mode=2 --versus-3d --pause-at=10|120"
"training|res://scenes/modes/versus_proto.tscn|--training --versus-3d|200"
"train_opts|res://scenes/modes/versus_proto.tscn|--training --versus-3d --pause-at=10 --pause-page=train|120"
"movelist|res://scenes/modes/versus_proto.tscn|--training --versus-3d --pause-at=10 --pause-page=moves|120"
"plug|res://scenes/tournament/plug_report.tscn|--plug-dev"
"news|res://scenes/modes/newsroom.tscn|"
)
for m in main buy sell train trade tuning hangar shop load delete sim trnselect new photo difficulty paint trade-in trade-in-confirm; do
  SCREENS+=("mech_$m|$ML|$D --mechlab-menu=$m")
done
SCREENS+=("mech|$ML|$D")
for e in "${SCREENS[@]}"; do
  IFS='|' read -r name scene args fr <<<"$e"
  [[ -n "$FILTER" && "$name" != *$FILTER* ]] && continue
  for r in $RES; do
    FR=${fr:-90} ~/.hermes/cache/scratch/fit/shot.sh "$name" $r $scene $args --text-audit=$name-$r | sed "s|^|$name $r: |"
    mv -f ~/.hermes/cache/scratch/fit/${name}_$r.png "$OUT/" 2>/dev/null
  done
done
