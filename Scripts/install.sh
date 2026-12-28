#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
domain="gui/$(id -u)"
root="$HOME"
case "${1:-}" in
  --stage) root=$(mktemp -d "$PWD/.build/stage.XXXXXX") ;;
  --install)
    for label in local.threefinger com.firedev.threefinger sh.brew.threefinger homebrew.mxcl.threefinger; do
      if launchctl print "$domain/$label" >/dev/null 2>&1 || [[ -e "$root/Library/LaunchAgents/$label.plist" ]]; then
        echo "Existing service or LaunchAgent found ($label). Leaving it untouched." >&2
        exit 1
      fi
    done ;;
  *) echo "Use make stage or make install." >&2; exit 2 ;;
esac
base="$root/Library/Application Support/ThreefingerLocal"
agent="$root/Library/LaunchAgents/local.threefinger.plist"
config="$root/.config/threefinger.json"
if [[ -e "$base" || -L "$base" || -e "$agent" || -L "$agent" || -L "$config" ]]; then
  echo "Fresh installs only. Existing files or links found." >&2
  exit 1
fi
if [[ -e "$config" ]]; then
  .build/threefinger-local --validate "$config"
fi
mkdir -p "$(dirname "$base")" "$(dirname "$agent")" "$root/.config"
mkdir "$base"
touch "$base/.managed-v1"
install -m 700 .build/threefinger-local "$base/"
install -m 600 LICENSE THIRD-PARTY-NOTICES.md "$base/"
if [[ ! -e "$config" ]]; then
  install -m 600 Config/threefinger.example.json "$config"
fi
touch "$base/enabled"
plutil -replace ProgramArguments.0 -string "$base/threefinger-local" -o "$agent" Resources/local.threefinger.plist.in
plutil -lint "$agent"
if [[ "$1" == --stage ]]; then
  echo "$root"
  exit 0
fi
launchctl bootstrap "$domain" "$agent"
echo "Agent registered. Check Accessibility for $base/threefinger-local."
