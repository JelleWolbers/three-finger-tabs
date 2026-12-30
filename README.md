# Three Finger Tabs

**Two fingers for scrolling. Three for tabs. Four for desktops.**

Switch tabs on your Mac the same way you switch desktops. Swipe three fingers **left** to move the content **left** (i.e. switch to the tab to the **right**) and vice versa. Once it’s muscle memory, you'll fly through tabs without moving the pointer.

![Safari with three tabs. Swipe left from GitHub to Wikipedia, up to open a fourth tab, down to close it and right to return to GitHub.](docs/assets/swipe.svg)

Works in any app (that uses these shortcuts). All swipes are configurable. Swipes are ignored when the desktop has focus.

<picture>
  <source media="(max-width: 600px)" srcset="docs/assets/gestures-compact.svg">
  <img src="docs/assets/gestures.svg" alt="Default swipes — left for next tab (⌘⇧]), right for previous tab (⌘⇧[), up for a new tab (⌘T), down to close (⌘W).">
</picture>

## Install

You’ll need an Apple silicon Mac, macOS 13 or later, and Apple Command Line Tools with Swift 6. Run `xcode-select --install` if needed.

In **System Settings → Trackpad → More Gestures**, set full-screen app switching, Mission Control and App Exposé to four fingers. Stop any other threefinger service before installing.

```sh
cd ~/code # or your preferred repo folder
git clone https://github.com/JelleWolbers/three-finger-tabs.git
cd three-finger-tabs
make install
```

Allow **three-finger-tabs** in **System Settings → Privacy & Security → Accessibility** (or **Device Control and Data Access**). Three Finger Tabs starts at login.

Run `make status` to check the installation. If you see `active, scroll filter on`, the utility is running and filtering out accidental scrolling during three-finger swipes. Otherwise, see [Troubleshooting](docs/help.md#troubleshooting).

**VS Code** — To open a new file with a swipe up, bind ⌘T to **File: New Untitled Text File** in Keyboard Shortcuts. This replaces **Go to Symbol in Workspace**. The other three swipes work by default.

**Privacy** — The utility uses Accessibility to filter stray scrolling and send shortcuts. It runs locally without recording keystrokes or making network requests.

## Optional Commands

Run these from the folder you cloned.

| Command | What it does |
| --- | --- |
| `make status` | Check the version and whether the utility is running. |
| `make restart` | Apply changes to `~/.config/three-finger-tabs-config.json`. |
| `make update` | Install the version in this folder. |
| `make rollback` | Restore the previous installation. |
| `make uninstall` | Remove the utility and keep your settings. |

[Change a gesture](docs/help.md#change-a-gesture) · [Update from GitHub](docs/help.md#update-or-remove) · [Troubleshooting](docs/help.md#troubleshooting)

## Credits

Maintained by Jelle Wolbers. Based on Nick Ostrovsky’s [threefinger](https://github.com/firedev/threefinger), with multitouch definitions from Mathew Huusko V’s [M5MultitouchSupport](https://github.com/mhuusko5/M5MultitouchSupport).

[MIT license](LICENSE) · [Third-party notices](THIRD-PARTY-NOTICES.md) · [Changelog](CHANGELOG.md) · [Report an issue](https://github.com/JelleWolbers/three-finger-tabs/issues)
