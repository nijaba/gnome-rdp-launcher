# Changelog

In the format of [Keep a Changelog](https://keepachangelog.com/).

## Unreleased

### Changed
- When logging in will hang, the alert and the known issues suggest a safer command first, and warn that the `sudo` one
  can cause the same problem.

## 0.1.1 (2026-12-27)

### Fixed
- The app could give up overnight. A sleeping Mac wakes for a few seconds at a time with its screen off, and the app
  reconnected then, only to be cut off by the next sleep. It now waits until the Mac is really awake.
- A connection lost again within 10 minutes is reconnected if the Mac slept in between. Repeated crashes still stop it.

## 0.1.0 (2026-12-26)

### Added
- `install.sh` makes a Mac app from a settings file, with one Dock icon and the password in the Keychain.
- Reconnects after a crash, a lost connection or a sleep, and stays closed after a quit.
- Shows the fix when GNOME's service forgot a running desktop, which makes every login hang.
