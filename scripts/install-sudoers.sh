#!/bin/sh
# ShutAwake one-time setup.
#
# Installs /etc/sudoers.d/shut-awake, which lets YOUR user run exactly these two commands
# with sudo and no password — nothing else:
#     /usr/bin/pmset -a disablesleep 0
#     /usr/bin/pmset -a disablesleep 1
# It asks for your password once (sudo). No password is stored anywhere.
# The app's menu item "Set up password-free toggle…" installs the same rule without Terminal
# (Sources/ShutAwakeCore/Sudoers.swift; a unit test keeps the two rule lines identical).
#
#   sh install-sudoers.sh               install
#   sh install-sudoers.sh --uninstall   remove the rule again
set -eu

DEST=/etc/sudoers.d/shut-awake
# The same rule under the app's old name (LidAwake). Replaced by $DEST on install, removed on uninstall.
LEGACY=/etc/sudoers.d/lid-awake

if [ "$(id -u)" -eq 0 ]; then
  echo "Run this as your normal user (without sudo). It asks for your password itself." >&2
  exit 1
fi

USER_NAME=$(id -un)
case "$USER_NAME" in
  ''|*[!A-Za-z0-9._-]*) echo "Unexpected user name '$USER_NAME' — not writing a sudoers rule." >&2; exit 1 ;;
esac

if [ "${1:-}" = "--uninstall" ]; then
  sudo /bin/rm -f "$DEST" "$LEGACY"
  echo "Removed $DEST (and $LEGACY if it was there). ShutAwake will ask for your password when you toggle."
  exit 0
fi

TMP=$(mktemp -t shut-awake-sudoers)
trap 'rm -f "$TMP"' EXIT INT TERM
cat > "$TMP" <<EOF
# Installed by ShutAwake. Lets $USER_NAME switch lid-closed sleep on/off without a password.
# Only these two exact commands are allowed. Remove with: sudo rm $DEST
$USER_NAME ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1
EOF

echo "This will install $DEST with:"
echo "----"
cat "$TMP"
echo "----"
echo "macOS will ask for your login password once."

# 1. Syntax-check the new rule on its own.
sudo /usr/sbin/visudo -cf "$TMP"

# 2. Install it root-owned, read-only.
sudo /usr/bin/install -m 0440 -o root -g wheel "$TMP" "$DEST"

# 3. Re-check the whole sudoers configuration; roll back if anything is off.
if ! sudo /usr/sbin/visudo -c >/dev/null; then
  sudo /bin/rm -f "$DEST"
  echo "sudoers check failed — removed $DEST again, nothing changed." >&2
  exit 1
fi

if ! sudo /usr/bin/grep -Eq '^[#@]includedir[[:space:]]+/(private/)?etc/sudoers\.d' /etc/sudoers; then
  echo "Warning: /etc/sudoers has no includedir for /etc/sudoers.d, so the rule will not be used." >&2
fi

# 3b. The new rule is in place and checked: drop the old-name copy so only one rule remains.
if [ -e "$LEGACY" ]; then
  sudo /bin/rm -f "$LEGACY"
  echo "Removed the old $LEGACY (same rule, old app name)."
fi

# 4. Verify without a password (forget the cached sudo login first). Lists the rule; does NOT run pmset.
sudo -k
if sudo -n -l /usr/bin/pmset -a disablesleep 1 >/dev/null 2>&1; then
  echo "Done. ShutAwake can now switch without asking for a password."
else
  echo "Installed, but the password-free check did not pass. ShutAwake will fall back to asking for your password." >&2
fi
