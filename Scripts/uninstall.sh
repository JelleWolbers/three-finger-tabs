#!/bin/bash
set -euo pipefail
root="$HOME"
case "${1:-}" in
  --stage)
    cd "$(dirname "$0")/.."
    root="${2:?Missing staging directory}"
    [[ "$(dirname "$root")" == "$PWD/.build" && "$(basename "$root")" == stage.* && ! -L "$root" ]] || exit 2 ;;
  --uninstall) ;;
  *) echo "Use make uninstall." >&2; exit 2 ;;
esac
base="$root/Library/Application Support/ThreefingerLocal"
agent="$root/Library/LaunchAgents/local.threefinger.plist"
if [[ -L "$base" || ! -f "$base/.managed-v1" ]]; then
  echo "No managed installation. Leaving existing files alone." >&2
  exit 1
fi
if [[ "$1" == --uninstall ]]; then
  job="gui/$(id -u)/local.threefinger"
  if launchctl print "$job" >/dev/null 2>&1; then
    launchctl bootout "$job"
  fi
fi
rm -f "$agent" "$base"/{threefinger-local,LICENSE,THIRD-PARTY-NOTICES.md,enabled,status,.managed-v1}
rmdir "$base" || echo "Additional files preserved in $base."
echo "Configuration preserved."
