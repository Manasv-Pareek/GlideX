#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
#  Glide — Build + DMG script
#  Usage: ./Scripts/make_dmg.sh [--signed]
#
#  Without --signed: builds with the "Personal Team" (free Apple ID, no
#    notarization). Useful for local testing and sharing with trusted testers.
#
#  With --signed: expects DEVELOPER_ID env var set to your Developer ID
#    Application certificate name, e.g.:
#      DEVELOPER_ID="Developer ID Application: Jane Smith (XXXXXXXXXX)" \
#        ./Scripts/make_dmg.sh --signed
#    After the DMG is produced, also runs notarization (see DISTRIBUTION.md).
#
#  Prerequisites:
#    brew install create-dmg   (for the polished DMG layout)
#    Xcode command-line tools
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

SCHEME="GlideX"
XCODE_PRODUCT="GlideX"    # matches productName in Xcode build settings
APP_NAME="Glide"          # user-facing name used in the DMG and volume label
BUNDLE_ID="com.manasvpareek.Glide"
VERSION=$(defaults read "$(pwd)/GlideX/Info.plist" CFBundleShortVersionString 2>/dev/null || echo "1.0.0")
BUILD=$(defaults read "$(pwd)/GlideX/Info.plist" CFBundleVersion 2>/dev/null || echo "1")

BUILD_DIR="$(pwd)/build"
ARCHIVE_PATH="$BUILD_DIR/$APP_NAME.xcarchive"
EXPORT_PATH="$BUILD_DIR/export"
DMG_DIR="$BUILD_DIR/dmg"
DMG_NAME="${APP_NAME}-${VERSION}.dmg"
DMG_PATH="$BUILD_DIR/$DMG_NAME"

SIGNED=false
for arg in "$@"; do
  [[ "$arg" == "--signed" ]] && SIGNED=true
done

echo "▶ Building $APP_NAME $VERSION (build $BUILD) — signed=$SIGNED"
echo ""

# ── 1. Archive ───────────────────────────────────────────────────────────────
echo "📦 Archiving..."
xcodebuild \
  -scheme "$SCHEME" \
  -configuration Release \
  -archivePath "$ARCHIVE_PATH" \
  archive \
  -quiet

# ── 2. Export ────────────────────────────────────────────────────────────────
echo "📤 Exporting..."
rm -rf "$EXPORT_PATH"

if $SIGNED; then
  # Developer ID export — requires paid Apple Developer account
  : "${DEVELOPER_ID:?DEVELOPER_ID env var must be set for signed builds}"

  cat > "$BUILD_DIR/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key>
  <string>developer-id</string>
  <key>signingStyle</key>
  <string>manual</string>
  <key>signingCertificate</key>
  <string>${DEVELOPER_ID}</string>
  <key>teamID</key>
  <string>${TEAM_ID:-}</string>
  <key>destination</key>
  <string>export</string>
</dict>
</plist>
PLIST
else
  # Personal Team / unsigned export for local testing
  cat > "$BUILD_DIR/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key>
  <string>mac-application</string>
  <key>destination</key>
  <string>export</string>
</dict>
</plist>
PLIST
fi

xcodebuild \
  -exportArchive \
  -archivePath "$ARCHIVE_PATH" \
  -exportPath "$EXPORT_PATH" \
  -exportOptionsPlist "$BUILD_DIR/ExportOptions.plist" \
  -quiet

# Xcode exports as <XCODE_PRODUCT>.app; rename to <APP_NAME>.app for distribution
RAW_APP_PATH="$EXPORT_PATH/$XCODE_PRODUCT.app"
if [[ ! -d "$RAW_APP_PATH" ]]; then
  RAW_APP_PATH=$(find "$EXPORT_PATH" -name "*.app" -maxdepth 2 | head -1)
fi
APP_PATH="$EXPORT_PATH/$APP_NAME.app"
if [[ "$RAW_APP_PATH" != "$APP_PATH" ]]; then
  mv "$RAW_APP_PATH" "$APP_PATH"
fi
echo "✅ Exported: $APP_PATH"

# ── 3. Create DMG ─────────────────────────────────────────────────────────────
echo "💿 Creating DMG..."
rm -rf "$DMG_DIR" "$DMG_PATH"
mkdir -p "$DMG_DIR"
cp -R "$APP_PATH" "$DMG_DIR/"

if command -v create-dmg &> /dev/null; then
  create-dmg \
    --volname "$APP_NAME" \
    --volicon "$APP_PATH/Contents/Resources/AppIcon.icns" \
    --window-pos 200 120 \
    --window-size 600 400 \
    --icon-size 128 \
    --icon "$APP_NAME.app" 160 180 \
    --hide-extension "$APP_NAME.app" \
    --app-drop-link 430 180 \
    "$DMG_PATH" \
    "$DMG_DIR" \
  || true   # create-dmg exits non-zero if no background is set; that's fine
else
  # Fallback: plain hdiutil DMG
  hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$DMG_DIR" \
    -ov \
    -format UDZO \
    "$DMG_PATH"
fi

echo "✅ DMG: $DMG_PATH"

# ── 4. Notarize (signed builds only) ─────────────────────────────────────────
if $SIGNED; then
  echo ""
  echo "🔏 Notarizing..."
  echo "   (Requires APPLE_ID, APPLE_APP_PASSWORD, and TEAM_ID env vars)"
  echo "   See DISTRIBUTION.md for full notarization instructions."
  echo ""

  : "${APPLE_ID:?}"
  : "${APPLE_APP_PASSWORD:?}"
  : "${TEAM_ID:?}"

  xcrun notarytool submit "$DMG_PATH" \
    --apple-id "$APPLE_ID" \
    --password "$APPLE_APP_PASSWORD" \
    --team-id "$TEAM_ID" \
    --wait

  echo "📎 Stapling..."
  xcrun stapler staple "$DMG_PATH"
  echo "✅ Notarized and stapled."
fi

echo ""
echo "🎉 Done!  →  $DMG_PATH"
echo "   Size: $(du -sh "$DMG_PATH" | cut -f1)"
