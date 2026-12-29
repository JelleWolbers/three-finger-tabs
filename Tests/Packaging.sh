#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
stage=$(Scripts/install.sh --stage | tail -1)
base="$stage/Library/Application Support/ThreeFingerTabs"
agent="$stage/Library/LaunchAgents/local.three-finger-tabs.plist"
test "$(plutil -extract Label raw "$agent")" = local.three-finger-tabs
test "$(plutil -extract RunAtLoad raw "$agent")" = true
test "$(plutil -extract KeepAlive.SuccessfulExit raw "$agent")" = true
test "$(plutil -extract KeepAlive.Crashed raw "$agent")" = true
config="$stage/.config/threefinger.json"
test "$(plutil -extract ProgramArguments raw "$agent")" = 1
test "$(plutil -extract ProgramArguments.0 raw "$agent")" = "$base/three-finger-tabs"
cmp .build/three-finger-tabs "$base/three-finger-tabs"
test "$("$base/three-finger-tabs" --version)" = "three-finger-tabs $(cat VERSION)"
cmp LICENSE "$base/LICENSE"
cmp THIRD-PARTY-NOTICES.md "$base/THIRD-PARTY-NOTICES.md"
cmp Config/threefinger.example.json "$config"
"$base/three-finger-tabs" --validate "$config" >/dev/null
if "$base/three-finger-tabs" --validate /dev/null 2>/dev/null; then exit 1; fi
Scripts/uninstall.sh --stage "$stage"
test ! -e "$agent"
test ! -e "$base"
cmp Config/threefinger.example.json "$config"
echo "Staged installation and removal passed."
