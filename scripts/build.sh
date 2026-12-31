#!/bin/bash
# Builds the release app into ./dist.
#   ./scripts/build.sh [version]        needs Xcode and XcodeGen (brew install xcodegen)
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${1:-}"
rm -rf dist && mkdir -p dist
xcodegen generate --quiet
xcodebuild -project Cantina.xcodeproj -scheme Cantina -configuration Release -derivedDataPath build -destination 'generic/platform=macOS' \
  ARCHS=arm64 ${VERSION:+MARKETING_VERSION="$VERSION"} -quiet build
APP=dist/Cantina.app
ditto build/Build/Products/Release/Cantina.app "$APP"
# Ad-hoc unless CANTINA_SIGN names a certificate (scripts/install.sh does that for this Mac only).
codesign --force --options runtime --sign "${CANTINA_SIGN:--}" "$APP"
codesign --verify --deep --strict "$APP"
ditto -c -k --keepParent "$APP" dist/Cantina.zip
echo "Cantina $(defaults read "$PWD/$APP/Contents/Info" CFBundleShortVersionString)"
