#!/usr/bin/env bash
# Build a Linux AppImage of the current checkout.
#   GODOT=<godot 4.7.2 binary> APPIMAGETOOL=<appimagetool> tools/build/build_appimage.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
APPIMAGETOOL="${APPIMAGETOOL:-appimagetool}"
VERSION="${OMF_SEMVER:-$(tools/dev/version.sh)}"
REV="$(git rev-parse --short HEAD)"
OUT="build/OMF2100-${VERSION}-${REV}-x86_64.AppImage"
rm -rf build/linux build/AppDir && mkdir -p build/linux build/AppDir/usr/bin
# build/ holds renders, old AppImages and scratch copies of models: keep it out of the import scan (UID clashes with
# the real assets, thousands of pointless imports). Export already excludes build/*; this only protects the import.
touch build/.gdignore
# only CI (OMF_BUILD_KIND=rolling|official) enables the updater; local builds are kind=local
tools/build/write_build_info.sh linux "${OMF_BUILD_KIND:-local}" >/dev/null
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release Linux build/linux/omf2100.x86_64
cp build/linux/omf2100.x86_64 build/AppDir/usr/bin/omf2100
cat > build/AppDir/AppRun <<'EOF'
#!/bin/sh
HERE="$(dirname "$(readlink -f "$0")")"
exec "$HERE/usr/bin/omf2100" "$@"
EOF
chmod +x build/AppDir/AppRun
cat > build/AppDir/omf2100.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=One Must Fall 2100
Exec=omf2100
Icon=omf2100
Categories=Game;
EOF
cp tools/build/icon.png build/AppDir/omf2100.png
ARCH=x86_64 "$APPIMAGETOOL" --no-appstream build/AppDir "$OUT" >/dev/null
echo "$OUT"
