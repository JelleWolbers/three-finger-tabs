# Three Finger Tabs help

Run commands from the folder you cloned.

## Change a gesture

Edit `~/.config/three-finger-tabs-config.json` and run `make restart`. If the file is invalid, the current settings stay active.

- **Disable a swipe** by removing its entry from `manipulators`. Keep at least one entry.
- **Change a shortcut** by editing its `key_code` and `modifiers`. Keys use US ANSI positions, so other layouts may behave differently.
- **Require a longer swipe** by adding `"threshold": 0.12,` before `"manipulators"`. This raises the minimum travel from 8% to 12% of the trackpad’s width or height.

Compare your settings with the [defaults](../Config/three-finger-tabs-config.json) if left and right seem reversed.

## Update or remove

On a clean copy of `main`, review the [changelog](../CHANGELOG.md) before updating.

```sh
git pull --ff-only && make update
```

Install and update preserve your current settings. If the current configuration file is missing, they copy settings from the previous version when available.

Use `make rollback` to restore the previous installation. A rollback to a build from before 0.4.0 uses the original configuration file again. macOS may ask you to approve Accessibility again after either change.

`make uninstall` removes the utility and its backup, keeping your configuration.

## Troubleshooting

**Missing Command Line Tools** — Run `xcode-select --install` in Terminal. Once installation finishes, retry the setup commands.

**Conflicting service** — Stop any other `threefinger` service and disable its login item before installing.

**Swiping down sends ⌘W by default.** Some apps close the whole window, especially on the last tab. Try it on a spare tab first.

For other problems, start with `make status`. If you see `active, scroll filter on`, the utility is running and filtering out accidental scrolling during three-finger swipes.

- **Waiting for Accessibility** — Add the installed executable in Privacy & Security. Press ⌘⇧G in the file picker and paste `~/Library/Application Support/ThreeFingerTabs/three-finger-tabs`.
- **No trackpad detected** — Check the connection and Input Monitoring. Run `make restart` after connecting a new trackpad.
- **Active, but the wrong action happens** — Try the keyboard shortcut directly in the same app. Shortcuts vary by app and keyboard layout.

The utility relies on a private macOS framework that can change with system updates. When [reporting an issue](https://github.com/JelleWolbers/three-finger-tabs/issues), include your macOS version, utility version, app and trackpad model.
