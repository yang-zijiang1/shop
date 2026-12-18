#!/usr/bin/env bash
# Build a signed TikTok Shop IPA on macOS with Xcode.
#
# Usage:
#   DEVELOPMENT_TEAM=ABCDE12345 bash tools/build_ipa.sh
#   DEVELOPMENT_TEAM=ABCDE12345 METHOD=app-store-connect bash tools/build_ipa.sh
#
# Requirements on the Mac:
#   - macOS + Xcode 16 or newer (Capacitor 7)
#   - Node.js 20+ and npm
#   - CocoaPods (brew install cocoapods)
#   - An Apple ID signed into Xcode (Xcode > Settings > Accounts) with access to the Team ID
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

METHOD="${METHOD:-development}"          # development | ad-hoc | app-store-connect | enterprise
BUNDLE_ID="${BUNDLE_ID:-com.tiktokshop.mx}"
TEAM="${DEVELOPMENT_TEAM:-}"
OUT_DIR="${OUT_DIR:-$ROOT/../dist}"
BUILD_DIR="$ROOT/build"
ARCHIVE="$BUILD_DIR/TikTokShop.xcarchive"

say() { printf '\n\033[1;36m== %s ==\033[0m\n' "$*"; }
die() { printf '\n\033[1;31m%s\033[0m\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || die "IPA 打包需要 macOS + Xcode：请把整个 app-ios 目录拷到 Mac 上，再执行本脚本（如 DEVELOPMENT_TEAM=你的团队ID bash tools/build_ipa.sh）。"
command -v xcodebuild >/dev/null 2>&1 || die "未找到 xcodebuild，请安装 Xcode 并在终端执行 sudo xcode-select -s /Applications/Xcode.app"
command -v node >/dev/null 2>&1 || die "未找到 Node.js（建议 20 或更高版本）"
command -v npm >/dev/null 2>&1 || die "未找到 npm"
command -v pod >/dev/null 2>&1 || die "未找到 CocoaPods，请先执行：brew install cocoapods（或 sudo gem install cocoapods）"

if [ -z "$TEAM" ]; then
  cat >&2 <<'EOF'

请先设置 Apple 开发者团队 ID（DEVELOPMENT_TEAM，10 位字符）：
  DEVELOPMENT_TEAM=ABCDE12345 bash tools/build_ipa.sh

查看团队 ID：登录 https://developer.apple.com/account → Membership details → Team ID；
或在 Xcode → Settings → Accounts 登录 Apple ID 后，在工程 Signing & Capabilities 里选择团队。
如只打 App Store / TestFlight 包：
  DEVELOPMENT_TEAM=ABCDE12345 METHOD=app-store-connect bash tools/build_ipa.sh
EOF
  exit 1
fi

say "检查 Xcode"
xcodebuild -version

say "同步 Capacitor 网页资源与 iOS 依赖"
if [ ! -d node_modules/@capacitor/ios ]; then
  npm ci
fi
npx cap sync ios
if [ ! -d ios/App/Pods ]; then
  (cd ios/App && pod install)
fi

mkdir -p "$BUILD_DIR" "$OUT_DIR"
VERSION="$(grep -m1 'MARKETING_VERSION' ios/App/App.xcodeproj/project.pbxproj | sed -E 's/.*MARKETING_VERSION = ([^;]+);/\1/' | tr -d '[:space:]')"
VERSION="${VERSION:-1.0.1}"
EXPORT_OPTIONS="$BUILD_DIR/ExportOptions.plist"

say "生成 ExportOptions.plist（method=$METHOD, team=$TEAM, bundle=$BUNDLE_ID）"
cat > "$EXPORT_OPTIONS" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>$METHOD</string>
    <key>destination</key>
    <string>export</string>
    <key>signingStyle</key>
    <string>automatic</string>
    <key>teamID</key>
    <string>$TEAM</string>
    <key>stripSwiftSymbols</key>
    <true/>
    <key>compileBitcode</key>
    <false/>
    <key>manageAppVersionAndBuildNumber</key>
    <true/>
</dict>
</plist>
EOF

say "Archive（Release，generic/platform=iOS）"
rm -rf "$ARCHIVE"
set +e
xcodebuild \
  -workspace ios/App/App.xcworkspace \
  -scheme App \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  -allowProvisioningUpdates \
  DEVELOPMENT_TEAM="$TEAM" \
  PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
  CODE_SIGN_STYLE=Automatic \
  clean archive 2>&1 | tee "$BUILD_DIR/archive.log"
STATUS="${PIPESTATUS[0]}"
set -e
if [ "$STATUS" -ne 0 ]; then
  die "Archive 失败，请查看 $BUILD_DIR/archive.log。常见原因：团队没有创建 App ID / 设备未注册 / Xcode 未登录对应 Apple ID。"
fi

say "Export IPA"
rm -rf "$BUILD_DIR/export"
set +e
xcodebuild \
  -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportOptionsPlist "$EXPORT_OPTIONS" \
  -exportPath "$BUILD_DIR/export" \
  -allowProvisioningUpdates 2>&1 | tee "$BUILD_DIR/export.log"
STATUS="${PIPESTATUS[0]}"
set -e
if [ "$STATUS" -ne 0 ]; then
  die "Export 失败，请查看 $BUILD_DIR/export.log。若为 development/ad-hoc 方式，请确认测试设备 UDID 已加入描述文件；如要上架或 TestFlight，请改用 METHOD=app-store-connect。"
fi

IPA_SRC="$(find "$BUILD_DIR/export" -maxdepth 1 -name '*.ipa' | head -n 1)"
[ -n "$IPA_SRC" ] || die "导出目录里没有找到 .ipa：$BUILD_DIR/export"
IPA_DST="$OUT_DIR/TikTokShop-$VERSION.ipa"
cp "$IPA_SRC" "$IPA_DST"

say "完成"
ls -lh "$IPA_DST"
echo "IPA: $IPA_DST"
echo "安装/分发：App Store Connect / TestFlight 上传该 IPA；development 方式可通过 Apple Configurator 或 Xcode Devices 安装到已注册设备。"
