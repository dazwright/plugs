#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/Plugs.app"
DMG_STAGING="$DIST_DIR/dmg-staging"
DMG_PATH="$DIST_DIR/Plugs.dmg"

"$ROOT_DIR/scripts/build-app.sh"

echo "==> Creating installable DMG at $DMG_PATH..."
rm -rf "$DMG_STAGING" "$DMG_PATH"
mkdir -p "$DMG_STAGING"

cp -R "$APP_BUNDLE" "$DMG_STAGING/Plugs.app"
ln -s /Applications "$DMG_STAGING/Applications"

hdiutil create \
  -volname "Plugs" \
  -srcfolder "$DMG_STAGING" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

rm -rf "$DMG_STAGING"

echo ""
echo "Installer created: $DMG_PATH"
echo "Double-click Plugs.dmg and drag Plugs into Applications to install."
