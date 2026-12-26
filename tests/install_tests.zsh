#!/bin/zsh
# The installer, in a temporary HOME. Never opens an app.
source ${0:A:h}/helpers.zsh
print '#!/bin/sh' >$T/freerdp; chmod +x $T/freerdp
A="$T/Applications/My Linux.app"; R=$A/Contents/Resources

out=$(install $T/none 2>&1); rc=$?
ok "I1 no settings file: says what to do" '(( rc )) && [[ $out == *config.example* && ! -e $T/Applications ]]'
print 'APP_NAME="a/b" RDP_PORT=x WINDOW_SIZE=big' >$T/bad; out=$(install $T/bad 2>&1); rc=$?
ok "I2 wrong settings: every problem listed, nothing made" '(( rc )) && [[ $out == *APP_NAME*RDP_HOST*RDP_USER*RDP_PORT*WINDOW_SIZE* && ! -e $T/Applications ]]'
for o in /p:secret +auto-reconnect; do
  settings $T/c 'APP_NAME="My Linux"' "FREERDP_OPTIONS=($o)"; out=$(install $T/c 2>&1); rc=$?
  ok "I3 $o is refused, without showing it" '(( rc )) && [[ $out == *"must not"* && $out != *secret* && ! -e $A ]]'
done
settings $T/c 'APP_NAME="My Linux"' "KEYCHAIN_ITEM=\"it's \\\$HOME\"" 'FREERDP_OPTIONS=(+clipboard "/drive:a b,/tmp")'
out=$(install $T/c 2>&1); rc=$?
ok "I4 makes a signed app, with the link to FreeRDP" '(( rc == 0 )) && codesign --verify $A && [[ $(readlink $A/Contents/MacOS/sdl-freerdp) == $T/freerdp ]]'
ok "I5 odd characters in settings survive" '( source $R/settings.zsh; [[ $KEYCHAIN_ITEM == "it'\''s \$HOME" && $#FREERDP_OPTIONS -eq 2 && $FREERDP_OPTIONS[2] == "/drive:a b,/tmp" && $SSH_HOST == alex@linux.example ]] )'
out=$(install $T/c 2>&1); rc=$?; ok "I6 an existing app needs --replace" '(( rc )) && [[ $out == *--replace* ]]'
touch $R/old; out=$(install --replace $T/c 2>&1); rc=$?
ok "I7 --replace keeps the old app" '(( rc == 0 )) && [[ ! -e $R/old && -n $(print $T/Library/Application\ Support/gnome-rdp-launcher/*.app.bak/Contents/Resources/old(N)) ]]'
settings $T/c APP_NAME=Other; mkdir -p $T/Applications/Other.app/Contents; out=$(install --replace $T/c 2>&1); rc=$?
ok "I8 an app it didn't make is left alone" '(( rc )) && [[ $out == *"left alone"* && ! -e $T/Applications/Other.app/Contents/MacOS ]]'
ok "I9 leaves no build folder behind" '[[ -z $(print $T/Applications/.gnome*(N)) ]]'
exit $FAILED
