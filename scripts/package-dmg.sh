#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="ClipSnap"
VERSION="0.1.0"
DIST_DIR="$ROOT_DIR/dist"
DMG_PATH="$DIST_DIR/${APP_NAME}-${VERSION}-macOS.dmg"
ICON_SRC="$ROOT_DIR/Resources/AppIcon.icns"

STAGE_DIR="$(mktemp -d /tmp/clipsnap-dmg-stage.XXXXXX)"
trap 'rm -rf "$STAGE_DIR"' EXIT

APP_BUNDLE="$STAGE_DIR/${APP_NAME}.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

cd "$ROOT_DIR"

echo "==> 1/5 Building Release arm64..."
swift build -c release --arch arm64
ARM64_BIN="$(swift build -c release --arch arm64 --show-bin-path)/$APP_NAME"

echo "==> 2/5 Building Release x86_64 (for Intel Mac compatibility)..."
swift build -c release --arch x86_64
X64_BIN="$(swift build -c release --arch x86_64 --show-bin-path)/$APP_NAME"

echo "==> 3/5 Creating stripped Universal binary (arm64 + x86_64, zero source files)..."
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$DIST_DIR"
lipo -create "$ARM64_BIN" "$X64_BIN" -output "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"
if codesign --display "$MACOS_DIR/$APP_NAME" 2>/dev/null; then
  codesign --remove-signature "$MACOS_DIR/$APP_NAME"
fi
# Strip debug symbols & local symbols to protect internals and minimize binary size
xcrun strip -S -x "$MACOS_DIR/$APP_NAME"

if [[ -f "$ICON_SRC" ]]; then
  cp "$ICON_SRC" "$RESOURCES_DIR/AppIcon.icns"
fi

cat > "$CONTENTS_DIR/Info.plist" << PLIST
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
    <string>${VERSION}</string>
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

echo "==> 4/5 Signing distributable app bundle (universal ad-hoc for Option A sharing)..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

# Add Applications drag-drop link and concise install guide
ln -s /Applications "$STAGE_DIR/Applications"

cat > "$STAGE_DIR/安装说明.txt" << 'GUIDE'
ClipSnap 安装与首次打开说明（支持 macOS 14+，M 芯片与 Intel 通用）
================================================================

一、安装步骤
1. 将「ClipSnap」拖入旁边的「Applications（应用程序）」文件夹即可完成安装。

二、首次打开（若系统提示“无法验证开发者”或“已损坏”）
由于本安装包为个人免费分享版（未购买苹果企业公证），从微信/网盘下载后首次打开会被 macOS 拦截。
只需任选以下一种方式放行一次即可（之后不会再提示）：

【方式一：最快捷，终端执行一行命令】
打开「终端」，粘贴执行下面这行命令后，即可直接双击打开 ClipSnap：
    xattr -cr /Applications/ClipSnap.app

【方式二：系统设置放行】
1. 双击 ClipSnap，看到拦截提示后点「完成」；
2. 打开「系统设置 → 隐私与安全性」，滑到页面最底部，点击「仍要打开」并输入开机密码。

三、权限与快捷键
- 打开后，顶部菜单栏会出现小鸟图标（左键呼出剪贴板历史，右键展开菜单）。
- 默认全局快捷键：
    ⌥V（Option + V）：呼出剪贴板历史，单击即可直接粘贴
    ⌥A（Option + A）：区域截图并原地标注（箭头/框选/序号/符号/文字/马赛克）
- 如需「单击自动粘贴」和「区域截图」，点浮窗右上角齿轮 →「系统权限」开启「辅助功能」与「屏幕录制」开关，然后点击「重启生效」即可。
GUIDE

echo "==> 5/5 Creating compressed DMG image..."
rm -f "$DMG_PATH"
hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  -imagekey zlib-level=9 \
  "$DMG_PATH"

echo "==> Cleaning temporary x86_64 build cache to keep workspace lean..."
rm -rf "$ROOT_DIR/.build/x86_64-apple-macosx"

echo "==> Verifying DMG binary architectures & contents..."
file "$MACOS_DIR/$APP_NAME"
ls -lh "$DMG_PATH"
echo "==> Done! Shareable installer ready at: $DMG_PATH"
