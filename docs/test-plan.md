# Test plan

`zsh tests/run.zsh` runs everything with stand-ins, in about a minute. It opens throwaway apps that stay out of the
Dock, and never touches your real app or a remote computer.

| ID | What it checks |
| --- | --- |
| I1 | no settings file: says what to do |
| I2 | wrong settings: every problem listed, nothing made |
| I3 | a password or auto-reconnect option is refused, without showing it |
| I4 | makes a signed app, with the link to FreeRDP |
| I5 | odd characters in settings survive |
| I6 | an existing app needs --replace |
| I7 | --replace keeps the old app |
| I8 | an app it didn't make is left alone |
| I9 | leaves no build folder behind |
| W1 | one FreeRDP, one watcher |
| W2 | the watcher survives apart from the app |
| W3 | FreeRDP gets the password and settings by pipe |
| W4 | password not in arguments, environment or logs |
| W5 | normal quit: no reconnect, watcher gone |
| W6 | TERM: no reconnect |
| W7 | kill -9: one reset, reopened |
| W8 | second crash: stops, alert |
| W9 | SEGV: one reset, reopened |
| W10 | SSH hangs: stops in time, alert, not reopened |
| W11 | a second watcher waits, never watches |
| W12 | connection breaks, no click: reset, reopened |
| W13 | message clicked away first: reset, reopened |
| W14 | network still down: waits, no alert |
| W15 | network back: reset, reopened |
| W16 | never connected: left closed |
| W17 | no wake: no check |
| W18 | after sleep, alive and silent: left alone |
| W19 | after sleep, computer unreachable: left alone |
| W20 | then dead (another port listed): reset, reopened |
| W21 | desktop known: checked once, no alert |
| W22 | desktop forgotten: one alert with the fix, nothing closed or reset |
| W23 | connection breaks in a dark wake: nothing yet |
| W24 | then a real wake: reset, reopened |
| W25 | dead connection in a dark wake: not even checked |
| W26 | back to sleep while reconnecting: not reopened |
| W27 | then a real wake: reset, reopened |
| W28 | lost again soon, but after a sleep: reopened again |
| W29 | lost again soon without a sleep: stops, alert |
| W30 | crashed again soon, even after a sleep: stops, alert |

## By hand, with the real FreeRDP

Stand-ins can't prove these. Run them after a FreeRDP or macOS update. Numbers 3 to 6 disconnect you.

1. One Dock icon with a dot, and clicking it brings the window forward.
2. Sound and microphone work.
3. Quit from the Dock, and close with the red button: the app stays closed.
4. `kill -9` on `sdl-freerdp`: the session comes back once.
5. Sleep long enough for the connection to die, then wake: the session comes back by itself.
6. Turn the network off for a few minutes, without sleep: the session comes back once the network does.
7. Leave the Mac asleep overnight, on battery: in the morning the session comes back once, and `<name>-watch.log` shows no
   `reopening` while the screen was off.
