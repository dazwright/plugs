#!/usr/bin/env bash
set -euo pipefail

# Compiles Plugs from source and packages it into an installable macOS .pkg installer
# targeting /Applications/Plugs.app using Apple's pkgbuild and productbuild tools.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
PKG_WORK_DIR="$DIST_DIR/pkg-staging"
APP_BUNDLE="$DIST_DIR/Plugs.app"
BUNDLE_ID="com.plugs.AudioPluginManager"

# Read default version from Info.plist (fallback to 1.0.0)
DEFAULT_VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$ROOT_DIR/Resources/Info.plist" 2>/dev/null || echo "1.0.0")"
VERSION="$DEFAULT_VERSION"
UNIVERSAL=false
APP_SIGN_IDENTITY="${DEVELOPER_ID_APP:-}"
INSTALLER_SIGN_IDENTITY="${DEVELOPER_ID_INSTALLER:-}"
KEYCHAIN_PATH="${SIGNING_KEYCHAIN:-}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --universal)
      UNIVERSAL=true
      shift
      ;;
    --version)
      VERSION="$2"
      shift 2
      ;;
    --sign-app)
      APP_SIGN_IDENTITY="$2"
      shift 2
      ;;
    --sign-installer)
      INSTALLER_SIGN_IDENTITY="$2"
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
  --universal                       Build a Universal binary (arm64 + x86_64)
  --version <X.Y.Z>                 Override package version (default: $DEFAULT_VERSION)
  --sign-app "<Identity>"           Developer ID Application certificate name
  --sign-installer "<Identity>"     Developer ID Installer certificate name
  --keychain "<Path>"               Keychain containing signing identities
  -h, --help                        Show this help message
EOF
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

# 1. Build Plugs.app
BUILD_APP_ARGS=()
if [[ "$UNIVERSAL" == true ]]; then
  BUILD_APP_ARGS+=(--universal)
fi
if [[ -n "$APP_SIGN_IDENTITY" ]]; then
  BUILD_APP_ARGS+=(--sign "$APP_SIGN_IDENTITY")
fi
if [[ -n "$KEYCHAIN_PATH" ]]; then
  BUILD_APP_ARGS+=(--keychain "$KEYCHAIN_PATH")
fi

"$ROOT_DIR/scripts/build-app.sh" "${BUILD_APP_ARGS[@]}"

if [[ ! -d "$APP_BUNDLE" ]]; then
  echo "Error: Plugs.app not found at $APP_BUNDLE" >&2
  exit 1
fi

# 2. Prepare staging directory and component plist (disable bundle relocation so it always installs to /Applications)
echo "==> Preparing PKG staging files (v$VERSION)..."
rm -rf "$PKG_WORK_DIR"
mkdir -p "$PKG_WORK_DIR/payload" "$PKG_WORK_DIR/resources"
cp -R "$APP_BUNDLE" "$PKG_WORK_DIR/payload/Plugs.app"

COMPONENT_PLIST="$PKG_WORK_DIR/component.plist"
pkgbuild --analyze --root "$PKG_WORK_DIR/payload" "$COMPONENT_PLIST"
/usr/libexec/PlistBuddy -c "Set :0:BundleIsRelocatable false" "$COMPONENT_PLIST"
/usr/libexec/PlistBuddy -c "Set :0:BundleHasStrictIdentifier true" "$COMPONENT_PLIST"
/usr/libexec/PlistBuddy -c "Set :0:BundleIsVersionChecked true" "$COMPONENT_PLIST"

COMPONENT_PKG="$PKG_WORK_DIR/Plugs-component.pkg"

echo "==> Building component package with pkgbuild..."
pkgbuild \
  --root "$PKG_WORK_DIR/payload" \
  --component-plist "$COMPONENT_PLIST" \
  --identifier "$BUNDLE_ID" \
  --version "$VERSION" \
  --install-location "/Applications" \
  "$COMPONENT_PKG"

# 3. Create installer resources (Welcome & License) and distribution.xml
cat > "$PKG_WORK_DIR/resources/welcome.html" <<EOF
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<style>
  body { font-family: -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif; font-size: 13px; line-height: 1.5; color: #222; }
  h1 { font-size: 18px; margin-bottom: 8px; }
  ul { padding-left: 18px; }
</style>
</head>
<body>
  <h1>Install Plugs ($VERSION)</h1>
  <p><strong>Plugs</strong> is an open-source macOS audio plugin manager for VST, VST3, Audio Unit (AU), CLAP, AAX, and standalone audio apps.</p>
  <ul>
    <li>Scans Main Library, User Profile Library, Applications, and an External Drive</li>
    <li>Groups &amp; sorts by File Type, Function Type, or Manufacturer</li>
    <li>Checks updates and launches manufacturer Hub Apps (BLEASS, Native Instruments, Klevgrand, and more)</li>
    <li>Safely removes plugins and associated support files to Trash</li>
  </ul>
  <p>Plugs will be installed to <code>/Applications/Plugs.app</code>.</p>
</body>
</html>
EOF

if [[ -f "$ROOT_DIR/LICENSE" ]]; then
  cp "$ROOT_DIR/LICENSE" "$PKG_WORK_DIR/resources/LICENSE.txt"
fi

DISTRIBUTION_XML="$PKG_WORK_DIR/distribution.xml"
cat > "$DISTRIBUTION_XML" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
    <title>Plugs</title>
    <organization>com.plugs</organization>
    <domains enable_localSystem="true" enable_currentUserHome="false"/>
    <options customize="never" require-scripts="false" hostArchitectures="arm64,x86_64"/>
    <volume-check>
        <allowed-os-versions>
            <os-version min="14.0"/>
        </allowed-os-versions>
    </volume-check>
    <welcome file="welcome.html" mime-type="text/html"/>
    <license file="LICENSE.txt" mime-type="text/plain"/>
    <choices-outline>
        <line choice="default">
            <line choice="com.plugs.AudioPluginManager"/>
        </line>
    </choices-outline>
    <choice id="default"/>
    <choice id="com.plugs.AudioPluginManager" visible="false">
        <pkg-ref id="com.plugs.AudioPluginManager"/>
    </choice>
    <pkg-ref id="com.plugs.AudioPluginManager" version="$VERSION" onConclusion="none">Plugs-component.pkg</pkg-ref>
</installer-gui-script>
EOF

# 4. Build final distribution .pkg with productbuild
VERSIONED_PKG="$DIST_DIR/Plugs-${VERSION}.pkg"
LATEST_PKG="$DIST_DIR/Plugs.pkg"
rm -f "$VERSIONED_PKG" "$LATEST_PKG"

PRODUCTBUILD_ARGS=(
  --distribution "$DISTRIBUTION_XML"
  --package-path "$PKG_WORK_DIR"
  --resources "$PKG_WORK_DIR/resources"
)

if [[ -n "$INSTALLER_SIGN_IDENTITY" ]]; then
  echo "==> Building signed installer package with '$INSTALLER_SIGN_IDENTITY'..."
  PRODUCTBUILD_ARGS+=(--sign "$INSTALLER_SIGN_IDENTITY" --timestamp)
  if [[ -n "$KEYCHAIN_PATH" ]]; then
    PRODUCTBUILD_ARGS+=(--keychain "$KEYCHAIN_PATH")
  fi
else
  echo "==> Building installer package with productbuild..."
fi

productbuild "${PRODUCTBUILD_ARGS[@]}" "$VERSIONED_PKG"

if [[ -n "$INSTALLER_SIGN_IDENTITY" ]]; then
  pkgutil --check-signature "$VERSIONED_PKG"
fi

cp "$VERSIONED_PKG" "$LATEST_PKG"

rm -rf "$PKG_WORK_DIR"

echo ""
echo "PKG installer built successfully:"
echo "  - $VERSIONED_PKG"
echo "  - $LATEST_PKG"
echo ""
echo "Install via GUI:  open \"$VERSIONED_PKG\""
echo "Install via CLI:  sudo installer -pkg \"$VERSIONED_PKG\" -target /"
