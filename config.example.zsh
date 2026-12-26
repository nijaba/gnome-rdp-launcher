# Settings for one app. Copy this file to config.local.zsh (git ignores it), edit it, then run ./install.sh
# Never put the password here: it belongs in the Keychain. ./install.sh prints the command that saves it.

APP_NAME="Linux Desktop"      # name of the app and its Dock icon: letters, digits, spaces, _ and -
RDP_HOST=linux.example        # the remote computer
RDP_USER=alex                 # your user name for remote login

# Optional. Commented lines show the default.
# RDP_PORT=3389
# SSH_HOST=alex@linux.example       # default: RDP_USER@RDP_HOST. Must work without a password prompt
# KEYCHAIN_ITEM=linux-desktop       # default: the app name in lowercase, with - for spaces
# BUNDLE_ID=local.rdp.linux-desktop
# WINDOW_SIZE=1920x1080             # made smaller if the main screen is smaller
# ICON=~/Pictures/linux.icns        # default: the generic app icon
# FREERDP=/opt/homebrew/bin/sdl-freerdp
# FREERDP_OPTIONS=(/cert:tofu /smart-sizing +clipboard /sound:sys:mac /microphone:sys:mac +sdl-allow-screensaver)

# To make both Command keys act as Control on the remote computer, add this to FREERDP_OPTIONS:
#   /kbd:remap:0x15b=0x1d,remap:0x15c=0x1d
