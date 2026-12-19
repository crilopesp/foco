#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

APP_DIR="$SCRIPT_DIR/Foco.app"
MACOS_DIR="$APP_DIR/Contents/MacOS"
RESOURCES_DIR="$APP_DIR/Contents/Resources"
MODULE_CACHE="/tmp/foco-module-cache"

mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$MODULE_CACHE"

echo "Compilando Foco (release)..."
swiftc -O \
    -parse-as-library \
    -target arm64-apple-macosx13.0 \
    -module-cache-path "$MODULE_CACHE" \
    -framework AppKit \
    -framework SwiftUI \
    -framework Carbon \
    -framework CoreGraphics \
    "$SCRIPT_DIR"/Sources/Foco/*.swift \
    -o "$MACOS_DIR/Foco"

cp "$SCRIPT_DIR/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"
chmod +x "$MACOS_DIR/Foco"

echo "Firmando ad-hoc..."
codesign --force --deep --sign - "$APP_DIR" >/dev/null 2>&1 || true

echo "Listo: $APP_DIR"
