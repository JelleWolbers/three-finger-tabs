# Change history

## Unreleased

- Rename the executable to `three-finger-tabs` and the login agent to `local.three-finger-tabs`. Keep the shared JSON configuration.

- Organize the Swift sources, gesture simulations and example configuration separately.
- Validate a chosen JSON file without updating daemon status.
- Add a local build, isolated packaging checks and guarded fresh-install scripts.

## 1.2.0+scroll.1

The original local build based on firedev/threefinger v1.2.0 added per-device swipe tracking, four-finger cancellation, continuous scroll and momentum filtering, and simulated checks. It removed the network-based reinstall command. The repository retains this build identifier until the first fork release.
