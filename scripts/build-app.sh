#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/Plugs.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

UNIVERSAL=false
SIGN_IDENTITY="${DEVELOPER_ID_APP:-}"
KEYCHAIN_PATH="${SIGNING_KEYCHAIN:-}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --universal)
      UNIVERSAL=true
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
    *)
      echo "Unknown option: $1" >&2
      echo "Usage: $0 [--universal] [--sign \"Developer ID Application: ...\"] [--keychain \"/path/to/keychain\"]" >&2
      exit 1
      ;;
  esac
done

cd "$ROOT_DIR"

if [[ "$UNIVERSAL" == true ]]; then
  echo "==> Building Plugs (Release, Universal arm64 + x86_64)..."
  swift build -c release --arch arm64 --arch x86_64
  BIN_PATH="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/Plugs"
else
  echo "==> Building Plugs (Release, native architecture)..."
  swift build -c release
  BIN_PATH="$(swift build -c release --show-bin-path)/Plugs"
fi

if [[ ! -f "$BIN_PATH" ]]; then
  echo "Error: compiled binary not found at $BIN_PATH" >&2
  exit 1
fi

echo "==> Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/Plugs"
chmod +x "$MACOS_DIR/Plugs"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"

echo "==> Generating AppIcon.icns..."
swift "$ROOT_DIR/scripts/generate-icon.swift" "$RESOURCES_DIR/AppIcon.icns"

if [[ -n "$SIGN_IDENTITY" ]]; then
  echo "==> Signing Plugs.app with '$SIGN_IDENTITY'..."
  CODESIGN_ARGS=(
    --force --deep --options runtime --timestamp
    --sign "$SIGN_IDENTITY"
    --entitlements "$ROOT_DIR/Resources/Plugs.entitlements"
  )
  if [[ -n "$KEYCHAIN_PATH" ]]; then
    CODESIGN_ARGS+=(--keychain "$KEYCHAIN_PATH")
  fi
  codesign "${CODESIGN_ARGS[@]}" "$APP_BUNDLE"
  codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"
else
  echo "==> Ad-hoc code signing Plugs.app..."
  codesign --force --deep --sign - \
    --entitlements "$ROOT_DIR/Resources/Plugs.entitlements" \
    "$APP_BUNDLE"
fi

echo ""
echo "Built $APP_BUNDLE successfully!"
echo "Next: run ./scripts/build-pkg.sh for a macOS .pkg installer or ./scripts/build-dmg.sh for a .dmg."
