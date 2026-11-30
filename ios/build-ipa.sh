#!/bin/bash
# Bouwt een ongetekende FitLog.ipa om te installeren met SideStore, AltStore of Sideloadly.
# Gebruik op je Mac (Xcode moet geïnstalleerd zijn):  cd ios && ./build-ipa.sh
# Resultaat: ios/build/FitLog.ipa
set -euo pipefail

cd "$(dirname "$0")"
BUILD_DIR="$(pwd)/build"
ARCHIVE="$BUILD_DIR/FitLog.xcarchive"

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

echo "▶ Bouwen (dit duurt 1–3 minuten)…"
xcodebuild archive \
  -project FitLog.xcodeproj \
  -scheme FitLog \
  -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath "$ARCHIVE" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  -quiet

echo "▶ IPA maken…"
mkdir -p "$BUILD_DIR/Payload"
cp -R "$ARCHIVE/Products/Applications/FitLog.app" "$BUILD_DIR/Payload/"
(cd "$BUILD_DIR" && zip -qry FitLog.ipa Payload)
rm -rf "$BUILD_DIR/Payload"

echo "✅ Klaar: $BUILD_DIR/FitLog.ipa"
echo "   Zet dit bestand op je iPhone (AirDrop of iCloud Drive) en open het met SideStore of AltStore."
