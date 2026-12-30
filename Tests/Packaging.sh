#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
stage=$(Scripts/manage.sh stage | tail -1)
[[ "$stage" == "$PWD"/.build/stage.?????? && -d "$stage" && ! -L "$stage" ]]
trap 'rm -rf "$stage"' EXIT
base="$stage/Library/Application Support/ThreeFingerTabs"
agent="$stage/Library/LaunchAgents/local.three-finger-tabs.plist"
test "$(plutil -extract Label raw "$agent")" = local.three-finger-tabs
test "$(plutil -extract RunAtLoad raw "$agent")" = true
test "$(plutil -extract KeepAlive.SuccessfulExit raw "$agent")" = true
test "$(plutil -extract KeepAlive.Crashed raw "$agent")" = true
config="$stage/.config/three-finger-tabs-config.json"
test "$(plutil -extract ProgramArguments raw "$agent")" = 1
test "$(plutil -extract ProgramArguments.0 raw "$agent")" = "$base/three-finger-tabs"
cmp .build/three-finger-tabs "$base/three-finger-tabs"
test "$("$base/three-finger-tabs" --version)" = "three-finger-tabs $(cat VERSION)"
cmp LICENSE "$base/LICENSE"
cmp THIRD-PARTY-NOTICES.md "$base/THIRD-PARTY-NOTICES.md"
cmp Config/three-finger-tabs-config.json "$config"
"$base/three-finger-tabs" --validate "$config" >/dev/null
if "$base/three-finger-tabs" --validate /dev/null 2>/dev/null; then exit 1; fi

# Use only the temporary home and mock job. No Accessibility grants required.
manage() { HOME="$stage" Tests/WithLaunchd.sh "$@" > "$stage/output" 2>&1 || { cat "$stage/output"; return 1; }; }
reject() {
    if manage "$1" >/dev/null; then
        echo "Unexpected success for $1" >&2
        exit 1
    fi
}
mock="$stage/mock"
bin="$base/three-finger-tabs"
mkdir -p "$mock"
reject status
reject rollback
manage uninstall
test ! -e "$agent"
test ! -e "$base"
cmp Config/three-finger-tabs-config.json "$config"

# A previous release keeps using its own file after rollback. Never overwrite
# either file, silently replace invalid settings, or follow a config symlink.
legacy="$stage/.config/threefinger.json"
test ! -e "$legacy"
mv "$config" "$legacy"
printf '\n' >> "$legacy"
cp "$legacy" "$stage/mappings"
ln -s "$legacy" "$config"
reject install
test -L "$config"
unlink "$config"
mv "$legacy" "$stage/saved"
ln -s "$stage/saved" "$legacy"
reject install
test ! -e "$config"
unlink "$legacy"
mv "$stage/saved" "$legacy"
manage install
cmp "$stage/mappings" "$legacy"
cmp "$legacy" "$config"
test "$(stat -f %Lp "$config")" = 600
manage uninstall
cmp "$stage/mappings" "$legacy"
cmp "$stage/mappings" "$config"

# An existing new file takes precedence, including when it is invalid.
echo '{}' > "$config"
reject install
grep -qx '{}' "$config"
cp "$stage/mappings" "$config"
echo '{}' > "$legacy"
manage install
manage restart
cp "$mock/log" "$stage/before"
mv "$config" "$stage/saved"
reject update
test ! -e "$config"
cmp "$mock/log" "$stage/before"
cp "$stage/mappings" "$legacy"
manage update
cmp "$mock/log" "$stage/before"
cmp "$stage/saved" "$config"
cmp "$stage/mappings" "$legacy"

# Stand in for a pre-rename executable. Restart must validate the file that
# the installed build uses even when both filenames exist.
mv "$bin" "$stage/current"
cat > "$bin" <<'STUB'
#!/bin/bash
case "$1" in
    --version) echo 'three-finger-tabs 0.3.1' ;;
    --validate) exec "$HOME/current" --validate "$2" ;;
    *) exit 2 ;;
esac
STUB
chmod 700 "$bin"
echo '{}' > "$legacy"
reject restart
cmp "$mock/log" "$stage/before"
cp "$stage/mappings" "$legacy"
echo '{}' > "$config"
manage restart
mv "$stage/current" "$bin"
cp "$stage/mappings" "$config"
manage uninstall

# Failed bootstrap cleans up its own files. Unrelated files and user config
# must survive a retry and every subsequent operation.
mkdir "$base"
echo personal > "$base/Switch.command"
printf '\n' >> "$config"
cp "$config" "$stage/custom.json"
touch "$mock/conflict"
reject install
rm "$mock/conflict"
touch "$mock/fail"
reject install
test ! -e "$bin"
test ! -e "$agent"
test ! -e "$base/.managed-v1"
test -f "$mock/log"
manage install
manage status
grep -q '4242 active' "$stage/output"
reject install
cp "$mock/log" "$stage/before"
manage update
cmp "$mock/log" "$stage/before"
test ! -e "$base/.previous"
touch "$mock/foreign"
reject update
reject uninstall
rm "$mock/foreign"
touch "$mock/busy"
reject restart
rm "$mock/busy"
cmp "$mock/log" "$stage/before"
mkdir "$stage/Library/Application Support/.three-finger-tabs.lock"
reject update
rmdir "$stage/Library/Application Support/.three-finger-tabs.lock"
echo '{}' > "$config"
reject restart
reject update
cmp "$mock/log" "$stage/before"
cp "$stage/custom.json" "$config"
manage restart
manage status

# Give the fixture a different ad-hoc signature and legacy plist so restoration
# has to recover both the exact executable bytes and service settings.
codesign --force --sign - --identifier old-three-finger-tabs "$bin" 2>/dev/null
plutil -replace KeepAlive -bool true "$agent"
echo old >> "$base/LICENSE"
cp "$bin" "$stage/old"
cp "$agent" "$stage/old.plist"
for error in fail invalid stale; do
    touch "$mock/$error"
    reject update
    test ! -f "$mock/$error"
    cmp "$bin" "$stage/old"
    cmp "$agent" "$stage/old.plist"
    grep -q '^old$' "$base/LICENSE"
    test ! -e "$base/.previous"
    manage status
done

touch "$mock/wait"
manage update
grep -q 'waiting for Accessibility' "$stage/output"
grep -Fq 'click − to remove' "$stage/output"
grep -Fxq "$bin" "$stage/output"
grep -Fq 'make status' "$stage/output"
# Repeating the update while permission is pending should still explain the fix.
manage update
grep -Fq 'Already up to date' "$stage/output"
grep -Fxq "$bin" "$stage/output"
reject status
cmp "$bin" .build/three-finger-tabs
cmp "$base/.previous/three-finger-tabs" "$stage/old"
cmp LICENSE "$base/LICENSE"
manage rollback
cmp "$stage/old" "$bin"
cmp "$stage/old.plist" "$agent"
manage status
touch "$mock/fail"
reject rollback
cmp "$bin" "$stage/old"
cmp .build/three-finger-tabs "$base/.previous/three-finger-tabs"
manage rollback
cmp "$bin" .build/three-finger-tabs
manage status

manage uninstall
test ! -e "$agent"
test ! -e "$bin"
test ! -e "$base/.previous"
grep -q '^personal$' "$base/Switch.command"
cmp "$stage/custom.json" "$config"
manage install
manage uninstall
cmp "$stage/custom.json" "$config"
echo "Staging, startup recovery, update, rollback, restart and reinstall checks passed."
