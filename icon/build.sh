#!/bin/bash
# Redraws AppIcon.icns and icon.png from icon.swift. Only needed after changing the drawing.
set -euo pipefail
cd "$(dirname "$0")"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
swiftc -O icon.swift -o "$TMP/draw"
mkdir "$TMP/AppIcon.iconset"
for size in 16 32 128 256 512; do
  "$TMP/draw" "$TMP/AppIcon.iconset/icon_${size}x${size}.png" $size
  "$TMP/draw" "$TMP/AppIcon.iconset/icon_${size}x${size}@2x.png" $((size * 2))
done
iconutil -c icns "$TMP/AppIcon.iconset" -o AppIcon.icns
"$TMP/draw" icon.png 256
