#!/bin/zsh
# install.sh [--replace] [settings file]: makes ~/Applications/<APP_NAME>.app from src/ and your settings.
# The settings file is config.local.zsh unless you name another. Never opens the app.
emulate -R zsh
setopt pipe_fail
HERE=${0:A:h}
die() { print -u2 -r -- "$1"; exit 1 }

replace=0 config=
while (( $# )); do
  case $1 in
    --replace) replace=1 ;;
    -h|--help) print "Usage: ./install.sh [--replace] [settings file]"; exit 0 ;;
    -*) die "Unknown option: $1" ;;
    *) config=$1 ;;
  esac
  shift
done
config=${config:-$HERE/config.local.zsh}
[[ -f $config ]] || die "No settings at $config. Copy config.example.zsh to config.local.zsh and edit it first."

APP_NAME= RDP_HOST= RDP_USER= RDP_PORT=3389 SSH_HOST= KEYCHAIN_ITEM= BUNDLE_ID= WINDOW_SIZE=1920x1080 ICON= FREERDP=
FREERDP_OPTIONS=(/cert:tofu /smart-sizing +clipboard /sound:sys:mac /microphone:sys:mac +sdl-allow-screensaver)
source "${config:A}" || die "Could not read $config."

# --- Check the settings, and report every problem at once ---
problems=()
[[ $APP_NAME == [A-Za-z0-9]* && $APP_NAME != *[^A-Za-z0-9\ _-]* ]] ||
  problems+=("APP_NAME needs letters, digits, spaces, _ or -, and starts with a letter or digit.")
[[ -n $RDP_HOST && $RDP_HOST != *[^A-Za-z0-9._-]* ]] || problems+=("RDP_HOST is missing or has an unexpected character.")
[[ -n $RDP_USER && $RDP_USER != *[[:space:]]* ]] || problems+=("RDP_USER is missing or has a space.")
[[ $RDP_PORT == <1-65535> ]] || problems+=("RDP_PORT must be a number from 1 to 65535.")
[[ $WINDOW_SIZE == <640->x<480-> ]] || problems+=("WINDOW_SIZE must look like 1920x1080, and be at least 640x480.")
slug=${${(L)APP_NAME}// /-}
SSH_HOST=${SSH_HOST:-$RDP_USER@$RDP_HOST} KEYCHAIN_ITEM=${KEYCHAIN_ITEM:-$slug} BUNDLE_ID=${BUNDLE_ID:-local.rdp.$slug}
[[ $SSH_HOST != -* && $SSH_HOST != *[[:space:]]* ]] || problems+=("SSH_HOST must be a host or user@host.")
[[ $BUNDLE_ID != *[^A-Za-z0-9.-]* ]] || problems+=("BUNDLE_ID needs letters, digits, dots and hyphens.")
[[ -z $ICON || -f $ICON ]] || problems+=("ICON not found: $ICON")
if [[ -z $FREERDP ]]; then
  for f in /opt/homebrew/bin/sdl-freerdp /usr/local/bin/sdl-freerdp; do [[ -x $f ]] && { FREERDP=$f; break } done
fi
[[ $FREERDP == /* && -x $FREERDP ]] || problems+=("FreeRDP not found${FREERDP:+ at $FREERDP}. Install it with: brew install freerdp")
for o in "${FREERDP_OPTIONS[@]}"; do
  case $o in
    /p:*|/p|/pwd*|/pass*|/gp:*|/gateway:*) problems+=("FREERDP_OPTIONS must not hold a password or gateway: use the Keychain.") ;;
    */auto-reconnect*|+auto-reconnect*) problems+=("FREERDP_OPTIONS must not use auto-reconnect: the watcher reconnects.") ;;
    *$'\n'*) problems+=("FREERDP_OPTIONS must not hold a line break.") ;;
  esac
done
(( ${#problems} )) && die "${(F)problems}"

# --- An app that is already there ---
apps=~/Applications app=~/Applications/$APP_NAME.app
if [[ -e $app || -L $app ]]; then
  /usr/bin/plutil -extract GRLVersion raw "$app/Contents/Info.plist" >/dev/null 2>&1 ||
    die "$app wasn't made by this installer, so it was left alone. Move it away or pick another APP_NAME."
  (( replace )) || die "$app exists. To replace it (the old one is kept), quit it and add --replace."
  /usr/bin/pgrep -f "^$app/Contents/" >/dev/null && die "$app is running. Quit it first."
fi

# --- Build next to the target, then move into place: zsh reads a running script as it goes ---
/bin/mkdir -p "$apps" || die "Could not create $apps."
work=$(/usr/bin/mktemp -d "$apps/.gnome-rdp-launcher.XXXXXX") || die "Could not create a folder in $apps."
trap '/bin/rm -rf -- "$work"' EXIT
new=$work/new.app c=$work/new.app/Contents
build() {
  local k
  /bin/mkdir -p "$c/MacOS" "$c/Resources" &&
  /usr/bin/install -m 755 "$HERE/src/launcher.zsh" "$c/MacOS/$slug" &&
  /usr/bin/install -m 644 "$HERE/src/watcher.zsh" "$c/Resources/watcher.zsh" &&
  /bin/ln -s "$FREERDP" "$c/MacOS/sdl-freerdp" &&
  {
    print "# Made by install.sh. To change a setting, edit your settings file and run it again."
    print -r -- "SLUG=${(qq)slug}"
    for k in RDP_HOST RDP_USER RDP_PORT SSH_HOST KEYCHAIN_ITEM WINDOW_SIZE; do print -r -- "$k=${(qq)${(P)k}}"; done
    print -r -- "FREERDP_OPTIONS=(${(j: :)${(qq)FREERDP_OPTIONS[@]}})"
  } >"$c/Resources/settings.zsh" &&
  /usr/bin/plutil -create xml1 "$c/Info.plist" || return 1
  local -A plist=(CFBundleDisplayName "$APP_NAME" CFBundleName "$APP_NAME" CFBundleExecutable "$slug"
    CFBundleIdentifier "$BUNDLE_ID" CFBundlePackageType APPL CFBundleShortVersionString 0.1.1 CFBundleVersion 1
    LSMinimumSystemVersion 13.0 GRLVersion 1
    NSMicrophoneUsageDescription "Sends your microphone to the remote desktop.")
  if [[ -n $ICON ]]; then
    /bin/cp "$ICON" "$c/Resources/AppIcon.icns" || return 1
    plist[CFBundleIconFile]=AppIcon
  fi
  for k in "${(@k)plist}"; do /usr/bin/plutil -insert $k -string "$plist[$k]" "$c/Info.plist" || return 1; done
  for k in "$c/MacOS/$slug" "$c/Resources/watcher.zsh" "$c/Resources/settings.zsh"; do /bin/zsh -n "$k" || return 1; done
  /usr/bin/codesign --force --sign - "$new" 2>/dev/null &&    # ad hoc
  /usr/bin/codesign --verify "$new"    # not --strict: it refuses a link that points outside the app
}
build || die "Could not build the app. Nothing was changed."

if [[ -e $app ]]; then
  old=~/"Library/Application Support/gnome-rdp-launcher/$slug-$(/bin/date +%Y%m%d-%H%M%S).app.bak"
  /bin/mkdir -p "${old:h}" && /bin/mv "$app" "$old" || die "Could not move the old app away. Nothing was changed."
  /bin/mv "$new" "$app" || { /bin/mv "$old" "$app"; die "Could not install the new app. The old one is back." }
  print -r -- "The old app is kept at $old"
else
  /bin/mv "$new" "$app" || die "Could not install the app."
fi
print -r -- "Made $app"
print -r -- "Save the password once, if you haven't yet (it asks for it):"
print -r -- "  security add-generic-password -s ${(q-)KEYCHAIN_ITEM} -a ${(q-)RDP_USER} -w"
