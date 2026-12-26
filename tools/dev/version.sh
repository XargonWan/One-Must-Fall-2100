#!/usr/bin/env bash
# Local fallback for the GitVersion result (CI uses GitVersion.yml): prints <config/version>-local.<commits since last tag>.
# Local builds are kind=local and have no updater, so this is only a label. Major is never 1 here either.
cd "$(dirname "$0")/../.."
BASE="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
N="$(git rev-list --count HEAD 2>/dev/null || echo 0)"
echo "${BASE}-local.${N}"
