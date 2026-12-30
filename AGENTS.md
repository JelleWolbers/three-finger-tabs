# Working on Three Finger Tabs

## Scope

- Keep this a small, polished macOS utility for controlling tabs with three fingers. Prefer features that improve reliability, accessibility or ease of use for that task. Avoid expanding into general gesture automation.
- Preserve native two-finger scrolling and momentum, four-finger system gestures and focused-app shortcuts. Keep mappings in JSON and preserve existing user configuration.
- Prefer Swift and system frameworks. Keep recognition independent of macOS input APIs so synthetic tests can exercise it without sending shortcuts.

## Development and safety

- Treat reviews and advice as read-only unless the user asks for changes. Make focused changes and leave unrelated edits alone.
- Keep builds and tests isolated. Get explicit permission before installing, switching, restarting or removing a service, or changing macOS permissions. Never run two active gesture daemons together.
- Never record raw keyboard input. Keep raw touch samples out of logs. Do not introduce telemetry, networking or automatic updates without explicit approval.
- Add regression tests for fixes. Run `make test check` after source or packaging changes. Report any checks you could not run, and distinguish simulations from physical trackpad tests.

## Documentation and versions

- Update the README for changes to setup, configuration or behavior. Preserve copyright, licensing and third-party notices in source and installed copies.
- Use [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Record user-visible changes in `CHANGELOG.md`. Reserve `Unreleased` for changes without an assigned version. Group them under Added, Changed, Deprecated, Removed, Fixed or Security. Omit empty categories. Write for users, without copying commit messages.
- Bump `VERSION` once per cohesive batch of user-facing changes. Use a patch bump for fixes and a minor bump for new functionality or breaking changes during 0.x. Document incompatibilities. Documentation-only and test-only changes need no bump.
- In the same commit that bumps `VERSION`, add or move the relevant entries to a dated `## [X.Y.Z] - YYYY-MM-DD` section, newest first. Retain `Unreleased` at the top. Before committing, verify that the newest dated heading and `--version` both match `VERSION`. Keep upstream versions separate.

## Git

- Use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/) with a lowercase type, optional scope and concise imperative subject, for example `fix(gestures): cancel interrupted swipes`.
- You may stage and commit cohesive requested work locally without asking. Review the staged diff, run relevant checks and use the configured Git author.
- Leave pushes to the maintainer unless the user explicitly requests a push for the current task. Never push to upstream or force-push. Pushing commits does not authorize creating tags, releases or pull requests.
