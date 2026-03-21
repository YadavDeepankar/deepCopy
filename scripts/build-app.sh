#!/usr/bin/env bash
set -euo pipefail

APP_NAME="deepCopy"
APP_BUNDLE="${APP_NAME}.app"
OUTPUT_DIR="dist"
# Must match the swift build invocation (universal builds land under .build/apple/…, not .build/release/)
BUILD_FLAGS=( -c release --arch arm64 --arch x86_64 )

echo "→ Building universal release binary (arm64 + x86_64)..."
swift build "${BUILD_FLAGS[@]}"

BIN_DIR="$(swift build "${BUILD_FLAGS[@]}" --show-bin-path)"
BIN="${BIN_DIR}/${APP_NAME}"

echo "→ Assembling ${APP_BUNDLE} (from ${BIN})..."
rm -rf "${OUTPUT_DIR}"
mkdir -p "${OUTPUT_DIR}/${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${OUTPUT_DIR}/${APP_BUNDLE}/Contents/Resources"

# Copy binary
cp "${BIN}" "${OUTPUT_DIR}/${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"

# Copy Info.plist (bump CFBundleVersion/CFBundleShortVersionString if VERSION is set)
VERSION="${VERSION:-1.0.0}"
sed "s|<string>1.0.0</string>|<string>${VERSION}</string>|g" Info.plist \
    > "${OUTPUT_DIR}/${APP_BUNDLE}/Contents/Info.plist"

echo "→ Ad-hoc signing ${APP_BUNDLE}..."
codesign --force --deep --sign - "${OUTPUT_DIR}/${APP_BUNDLE}"

# In local dev, clear the stale TCC entry so macOS prompts cleanly on next launch
if [ -z "${CI:-}" ]; then
    echo "→ Resetting Accessibility TCC entry (local dev only)..."
    tccutil reset Accessibility com.yadavdeepankar.deepcopy 2>/dev/null || true
fi

echo "→ Packaging as ${APP_NAME}-${VERSION}.zip..."
cd "${OUTPUT_DIR}"
zip -r --symlinks "${APP_NAME}-${VERSION}.zip" "${APP_BUNDLE}"
cd ..

echo ""
echo "✓ Done!  dist/${APP_NAME}-${VERSION}.zip"
echo ""
echo "To install: unzip and drag deepCopy.app to /Applications"
echo "First launch: right-click → Open (bypasses Gatekeeper for unsigned apps)"
