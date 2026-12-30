# Changelog

All notable changes to Three Finger Tabs are recorded here using [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.0.0] - 2026-12-30

First stable release of Three Finger Tabs for Apple silicon Macs. Swipe with three fingers to switch, open, and close tabs in apps that support the configured shortcuts.

Gesture behavior and configuration are unchanged from 0.4.2. Existing settings carry over automatically.

## [0.4.2] - 2026-12-30

### Changed

- When Accessibility access is missing, `make update` now shows how to remove and re-add the executable in System Settings.

## [0.4.1] - 2026-12-30

### Fixed

- Ignore all four swipes when the desktop has focus so swiping up no longer opens the Fonts panel.

## [0.4.0] - 2026-12-29

### Changed

- Settings now live in `~/.config/three-finger-tabs-config.json`. Install and update copy the previous configuration file only if the new file is missing. Older builds still use the original file after rollback.

## [0.3.1] - 2026-12-29

### Changed

- Building from source now requires a Swift 6 compiler. Existing JSON files, swipe directions and timing thresholds are unchanged.

### Fixed

- Release the previous trackpad list when reconnecting after wake. Clear pending gestures before stopping devices and ignore late frames from devices that are no longer registered.

## [0.3.0] - 2026-12-29

### Added

- Update a managed installation from a local checkout with `make update`. An identical build and service configuration leave the running utility alone.
- Use `make rollback` to switch back to the previous executable, login agent and license files without replacing your JSON.
- Check the installed version and active process with `make status`. Apply configuration changes with `make restart` after automatic validation.

### Changed

- The [service manager](Scripts/manage.sh) replaces the separate installation and removal scripts. Use the Makefile commands for all operations.
- Installation and updates distinguish a pending Accessibility approval from an active or failed startup.

### Fixed

- Clean up failed registrations and try to restore the previous installation when an update fails to start.
- Preserve unrelated files on removal and allow reinstallation when those files remain.
- Reject stale reports from earlier process IDs when verifying activation.

## [0.2.0] - 2026-12-29

### Added

- Switch tabs with horizontal three-finger swipes, open a tab with an upward swipe and close it with a downward swipe. The focused app receives the shortcut.
- Filter unwanted scrolling and trailing momentum during three-finger swipes. Leave four-finger gestures to macOS.
- Build from source, test in isolation and install a per-user login agent. Uninstalling preserves the shared configuration.
- Show readable shortcuts and the movement threshold with `--validate`. Report startup problems with `--check`.

### Changed

- Fresh installations use natural horizontal navigation. Swipe left for the tab on the right. Existing installations keep their swipe mappings.
- Rename the executable from `threefinger-local` to `three-finger-tabs` and the login agent from `local.threefinger` to `local.three-finger-tabs`. The installer supports fresh installations only.
- **Configuration compatibility** — Invalid entries now fail the entire configuration. Remove unknown fields, duplicate gestures and empty action lists. Set the threshold strictly between 0 and 1.
- Use independent fork versions. The earlier local prototype identified itself as `1.2.0+scroll.1` after [upstream v1.2.0](https://github.com/firedev/threefinger/tree/v1.2.0).

### Fixed

- Cancel pending shortcuts when a swipe drops to one or two fingers. Restart the fourth-finger delay on each new three-finger contact.
- Keep an established two-finger scroll from triggering a shortcut when another finger touches the pad.
- Remove an extra login agent argument that prevented startup on some installations.
- Stop repeatedly launching after a handled configuration or startup failure. Allow time for trackpad detection at login and after wake.

### Removed

- Remove upstream’s network-based reinstall command. Updates are manual.
