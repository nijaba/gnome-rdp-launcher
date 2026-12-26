# gnome-rdp-launcher

zsh scripts that make a Mac app which opens a GNOME desktop over RDP with FreeRDP and reconnects by itself.

- `docs/design.md` is the source of truth for behavior. Read it before changing code.
- `docs/known-issues.md` collects problems as they are found. `docs/test-plan.md` lists every test ID.

## Firm constraints

Decided by the owner. Ask before trading one away.

- The password never appears in the process list, a file, the environment or a log.
- No `+auto-reconnect`.
- Never reconnect after a quit. Never two watchers. An idle session isn't a dead one.
- Replace installed scripts with a move, never in place: zsh reads a running script as it goes.
- Don't lose crash recovery for a nicer icon.
- Ask before anything that disconnects a real session, and before replacing the owner's app. Keep the old one.
- Before killing a real FreeRDP in a test, make sure the login has finished: see the first known issue.
- No personal data in the repository, commit messages included. Exception: the GitHub handle in LICENSE and links.
- The repository is public (owner, 2026-12-26: release early, release often). Ask before merging a PR or releasing.
- A release: version in `install.sh`, `CHANGELOG.md`, a `v` tag, a GitHub release.

## Commands

```bash
zsh tests/run.zsh                       # everything, in about a minute
zsh tests/watcher_tests.zsh lost        # one group
```

`tests/personal.local` (ignored by git) holds one pattern per line that must not appear in the repository.
