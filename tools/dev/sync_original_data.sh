#!/usr/bin/env bash
# Keep the private data repo (XargonWan/omf2100-data) in sync with the local original OMF 2097 data.
#   tools/dev/sync_original_data.sh [--extract] ["commit message"]
# --extract re-runs tools/extraction/extract_local.py first (raw files in reference/omf2097-data/_raw).
# Rebuilds the minimal set from assets/*/unlicensed, rewrites tools/dev/original_data_manifest.json
# (names + sha256 only: commit THAT file to the public repo, never the data), commits + pushes the data.
set -euo pipefail
cd "$(dirname "$0")/../.."
[ "${1:-}" = "--extract" ] && { shift; python3 tools/extraction/extract_local.py; }
MSG="${1:-data: refresh original data set}"
WORK="${OMF_DATA_WORK:-${TMPDIR:-/tmp}/omf2100-data-sync}"
if [ -d "$WORK/.git" ]; then git -C "$WORK" pull -q --ff-only origin main; else git clone -q git@github.com:XargonWan/omf2100-data.git "$WORK" 2>/dev/null || git clone -q https://github.com/XargonWan/omf2100-data.git "$WORK"; fi
rm -rf "$WORK/assets"
python3 tools/dev/original_data.py stage "$WORK"
python3 tools/dev/original_data.py manifest "$WORK"
cp tools/dev/original_data_manifest.json "$WORK/"
git -C "$WORK" add -A
if git -C "$WORK" diff --cached --quiet; then echo "data repo already up to date"; else
  git -C "$WORK" commit -q -m "$MSG"; git -C "$WORK" push -q origin HEAD:main; echo "pushed data repo"; fi
echo "Now commit tools/dev/original_data_manifest.json on develop if it changed (git diff --stat tools/dev/original_data_manifest.json)."
