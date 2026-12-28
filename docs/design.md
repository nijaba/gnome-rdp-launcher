# Design

The source of truth for behavior. Change it in the same commit as the code.

## Parts

| File | Becomes | Job |
| --- | --- | --- |
| `src/launcher.zsh` | `Contents/MacOS/<slug>` | Starts the watcher, reads the password, then becomes FreeRDP |
| `src/watcher.zsh` | `Contents/Resources/watcher.zsh` | Watches one FreeRDP, reconnects, and ends with it |
| `install.sh` | | Checks the settings, builds and signs the app, never overwrites |

## Dock icon

macOS identifies a process by where its program file is. If the launcher runs Homebrew's `sdl-freerdp` directly, the
Dock shows a second, generic `exec` icon. So the app holds a link, `Contents/MacOS/sdl-freerdp`, and the launcher
becomes FreeRDP (`exec`) through it. The app is signed ad hoc. `codesign --verify` accepts the link, `--strict` doesn't.

## Password

Keychain, then a shell variable that is never exported, then a pipe to `/args-from:stdin`. The watcher starts before
the password is read, so it never holds it.

## How FreeRDP ended

The watcher isn't FreeRDP's parent, so it can't ask for the exit code. macOS reports it once in the live system log
(`runningboardd`, "termination reported by launchd (domain, code, status)"), and the record isn't kept, so the watcher
listens the whole time.

| Seen | Meaning | Action |
| --- | --- | --- |
| Domain 2, any signal but HUP, INT, TERM | Crash, or Force Quit | Reset and reopen |
| HUP, INT or TERM | Asked to stop, or the Mac is shutting down | Nothing |
| Exit code 147, after a minute or more | Connection lost, message clicked away | Reset and reopen |
| Any other exit, such as 145 | Quit | Nothing |
| No record | Unknown | Nothing |

When the connection breaks, FreeRDP shows a message and waits for a click. The watcher sees the error in FreeRDP's log
(`ERRCONNECT_CONNECT_TRANSPORT_FAILED`), closes FreeRDP and reconnects without that click.

## Reset and reopen

1. Wait until the Mac is really awake (see below) and, after a lost connection, until the remote computer answers over
   SSH. Give up after at least 10 minutes awake.
2. Run `systemctl --user restart gnome-remote-desktop-handover` there.
3. Reopen the app, unless you already did. A session that was reopened and fails again within 10 minutes isn't
   reopened, unless its connection was lost and the Mac slept in between.

## After sleep or a network change

The watcher compares FreeRDP's local port with the connections the remote computer lists. "Dead" needs two checks in a
row. Traffic is never used: an idle desktop sends nothing, and an idle session isn't a dead one. If the remote computer
can't be reached, the answer is "unknown" and nothing is closed.

While it sleeps, a Mac also wakes for a few seconds at a time with its screen off (a dark wake). Reconnecting then gets
cut off, maybe in the middle of a login, so the watcher does nothing until `pmset -g systemstate` lists Graphics. If macOS
doesn't say, it assumes the Mac is awake.

FreeRDP's own `+auto-reconnect` isn't used, and the installer refuses it: two mechanisms would compete.

## Forgotten desktop

45 seconds after each start, the watcher asks once whether GNOME's service still lists your running desktop. If not,
every login would hang, so it shows what to try, safest first. It runs neither command itself: the
second needs an administrator password, and can make things worse.
Cause and details: [known issues](known-issues.md).
