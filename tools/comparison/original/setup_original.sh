#!/bin/bash
# One-time setup: OpenOMF 0.8.6 prebuilt AppImage + the owner's OMF 2097 data in a throw-away dir (NEVER commit).
#   tools/comparison/original/setup_original.sh        (scratch dir: $OMF_SCRATCH, default ~/.hermes/cache/scratch/openomf)
set -euo pipefail
S=${OMF_SCRATCH:-$HOME/.hermes/cache/scratch/openomf}
REPO=$(cd "$(dirname "$0")/../../.." && pwd)
mkdir -p "$S/xdg/data/openomf" "$S/xdg/config" && cd "$S"
gh release download 0.8.6 --repo omf2097/openomf --pattern 'OpenOMF-0.8.6-x86_64.AppImage' -D . --skip-existing
chmod +x OpenOMF-0.8.6-x86_64.AppImage
[ -d squashfs-root ] || ./OpenOMF-0.8.6-x86_64.AppImage --appimage-extract >/dev/null
# the extracted binary looks for resources/shaders/mods NEXT TO ITSELF (no APPDIR env outside the AppImage)
for d in resources shaders mods; do ln -sfn ../share/games/openomf/$d squashfs-root/usr/bin/$d; done
# original game data (same files tools/extraction reads) as symlinks
for f in "$REPO"/reference/omf2097-data/_raw/*; do ln -sf "$f" "xdg/data/openomf/$(basename "$f")"; done
echo "ready in $S"
