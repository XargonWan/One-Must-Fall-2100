#!/usr/bin/env bash
# Called by the git pre-push hook (tools/dev/install_hooks.sh). NEVER blocks a push: always exits 0.
# Warns when the pushed commits to develop/main touch code that triggers a build and the showcase
# manifest is older than HEAD. Skip: OMF_SKIP_SHOWCASE=1. stdin: "<lref> <lsha> <rref> <rsha>" lines.
[ "${OMF_SKIP_SHOWCASE:-}" = "1" ] && exit 0
ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
cd "$ROOT" || exit 0
ZERO=0000000000000000000000000000000000000000
PATHS=(src scenes assets data project.godot tools/build)
hit=0
while read -r lref lsha rref rsha; do
	case "$rref" in refs/heads/develop|refs/heads/main) ;; *) continue ;; esac
	[ "$lsha" = "$ZERO" ] && continue
	if [ "$rsha" = "$ZERO" ]; then range="$lsha"; else range="$rsha..$lsha"; fi
	if [ -n "$(git log --format=%H -1 "$range" -- "${PATHS[@]}" 2>/dev/null)" ]; then hit=1; fi
done
[ "$hit" = 1 ] || exit 0
last="$(sed -n 's/.*"commit": *"\([0-9a-f]*\)".*/\1/p' docs/showcase/manifest.json 2>/dev/null | head -1)"
head="$(git rev-parse HEAD)"
if [ -n "$last" ] && [ "$last" = "$head" ]; then exit 0; fi
if [ -n "$last" ] && ! git diff --quiet "$last" HEAD -- "${PATHS[@]}" 2>/dev/null; then :; elif [ -n "$last" ]; then exit 0; fi
echo "WARNING: showcase screenshots are older than HEAD and this push touches build-triggering paths." >&2
echo "         Regenerate (images are NOT FINAL, watermarked):  tools/dev/regen_showcase.sh --commit" >&2
echo "         Skip this notice: OMF_SKIP_SHOWCASE=1 git push" >&2
exit 0
