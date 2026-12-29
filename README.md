# Three Finger Tabs

**Two fingers to scroll. Three for tabs. Four for windows and desktops.**

Three Finger Tabs is a small, open-source macOS utility for switching, opening and closing tabs with three fingers. It runs locally, with no network calls or automatic updates.

If you already swipe with four fingers to move between desktops and full-screen apps on macOS, use the same motion with three fingers to move between tabs. Imagine sliding the whole row of tabs under your fingers. **Swipe from right to left to bring the tab on the right into view.** Swipe from left to right to bring back the tab on the left.

The directions quickly become second nature. Once they do, you can fly through a busy tab bar, open a new tab and close it again without moving the pointer or reaching for the keyboard.

## Default gestures

| Three-finger swipe | Action | Shortcut |
| --- | --- | --- |
| ← Right to left | Next tab (to the right) | ⌘⇧] |
| → Left to right | Previous tab (to the left) | ⌘⇧[ |
| ↑ Up | Open a new tab | ⌘T |
| ↓ Down | Close the current tab | ⌘W |

Three Finger Tabs sends shortcuts to the focused app. In some apps, **⌘W closes the window**, so try swiping down on a spare tab first. Two-finger scrolling and momentum stay native, and macOS handles four-finger gestures.

## Build and test

Targeted at Apple silicon Macs with Apple Command Line Tools installed. No third-party libraries are required.

```sh
git clone https://github.com/JelleWolbers/three-finger-tabs.git
cd three-finger-tabs
make test check
```

These checks compile the utility, simulate touch sequences, validate the example configuration and test installation and removal under `.build/`. They leave your login services alone. Run `make` for just the executable or `make clean` to remove build artifacts.

## Install on a fresh Mac

The installer is for **fresh installations only**. It refuses to overwrite an existing ThreeFingerTabs directory or compete with known Threefinger launch agents. Keep an existing working installation in place while evaluating this build. In-place upgrades and migration from Homebrew are still under development.

1. In System Settings → Trackpad → More Gestures, set switching full-screen apps, Mission Control and App Exposé to four fingers.
2. Review [the installer](Scripts/install.sh), then run `make install` as your regular user.
3. Allow the installed `three-finger-tabs` executable in Privacy & Security → Accessibility or Device Control and Data Access. Use ⌘⇧G in the file picker to reach `~/Library/Application Support/ThreeFingerTabs/`. If no trackpad is detected, check Input Monitoring for the executable.
4. Verify the service and test the gestures. A changed ad-hoc signed binary may need permission again.

The per-user agent at `~/Library/LaunchAgents/local.three-finger-tabs.plist` starts the utility at login. Disable the legacy `local.threefinger` agent before migrating to avoid duplicate shortcuts.

```sh
launchctl print "gui/$(id -u)/local.three-finger-tabs" | grep -E 'state =|pid ='
"$HOME/Library/Application Support/ThreeFingerTabs/three-finger-tabs" --check
```

Compare the running PID with the last recorded status. `--check` returns success only if the status says active and the recorded PID exists. This checks the process, not whether the trackpad is currently delivering events.

- **Waiting for Accessibility** — Grant access to the installed binary. The agent requests a fresh process once it detects approval.
- **Startup failed** — Correct the reported problem, then restart the agent using the command below. After a handled failure the agent waits until restart or the next login. If the private framework is missing, check macOS compatibility before retrying.
- **Uninstall** — Run `make uninstall`. This preserves your JSON and leaves Homebrew alone.

## Configure

The installer uses [the default gestures](Config/threefinger.example.json) above when it creates `~/.config/threefinger.json`. If you already have a configuration from [threefinger](https://github.com/firedev/threefinger), the installer preserves it. This fork reverses the upstream horizontal defaults and uses ANSI key positions. Edit the actions there to change directions or shortcuts. The optional top-level `threshold` defaults to `0.08` of the trackpad dimension along the swipe axis. See [Configuration.swift](Sources/Configuration.swift) for keys and modifiers.

Use one entry per gesture. Omit a gesture to disable its shortcut. At least one mapping is required, each with a nonempty `to` array. Use `"type": "basic"` or omit `type`. If specified, `threshold` must be greater than 0 and less than 1. Unknown properties, keys or modifiers invalidate the entire file.

Validate before restarting. The second command runs only if validation succeeds.

```sh
.build/three-finger-tabs --validate "$HOME/.config/threefinger.json" &&
  launchctl kickstart -k "gui/$(id -u)/local.three-finger-tabs"
```

## How it works

The private MultitouchSupport framework supplies touch positions. A session event tap listens to scroll-wheel events. The utility posts shortcuts without subscribing to keyboard input. The daemon has no network or update code. Review changes before installing because Accessibility is a powerful permission.

Each uninterrupted three-finger contact gets a 45 ms window for a fourth finger to land. A quick flick can finish early if all fingers lift together. Dropping to one or two fingers cancels a pending shortcut. A fourth finger cancels recognition until all fingers lift.

Once two fingers move past the configured threshold, scrolling takes priority until all fingers lift. Lift your hand before starting a new swipe. A 65 ms release window and a renewable 200 ms momentum window catch trailing scroll events after a swipe.

Raw touches and scroll events arrive separately. Early scroll movement can slip through, a late fourth finger can arrive after a shortcut, and another continuous scrolling device can be affected. A macOS update may break the private framework.

For a hardware check, use spare tabs. Try two-finger momentum before and after each swipe, briefly add a third finger mid-scroll, interrupt a downward swipe, then test all four shortcuts, four-finger Spaces and Mission Control, and sleep followed by wake. Simulations cannot verify these macOS interactions.

## Credits and license

Jelle Wolbers maintains Three Finger Tabs, a fork of [threefinger v1.2.0](https://github.com/firedev/threefinger/tree/v1.2.0) by Nick Ostrovsky. The multitouch declarations come from [M5MultitouchSupport](https://github.com/mhuusko5/M5MultitouchSupport) by Mathew Huusko V.

Three Finger Tabs is distributed under the [MIT license](LICENSE). Include the license and [third-party notices](THIRD-PARTY-NOTICES.md) when redistributing the utility. See the [changelog](CHANGELOG.md) for changes since upstream.
