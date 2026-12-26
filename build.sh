#!/bin/bash
# Builds GlossBar.app and packages dist/GlossBar-<version>.zip
# (GlossBar.app, install.sh, uninstall.sh, README.md, LICENSE).
#
# Optional environment:
#   BUNDLE_ID       bundle identifier, also the launch agent label (default: local.glossbar)
#   SIGN_ID         codesign identity, e.g. "Developer ID Application: Name (TEAMID)" (default: ad hoc)
#   NOTARY_PROFILE  notarytool keychain profile; when set, the app is notarized and stapled
set -euo pipefail
cd "$(dirname "$0")"
VERSION="0.1"
LABEL="${BUNDLE_ID:-local.glossbar}"
SIGN_ID="${SIGN_ID:--}"
NAME="GlossBar-$VERSION"

swift build -c release --product GlossBar

# Every build is put together in a new empty folder, so nothing from an older build gets in.
PACKAGE_FOLDER="$(mktemp -d)/$NAME"
APP="$PACKAGE_FOLDER/GlossBar.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" dist
cp .build/release/GlossBar "$APP/Contents/MacOS/"
cp Resources/AppIcon.icns Resources/Assets.car "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
 <key>CFBundleIdentifier</key><string>$LABEL</string>
 <key>CFBundleName</key><string>GlossBar</string>
 <key>CFBundleExecutable</key><string>GlossBar</string>
 <key>CFBundleIconFile</key><string>AppIcon</string>
 <key>CFBundleIconName</key><string>AppIcon</string>
 <key>CFBundlePackageType</key><string>APPL</string>
 <key>CFBundleShortVersionString</key><string>$VERSION</string>
 <key>CFBundleVersion</key><string>$VERSION</string>
 <key>LSUIElement</key><true/>
 <key>LSMinimumSystemVersion</key><string>26.4</string>
 <key>NSHumanReadableCopyright</key><string>Open source</string>
</dict></plist>
PL
if [ "$SIGN_ID" = "-" ]; then
  codesign --force -s - "$APP"
else
  codesign --force --options runtime --timestamp -s "$SIGN_ID" "$APP"
fi
codesign --verify --strict "$APP"

if [ -n "${NOTARY_PROFILE:-}" ]; then
  [ "$SIGN_ID" != "-" ] || { echo "Notarization needs SIGN_ID (a Developer ID identity)"; exit 1; }
  ditto -c -k --keepParent "$APP" "$PACKAGE_FOLDER.notarize.zip"
  xcrun notarytool submit "$PACKAGE_FOLDER.notarize.zip" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$APP"
fi

cp scripts/install.sh scripts/uninstall.sh README.md LICENSE "$PACKAGE_FOLDER/"
ditto -c -k --keepParent "$PACKAGE_FOLDER" "dist/$NAME.zip"
echo "Built $(pwd)/dist/$NAME.zip"
