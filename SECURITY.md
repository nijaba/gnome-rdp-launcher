# Security

- The password is read from the Keychain and piped to FreeRDP. The installer refuses a password in the settings.
- The default `/cert:tofu` trusts the remote computer's certificate the first time, and refuses a changed one.
- The app runs three things over SSH as you: a restart of your own hand-over helper, and two checks that only read.
- The app is signed ad hoc, not notarized: build it yourself rather than sharing the built app.
- `config.local.zsh` runs as a script when you install. Only use one you wrote.

To report a problem privately, use "Report a vulnerability" on the repository's Security tab.
