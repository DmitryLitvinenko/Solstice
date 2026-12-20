#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Solstice"
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_BUNDLE="${ROOT_DIR}/build/${APP_NAME}.app"
ZIP_PATH="${ROOT_DIR}/build/${APP_NAME}-macOS-universal.zip"

cd "${ROOT_DIR}"
echo "Building ${APP_NAME} (Universal: arm64 + x86_64)..."

rm -rf "${APP_BUNDLE}" "${ZIP_PATH}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${APP_BUNDLE}/Contents/Resources"
if [[ -f "${ROOT_DIR}/resources/Solstice.icns" ]]; then
    cp "${ROOT_DIR}/resources/Solstice.icns" "${APP_BUNDLE}/Contents/Resources/Solstice.icns"
fi

COMMON_FLAGS=(
    -O2 -fobjc-arc -Wall -Wextra -Wno-unused-parameter
    -mmacosx-version-min=13.0
    -framework Cocoa
    -framework QuartzCore
    -framework CoreGraphics
    -framework Metal
    -framework ServiceManagement
    -framework AVFoundation
)

BIN_ARM64="${ROOT_DIR}/build/${APP_NAME}-arm64"
BIN_X86="${ROOT_DIR}/build/${APP_NAME}-x86_64"

clang -arch arm64 "${COMMON_FLAGS[@]}" -o "${BIN_ARM64}" src/*.m
clang -arch x86_64 "${COMMON_FLAGS[@]}" -o "${BIN_X86}" src/*.m

lipo -create -output "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}" "${BIN_ARM64}" "${BIN_X86}"
rm -f "${BIN_ARM64}" "${BIN_X86}"

cat > "${APP_BUNDLE}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>Solstice</string>
    <key>CFBundleIdentifier</key>
    <string>com.local.solstice</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.1.4</string>
    <key>CFBundleVersion</key>
    <string>11</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

# Ad-hoc codesign for clean execution on Apple Silicon & Intel Macs
codesign --force --deep --sign - "${APP_BUNDLE}"

# Package distributable zip preserving macOS bundle metadata
ditto -c -k --keepParent "${APP_BUNDLE}" "${ZIP_PATH}"

echo "Built Universal app: ${APP_BUNDLE}"
echo "Architectures: $(lipo -archs "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}")"
echo "Packaged zip: ${ZIP_PATH}"
