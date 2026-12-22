#!/bin/bash
# Build dist/CubePets.app from the Swift package.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CONFIG="${1:-release}"
swift build -c "$CONFIG"
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

APP="$ROOT/dist/CubePets.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$BIN_DIR/CubePets" "$APP/Contents/MacOS/CubePets"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"

# The app looks these up in Bundle.main.resourceURL first.
cp -R "$ROOT/Sources/PetCore/Resources/Models" "$APP/Contents/Resources/Models"
cp -R "$ROOT/Sources/PetCore/Resources/Previews" "$APP/Contents/Resources/Previews"
cp "$ROOT/Sources/PetCore/Resources/Kenney-License.txt" "$APP/Contents/Resources/Kenney-License.txt"

if [ ! -f "$ROOT/Resources/AppIcon.icns" ]; then
  "$ROOT/scripts/make_icon.sh"
fi
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

codesign --force --deep --sign - "$APP" >/dev/null

echo "Built $APP"
echo "Run: open \"$APP\""
