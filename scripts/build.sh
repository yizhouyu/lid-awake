#!/bin/sh
# Builds LidAwake.app into ./build/ with only the Command Line Tools (no Xcode needed).
#   sh scripts/build.sh
set -eu
cd "$(dirname "$0")/.."
ROOT=$(pwd)

swift build -c release
BIN="$(swift build -c release --show-bin-path)/LidAwake"

APP="$ROOT/build/LidAwake.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/LidAwake"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp scripts/install-sudoers.sh "$APP/Contents/Resources/install-sudoers.sh"
chmod 755 "$APP/Contents/Resources/install-sudoers.sh"

# App icon, drawn by the app itself.
ICONSET="$ROOT/build/AppIcon.iconset"
rm -rf "$ICONSET"
"$BIN" --write-iconset "$ICONSET"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"

# Ad-hoc signature so macOS treats it as one stable bundle (login item, notifications).
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --strict "$APP"
echo "Built $APP"
