#!/bin/bash
# Builds Starfall.app (release) from the Swift package.
# Usage: Scripts/build-app.sh
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release

APP="build/Starfall.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp ".build/release/Starfall" "$APP/Contents/MacOS/Starfall"
cp "Resources/Info.plist" "$APP/Contents/Info.plist"

codesign --force --sign - "$APP" >/dev/null 2>&1 || true

echo "Built $APP"
