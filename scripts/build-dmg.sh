#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/Plugs.app"
DMG_STAGING="$DIST_DIR/dmg-staging"
DMG_PATH="$DIST_DIR/Plugs.dmg"

UNIVERSAL=false
SKIP_BUILD=false
SIGN_IDENTITY="${DEVELOPER_ID_APP:-}"
KEYCHAIN_PATH="${SIGNING_KEYCHAIN:-}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --universal)
      UNIVERSAL=true
      shift
      ;;
    --skip-build)
      SKIP_BUILD=true
      shift
      ;;
    --sign)
      SIGN_IDENTITY="$2"
      shift 2
      ;;
    --keychain)
      KEYCHAIN_PATH="$2"
      shift 2
      ;;
    -h|--help)
      cat <<EOF
Usage: $0 [options]

Options:
  --universal                 Build a Universal binary (arm64 + x86_64)
  --skip-build                Reuse existing dist/Plugs.app instead of rebuilding
  --sign "<Identity>"         Developer ID Application certificate name
  --keychain "<Path>"         Keychain containing signing identities
  -h, --help                  Show this help message
EOF
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

if [[ "$SKIP_BUILD" != true ]]; then
  BUILD_APP_ARGS=()
  if [[ "$UNIVERSAL" == true ]]; then
    BUILD_APP_ARGS+=(--universal)
  fi
  if [[ -n "$SIGN_IDENTITY" ]]; then
    BUILD_APP_ARGS+=(--sign "$SIGN_IDENTITY")
  fi
  if [[ -n "$KEYCHAIN_PATH" ]]; then
    BUILD_APP_ARGS+=(--keychain "$KEYCHAIN_PATH")
  fi
  "$ROOT_DIR/scripts/build-app.sh" "${BUILD_APP_ARGS[@]}"
fi

if [[ ! -d "$APP_BUNDLE" ]]; then
  echo "Error: Plugs.app not found at $APP_BUNDLE" >&2
  exit 1
fi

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

if [[ -n "$SIGN_IDENTITY" ]]; then
  echo "==> Signing $DMG_PATH with '$SIGN_IDENTITY'..."
  CODESIGN_ARGS=(--force --timestamp --sign "$SIGN_IDENTITY")
  if [[ -n "$KEYCHAIN_PATH" ]]; then
    CODESIGN_ARGS+=(--keychain "$KEYCHAIN_PATH")
  fi
  codesign "${CODESIGN_ARGS[@]}" "$DMG_PATH"
  codesign --verify --verbose=2 "$DMG_PATH"
fi

echo ""
echo "Installer created: $DMG_PATH"
echo "Double-click Plugs.dmg and drag Plugs into Applications to install."
