#!/usr/bin/env bash
# Regenerates docs/showcase/NN_name.png (1920x1080, watermarked "WORK IN PROGRESS - NOT FINAL"),
# docs/showcase/manifest.json and the README gallery block (<!-- showcase:start/end -->).
#   tools/dev/regen_showcase.sh            regenerate only
#   tools/dev/regen_showcase.sh --commit   regenerate, stage ONLY docs/showcase + the README gallery hunk, commit
# Env: OMF_SHOWCASE_ONLY="01 04"  render only these numbers; OMF_SHOWCASE_DISPLAY=xvfb  force xvfb.
# Reuses the dev flags + src/presentation/dev_screenshot.gd (--shot=, --shot-frames=, --window-size=).
# Uses a throw-away XDG_DATA_HOME: test pilots only (DEV PILOT), the real saves are never read or written.
# One godot at a time, nice 19, temp files removed. Images are NOT FINAL: they show placeholder art.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1
OUT="$ROOT/docs/showcase"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/omf_showcase.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
export XDG_DATA_HOME="$TMP/xdg" XDG_CONFIG_HOME="$TMP/xdgc"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"

GODOT="${GODOT:-godot}"
PY=(env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with pillow python "$ROOT/tools/dev/showcase_img.py")
W=1920 H=1080
COMMIT=0; [ "${1:-}" = "--commit" ] && COMMIT=1

# display: local Wayland session, else xvfb
DRIVER=()
if [ "${OMF_SHOWCASE_DISPLAY:-}" != "xvfb" ] && [ -n "${WAYLAND_DISPLAY:-}" ]; then
	DRIVER=(--display-driver wayland)
	RUN=(nice -n 19)
elif command -v xvfb-run >/dev/null; then
	RUN=(nice -n 19 xvfb-run -a -s "-screen 0 ${W}x${H}x24")
else
	echo "no Wayland session and no xvfb-run: cannot render" >&2; exit 1
fi

SKIPPED=()
OKN=0
# shot NN name frames scene|- flags...   (flags go after "--"; deterministic: fixed frame, fixed seeds)
shot() {
	local nn="$1" name="$2" frames="$3" scene="$4"; shift 4
	if [ -n "${OMF_SHOWCASE_ONLY:-}" ] && [[ " $OMF_SHOWCASE_ONLY " != *" $nn "* ]]; then return; fi
	local raw="$TMP/${nn}_${name}.png" scn=() try
	[ "$scene" != "-" ] && scn=("$scene")
	for try in 1 2; do
		rm -f "$raw"
		"${RUN[@]}" timeout 150 "$GODOT" --path "$ROOT" "${DRIVER[@]}" --resolution ${W}x${H} "${scn[@]}" -- \
			--no-update --no-preload --touch-controls=off --window-size=${W}x${H} --shot="$raw" --shot-frames="$frames" "$@" \
			>"$TMP/log_$nn.txt" 2>&1
		if [ -s "$raw" ] && "${PY[@]}" check "$raw"; then break; fi
		echo "  [$nn $name] blank or missing (try $try)" >&2
		rm -f "$raw"
	done
	if [ ! -s "$raw" ]; then
		echo "WARNING: screen $nn $name skipped (flags failed; log tail below)" >&2
		tail -n 5 "$TMP/log_$nn.txt" >&2
		SKIPPED+=("$nn $name"); return
	fi
	"${PY[@]}" stamp "$raw" || { SKIPPED+=("$nn $name (stamp)"); return; }
	mkdir -p "$OUT"; cp "$raw" "$OUT/${nn}_${name}.png"; rm -f "$raw"
	OKN=$((OKN + 1)); echo "ok $nn $name"
}

M=res://scenes/modes; T=res://scenes/tournament
MECH=(--mechlab-dev-pilot)
FIGHT=(--versus-autostart --versus-mode=1 --versus-hars=0,2 --versus-pilots=0,1 --versus-arena=1)

shot 01 main_menu       260 -                         --no-intro --menu-har=jaguar --menu-pilot=crystal
shot 02 har_select      60  $M/melee_select.tscn      --melee-har-page --melee-pilots=0,1 --melee-hars=0,2
shot 03 vs_screen       90  $M/vs_screen.tscn         --vs-pilots=0,1
shot 04 fight           330 $M/versus_proto.tscn      "${FIGHT[@]}"
shot 05 tournament      60  $T/mechlab.tscn           "${MECH[@]}" --mechlab-menu=trnselect
shot 06 sim_hub         60  $T/mechlab.tscn           "${MECH[@]}" --mechlab-menu=sim
shot 07 hangar_paint    90  $T/mechlab.tscn           "${MECH[@]}" --dev-hangar --mechlab-menu=paint --paint-dev-presets
shot 08 newsroom        90  $M/newsroom.tscn          --news-blink=0
shot 09 plug_report     90  $T/plug_report.tscn       --plug-dev --plug-seed=7 --plug-tick=60
shot 10 training        200 $M/versus_proto.tscn      --training --versus-hars=0,2 --versus-arena=1
shot 11 pause_movelist  120 $M/versus_proto.tscn      "${FIGHT[@]}" --pause-at=20 --pause-page=moves
shot 12 story           60  -                         --no-intro --menu-har=jaguar --menu-pilot=crystal --story=prologue
shot 13 configuration   60  -                         --no-intro --menu-har=jaguar --menu-pilot=crystal --config-menu=video
shot 14 touch_fight     200 $M/versus_proto.tscn      "${FIGHT[@]}" --touch-controls=on
shot 15 codex           60  -                         --no-intro --menu-har=jaguar --menu-pilot=crystal --codex-har=flail

SHA="$(git rev-parse HEAD)"; DATE="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
if [ "$OKN" -gt 0 ] && [ -z "${OMF_SHOWCASE_ONLY:-}" ]; then
	"${PY[@]}" manifest "$OUT" "$SHA" "$DATE"
	"${PY[@]}" gallery "$ROOT/README.md" "$OUT"
fi
echo "rendered $OKN, skipped ${#SKIPPED[@]}: ${SKIPPED[*]:-none}"

if [ "$COMMIT" = 1 ] && [ -z "${OMF_SHOWCASE_ONLY:-}" ]; then
	# README.md may carry other people's edits: put only the gallery block into the index
	git add docs/showcase
	python3 - "$ROOT" <<'PYE'
import re, subprocess, sys
root = sys.argv[1]
head = subprocess.run(["git", "show", "HEAD:README.md"], cwd=root, capture_output=True, text=True).stdout
work = open(root + "/README.md", encoding="utf-8").read()
pat = re.compile(r"(## Screenshots\n\n)?<!-- showcase:start -->.*?<!-- showcase:end -->\n*", re.S)
blk = pat.search(work)
if blk:
    if pat.search(head):
        new = pat.sub(lambda _m: blk.group(0), head, count=1)
    else:
        m = re.search(r"^## ", head, flags=re.M)
        new = head[:m.start()] + blk.group(0).rstrip("\n") + "\n\n" + head[m.start():]
    blob = subprocess.run(["git", "hash-object", "-w", "--stdin"], cwd=root, input=new, capture_output=True, text=True).stdout.strip()
    subprocess.run(["git", "update-index", "--cacheinfo", f"100644,{blob},README.md"], cwd=root, check=True)
PYE
	git commit -q -m "docs(showcase): regenerate screenshots (not final)" \
		&& echo "committed: docs(showcase): regenerate screenshots (not final)" || echo "nothing to commit"
fi
[ "$OKN" -gt 0 ] || exit 1
exit 0
