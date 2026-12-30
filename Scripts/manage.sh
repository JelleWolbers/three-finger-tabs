#!/bin/bash
# One user, one LaunchAgent. Only replace files we own.
set -euo pipefail
umask 077
cd "$(dirname "${BASH_SOURCE[0]}")/.."
mode=${1:-}
root=${HOME:?}
case "$mode" in
    stage) root=$(mktemp -d "$PWD/.build/stage.XXXXXX") ;;
    install|update|rollback|restart|status|uninstall) ;;
    *) echo "Use make install, update, rollback, restart, status or uninstall." >&2; exit 2 ;;
esac
domain="gui/$(id -u)"
label=local.three-finger-tabs
job="$domain/$label"
support="$root/Library/Application Support"
base="$support/ThreeFingerTabs"
agent="$root/Library/LaunchAgents/$label.plist"
config="$root/.config/three-finger-tabs-config.json"
legacy_config="$root/.config/threefinger.json"
exe=three-finger-tabs
previous="$base/.previous"
files=("$exe" LICENSE THIRD-PARTY-NOTICES.md)
lock="$support/.three-finger-tabs.lock"

fail() { echo "$*" >&2; exit 1; }
exists() { [[ -e "$1" || -L "$1" ]]; }
regular() { [[ -f "$1" && ! -L "$1" ]]; }

# Query the actual job. A status file left by an earlier PID is never proof
# that the replacement has started.
loaded() { launchctl print "$job" >/dev/null 2>&1; }
check_owner() {
    local info
    if info=$(launchctl print "$job" 2>/dev/null); then
        [[ "$(printf '%s\n' "$info" | sed -n 's/^[[:space:]]*program = //p' | head -1)" == "$base/$exe" ]] ||
            fail "Another program owns $job. Leaving it alone."
    fi
}
check_agent() {
    regular "$1" &&
        [[ "$(plutil -extract Label raw "$1")" == "$label" ]] &&
        [[ "$(plutil -extract ProgramArguments raw "$1")" == 1 ]] &&
        [[ "$(plutil -extract ProgramArguments.0 raw "$1")" == "$base/$exe" ]] ||
        fail "Unexpected LaunchAgent contents in $1."
}
check_conflicts() {
    local other
    for other in local.threefinger com.firedev.threefinger sh.brew.threefinger homebrew.mxcl.threefinger; do
        if launchctl print "$domain/$other" >/dev/null 2>&1 || exists "$root/Library/LaunchAgents/$other.plist"; then
            fail "Conflicting service or LaunchAgent ($other). Disable it and move its plist first."
        fi
    done
}

# Return 0 for active, 2 for a user action, 1 for not ready.
read_status() {
    local pid
    record="Service is not running."
    pid=$(launchctl print "$job" 2>/dev/null | awk '/^[[:space:]]*pid = /{print $3; exit}') || return 1
    [[ "$pid" =~ ^[1-9][0-9]*$ ]] || return 1
    record="PID $pid has no current status."
    regular "$base/status" || return 1
    local line
    IFS= read -r line < "$base/status" || return 1
    [[ "$line" == "$pid "* ]] || return 1
    record="$line"
    case "$line" in
        "$pid active, scroll filter on,"*) return 0 ;;
        "$pid waiting for Accessibility") return 2 ;;
        *) return 1 ;;
    esac
}
show_update_permissions() {
    echo "$record"
    echo "Open System Settings → Privacy & Security → Accessibility (or Device Control and Data Access)."
    echo "1. If $exe is listed, select it and click − to remove it."
    echo "2. Click +, press ⇧⌘G, and paste the following path."
    echo "$base/$exe"
    echo "3. Press Return, click Open, and enable $exe."
    echo "4. Run make status to check for 'active, scroll filter on'."
}
wait_ready() {
    local attempt
    for attempt in {1..48}; do
        if read_status; then
            echo "$record"
            return 0
        elif [[ $? == 2 ]]; then
            if [[ "$mode" == update ]]; then
                show_update_permissions
            else
                echo "$record. Approve $base/$exe in System Settings, then run make status."
            fi
            return 0
        fi
        if regular "$base/status" && grep -q '^[0-9][0-9]* startup failed' "$base/status"; then break; fi
        sleep 0.25
    done
    echo "$record" >&2
    if regular "$base/status"; then cat "$base/status" >&2; fi
    return 1
}
stop_job() {
    local attempt
    if loaded; then
        check_owner
        launchctl bootout "$job" || return 1
        for attempt in {1..48}; do
            if ! loaded; then return 0; fi
            sleep 0.25
        done
        echo "Timed out waiting for $job to stop." >&2
        return 1
    fi
}
start_job() {
    rm -f "$base/status" || return 1
    launchctl bootstrap "$domain" "$agent" || return 1
    wait_ready
}

# Snapshots contain just the executable, its notices and the matching plist.
# Put replacements on the destination filesystem before renaming them.
apply_snapshot() {
    local from=$1 file
    for file in "${files[@]}"; do
        if ! cmp -s "$from/$file" "$base/$file"; then
            cp -p "$from/$file" "$work/replacement" || return 1
            mv -f "$work/replacement" "$base/$file" || return 1
        fi
    done
    cp -p "$from/agent.plist" "$work/replacement" || return 1
    mv -f "$work/replacement" "$agent"
}
remove_snapshot() {
    local dir=$1
    [[ -d "$dir" && ! -L "$dir" ]] || return 0
    rm -f "$dir/$exe" "$dir/LICENSE" "$dir/THIRD-PARTY-NOTICES.md" "$dir/agent.plist"
    rmdir "$dir"
}
remove_install() {
    rm -f "$agent" "$base/$exe" "$base/LICENSE" "$base/THIRD-PARTY-NOTICES.md" \
        "$base/enabled" "$base/status" "$base/.managed-v1"
    rmdir "$base" 2>/dev/null || echo "Additional files preserved in $base."
}

# Keep the last good installation intact until the new process acknowledges
# startup. On failure, return to the original files and registration state.
recover=none
was_loaded=false
cleanup() {
    local result=$?
    trap - EXIT INT TERM HUP
    if [[ "$recover" != none ]]; then
        if ! stop_job; then
            echo "Could not stop the job. Recovery files retained at $work." >&2
            exit 1
        fi
        if [[ "$recover" == fresh ]]; then
            remove_install
        else
            echo "Restoring the previous installation." >&2
            if ! apply_snapshot "$work/current"; then
                echo "Restore failed. Recovery files retained at $work." >&2
                exit 1
            fi
            if [[ -d "$work/older" ]]; then mv "$work/older" "$previous"; fi
            if "$was_loaded" && ! start_job; then
                echo "Files restored. Check permissions and run make restart." >&2
            fi
        fi
    fi
    remove_snapshot "$work/current"
    remove_snapshot "$work/new"
    remove_snapshot "$work/older"
    rm -f "$work/replacement"
    rmdir "$work" "$lock"
    exit "$result"
}

[[ "$root" == /* && "$root" != / ]] || fail "Expected an absolute home directory."
[[ ! -L "$base" && ! -L "$previous" ]] || fail "Refusing linked installation directories."
check_managed() {
    regular "$base/.managed-v1" || fail "No managed installation. Use make install."
    regular "$base/$exe" || fail "Missing or linked executable."
    check_agent "$agent"
    check_owner
}
if [[ "$mode" == status ]]; then
    check_managed
    "$base/$exe" --version
    if read_status; then echo "$record"; exit 0; fi
    echo "$record" >&2
    if regular "$base/status" && [[ "$record" != "$(cat "$base/status")" ]]; then
        echo "Last report: $(cat "$base/status")" >&2
    fi
    exit 1
fi

mkdir -p "$support"
mkdir "$lock" 2>/dev/null || fail "Another operation is in progress. Check $lock."
work=$(mktemp -d "$support/.three-finger-tabs.XXXXXX") || { rmdir "$lock"; exit 1; }
trap cleanup EXIT
trap 'exit 1' INT TERM HUP

if [[ "$mode" != install && "$mode" != stage ]]; then check_managed; fi
for name in "${files[@]}" status enabled .managed-v1; do
    if exists "$base/$name"; then regular "$base/$name" || fail "Unexpected file: $base/$name"; fi
done
if exists "$previous"; then
    [[ -d "$previous" ]] || fail "Unexpected backup path."
    check_agent "$previous/agent.plist"
    for name in "${files[@]}"; do regular "$previous/$name" || fail "Incomplete backup."; done
    [[ -z "$(find "$previous" -mindepth 1 -maxdepth 1 ! -name "$exe" ! -name agent.plist ! -name LICENSE ! -name THIRD-PARTY-NOTICES.md -print)" ]] ||
        fail "Move unrelated files out of $previous before continuing."
fi
if [[ "$mode" == uninstall ]]; then
    stop_job
    remove_snapshot "$previous"
    remove_install
    echo "Configuration preserved."
    exit 0
fi
if [[ "$mode" != stage ]]; then check_conflicts; fi

# Restart and rollback must validate the file read by the target executable.
# The local prototype predates independent version numbering.
validate_config() {
    local binary=$1 path="$config" version
    if [[ "$mode" == restart || "$mode" == rollback ]]; then
        version=$("$binary" --version)
        case "$version" in
            "three-finger-tabs 1.2.0+scroll.1"|"three-finger-tabs 0.2.0"|"three-finger-tabs 0.3."*)
                path="$legacy_config" ;;
        esac
    elif ! exists "$path"; then
        local source
        if exists "$legacy_config"; then
            regular "$legacy_config" || fail "Expected a regular file: $legacy_config"
            source="$legacy_config"
        elif [[ "$mode" == install || "$mode" == stage ]]; then
            source=Config/three-finger-tabs-config.json
        else
            fail "Missing configuration: $path"
        fi
        # Reject invalid old settings before creating a new file. Never
        # overwrite either copy, even if a file appears during validation.
        "$binary" --validate "$source" >/dev/null
        (set -C; cat "$source" > "$path")
        echo "Created $path from $source."
    fi
    regular "$path" || fail "Expected a regular configuration file: $path"
    "$binary" --validate "$path"
}

if [[ "$mode" == restart ]]; then
    regular "$base/enabled" || fail "The local installation is disabled."
    validate_config "$base/$exe"
    stop_job
    start_job
    exit 0
fi

if [[ "$mode" == rollback ]]; then
    [[ -d "$previous" ]] || fail "No previous version to restore."
    candidate="$previous"
else
    candidate="$work/new"
    mkdir "$candidate"
    install -m 700 ".build/$exe" "$candidate/"
    install -m 600 LICENSE THIRD-PARTY-NOTICES.md "$candidate/"
    plutil -insert ProgramArguments.0 -string "$base/$exe" -o "$candidate/agent.plist" "Resources/$label.plist.in"
fi
check_agent "$candidate/agent.plist"
codesign --verify "$candidate/$exe"

if [[ "$mode" == install || "$mode" == stage ]]; then
    if [[ "$mode" == install ]] && loaded; then fail "Already registered. Use make update."; fi
    for path in "$agent" "$previous" "$base/$label.plist" "$base/disabled" "$base/.managed-v1" \
        "$base/$exe" "$base/status" "$base/enabled" "$base/LICENSE" "$base/THIRD-PARTY-NOTICES.md"; do
        if exists "$path"; then fail "Existing file: $path. Use make update for a managed install."; fi
    done
    mkdir -p "$(dirname "$agent")" "$root/.config" "$base"
    validate_config "$candidate/$exe"
    if [[ "$mode" == install ]]; then recover=fresh; fi
    apply_snapshot "$candidate"
    touch "$base/enabled" "$base/.managed-v1"
    if [[ "$mode" == stage ]]; then echo "$root"; exit 0; fi
    start_job
    recover=none
    exit 0
fi

regular "$base/enabled" || fail "The local installation is disabled. Enable it before changing versions."
validate_config "$candidate/$exe"
mkdir "$work/current"
for name in "${files[@]}"; do
    regular "$base/$name" || fail "Incomplete installation."
    cp -p "$base/$name" "$work/current/"
done
cp -p "$agent" "$work/current/agent.plist"
if diff -qr "$candidate" "$work/current" >/dev/null; then
    echo "Already up to date. Service left untouched."
    if [[ "$mode" == update ]] && ! read_status; then
        [[ "$record" == *" waiting for Accessibility" ]] && show_update_permissions
    fi
    exit 0
elif [[ $? != 1 ]]; then
    fail "Could not compare versions."
fi
if loaded; then was_loaded=true; fi
stop_job
recover=update
apply_snapshot "$candidate"
start_job
# Commit the backup rotation without interrupting between the two renames.
trap '' INT TERM HUP
if [[ -d "$previous" ]]; then mv "$previous" "$work/older"; fi
mv "$work/current" "$previous"
recover=none
echo "Previous version saved. Use make rollback to switch back."
