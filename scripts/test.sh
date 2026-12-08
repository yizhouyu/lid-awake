#!/bin/sh
# Runs the unit tests (pmset parsing, low-battery rule, lock-warning rule, voice choice, setup offer,
# sudoers rule and a dry run of the root scripts in a temp directory).
# With only Command Line Tools installed, swift-testing lives outside the default search path,
# so point the compiler and linker at it. With full Xcode, plain `swift test` also works.
set -eu
cd "$(dirname "$0")/.."
DEV=$(xcode-select -p)
for F in "$DEV/Library/Developer/Frameworks" "$DEV/Platforms/MacOSX.platform/Developer/Library/Frameworks"; do
  [ -d "$F/Testing.framework" ] && break
done
L="$DEV/Library/Developer/usr/lib"
exec swift test -Xswiftc -F -Xswiftc "$F" -Xlinker -F -Xlinker "$F" \
  -Xlinker -rpath -Xlinker "$F" -Xlinker -rpath -Xlinker "$L" "$@"
