# gnome-rdp-launcher

Makes a small Mac app that opens your GNOME desktop over RDP with [FreeRDP](https://www.freerdp.com), and brings the
session back by itself after a crash, a lost connection or a sleep.

- **One Dock icon.** FreeRDP belongs to the app: one icon with your name and picture, and clicking it brings the window
  forward.
- **It reconnects.** After a crash or a dead connection it restarts GNOME's hand-over helper over SSH and reopens the
  app, once. If that fails again within 10 minutes, it stops and tells you.
- **It stays closed when you quit.**
- **The password stays in the Keychain.** It reaches FreeRDP through a pipe, never through the process list, a file, the
  environment or a log.

An early release of a personal project, shared as it is: read the [known issues](docs/known-issues.md) first. Not made or supported by the FreeRDP or GNOME projects.

## Requirements

- macOS 13 or later, and FreeRDP: `brew install freerdp`. Use 3.34.2 or later: earlier 3.34 versions can crash when GNOME
  moves you from the login screen to your desktop
  ([FreeRDP issue 14531](https://github.com/FreeRDP/FreeRDP/issues/14531)).
- A computer running GNOME with **Remote Login** on (Settings > System > Remote Desktop).
- SSH from the Mac to that computer that works without a password prompt, as the same user.

Tested on one setup: macOS 27.3 on Apple silicon, FreeRDP 3.35.0, and Ubuntu 26.04 with gnome-remote-desktop 50.2.

## Install

```bash
git clone https://github.com/nijaba/gnome-rdp-launcher.git
cd gnome-rdp-launcher
cp config.example.zsh config.local.zsh
```

Edit `config.local.zsh` (git ignores it), then:

```bash
./install.sh
```

It makes `~/Applications/<APP_NAME>.app` and prints the command that saves your remote login password in the Keychain.
Run that once, then open the app.

To change a setting or update, quit the app and run `./install.sh --replace`. The old app is kept in
`~/Library/Application Support/gnome-rdp-launcher`.

## Good to know

- **Quit or close the window to stop.** Force Quit counts as a crash, so the app comes back.
- **The microphone:** macOS gives permission to FreeRDP, not to this app, and may ask again after a FreeRDP update.
- **Logs** are in `~/Library/Logs`: `<name>.log` from FreeRDP, and `<name>-watch.log`, which says why it did or didn't
  reconnect.
- **If logging in hangs**, see [known issues](docs/known-issues.md).

## Remove it

Quit the app and move it to the Trash. Delete its password in Keychain Access and its logs in `~/Library/Logs`.

## How it works

See [docs/design.md](docs/design.md). `zsh tests/run.zsh` runs the tests, in about a minute, without a remote computer.
