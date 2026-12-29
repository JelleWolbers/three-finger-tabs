#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bin=.build/three-finger-tabs
tmp=$(mktemp -d "$PWD/.build/config.XXXXXX")
trap 'rm -f "$tmp/config" "$tmp/error" "$tmp/out"; rmdir "$tmp"' EXIT

down='{"gesture":"three_finger_swipe_down"}'
up='{"gesture":"three_finger_swipe_up"}'
valid='{"from":'"$down"',"to":[{"key_code":"w","modifiers":["left_command"]}]}'
failures=0
reject() {
    printf '%s\n' "$2" > "$tmp/config"
    if "$bin" --validate "$tmp/config" >"$tmp/out" 2>"$tmp/error" ||
        ! grep -Fiq "$1" "$tmp/error" || [[ -s "$tmp/out" ]]; then
        echo "Expected failure mentioning $1 for $2" >&2
        failures=$((failures+1))
    fi
}

reject 'JSON' '{'
reject 'manipulators' '{"manipulators":[]}'
reject 'duplicate' '{"manipulators":['"$valid,$valid"']}'
reject 'to' '{"manipulators":[{"from":'"$down"',"to":[]}]}'
reject 'type' '{"manipulators":[{"type":"complex","from":'"$down"',"to":[{"key_code":"w"}]}]}'
reject 'key_code' '{"manipulators":['"$valid"',{"from":'"$up"',"to":[{"key_code":"nope"}]}]}'
reject 'gesture' '{"manipulators":[{"from":{"gesture":"tap"},"to":[{"key_code":"a"}]}]}'
reject 'modifers' '{"manipulators":[{"from":'"$down"',"to":[{"key_code":"w","modifers":["command"]}]}]}'
reject 'modifier' '{"manipulators":[{"from":'"$down"',"to":[{"key_code":"w","modifiers":["left_right_command"]}]}]}'
reject 'modifier' '{"manipulators":[{"from":'"$down"',"to":[{"key_code":"w","modifiers":null}]}]}'
reject 'thresholds' '{"thresholds":0.1,"manipulators":['"$valid"']}'
reject 'extra' '{"manipulators":[{"from":{"gesture":"three_finger_swipe_up","extra":0},"to":[]}]}'
for value in 0 -0.01 1 1.1 null true '"0.1"'; do
    reject 'threshold' '{"threshold":'"$value"',"manipulators":['"$valid"']}'
done
test "$failures" = 0

printf '%s\n' '{"threshold":0.1,"manipulators":[{"from":'"$down"',"to":[{"key_code":"w","modifiers":["right_command"]},{"key_code":"return_or_enter"}]}]}' > "$tmp/config"
"$bin" --validate "$tmp/config" > "$tmp/out"
grep -Fq '⌘W → return_or_enter' "$tmp/out"
grep -Fq 'Threshold 10%' "$tmp/out"
"$bin" --validate Config/three-finger-tabs-config.json > "$tmp/out"
for binding in 'left  ⌘⇧]' 'right  ⌘⇧[' 'up  ⌘T' 'down  ⌘W' 'Threshold 8%'; do
    grep -Fq "$binding" "$tmp/out"
done
if "$bin" --validate --version >/dev/null 2>&1; then exit 1; fi
echo 'Configuration checks passed.'
