#!/usr/bin/env bash
set -euo pipefail

APP_NAME="deepCopy"
BUILD_DIR=".build/release"
APP_BUNDLE="${APP_NAME}.app"
OUTPUT_DIR="dist"

echo "→ Building universal release binary (arm64 + x86_64)..."
swift build -c release --arch arm64 --arch x86_64

echo "→ Assembling ${APP_BUNDLE}..."
rm -rf "${OUTPUT_DIR}"
mkdir -p "${OUTPUT_DIR}/${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${OUTPUT_DIR}/${APP_BUNDLE}/Contents/Resources"

# Copy binary
cp "${BUILD_DIR}/${APP_NAME}" "${OUTPUT_DIR}/${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"

# Copy Info.plist (bump CFBundleVersion/CFBundleShortVersionString if VERSION is set)
VERSION="${VERSION:-1.0.0}"
sed "s|<string>1.0.0</string>|<string>${VERSION}</string>|g" Info.plist \
    > "${OUTPUT_DIR}/${APP_BUNDLE}/Contents/Info.plist"

echo "→ Packaging as ${APP_NAME}-${VERSION}.zip..."
cd "${OUTPUT_DIR}"
zip -r --symlinks "${APP_NAME}-${VERSION}.zip" "${APP_BUNDLE}"
cd ..

echo ""
echo "✓ Done!  dist/${APP_NAME}-${VERSION}.zip"
echo ""
echo "To install: unzip and drag deepCopy.app to /Applications"
echo "First launch: right-click → Open (bypasses Gatekeeper for unsigned apps)"
