#!/usr/bin/env bash
# Builds Detour.app and a drag-to-install DMG in dist/.
# Usage: scripts/package.sh [version]     (default version: 0.1.0)
# Needs only the Xcode Command Line Tools.
set -euo pipefail

VERSION="${1:-0.1.0}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
APP="$DIST/Detour.app"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

cd "$ROOT"
rm -rf "$DIST" && mkdir -p "$DIST"

echo "Building universal binary (Apple silicon + Intel)"
for arch in arm64 x86_64; do
  swift build -c release --triple "$arch-apple-macosx14.4"
done
BIN="$WORK/Detour"
lipo -create \
  .build/arm64-apple-macosx/release/Detour \
  .build/x86_64-apple-macosx/release/Detour \
  -output "$BIN"

echo "Assembling Detour.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Detour"
sed "s/__VERSION__/$VERSION/g" Resources/Info.plist > "$APP/Contents/Info.plist"

echo "Rendering app icon"
swift scripts/make_icon.swift "$WORK/icon_1024.png" >/dev/null
ICONSET="$WORK/AppIcon.iconset"
mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s "$WORK/icon_1024.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$WORK/icon_1024.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

echo "Signing (ad-hoc)"
codesign --force --deep --sign - "$APP"

echo "Creating DMG"
STAGE="$WORK/dmg"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -volname "Detour" -srcfolder "$STAGE" -ov -format UDZO "$DIST/Detour-$VERSION.dmg"

echo "Done: $DIST/Detour-$VERSION.dmg"
