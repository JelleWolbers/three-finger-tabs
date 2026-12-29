#!/bin/bash
# Test-only launchd stand-in. Never forward a command to the system.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(dirname "$HOME")" == "$PWD/.build" && "$(basename "$HOME")" == stage.* && ! -L "$HOME" ]] || exit 2
launchctl() (
    local state="$HOME/mock" pid=4242
    mkdir -p "$state"
    case "$1" in
        print)
            if [[ "$2" != "$job" ]]; then
                [[ "$2" == "$domain/sh.brew.threefinger" && -e "$state/conflict" ]]
                exit
            fi
            [[ -f "$state/loaded" ]] || exit 1
            if [[ -f "$state/foreign" ]]; then echo "program = /other"; else echo "program = $base/$exe"; fi
            echo "pid = $pid" ;;
        bootout)
            [[ "$2" == "$job" && ! -e "$state/busy" ]] || exit 1
            echo bootout >> "$state/log"
            rm -f "$state/loaded" ;;
        bootstrap)
            [[ "$2" == "$domain" && "$3" == "$agent" && ! -e "$state/loaded" ]] || exit 1
            echo bootstrap >> "$state/log"
            if [[ -e "$state/fail" ]]; then rm "$state/fail"; exit 1; fi
            touch "$state/loaded"
            message="active, scroll filter on, 1 device(s), 4 gestures"
            if [[ -e "$state/invalid" ]]; then
                rm "$state/invalid"
                message="startup failed — simulated"
            elif [[ -e "$state/wait" ]]; then
                rm "$state/wait"
                message="waiting for Accessibility"
            elif [[ -e "$state/stale" ]]; then
                rm "$state/stale"
                pid=21
            fi
            echo "$pid $message" > "$base/status" ;;
        *) exit 2 ;;
    esac
)
sleep() { :; }
source Scripts/manage.sh "$@"
