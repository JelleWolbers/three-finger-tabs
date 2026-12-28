#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
stage=$(Scripts/install.sh --stage | tail -1)
base="$stage/Library/Application Support/ThreefingerLocal"
agent="$stage/Library/LaunchAgents/local.threefinger.plist"
config="$stage/.config/threefinger.json"
test "$(plutil -extract ProgramArguments.0 raw "$agent")" = "$base/threefinger-local"
cmp .build/threefinger-local "$base/threefinger-local"
cmp Config/threefinger.example.json "$config"
"$base/threefinger-local" --validate "$config" >/dev/null
if "$base/threefinger-local" --validate /dev/null 2>/dev/null; then exit 1; fi
Scripts/uninstall.sh --stage "$stage"
test ! -e "$agent"
test ! -e "$base"
cmp Config/threefinger.example.json "$config"
echo "Staged installation and removal passed."
