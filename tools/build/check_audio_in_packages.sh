#!/usr/bin/env bash
# CI gate: every platform package must contain the audio the game loads by path at runtime.
#   tools/build/check_audio_in_packages.sh <with-original-data: true|false>
# Checks the Linux binary (embedded pck), the Windows exe (embedded pck) and the Android apk (zip).
# Always: weld sfx + crowd + thunder. With original data: menu music (menu.ogg, the fallback for the
# owner-only menu_theme.ogg), every arena track and the end theme.
set -uo pipefail
cd "$(dirname "$0")/../.."
WITH_DATA="${1:-false}"
LINUX="${OMF_LINUX:-build/AppDir/usr/bin/omf2100}"
EXE="${OMF_EXE:-build/windows/omf2100.exe}"
APK="${OMF_APK:-build/android/omf2100.apk}"
SFX="assets/audio/sfx/weld_0.wav assets/audio/crowd/crowd_bed.ogg assets/audio/sfx/thunder_clap.ogg"
MUSIC="assets/audio/unlicensed/original/menu.ogg assets/audio/unlicensed/original/arena0.ogg assets/audio/unlicensed/original/arena1.ogg assets/audio/unlicensed/original/arena2.ogg assets/audio/unlicensed/original/arena3.ogg assets/audio/unlicensed/original/arena4.ogg assets/audio/unlicensed/original/end.ogg"
WANT="$SFX"
[ "$WITH_DATA" = "true" ] && WANT="$SFX $MUSIC"
fail=0
APK_LIST="$(unzip -l "$APK")"
for f in $WANT; do
  base="$(basename "$f")"
  # pck-based packages store the res:// path and the imported stream under .godot/imported
  for pkg in "$LINUX" "$EXE"; do
    grep -aq "res://$f" "$pkg" || { echo "::error::$pkg lacks $f"; fail=1; }
    grep -aq "res://.godot/imported/$base-" "$pkg" || { echo "::error::$pkg lacks the imported stream of $f"; fail=1; }
  done
  # apk: loose files, the .import redirect AND its imported stream must both be there
  grep -q "assets/$f.import" <<<"$APK_LIST" || { echo "::error::apk lacks $f.import"; fail=1; }
  grep -Eq "assets/.godot/imported/$base-[0-9a-f]+\.(oggvorbisstr|sample)" <<<"$APK_LIST" || { echo "::error::apk lacks the imported stream of $f"; fail=1; }
done
if [ "$fail" -ne 0 ]; then exit 1; fi
echo "audio present in AppImage, exe and apk: $WANT"
