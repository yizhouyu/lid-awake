#!/bin/sh
# Packs build/ShutAwake.app into build/ShutAwake.dmg: the app, an Applications shortcut to drag it
# onto, and a short "how to open it" note. Run scripts/build.sh first.
#   sh scripts/make-dmg.sh
set -eu
cd "$(dirname "$0")/.."
APP=build/ShutAwake.app
DMG=build/ShutAwake.dmg
if [ ! -x "$APP/Contents/MacOS/ShutAwake" ]; then
  echo "No $APP — build it first: sh scripts/build.sh" >&2
  exit 1
fi
codesign --verify --strict "$APP"

STAGE=$(mktemp -d -t shut-awake-dmg)
trap 'rm -rf "$STAGE"' EXIT INT TERM
ditto "$APP" "$STAGE/ShutAwake.app"
ln -s /Applications "$STAGE/Applications"
cp packaging/first-open.txt "$STAGE/If macOS blocks it - 打不开看这里.txt"

rm -f "$DMG"
hdiutil create -volname ShutAwake -srcfolder "$STAGE" -fs HFS+ -format UDZO -imagekey zlib-level=9 -ov "$DMG" >/dev/null
hdiutil verify "$DMG" >/dev/null 2>&1
echo "Built $DMG ($(du -h "$DMG" | cut -f1 | tr -d ' '))"
