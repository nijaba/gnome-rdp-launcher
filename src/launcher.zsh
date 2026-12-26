#!/bin/zsh
# The app's program: connects to a GNOME desktop over RDP (Remote Login) with FreeRDP.
# - The RDP password comes from the Keychain and reaches FreeRDP through a pipe. printf is built
#   into zsh, so the password never shows in the process list, a file, the environment or the log.
# - This script becomes FreeRDP (exec), through a link inside the app, so FreeRDP belongs to this app's Dock icon.
# - Resources/watcher.zsh, started first, reconnects after a crash or a dead connection.
# Resources/settings.zsh holds the settings.
# Logs, in ~/Library/Logs: <SLUG>.log (FreeRDP; the last one is kept as .1) and <SLUG>-watch.log.

SECURITY=/usr/bin/security
OSASCRIPT=/usr/bin/osascript

app=${0:A:h:h:h}
name=${app:t:r}
source "$app/Contents/Resources/settings.zsh" || exit 1
freerdp=$app/Contents/MacOS/sdl-freerdp
log=~/Library/Logs/$SLUG.log

unset pw    # if the environment had a "pw", zsh would export ours too
[[ -e $log ]] && /bin/mv -f "$log" "$log.1"
print -r -- "=== $(date '+%F %T') start, pid $$ $1" >"$log"

fail() {
  $OSASCRIPT -e 'on run argv' -e 'display alert (item 1 of argv) message (item 2 of argv) as critical' -e 'end run' \
    "$name: $1" "$2"
  exit 1
}
[[ -x $freerdp ]] || fail "FreeRDP not found" "The app expects it at $(/usr/bin/readlink "$freerdp"). Is it still installed?"

# The watcher, in a session of its own, started before the password is read so it never holds it.
# $1 is "recovered" when the watcher itself reopened the app.
/usr/bin/perl -e 'use POSIX; fork and exit; setsid; exec @ARGV' \
  /bin/zsh "$app/Contents/Resources/watcher.zsh" $$ "$app" "$1" </dev/null >/dev/null 2>&1

# Window size: WINDOW_SIZE, or less if the main screen is smaller (menu bar, Dock and title bar taken off).
size=$($OSASCRIPT -l JavaScript -e 'function run(want) {
  ObjC.import("AppKit");
  const v = $.NSScreen.screens.objectAtIndex(0).visibleFrame;
  const c = $.NSWindow.contentRectForFrameRectStyleMask(v, 15).size;
  const even = n => Math.floor(n / 2) * 2;
  return even(Math.min(want[0], c.width)) + "x" + Math.floor(Math.min(want[1], c.height)) }' ${(s:x:)WINDOW_SIZE} 2>/dev/null)
[[ $size == <640->x<480-> ]] || size=$WINDOW_SIZE

pw=$($SECURITY find-generic-password -s "$KEYCHAIN_ITEM" -a "$RDP_USER" -w 2>/dev/null) ||
  fail "no saved password" $'Add it once in Terminal with:\n\n'"security add-generic-password -s ${(q-)KEYCHAIN_ITEM} -a ${(q-)RDP_USER} -w"

exec "$freerdp" /args-from:stdin >>"$log" 2>&1 < <(
  printf '%s\n' "/v:$RDP_HOST:$RDP_PORT" "/u:$RDP_USER" "/p:$pw" "/size:$size" "${FREERDP_OPTIONS[@]}")
