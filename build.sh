#!/bin/bash
# Builds the LidAwake menu bar app with the Command Line Tools, signs it ad-hoc,
# installs it to ~/Applications and launches it.
#   ./build.sh [--no-install]
set -euo pipefail
cd "$(dirname "$0")"

# ".noindex" keeps Spotlight from listing this intermediate copy next to the installed app.
BUILD=build.noindex
APP=$BUILD/LidAwake.app

rm -rf "$BUILD"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -wmo -swift-version 5 -parse-as-library -target arm64-apple-macos14.0 -module-name LidAwake \
  Sources/*.swift -o "$APP/Contents/MacOS/LidAwake"
cp Resources/App-Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns Resources/lidawake-helper "$APP/Contents/Resources/"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
[[ "${1:-}" == "--no-install" ]] && exit 0

DEST="$HOME/Applications/LidAwake.app"
pkill -x LidAwake || true
rm -rf "$DEST"
cp -R "$APP" "$DEST"
rm -rf "$BUILD"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST"
open "$DEST"
echo "Installed $DEST"
