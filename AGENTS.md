# Working in this repository

- Use Conventional Commits for all new commits, including the first commit in a new branch. Use a lowercase type, optional scope, and a concise imperative subject, for example `fix(gestures): cancel pending swipes on fourth contact`.
- You may stage and commit cohesive changes locally without asking. Keep unrelated work separate, inspect the staged diff, run relevant checks, and use the configured Git author. Leave unrelated user edits alone.
- Never push. The user handles all pushes manually. Do not publish branches, tags, releases or pull requests on the user's behalf.
- Keep development builds isolated. Do not install, switch, restart, or remove a running service or change macOS permissions without explicit permission.
- Preserve native two-finger scrolling and four-finger system gestures. Send shortcuts to the focused application. Keep personal mappings in JSON.
- Run `make test` and `make check` after source or packaging changes. Describe any checks you could not run.
