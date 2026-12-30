# Three Finger Tabs

**Two fingers for scrolling. Three for tabs. Four for desktops.**

Switch tabs on your Mac the same way you switch desktops. Once it’s muscle memory, you’ll fly through tabs without moving the pointer.

![Safari with three tabs. Swipe left from GitHub to Wikipedia, up to open a fourth tab, down to close it and right to return to GitHub.](docs/assets/swipe.svg)

Swipes trigger keyboard shortcuts and work across apps that support them. [All gestures are configurable.](docs/help.md#change-a-gesture)

<picture>
  <source media="(max-width: 600px)" srcset="docs/assets/gestures-compact.svg">
  <img src="docs/assets/gestures.svg" alt="Default swipes — left for next tab (⌘⇧]), right for previous tab (⌘⇧[), up for a new tab (⌘T), down to close (⌘W).">
</picture>

## Install

Requires an Apple silicon Mac running macOS Sonoma 14.5 or later and Apple’s Command Line Tools with Swift 6 or later.

1. **Configure your trackpad**

   In **System Settings → Trackpad → More Gestures**, set full-screen app switching, Mission Control and App Exposé to **four fingers**.

2. **Install Three Finger Tabs**

   Run the following in Terminal.

   ```sh
   git clone https://github.com/JelleWolbers/three-finger-tabs.git
   cd three-finger-tabs
   make install
   ```

3. **Grant Accessibility access**

   Allow **three-finger-tabs** in **System Settings → Privacy & Security → Accessibility** (or **Device Control and Data Access**). Three Finger Tabs uses Accessibility to send shortcuts and prevent accidental scrolling. It runs locally without recording keystrokes or making network requests.

Three Finger Tabs starts automatically at login.

> [!TIP]
> **VS Code** — Bind ⌘T to **File: New Untitled Text File** in Keyboard Shortcuts to open a new file with a swipe up. This overrides the default ⌘T shortcut for **Go to Symbol in Workspace**.

## Optional Commands

Run these as needed from the folder you cloned.

| Command | What it does |
| --- | --- |
| `make status` | Check the version and whether the utility is running. |
| `make restart` | Apply changes to `~/.config/three-finger-tabs-config.json`. |
| `make update` | Install the version in this folder. macOS may ask you to grant Accessibility access again. |
| `make rollback` | Restore the previous installation. |
| `make uninstall` | Remove the utility and keep your settings. |

[Change a gesture](docs/help.md#change-a-gesture) · [Update from GitHub](docs/help.md#update-or-remove) · [Troubleshooting](docs/help.md#troubleshooting)

## Credits

Maintained by Jelle Wolbers. Based on Nick Ostrovsky’s [threefinger](https://github.com/firedev/threefinger), with multitouch definitions from Mathew Huusko V’s [M5MultitouchSupport](https://github.com/mhuusko5/M5MultitouchSupport).

[MIT license](LICENSE) · [Third-party notices](THIRD-PARTY-NOTICES.md) · [Changelog](CHANGELOG.md) · [Report an issue](https://github.com/JelleWolbers/three-finger-tabs/issues)
