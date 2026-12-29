# Three Finger Tabs

**Two fingers to scroll. Three for tabs. Four for windows and desktops.**

Three Finger Tabs is a small, open-source macOS utility for switching, opening and closing tabs with three fingers. It runs locally, with no network calls or automatic updates.

It builds on Nick Ostrovsky’s [threefinger](https://github.com/firedev/threefinger). Three Finger Tabs adds scroll filtering, a short delay to catch four-finger gestures, and its own update and rollback tools.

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

## Install

You need an Apple silicon Mac running macOS 13 or later and Apple Command Line Tools with Swift 6. Check the compiler with `xcrun swiftc --version`. If necessary, run `xcode-select --install` first. Use your regular macOS account.

1. In System Settings → Trackpad → More Gestures, set switching full-screen apps, Mission Control and App Exposé to four fingers.
2. Disable any other threefinger service before installing. The [installer](Scripts/manage.sh) checks for known jobs and login agents. It leaves Homebrew and existing configuration files alone.
3. Build, test and install from source.

   ```sh
   git clone https://github.com/JelleWolbers/three-finger-tabs.git
   cd three-finger-tabs
   make install
   ```

4. Allow **three-finger-tabs** in System Settings → Privacy & Security → Accessibility or Device Control and Data Access. If you need to add the binary manually, press ⌘⇧G in the file picker and enter `~/Library/Application Support/ThreeFingerTabs/three-finger-tabs`.
5. Run `make status` and look for **active, scroll filter on**. The per-user LaunchAgent starts the utility at login.

If you already installed Three Finger Tabs with its own `local.three-finger-tabs` login agent, use `make update` instead. Older `threefinger-local` installations use a different agent and require manual migration.

## Manage your installation

Run these commands from your checkout. The installed utility runs independently of that folder.

| Command | Effect |
| --- | --- |
| `make status` | Show the installed version and compare the latest service report with the current launchd PID. |
| `make restart` | Validate your JSON with the installed binary and restart the agent. |
| `make update` | Build and test the current checkout, validate your configuration and update a managed installation. |
| `make rollback` | Swap the installed version with the previous version, including its login agent and licenses. |
| `make uninstall` | Stop the agent and remove managed files, including the backup. Keep your configuration and unrelated files. |

To update from GitHub, fetch and review the changes before installing. These commands assume a clean checkout on `master` tracking this repository.

```sh
git fetch origin
git log --oneline HEAD..origin/master
git diff HEAD..origin/master
```

When ready, fast-forward and install.

```sh
git merge --ff-only origin/master && make update
```

An unchanged installation stays running. An update saves one previous version in `~/Library/Application Support/ThreeFingerTabs/.previous/`. If registration or startup fails during the switch, the manager tries to restore the previous files and service. Rollback uses your current JSON, so the target version must accept it.

**Waiting for Accessibility** means macOS needs approval for the new build. The manager leaves it installed so you can approve it. The agent requests a fresh process after approval. Check `make status` again. If the new version fails after that point, use `make rollback` manually. macOS may also ask you to approve the restored binary.

## Troubleshooting

- **Startup failed** — Correct the reported problem and run `make restart`. If no trackpad is detected, check the device and Input Monitoring for the installed binary. A missing private framework can indicate an incompatible macOS version.
- **No current status** — A previous process may have left an old report. Check `make status` again after startup. A matching PID confirms that the current job reported its state. Test a swipe to confirm it receives touch events.
- **Conflicting service** — Stop the other gesture utility using its own controls. A leftover LaunchAgent plist can also block installation. Move it out of `~/Library/LaunchAgents/` only after confirming its owner and stopping that service.
- **Interrupted operation** — A power loss or forced termination can leave a lock and recovery files under `~/Library/Application Support/`. Check that no operation is running and preserve any reported recovery directory before removing an empty `.three-finger-tabs.lock` with `rmdir`.

## Configure

The installer uses [the default gestures](Config/threefinger.example.json) above when it creates `~/.config/threefinger.json`. If you already have a configuration from [threefinger](https://github.com/firedev/threefinger), the installer preserves it. On a fresh install, Three Finger Tabs reverses threefinger’s default horizontal shortcuts and uses ANSI key positions. Edit the JSON to change directions or shortcuts. The optional top-level `threshold` defaults to `0.08` of the trackpad dimension along the swipe axis. See [Configuration.swift](Sources/Configuration.swift) for keys and modifiers.

Use one entry per gesture. Omit a gesture to disable its shortcut. At least one mapping is required, each with a nonempty `to` array. Use `"type": "basic"` or omit `type`. If specified, `threshold` must be greater than 0 and less than 1. Unknown properties, keys or modifiers invalidate the entire file.

After editing, run `make restart`. Validation errors leave the current process running. To preview the shortcuts without restarting, run the installed binary with `--validate`.

```sh
"$HOME/Library/Application Support/ThreeFingerTabs/three-finger-tabs" --validate
```

## Build and test without installing

Run `make` to compile or `make test check` to run the gesture simulations, device lifecycle checks, configuration checks and installation tests. The tests simulate launchd in a temporary home under `.build/`. Run `make stage` to inspect a staged installation, or `make clean` to remove build artifacts.

## How it works

The private MultitouchSupport framework supplies touch positions. A session event tap listens to scroll-wheel events. The utility posts shortcuts without subscribing to keyboard input. The daemon has no network or update code. Review changes before installing because Accessibility is a powerful permission.

Each uninterrupted three-finger contact gets a 45 ms window for a fourth finger to land. A quick flick can finish early if all fingers lift together. Dropping to one or two fingers cancels a pending shortcut. A fourth finger cancels recognition until all fingers lift.

Once two fingers move past the configured threshold, scrolling takes priority until all fingers lift. Lift your hand before starting a new swipe. A 65 ms release window and a renewable 200 ms momentum window catch trailing scroll events after a swipe.

At startup and after wake, the utility scans for trackpads. It clears pending swipes before reconnecting. If you connect a new trackpad while the Mac is awake, run `make restart` to rescan.

Raw touches and scroll events arrive separately. Early scroll movement can slip through, a late fourth finger can arrive after a shortcut, and another continuous scrolling device can be affected. A macOS update may break the private framework.

For a hardware check, use spare tabs. Try two-finger momentum before and after each swipe, briefly add a third finger mid-scroll, interrupt a downward swipe, then test all four shortcuts, four-finger Spaces and Mission Control, and sleep followed by wake. Simulations cannot verify these macOS interactions.

## Report a problem

[Open an issue](https://github.com/JelleWolbers/three-finger-tabs/issues) for Three Finger Tabs. Include the macOS and utility versions, the app you were using, and what happened when you swiped. Mention whether you used a built-in or external trackpad.

## Credits and license

Jelle Wolbers maintains Three Finger Tabs independently. The project began with [threefinger v1.2.0](https://github.com/firedev/threefinger/tree/v1.2.0) by Nick Ostrovsky, whose Swift implementation provided the foundation for recognizing swipes and sending shortcuts. The repository retains the original Git history.

The multitouch declarations in [Sources/mt.h](Sources/mt.h) come from [M5MultitouchSupport](https://github.com/mhuusko5/M5MultitouchSupport) by Mathew Huusko V.

Three Finger Tabs is distributed under the [MIT license](LICENSE). Include the license and [third-party notices](THIRD-PARTY-NOTICES.md) when redistributing the utility. See the [changelog](CHANGELOG.md) for the history of Three Finger Tabs.
