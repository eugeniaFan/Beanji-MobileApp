#!/usr/bin/env bash
# Usage: bash scripts/build-ipa.sh
# Builds an unsigned Release app for real devices and packs it as build/Beanji.ipa.
# The .ipa is unsigned and has to be signed before it can be installed.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

PROJECT="Beanji/Beanji.xcodeproj"
EXPECTED_BUNDLE_ID="de.eugeniafanenstiel.Beanji"
EXPECTED_MIN_IOS="26.5"
DERIVED="build/DerivedData"
IPA="build/Beanji.ipa"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "ERROR: xcodebuild not found. Building the .ipa needs macOS with Xcode." >&2
  echo "       Run this script in the CI workflow (macOS runner) instead." >&2
  exit 1
fi

echo "== Build (Release, generic iOS device, unsigned) =="
rm -rf "$DERIVED" "$IPA" build/Payload
mkdir -p build
xcodebuild build \
  -project "$PROJECT" \
  -scheme Beanji \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""

APP="$DERIVED/Build/Products/Release-iphoneos/Beanji.app"
if [ ! -d "$APP" ]; then
  echo "ERROR: built app not found at $APP" >&2
  exit 1
fi

echo "== Pack =="
mkdir -p build/Payload
cp -R "$APP" build/Payload/Beanji.app
(cd build && zip -qry Beanji.ipa Payload)
rm -rf build/Payload

echo "== Check $IPA =="
CHECK_DIR="$(mktemp -d)"
trap 'rm -rf "$CHECK_DIR"' EXIT
unzip -q "$IPA" -d "$CHECK_DIR"
PLIST="$CHECK_DIR/Payload/Beanji.app/Info.plist"
[ -f "$PLIST" ] || { echo "ERROR: Payload/Beanji.app/Info.plist missing in the .ipa" >&2; exit 1; }

plist_get() { /usr/libexec/PlistBuddy -c "Print :$1" "$PLIST" 2>/dev/null || true; }

BUNDLE_ID="$(plist_get CFBundleIdentifier)"
MIN_IOS="$(plist_get MinimumOSVersion)"
echo "Bundle ID:   $BUNDLE_ID"
echo "Minimum iOS: $MIN_IOS"

[ "$BUNDLE_ID" = "$EXPECTED_BUNDLE_ID" ] \
  || { echo "ERROR: bundle ID is '$BUNDLE_ID', expected '$EXPECTED_BUNDLE_ID'" >&2; exit 1; }
[ "$MIN_IOS" = "$EXPECTED_MIN_IOS" ] \
  || { echo "ERROR: minimum iOS is '$MIN_IOS', expected '$EXPECTED_MIN_IOS'" >&2; exit 1; }

USAGE="$(plutil -convert xml1 -o - "$PLIST" | grep -oE '<key>NS[A-Za-z]*UsageDescription</key>' || true)"
if [ -n "$USAGE" ]; then
  echo "ERROR: Info.plist contains usage descriptions (the app needs no permissions):" >&2
  echo "$USAGE" >&2
  exit 1
fi
echo "Usage descriptions: none"

SIZE="$(du -h "$IPA" | cut -f1)"
echo "Size: $SIZE ($(wc -c < "$IPA" | tr -d ' ') bytes)"
echo "OK: $IPA"
