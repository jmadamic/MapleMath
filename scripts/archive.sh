#!/bin/bash
# Builds a Release archive of Maple Math and exports it for the App Store.
#
#   scripts/archive.sh            archive + export an .ipa to build/export (nothing leaves this Mac)
#   scripts/archive.sh --upload   archive + upload straight to App Store Connect (then TestFlight)
#
# The version (e.g. 1.0) comes from MARKETING_VERSION in project.yml.
# The build number is set here: BUILD_NUMBER=7 scripts/archive.sh, or by default
# the current date and time (YYYYMMDDHHMM), so every upload is higher than the last.
# Uploading uses the Apple ID signed in to Xcode (Settings › Accounts).
set -euo pipefail

cd "$(dirname "$0")/.."

UPLOAD=false
[[ "${1:-}" == "--upload" ]] && UPLOAD=true

BUILD_NUMBER="${BUILD_NUMBER:-$(date +%Y%m%d%H%M)}"
ARCHIVE="build/MapleMath.xcarchive"
EXPORT_DIR="build/export"
OPTIONS="build/ExportOptions.plist"

echo "› Generating project"
xcodegen generate --quiet

echo "› Running tests"
SIM_ID=$(xcrun simctl list devices available | grep -m1 -E '^ +iPhone' | grep -oE '[0-9A-F-]{36}')
xcodebuild test -scheme MapleMath \
  -destination "platform=iOS Simulator,id=$SIM_ID" \
  -derivedDataPath build/DerivedData -quiet
xcrun simctl shutdown "$SIM_ID" 2>/dev/null || true

echo "› Archiving (build $BUILD_NUMBER)"
rm -rf "$ARCHIVE"
xcodebuild archive -scheme MapleMath -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  -derivedDataPath build/DerivedData \
  -allowProvisioningUpdates \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  -quiet

# Never ship Google's sample AdMob IDs (they only serve test ads).
APP_PLIST="$ARCHIVE/Products/Applications/MapleMath.app/Info.plist"
for KEY in GADApplicationIdentifier MapleMathBannerAdUnitID; do
  if /usr/libexec/PlistBuddy -c "Print :$KEY" "$APP_PLIST" | grep -q 'ca-app-pub-3940256099942544'; then
    echo "✗ The archive's $KEY is a Google test ID. Set the real one in project.yml (ADMOB_* for Release)." >&2
    exit 1
  fi
done

cp scripts/ExportOptions.plist "$OPTIONS"
if $UPLOAD; then
  plutil -replace destination -string upload "$OPTIONS"
  echo "› Uploading to App Store Connect"
else
  echo "› Exporting .ipa to $EXPORT_DIR"
fi
rm -rf "$EXPORT_DIR"
xcodebuild -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportOptionsPlist "$OPTIONS" \
  -exportPath "$EXPORT_DIR" \
  -allowProvisioningUpdates \
  -quiet

VERSION=$(/usr/libexec/PlistBuddy -c 'Print :ApplicationProperties:CFBundleShortVersionString' "$ARCHIVE/Info.plist")
if $UPLOAD; then
  echo "✓ Uploaded Maple Math $VERSION ($BUILD_NUMBER). It appears in App Store Connect › TestFlight after processing (usually 10–30 min)."
else
  echo "✓ Exported Maple Math $VERSION ($BUILD_NUMBER) to $EXPORT_DIR. Run with --upload to send it to App Store Connect."
fi
