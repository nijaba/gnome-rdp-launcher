#!/bin/zsh
# watcher.zsh <FreeRDP pid> <app> [recovered]
# Watches one FreeRDP and ends with it. It isn't FreeRDP's parent, so it learns how FreeRDP ended from the system log,
# live: runningboardd reports "termination reported by launchd (domain, code, status)". Domain 2 is a signal.
# That record isn't kept, so it must be listened to the whole time. When in doubt, it does nothing.
zmodload zsh/system zsh/datetime

LOG=/usr/bin/log
OSASCRIPT=/usr/bin/osascript
SSH=/usr/bin/ssh
LSOF=/usr/sbin/lsof
OPEN=/usr/bin/open
NWI=(/usr/sbin/scutil --nwi)
WAKE=(/usr/sbin/sysctl -n kern.waketime)    # when the Mac last woke: changes even after a sleep of a second
AWAKE=(/usr/bin/pmset -g systemstate)       # lists Graphics only when the Mac is really awake
RETRY=15     # seconds before the next connection check while one is due; doubles, up to 5 minutes, if unreachable
SETTLED=60   # seconds after which a failed connection is a lost one, not one that never started
STRANDED=45  # seconds after which to check that the remote computer still knows the desktop (see stranded)
FRESH=600    # a recovered session that lasted this long may be recovered again

pid=$1 app=$2 recovered=$3
[[ $pid == <2-> && -d $app ]] && source "$app/Contents/Resources/settings.zsh" || exit 2
name=${app:t:r}
wlog=~/Library/Logs/$SLUG-watch.log
rlog=~/Library/Logs/$SLUG.log    # FreeRDP's
[[ -n $(/usr/bin/find "$wlog" -size +512k 2>/dev/null) ]] && /bin/mv -f "$wlog" "$wlog.1"
exec 2>>"$wlog"    # its own errors
say() { print -r -- "$(date '+%F %T') [$pid] $*" >>"$wlog" }

# One watcher at a time. The previous one may still be finishing: wait for it a little.
lock=~/Library/Caches/$SLUG-watch.lock
: >>"$lock"
zsystem flock -t 40 "$lock" || { say "another watcher is running: not starting"; exit 1 }

notify() {
  $OSASCRIPT -e 'on run argv' -e 'display notification (item 2 of argv) with title (item 1 of argv)' -e 'end run' "$name" "$1"
}
stop() {    # the end, with an alert
  say "$1"
  $OSASCRIPT -e 'on run argv' -e 'display alert (item 1 of argv) message (item 2 of argv) as critical' -e 'end run' \
    "$name: $1" "$2 Details are in ~/Library/Logs/$SLUG-watch.log."
  exit 1
}
# ConnectTimeout doesn't cover Tailscale asking to sign in again, so the whole command gets a time limit.
remote() { /usr/bin/perl -e 'alarm shift; exec @ARGV' 25 $SSH -o BatchMode=yes -o ConnectTimeout=10 "$SSH_HOST" "$1" </dev/null }
alive() { kill -0 $pid 2>/dev/null }
# While it sleeps, a Mac wakes for a few seconds at a time with the screen off. Reconnecting then is cut off by the next
# sleep, maybe in the middle of a login, so everything waits for a real wake. If macOS doesn't say, assume it's awake.
awake() { local s=$($AWAKE 2>/dev/null); [[ $s != *"Capabilities are:"* || $s == *Graphics* ]] }
slept() { [[ $($WAKE 2>/dev/null) != $first ]] }    # since this watcher started
reopened() { /usr/bin/pgrep -f "^$app/Contents/MacOS/" >/dev/null && { say "already reopened: leaving it"; exit 0 } }

# FreeRDP writes this at once when its connection breaks, then shows a message and waits for a click. A quit gives
# ERRCONNECT_CONNECT_CANCELLED instead.
lost() {
  (( EPOCHSECONDS - started >= SETTLED )) &&
    /usr/bin/grep -q "\[$pid:.*ERRCONNECT_CONNECT_TRANSPORT_FAILED" "$rlog" 2>/dev/null
}
close_rdp() {    # closes a FreeRDP whose connection is gone
  local i
  kill -TERM $pid 2>/dev/null; for i in {1..10}; do alive || break; sleep 0.5; done
  alive && kill -KILL $pid; sleep 1
}

recover() {    # $1: what happened; $2: wait, for a lost connection: wait until the remote computer can be reached
  local i=0
  say "$1"
  [[ $recovered == recovered ]] && (( EPOCHSECONDS - started < FRESH )) && ! { [[ $2 == wait ]] && slept } &&
    stop "$1 again" "It had just been reconnected, so it was not reconnected again."
  notify "$1. Resetting the remote desktop handover and reconnecting…"
  # The network may not be back yet, and the Mac may go back to sleep. Only time awake counts towards giving up.
  until awake && { [[ $2 != wait ]] || remote true >/dev/null 2>&1 } && awake; do
    reopened
    awake && (( ++i >= 120 )) && break
    sleep 5
  done
  remote 'systemctl --user restart gnome-remote-desktop-handover' >>"$wlog" 2>&1 ||
    stop "reset failed" "$1, and the remote desktop helper on $RDP_HOST could not be restarted over SSH."
  sleep 2
  reopened
  say "reopening"
  $OPEN "$app" --args recovered
  exit 0
}

# Prints alive, dead or unknown. Dead only if this Mac has a connection that the remote computer says it doesn't have. A silent
# connection is normal (an idle desktop sends nothing), so traffic is never used.
connection() {
  local port peers
  port=$($LSOF -nP -a -p $pid -iTCP:$RDP_PORT -sTCP:ESTABLISHED -Fn 2>/dev/null | /usr/bin/sed -n 's/^n.*:\([0-9]*\)->.*/\1/p')
  [[ $port == <1-> ]] || { print unknown; return }
  peers=$(remote "ss -Htn state established 'sport = :$RDP_PORT' && echo LISTED" 2>/dev/null)
  [[ $peers == *LISTED ]] || { print unknown; return }
  [[ $peers == *:${port}[[:space:]]* ]] && print alive || print dead
}

# If the connection breaks in the middle of a login, GNOME's system service can forget a desktop that is still running.
# Every later login then hangs, and fixing it may take an administrator there. (Seen with gnome-remote-desktop 50.2.)
# True only if the remote computer has a remote desktop of ours that its service doesn't list.
stranded() {
  [[ $(remote '
    known=$(busctl --system tree org.gnome.RemoteDesktop --list --no-pager) || exit
    for s in $(loginctl list-sessions --no-legend | awk -v u="$(id -u)" "\$2 == u { print \$1 }"); do
      case $(loginctl show-session "$s" -p Class -p Remote -p Type | sort | tr "\n" " ") in
        "Class=user Remote=yes Type=wayland "|"Class=user Remote=yes Type=x11 ") ;;
        *) continue ;;
      esac
      echo "$known" | grep -q "/Handovers/session$s\$" || { echo STRANDED; exit; }
    done; echo TRACKED' 2>/dev/null) == STRANDED ]]
}

started=$EPOCHSECONDS first=$($WAKE 2>/dev/null)
coproc $LOG stream --style compact --predicate \
  "process == 'runningboardd' AND eventMessage CONTAINS ':$pid] termination reported by launchd'" 2>/dev/null
stream=$!
trap 'kill $stream 2>/dev/null' EXIT
say "watching $app $recovered"

checked=0 record= due=0 dead=0 next=0 wait=$RETRY woke=$first net=$($NWI 2>/dev/null)
while alive; do
  if ! read -t 2 -p line; then
    kill -0 $stream 2>/dev/null || sleep 2
  elif [[ $line == *"termination reported by launchd"* && $line != Filtering* ]]; then
    record=$line; break
  fi
  lost && awake && { close_rdp; recover "The connection was lost" wait }
  if (( ! checked && EPOCHSECONDS - started >= STRANDED )) && awake; then
    checked=1
    if stranded; then
      say "stranded: $RDP_HOST lost track of the running desktop"
      $OSASCRIPT -e 'on run argv' -e 'display alert (item 1 of argv) message (item 2 of argv) as critical' -e 'end run' \
        "$name: logging in will hang" "Your desktop on $RDP_HOST is still running, but its remote desktop service lost track of it. Quit $name, run this on $RDP_HOST as your own user, then open $name again:"$'\n\nsystemctl --user restart gnome-remote-desktop-handover\n\n'"If logging in still hangs, do the same with the command below. It can also make this worse, so try it last:"$'\n\nsudo systemctl restart gnome-remote-desktop\n\n'"Don't restart $RDP_HOST or its login manager: that would close your desktop." &
    fi
  fi
  now=$($WAKE 2>/dev/null)
  [[ $now == $woke ]] || { woke=$now; say "the Mac woke up: checking the connection"; due=1 dead=0 next=0 wait=$RETRY }
  if (( EPOCHSECONDS % 10 < 2 )); then
    now=$($NWI 2>/dev/null)
    [[ $now == $net ]] || { net=$now; say "the network changed: checking the connection"; due=1 dead=0 next=0 wait=$RETRY }
  fi
  if (( due && EPOCHSECONDS >= next )) && awake; then
    state=$(connection)
    alive || continue
    say "connection: $state"
    next=$(( EPOCHSECONDS + RETRY ))
    case $state in
      alive) due=0 dead=0 ;;
      dead) (( ++dead < 2 )) && next=$(( EPOCHSECONDS + 5 )) || { close_rdp; recover "The connection was lost" wait } ;;
      *) dead=0 next=$(( EPOCHSECONDS + wait )) wait=$(( wait * 2 > 300 ? 300 : wait * 2 )) ;;
    esac
  fi
done

# FreeRDP ended. Its record may still be on its way.
for i in {1..5}; do
  [[ -n $record ]] && break
  read -t 1 -p line && [[ $line == *"termination reported by launchd"* && $line != Filtering* ]] && record=$line
done
if [[ $record =~ 'launchd \(([0-9]+), ([0-9]+), ([0-9]+)\)' ]]; then
  if (( match[1] == 2 )); then
    # HUP, INT and TERM are someone asking it to stop, or the Mac shutting down
    (( match[2] == 1 || match[2] == 2 || match[2] == 15 )) && { say "stopped by signal $match[2]: a quit"; exit 0 }
    recover "FreeRDP crashed (signal $match[2])"
  fi
  # Exit code 147, if the message was clicked away first
  (( match[3] >> 8 == 147 )) && (( EPOCHSECONDS - started >= SETTLED )) && recover "The connection was lost" wait
  say "ended by itself (status $match[3]): a quit"
else
  say "ended, but no record of how: not reconnecting"
fi
