#!/bin/zsh
# watcher_tests.zsh <group>: the launcher and watcher in a throwaway app, with stand-ins for FreeRDP, SSH, lsof, the
# Keychain and alerts. Opens that app, but never your real one. Its logs go to the temporary folder too.
source ${0:A:h}/helpers.zsh
D=$T NAME="GRL test $$ $1"; SLUG=${${(L)NAME}// /-}
A="$T/Applications/$NAME.app"; C=$A/Contents; W=$D/watch.log; exe="$C/MacOS/sdl-freerdp"
print 1 >$D/waketime
full() { print 'Current System Capabilities are: CPU Graphics Audio Network ' >$D/power }
dark() { print 'Current System Capabilities are: CPU Network ' >$D/power }    # a dark wake: screen off, for a few seconds
full
print -r -- '#!/bin/zsh
print fake-password' >$D/security
print -r -- "#!/bin/zsh
[[ \$1 == -l ]] && exit
print -r -- \"\$@\" >>$D/alerts" >$D/osascript
print -r -- "#!/bin/zsh
print -r -- \"\$*\" >>$D/sshcalls
m=\$(<$D/mode)
[[ \$m == hang ]] && exec /bin/sleep 100
[[ \$m == down ]] && exit 255
[[ \"\$*\" == *Handovers* ]] && { [[ \$m == stranded ]] && print STRANDED || print TRACKED; exit }
[[ \"\$*\" == *restart* ]] && exit 0
[[ \$m == alive ]] && print '0 0 1.1.1.1:3390 2.2.2.2:5555 '
print '0 0 1.1.1.1:3390 2.2.2.2:55551 '; print LISTED" >$D/ssh
print -r -- "#!/bin/zsh
print -r -- \"\$*\" >>$D/lsofcalls
print 'n2.2.2.2:5555->1.1.1.1:3390'" >$D/lsof
print -r -- "#!/bin/zsh
{ ps -o command= -p \$\$; env } >$D/seen; cat >$D/stdin; code=145; TRAPUSR1() { exit \$code }; TRAPUSR2() { code=147; print -u2 -r -- '[1:2:3:4] ['\$\$':abc] [ERROR][x] - [y]: ERRCONNECT_CONNECT_TRANSPORT_FAILED [0x0002000D]' }; while :; do sleep 0.2; done" >$D/freerdp
chmod +x $D/{security,osascript,ssh,lsof,freerdp}
settings $T/c "APP_NAME=\"$NAME\"" RDP_PORT=3390 WINDOW_SIZE=800x600
install $T/c >/dev/null || { print "FAIL  could not install"; exit 1 }
# Point the installed scripts at the stand-ins, shorten the waits, keep the app out of the Dock, sign again
swap() { local f=$1 k; shift; for k in "$@"; do grep -q "^${k%%=*}=" $f || { print "FAIL  no ${k%%=*} in $f"; exit 1 }; sed -i '' "s|^${k%%=*}=[^#]*|$k |" $f; done }
swap $C/MacOS/$SLUG SECURITY=$D/security OSASCRIPT=$D/osascript log=$D/rdp.log
swap $C/Resources/watcher.zsh SSH=$D/ssh LSOF=$D/lsof OSASCRIPT=$D/osascript "WAKE=(/bin/cat $D/waketime)" "AWAKE=(/bin/cat $D/power)" RETRY=2 SETTLED=5 STRANDED=3 \
  wlog=$W rlog=$D/rdp.log lock=$D/lock
sed -i '' 's|alarm shift;|alarm(shift() > 0 ? 4 : 0);|' $C/Resources/watcher.zsh
plutil -insert LSUIElement -bool true $C/Info.plist; codesign --force --sign - $A 2>/dev/null

rdp() { pgrep -f "sdl-freerdp /args-from:stdin" | while read p; do [[ $(ps -o command= -p $p) == *"$exe"* ]] && print $p; done }
watch() { pgrep -f "watcher.zsh .*$A" }
up() { local i; for i in {1..100}; do [[ -n $(rdp) && $(rdp) != $1 && -n $(watch) ]] && grep -q "\[$(rdp)\] watching" $W && break; sleep 0.25; done; sleep 1.2; rdp }
stopall() { local p; for p in $(watch) $(rdp); do kill -9 $p; done }
fresh() { stopall; full; sleep 0.5; : >$D/alerts; : >$D/sshcalls; : >$W; print ${1:-alive} >$D/mode; open -g "$A"; P1=$(up) }
gone() { local i; for i in {1..60}; do [[ -z $(watch) ]] && return; sleep 0.25; done }
nosleep() { print $RANDOM$RANDOM >$D/waketime; sleep 3 }    # macOS reports a new wake time
resets() { grep -c restart $D/sshcalls || true }
trap stopall EXIT

case $1 in
 exits)
  fresh; ok "W1 one FreeRDP, one watcher" '[[ $(rdp | wc -l) -eq 1 && $(watch | wc -l) -eq 1 ]]'
  ok "W2 the watcher survives apart from the app" '[[ $(ps -o ppid= -p $(watch)) -eq 1 ]]'
  ok "W3 FreeRDP gets the password and settings by pipe" 'grep -qx /p:fake-password $D/stdin && grep -qx /v:linux.example:3390 $D/stdin && grep -qx /size:800x600 $D/stdin && grep -qx +clipboard $D/stdin'
  ok "W4 password not in arguments, environment or logs" '[[ -s $D/seen && -s $D/rdp.log ]] && ! grep -q fake-password $D/seen $D/rdp.log $W'
  kill -USR1 $P1; gone; ok "W5 normal quit: no reconnect, watcher gone" '[[ -z $(rdp) && $(resets) -eq 0 ]] && grep -q "a quit" $W'
  fresh; kill -TERM $P1; gone; ok "W6 TERM: no reconnect" '[[ -z $(rdp) && $(resets) -eq 0 ]]'
  fresh; kill -9 $P1; P2=$(up $P1); ok "W7 kill -9: one reset, reopened" '[[ -n $P2 && $P2 != $P1 && $(resets) -eq 1 && $(watch | wc -l) -eq 1 ]]'
  kill -9 $P2; gone; ok "W8 second crash: stops, alert" '[[ -z $(rdp) && $(resets) -eq 1 ]] && grep -q again $D/alerts' ;;
 more)
  fresh; kill -SEGV $P1; P2=$(up $P1); ok "W9 SEGV: one reset, reopened" '[[ -n $P2 && $P2 != $P1 && $(resets) -eq 1 ]]'
  fresh hang; kill -9 $P1; gone; ok "W10 SSH hangs: stops in time, alert, not reopened" '[[ -z $(rdp) ]] && grep -q "reset failed" $D/alerts'
  fresh; zsh $C/Resources/watcher.zsh $P1 "$A" & W2=$!; sleep 1; ok "W11 a second watcher waits, never watches" '[[ $(grep -c watching $W) -eq 1 ]]'; kill $W2 ;;
 lost)
  fresh; sleep 5; kill -USR2 $P1; P2=$(up $P1); ok "W12 connection breaks, no click: reset, reopened" '[[ -n $P2 && $P2 != $P1 && $(resets) -eq 1 ]]'
  fresh; sleep 5; kill -USR2 $P1; kill -USR1 $P1; P2=$(up $P1); ok "W13 message clicked away first: reset, reopened" '[[ -n $P2 && $P2 != $P1 && $(resets) -eq 1 ]]' ;;
 lost2)
  fresh down; sleep 5; kill -USR2 $P1; sleep 8; ok "W14 network still down: waits, no alert" '[[ -z $(rdp) && $(resets) -eq 0 && -n $(watch) ]] && ! grep -q "reset failed" $D/alerts'
  print alive >$D/mode; P2=$(up $P1); ok "W15 network back: reset, reopened" '[[ -n $P2 && $P2 != $P1 && $(resets) -eq 1 ]]'
  fresh; kill -USR2 $P1; sleep 0.3; kill -USR1 $P1; gone; ok "W16 never connected: left closed" '[[ -z $(rdp) && $(resets) -eq 0 ]]' ;;
 wake)
  fresh alive; sleep 3; ok "W17 no wake: no check" '! grep -q "connection:" $W'
  nosleep; sleep 4; ok "W18 after sleep, alive and silent: left alone" '[[ $(rdp) == $P1 && $(resets) -eq 0 ]] && grep -q "connection: alive" $W && grep -q iTCP:3390 $D/lsofcalls'
  print down >$D/mode; nosleep; sleep 3; ok "W19 after sleep, computer unreachable: left alone" '[[ $(rdp) == $P1 && $(resets) -eq 0 ]] && grep -q "connection: unknown" $W'
  print dead >$D/mode; P2=$(up $P1); ok "W20 then dead (another port listed): reset, reopened" '[[ -n $P2 && $P2 != $P1 && $(resets) -eq 1 && $(grep -c "connection: dead" $W) -eq 2 ]]' ;;
 stranded)
  fresh alive; sleep 4; ok "W21 desktop known: checked once, no alert" '[[ $(grep -c Handovers $D/sshcalls) -eq 1 && ! -s $D/alerts ]]'
  fresh stranded; sleep 6; ok "W22 desktop forgotten: one alert with the fix, nothing closed or reset" '[[ $(rdp) == $P1 && $(resets) -eq 0 && $(grep -c "will hang" $D/alerts) -eq 1 ]] && grep -qx "systemctl --user restart gnome-remote-desktop-handover" $D/alerts && grep -qx "sudo systemctl restart gnome-remote-desktop" $D/alerts' ;;
 dark)
  fresh; sleep 5; dark; nosleep; kill -USR2 $P1; sleep 6; ok "W23 connection breaks in a dark wake: nothing yet" '[[ $(rdp) == $P1 && $(resets) -eq 0 ]]'
  full; P2=$(up $P1); ok "W24 then a real wake: reset, reopened" '[[ -n $P2 && $P2 != $P1 && $(resets) -eq 1 ]]'
  fresh dead; dark; nosleep; sleep 5; ok "W25 dead connection in a dark wake: not even checked" '[[ $(rdp) == $P1 && $(resets) -eq 0 ]] && ! grep -q "connection:" $W' ;;
 dark2)
  fresh down; sleep 5; kill -USR2 $P1; sleep 3; dark; print alive >$D/mode; sleep 9; ok "W26 back to sleep while reconnecting: not reopened" '[[ -z $(rdp) && $(resets) -eq 0 && -n $(watch) ]]'
  full; P2=$(up $P1); ok "W27 then a real wake: reset, reopened" '[[ -n $P2 && $P2 != $P1 && $(resets) -eq 1 ]]' ;;
 again)
  fresh; sleep 5; kill -USR2 $P1; P2=$(up $P1); sleep 5; nosleep; kill -USR2 $P2; P3=$(up $P2); ok "W28 lost again soon, but after a sleep: reopened again" '[[ -n $P3 && $P3 != $P2 && $(resets) -eq 2 ]] && ! grep -q "display alert" $D/alerts' ;;
 again2)
  fresh; sleep 5; kill -USR2 $P1; P2=$(up $P1); sleep 5; kill -USR2 $P2; gone; ok "W29 lost again soon without a sleep: stops, alert" '[[ -z $(rdp) && $(resets) -eq 1 ]] && grep -q again $D/alerts'
  fresh; kill -9 $P1; P2=$(up $P1); nosleep; kill -9 $P2; gone; ok "W30 crashed again soon, even after a sleep: stops, alert" '[[ -z $(rdp) && $(resets) -eq 1 ]] && grep -q again $D/alerts' ;;
 *) print "FAIL  unknown group: $1"; exit 1 ;;
esac
exit $FAILED
