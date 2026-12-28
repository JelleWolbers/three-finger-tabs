# Three Finger Tabs

Swipe with three fingers to switch, open and close tabs on macOS. This small Swift utility sends keyboard shortcuts to the focused app. It filters continuous scrolling during three-finger contact and leaves four-finger system gestures to macOS.

| Swipe | Shortcut | Default action |
| --- | --- | --- |
| Left | ⌘⇧] | Next tab |
| Right | ⌘⇧[ | Previous tab |
| Up | ⌘T | New tab |
| Down | ⌘W | Close tab or window |

The app decides what each shortcut does. Try swipe-down on a disposable tab first. The horizontal defaults reverse the original [threefinger](https://github.com/firedev/threefinger) mappings. The example uses ANSI key positions.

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

Compare the running PID with the last recorded startup status. A stale status file can outlive a process. To remove an installation made by this installer, run `make uninstall`. It preserves your JSON and leaves Homebrew alone.

## Configure

The installer copies [the example](Config/threefinger.example.json) to `~/.config/threefinger.json` only if missing. The file is shared with upstream. Edit the actions there to change directions or shortcuts. The optional top-level `threshold` defaults to `0.08` of the trackpad dimension along the swipe axis. See [Configuration.swift](Sources/Configuration.swift) for keys and modifiers.

Validate your edits, review the printed mappings for skipped entries, and restart the installed agent when ready.

```sh
.build/three-finger-tabs --validate "$HOME/.config/threefinger.json"
launchctl kickstart -k "gui/$(id -u)/local.three-finger-tabs"
```

## How it works

The private MultitouchSupport framework supplies touch positions. A session event tap listens to scroll-wheel events. The utility posts shortcuts without subscribing to keyboard input. The daemon has no network or update code. Review changes before installing because Accessibility is a powerful permission.

The recognizer allows 45 ms for a fourth finger to land, with early completion on full lift. Four fingers cancel pending shortcuts until all fingers lift. A 65 ms release window and a renewable 200 ms momentum window catch trailing scroll events.

Raw touches and scroll events arrive separately. Early scroll movement can slip through, a late fourth finger can arrive after a shortcut, and another continuous scrolling device can be affected. A macOS update may break the private framework.

For a hardware check, try two-finger momentum before and after each swipe, all four shortcuts, four-finger Spaces and Mission Control, and sleep followed by wake. Simulations cannot verify these macOS interactions.

## Credits

Derived from Nick Ostrovsky’s [threefinger v1.2.0](https://github.com/firedev/threefinger/tree/v1.2.0). The multitouch declarations come from Mathew Huusko V’s M5MultitouchSupport. See [LICENSE](LICENSE), [third-party notices](THIRD-PARTY-NOTICES.md) and [change history](CHANGELOG.md).
