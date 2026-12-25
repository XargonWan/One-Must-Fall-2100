#!/bin/bash
# capture_ours.sh out.avi [frames] [har ids a,b] : our training match, same scripted inputs as the original capture (30 fps movie)
HERE=$(cd "$(dirname "$0")" && pwd)
"$HERE/headless_godot.sh" "--path . --display-driver wayland --resolution 1280x800 --write-movie $1 --fixed-fps 30 --quit-after ${2:-1500} res://scenes/modes/versus_proto.tscn -- --training --versus-hars=${3:-3,3} --versus-arena=0 --dev-keys=$(python3 "$HERE/dev_keys.py" 300)"
