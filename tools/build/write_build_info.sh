#!/usr/bin/env bash
# Stamp the build identity read by src/updater (res://data/build_info.json, git-ignored).
#   tools/build/write_build_info.sh <platform: linux|windows|android> [kind: rolling|official|local]
# kind defaults to $OMF_BUILD_KIND, else local (local/dev builds have no updater at all).
set -euo pipefail
cd "$(dirname "$0")/../.."
PLATFORM="${1:?platform}"
KIND="${2:-${OMF_BUILD_KIND:-local}}"
VERSION="${OMF_SEMVER:-$(tools/dev/version.sh)}" # GitVersion FullSemVer in CI
REV="$(git rev-parse --short HEAD)"
printf '{"rev":"%s","version":"%s","kind":"%s","platform":"%s","built_at":%s}\n' \
  "$REV" "$VERSION" "$KIND" "$PLATFORM" "$(date +%s)" > data/build_info.json
cat data/build_info.json
