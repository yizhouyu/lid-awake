#!/bin/sh
# Builds ShutAwake.app into ./build/ with only the Command Line Tools (no Xcode needed).
#   sh scripts/build.sh                    universal app (Apple Silicon + Intel)
#   ARCHS=arm64 sh scripts/build.sh        one architecture only (faster)
#   VERSION=1.2.0 sh scripts/build.sh      set the app's version (default: Resources/Info.plist)
set -eu
cd "$(dirname "$0")/.."
ROOT=$(pwd)
ARCHS=${ARCHS:-"arm64 x86_64"}
MIN_MACOS=13.0   # matches Package.swift and LSMinimumSystemVersion

# One build per architecture (`swift build --arch a --arch b` needs Xcode's xcbuild), then lipo.
SLICES=""
for A in $ARCHS; do
  swift build -c release --triple "$A-apple-macosx$MIN_MACOS"
  SLICES="$SLICES $(swift build -c release --triple "$A-apple-macosx$MIN_MACOS" --show-bin-path)/ShutAwake"
done
BIN="$ROOT/build/ShutAwake-bin"
mkdir -p "$ROOT/build"
# shellcheck disable=SC2086
lipo -create $SLICES -output "$BIN"

APP="$ROOT/build/ShutAwake.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/ShutAwake"
rm -f "$BIN"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ -n "${VERSION:-}" ]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" -c "Set :CFBundleVersion $VERSION" "$APP/Contents/Info.plist"
fi
cp scripts/install-sudoers.sh "$APP/Contents/Resources/install-sudoers.sh"
chmod 755 "$APP/Contents/Resources/install-sudoers.sh"

# App icon, drawn by the app itself.
ICONSET="$ROOT/build/AppIcon.iconset"
rm -rf "$ICONSET"
"$APP/Contents/MacOS/ShutAwake" --write-iconset "$ICONSET"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"

# Ad-hoc signature so macOS treats it as one stable bundle (login item, notifications).
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --strict "$APP"
echo "Built $APP ($(lipo -archs "$APP/Contents/MacOS/ShutAwake"))"
