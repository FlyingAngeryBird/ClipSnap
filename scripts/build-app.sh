#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="ClipSnap"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/${APP_NAME}.app"
INSTALL_PATH="/Applications/${APP_NAME}.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICON_SRC="$ROOT_DIR/Resources/AppIcon.icns"

INSTALL_TO_APPLICATIONS=false
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL_TO_APPLICATIONS=true ;;
  esac
done

# Detect Apple Silicon even when invoked from an x86_64/Rosetta shell
if [[ -z "${TARGET_ARCH:-}" ]]; then
  if [[ "$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" == "1" ]]; then
    TARGET_ARCH="arm64"
  else
    TARGET_ARCH="$(uname -m)"
  fi
fi

# Prefer a persistent local Code Signing certificate (so macOS Sequoia/Tahoe TCC permissions survive rebuilds).
# Order: explicit SIGN_IDENTITY env -> "ClipSnap CodeSign" -> "ClipSnap Local Dev" -> Apple Development -> fallback ad-hoc "-"
if [[ -z "${SIGN_IDENTITY:-}" ]]; then
  if security find-identity -p codesigning 2>/dev/null | grep -q '"ClipSnap CodeSign"'; then
    SIGN_IDENTITY="ClipSnap CodeSign"
  elif security find-identity -p codesigning 2>/dev/null | grep -q '"ClipSnap Local Dev"'; then
    SIGN_IDENTITY="ClipSnap Local Dev"
  else
    APPLE_DEV="$(security find-identity -v -p codesigning 2>/dev/null | sed -n 's/.*"\(Apple Development:[^"]*\)".*/\1/p' | head -n 1 || true)"
    if [[ -n "$APPLE_DEV" ]]; then
      SIGN_IDENTITY="$APPLE_DEV"
    else
      SIGN_IDENTITY="-"
    fi
  fi
fi

echo "==> Building $APP_NAME (Release, native $TARGET_ARCH)..."
cd "$ROOT_DIR"
swift build -c release --arch "$TARGET_ARCH"

BIN_DIR="$(swift build -c release --arch "$TARGET_ARCH" --show-bin-path)"
BIN_PATH="$BIN_DIR/$APP_NAME"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "Error: Binary not found at $BIN_PATH" >&2
  exit 1
fi

echo "==> Packaging $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"
if codesign --display "$MACOS_DIR/$APP_NAME" 2>/dev/null; then
  codesign --remove-signature "$MACOS_DIR/$APP_NAME"
fi
xcrun strip -S -x "$MACOS_DIR/$APP_NAME"

if [[ -f "$ICON_SRC" ]]; then
  cp "$ICON_SRC" "$RESOURCES_DIR/AppIcon.icns"
fi

cat > "$CONTENTS_DIR/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>ClipSnap</string>
    <key>CFBundleExecutable</key>
    <string>ClipSnap</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.clipsnap.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>ClipSnap</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
PLIST

plutil -lint "$CONTENTS_DIR/Info.plist"

if [[ "$SIGN_IDENTITY" == "-" ]]; then
  echo "⚠️  Warning: Using Ad-hoc signing (-). On macOS 15/26, TCC Screen Recording & Accessibility"
  echo "   permissions may fail or reset across rebuilds. Create a local 'ClipSnap Local Dev' Code Signing"
  echo "   certificate in Keychain Access for rock-solid persistent permissions."
  codesign --force --deep --sign - "$APP_BUNDLE"
else
  echo "==> Code signing with persistent identity: $SIGN_IDENTITY"
  codesign --force --deep --sign "$SIGN_IDENTITY" "$APP_BUNDLE"
fi
codesign --verify --strict --verbose=2 "$APP_BUNDLE"

if [[ "$INSTALL_TO_APPLICATIONS" == "true" ]]; then
  echo "==> Installing single canonical copy to $INSTALL_PATH..."
  rm -rf "$INSTALL_PATH"
  mv "$APP_BUNDLE" "$INSTALL_PATH"
  rmdir "$BUILD_DIR" 2>/dev/null || true
  touch "$INSTALL_PATH"
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$INSTALL_PATH" 2>/dev/null || true
  echo "==> Installed cleanly to $INSTALL_PATH"
else
  touch "$APP_BUNDLE"
  echo "==> Local test bundle ready at $APP_BUNDLE (not installed to /Applications)"
  echo "    Pass --install once verified to install cleanly into /Applications."
fi
