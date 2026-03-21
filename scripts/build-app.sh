#!/usr/bin/env bash
set -euo pipefail

APP_NAME="deepCopy"
APP_BUNDLE="${APP_NAME}.app"
OUTPUT_DIR="dist"

# Universal binary needs full Xcode (xcbuild). Fall back to native arch for local machines without it.
BUILD_FLAGS=( -c release --arch arm64 --arch x86_64 )
echo "→ Building release binary (trying universal arm64 + x86_64)..."
if ! swift build "${BUILD_FLAGS[@]}" 2>/dev/null; then
    echo "→ Universal build unavailable (install Xcode for fat binary). Building native release only…"
    BUILD_FLAGS=( -c release )
    swift build "${BUILD_FLAGS[@]}"
fi

BIN_DIR="$(swift build "${BUILD_FLAGS[@]}" --show-bin-path)"
BIN="${BIN_DIR}/${APP_NAME}"

echo "→ Assembling ${APP_BUNDLE} (from ${BIN})..."
rm -rf "${OUTPUT_DIR}"
mkdir -p "${OUTPUT_DIR}/${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${OUTPUT_DIR}/${APP_BUNDLE}/Contents/Resources"

# Copy binary
cp "${BIN}" "${OUTPUT_DIR}/${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"

# Copy Info.plist (replace CFBundleVersion / CFBundleShortVersionString semver with VERSION)
VERSION="${VERSION:-1.0.0}"
sed -E "s|<string>[0-9]+\\.[0-9]+\\.[0-9]+</string>|<string>${VERSION}</string>|g" Info.plist \
    > "${OUTPUT_DIR}/${APP_BUNDLE}/Contents/Info.plist"

echo "→ Ad-hoc signing ${APP_BUNDLE}..."
codesign --force --deep --sign - "${OUTPUT_DIR}/${APP_BUNDLE}"

# Optional: RESET_TCC=1 clears Accessibility for this bundle id (use after reinstall / signature change)
if [ -n "${RESET_TCC:-}" ] && [ -z "${CI:-}" ]; then
    echo "→ Resetting Accessibility TCC entry (RESET_TCC=1)..."
    tccutil reset Accessibility com.yadavdeepankar.deepcopy 2>/dev/null || true
fi

echo "→ Packaging as ${APP_NAME}-${VERSION}.zip..."
cd "${OUTPUT_DIR}"
zip -r --symlinks "${APP_NAME}-${VERSION}.zip" "${APP_BUNDLE}"
cd ..

echo ""
echo "✓ Done!  dist/${APP_NAME}-${VERSION}.zip"
if command -v lipo >/dev/null 2>&1; then
    echo "  Architectures: $(lipo -archs "${OUTPUT_DIR}/${APP_BUNDLE}/Contents/MacOS/${APP_NAME}" 2>/dev/null | tr '\n' ' ' || echo "(see binary)")"
fi
echo ""
echo "To install: unzip and drag deepCopy.app to /Applications"
echo "First launch: right-click → Open (bypasses Gatekeeper for unsigned apps)"
