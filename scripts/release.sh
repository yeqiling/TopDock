#!/usr/bin/env bash
set -euo pipefail

APP_NAME="float-bar"
EXECUTABLE_NAME="float-bar"
VERSION="${VERSION:-0.1.0}"
BUILD_CONFIG="${BUILD_CONFIG:-release}"
DIST_DIR="${DIST_DIR:-dist}"
BUNDLE_ID="${BUNDLE_ID:-com.example.float-bar}"
TEAM_ID="${TEAM_ID:-}"
SIGN_IDENTITY="${SIGN_IDENTITY:-}"
NOTARY_PROFILE="${NOTARY_PROFILE:-}"
DMG_VOL_NAME="${DMG_VOL_NAME:-float-bar}"

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_RESOURCES="$APP_CONTENTS/Resources"
ARCH="$(uname -m)"
if [[ "$ARCH" == "x86_64" ]]; then
  SWIFT_ARCH="x86_64-apple-macosx"
else
  SWIFT_ARCH="arm64-apple-macosx"
fi
EXECUTABLE_PATH=".build/$SWIFT_ARCH/$BUILD_CONFIG/$EXECUTABLE_NAME"
DMG_PATH="$DIST_DIR/$APP_NAME-$VERSION.dmg"

echo "==> Cleaning dist directory"
rm -rf "$DIST_DIR"
mkdir -p "$APP_MACOS" "$APP_RESOURCES"

echo "==> Building swift package ($BUILD_CONFIG) for $ARCH"
swift build -c "$BUILD_CONFIG"

if [[ ! -f "$EXECUTABLE_PATH" ]]; then
  echo "Build output not found: $EXECUTABLE_PATH"
  echo "You may need to adjust EXECUTABLE_PATH for your Swift toolchain layout."
  exit 1
fi

echo "==> Assembling app bundle"
cp "$EXECUTABLE_PATH" "$APP_MACOS/$EXECUTABLE_NAME"
chmod +x "$APP_MACOS/$EXECUTABLE_NAME"

cat > "$APP_CONTENTS/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>$APP_NAME</string>
  <key>CFBundleDisplayName</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleVersion</key>
  <string>$VERSION</string>
  <key>CFBundleShortVersionString</key>
  <string>$VERSION</string>
  <key>CFBundleExecutable</key>
  <string>$EXECUTABLE_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>LSMinimumSystemVersion</key>
  <string>10.15</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF

if [[ -n "$SIGN_IDENTITY" ]]; then
  echo "==> Signing app bundle"
  codesign --force --timestamp --options runtime --sign "$SIGN_IDENTITY" "$APP_BUNDLE"
else
  echo "==> Skipping codesign (SIGN_IDENTITY not set)"
fi

echo "==> Building dmg"
hdiutil create \
  -volname "$DMG_VOL_NAME" \
  -srcfolder "$APP_BUNDLE" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

if [[ -n "$SIGN_IDENTITY" ]]; then
  echo "==> Signing dmg"
  codesign --force --timestamp --sign "$SIGN_IDENTITY" "$DMG_PATH"
fi

if [[ -n "$NOTARY_PROFILE" ]]; then
  if [[ -z "$TEAM_ID" ]]; then
    echo "TEAM_ID is required when NOTARY_PROFILE is set"
    exit 1
  fi
  echo "==> Submitting dmg for notarization"
  xcrun notarytool submit "$DMG_PATH" \
    --keychain-profile "$NOTARY_PROFILE" \
    --team-id "$TEAM_ID" \
    --wait
  echo "==> Stapling notarization ticket"
  xcrun stapler staple "$APP_BUNDLE"
  xcrun stapler staple "$DMG_PATH"
else
  echo "==> Skipping notarization (NOTARY_PROFILE not set)"
fi

echo "==> Done"
echo "App: $APP_BUNDLE"
echo "DMG: $DMG_PATH"
