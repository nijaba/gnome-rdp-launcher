# Known issues

Add what you find here: what you see, why, and what to do.

## Logging in hangs after a connection broke during a login

**You see:** the login screen accepts your password, then nothing happens, every time.

**Try:** quit the app, run this on the remote computer over SSH, as your own user, then open the app again. It fixed a
similar problem in [GNOME issue 380](https://gitlab.gnome.org/GNOME/gnome-remote-desktop/-/work_items/380).

```bash
systemctl --user restart gnome-remote-desktop-handover
```

**If it still hangs,** quit the app, run this, and open the app again. It worked here, and the desktop kept running. But in
[GNOME issue 383](https://gitlab.gnome.org/GNOME/gnome-remote-desktop/-/work_items/383), the same command
caused this problem, and nothing brought the desktop back in Remote Login. So keep it as the last thing to try before a
restart of the computer or `gdm`, which closes your desktop.

```bash
sudo systemctl restart gnome-remote-desktop
```

**Why** (seen once, with gnome-remote-desktop 50.2; the explanation comes from its source code): when you log in, GNOME
moves your connection from the login screen to your running desktop. If the connection breaks at that moment, the service
gives up after 30 seconds and removes the client, and with it its only record of your desktop. Restarting
the service made it list the running session again. Restarting only the helper, as this app does after a crash, wasn't
enough.

**In this app:** it is detected, not prevented. The app shows both commands, 45 seconds after it opens. The check was
tried against a real computer, but the alert only with stand-ins.

## A freeze where both sides still list the connection isn't detected

**You see:** the picture stops, and nothing reconnects. Seen once, cause unknown.

**Do:** Force Quit the app. It counts as a crash, so the session comes back.

## Not tested with a real connection

- Waiting for a real wake during a night of short wakes. Tried only with stand-ins.
- A network drop without sleep. FreeRDP should report the same error as after a sleep.
- Intel Macs, other Linux distributions, and GNOME versions other than 50.

## It depends on things that can change

- The wording of a macOS system log message. If it changes, the app stops reconnecting after crashes, and never
  reconnects by mistake.
- What `pmset -g systemstate` lists. If it changes, the app may reconnect while the Mac is half asleep, or wait too long.
- FreeRDP's exit codes and one of its error messages.
