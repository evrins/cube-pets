#!/bin/bash
# Render Resources/AppIcon.icns from the live SceneKit pet scene.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

swift build >/dev/null
BIN_DIR="$(swift build --show-bin-path)"
"$BIN_DIR/CubePets" --render-icon "$ROOT/Resources/AppIcon-1024.png"

ICONSET="$ROOT/Resources/AppIcon.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
SRC="$ROOT/Resources/AppIcon-1024.png"

for size in 16 32 128 256 512; do
  sips -z "$size" "$size" "$SRC" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -z "$double" "$double" "$SRC" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done

iconutil -c icns "$ICONSET" -o "$ROOT/Resources/AppIcon.icns"
rm -rf "$ICONSET"
cp "$SRC" "$ROOT/docs/AppIcon.png"
echo "Wrote Resources/AppIcon.icns"
