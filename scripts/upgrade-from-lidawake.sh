#!/bin/sh
# Upgrades an existing install of LidAwake (this app's old name) to ShutAwake. No password needed.
#
#   sh scripts/build.sh && sh scripts/upgrade-from-lidawake.sh
#
# - Keeps the current ON/OFF state: it lives in pmset, and quitting the app never changes it.
# - Removes /Applications/LidAwake.app and its Open at Login entry, installs
#   /Applications/ShutAwake.app and turns Open at Login on for it if it was on for LidAwake.
# - The menu settings (auto turn-off, lock warning, last auto turn-off) are copied by ShutAwake
#   itself on its first launch.
# - The password-free rule /etc/sudoers.d/lid-awake keeps working as is (same two pmset commands,
#   not tied to the app name). Re-running install-sudoers.sh renames it to shut-awake; that asks
#   for your password once and is optional.
set -eu
cd "$(dirname "$0")/.."

SRC=${1:-build/ShutAwake.app}
OLD=/Applications/LidAwake.app
NEW=/Applications/ShutAwake.app
OLD_ID=io.github.yizhouyu.lid-awake

if [ "$(id -u)" -eq 0 ]; then
  echo "Run this as your normal user (without sudo)." >&2
  exit 1
fi
if [ ! -x "$SRC/Contents/MacOS/ShutAwake" ]; then
  echo "No $SRC — build it first: sh scripts/build.sh" >&2
  exit 1
fi

quit_app() {   # $1 = process name; waits up to 5 s
  pkill -x "$1" 2>/dev/null || return 0
  i=0
  while pgrep -x "$1" >/dev/null 2>&1 && [ $i -lt 50 ]; do sleep 0.1; i=$((i + 1)); done
}

if [ "$(pmset -g | awk '$1 == "SleepDisabled" { print $2 }')" = 1 ]; then
  echo "ShutAwake (disablesleep) is ON now. The upgrade keeps it ON."
else
  echo "ShutAwake (disablesleep) is OFF now. The upgrade keeps it OFF."
fi

login_was=notRegistered
if [ -d "$OLD" ]; then
  quit_app LidAwake

  # Only a process with LidAwake's bundle id can remove LidAwake's Open at Login entry. The old app
  # has no command for that, so put a copy of the new app, relabelled with the old id, at the old
  # path, let it unregister, then delete it. The original old app waits in a temp folder meanwhile.
  TMPD=$(mktemp -d -t shut-awake-upgrade)
  restore() {
    if [ ! -d "$OLD" ] && [ -d "$TMPD/LidAwake.app" ]; then mv "$TMPD/LidAwake.app" "$OLD"; fi
    rm -rf "$TMPD"
  }
  trap restore EXIT INT TERM
  mv "$OLD" "$TMPD/LidAwake.app"
  ditto "$SRC" "$OLD"
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $OLD_ID" \
    -c "Set :CFBundleName LidAwake" -c "Set :CFBundleDisplayName LidAwake" "$OLD/Contents/Info.plist"
  codesign --force --sign - --timestamp=none "$OLD" 2>/dev/null
  if login_was=$("$OLD/Contents/MacOS/ShutAwake" --login-item unregister); then
    echo "Removed LidAwake's Open at Login entry (it was: $login_was)."
  else
    login_was=unknown
    echo "Could not remove LidAwake's Open at Login entry. Remove it by hand in System Settings › General › Login Items." >&2
  fi
  rm -rf "$OLD" "$TMPD/LidAwake.app"
  trap - EXIT INT TERM
  rm -rf "$TMPD"
  echo "Removed $OLD."
elif [ -x "$NEW/Contents/MacOS/ShutAwake" ]; then
  # Re-run, or ShutAwake is already installed: keep its own Open at Login setting.
  login_was=$("$NEW/Contents/MacOS/ShutAwake" --login-item status 2>/dev/null) || login_was=unknown
fi

quit_app ShutAwake
rm -rf "$NEW"
ditto "$SRC" "$NEW"
echo "Installed $NEW."

case "$login_was" in
  enabled|requiresApproval)
    "$NEW/Contents/MacOS/ShutAwake" --login-item register >/dev/null
    echo "Open at Login is on for ShutAwake." ;;
  *)
    echo "Open at Login was off; tick it in ShutAwake's menu if you want it." ;;
esac

if [ -e /etc/sudoers.d/shut-awake ] || [ -e /etc/sudoers.d/lid-awake ]; then
  if sudo -n -l /usr/bin/pmset -a disablesleep 1 >/dev/null 2>&1; then
    echo "Password-free toggle: works."
  else
    echo "Password-free toggle: the rule file is there but sudo -n does not accept it." >&2
  fi
else
  echo "Password-free toggle: not installed (optional): sh $NEW/Contents/Resources/install-sudoers.sh"
fi

open "$NEW"
echo "Done. macOS treats ShutAwake as a new app for notifications: click Allow when it asks,"
echo "or turn on Allow notifications in System Settings › Notifications › ShutAwake."
