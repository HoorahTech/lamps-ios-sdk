#!/usr/bin/env bash
# 产出 LampsSDK / LampsPay / LampsCSJAdapter / LampsGDTAdapter / LampsNoahAdapter /
# LampsTakuAdapter / LampsAlipayAdapter / LampsWeChatAdapter / LampsDevTools
# 共 9 个 xcframework、LampsSDKResources.bundle，以及可选 ThirdParty
# （汇川 Vendor；穿山甲/优量汇/Taku 来自 Pods 时可一并拷贝）。
# 支付宝、微信不进 ThirdParty，产物不内嵌对应 SDK，宿主自备。
#
# 资源不能打进静态 xcframework：静态 linkage 下 .framework 不会进 App 包，
# 宿主拿不到里面的图片。因此单独编 LampsSDKResources.bundle，与 xcframework 并列分发。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/Distribution"
OUT="$ROOT/build/xcframeworks"
ARCHIVES="$ROOT/build/archives"
VERSION="${LAMPS_SDK_VERSION:-1.0.6.1}"

export LANG="${LANG:-en_US.UTF-8}"
export LC_ALL="${LC_ALL:-en_US.UTF-8}"

# 允许 Swift 6.2.x 出包；发布前须用最低支持的 Swift 6.2.0 宿主验证。
MINIMUM_IOS="12.0"
fail() { echo "error: $*" >&2; exit 1; }

[[ -d "${DEVELOPER_DIR:-}" ]] || fail "请通过 DEVELOPER_DIR 指定 Xcode 26。"
export DEVELOPER_DIR
XCODE_VERSION="$(xcodebuild -version)"
SWIFT_COMPILER="$(xcrun swiftc --version)"
grep -Eq '^Xcode 26([.]|$)' <<< "$XCODE_VERSION" || fail "请使用 Xcode 26 出包。"
grep -Eq '^Apple Swift version 6[.]2([.][0-9]+)*[[:space:]]' <<< "$SWIFT_COMPILER" || fail "需要 Apple Swift 6.2.x 工具链。"
XCODE_BUILD="$(awk '/^Build version / { print $3 }' <<< "$XCODE_VERSION")"
printf '==> Build toolchain:\n%s\n%s\n' "$XCODE_VERSION" "$SWIFT_COMPILER"
grep -Eq '^[[:space:]]*use_binary[[:space:]]*=[[:space:]]*false[[:space:]]*(#.*)?$' "$ROOT/LampsSDK.podspec" || fail "出包前请将 use_binary 改为 false。"

# 同步前检查接口及真实二进制的最低系统版本。
validate_framework() {
  local framework="$1" executable architectures architecture
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :MinimumOSVersion' "$framework/Info.plist")" == "$MINIMUM_IOS" ]] || fail "$framework 最低系统版本必须为 iOS ${MINIMUM_IOS}。"
  compgen -G "$framework/Modules/*.swiftmodule/*.swiftinterface" > /dev/null || fail "$framework 缺少 .swiftinterface。"
  executable="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$framework/Info.plist")"
  architectures="$(xcrun lipo -archs "$framework/$executable")"
  for architecture in $architectures; do
    xcrun otool -arch "$architecture" -l "$framework/$executable" | awk -v maximum="$MINIMUM_IOS" -v architecture="$architecture" '
      $1 == "cmd" { build = ($2 == "LC_BUILD_VERSION"); legacy = ($2 == "LC_VERSION_MIN_IPHONEOS"); platform = "" }
      build && $1 == "platform" { platform = $2 }
      (build && $1 == "minos") || (legacy && $1 == "version") {
        count++
        allowed = maximum
        # LC_BUILD_VERSION platform 7 为 iOS 模拟器，arm64 支持始于 iOS 14。
        if (architecture == "arm64" && platform == 7 && maximum + 0 < 14) allowed = "14.0"
        split($2, actual, "."); split(allowed, limit, ".")
        for (i = 1; i <= 3; i++) {
          if (actual[i] + 0 > limit[i] + 0) { bad = 1; break }
          if (actual[i] + 0 < limit[i] + 0) break
        }
      }
      END { if (!count || bad) exit 1 }
    ' || fail "$framework ($architecture) 最低系统版本校验失败，要求 iOS ${MINIMUM_IOS}（arm64 模拟器允许 iOS 14.0），或无法确认最低系统版本。"
  done
}

# 将 xcassets 编成独立 bundle。静态二进制下必须与 xcframework 并列，由宿主拷进 App。
compile_resource_bundle() {
  local dest="$1"
  local assets="$ROOT/LampsSDK/Assets/LampsSDK.xcassets"
  local tmp partial
  if [[ ! -d "$assets" ]]; then
    echo "error: missing $assets" >&2
    exit 1
  fi

  echo "==> Compile LampsSDKResources.bundle"
  tmp="$(mktemp -d)"
  partial="$tmp/partial.plist"
  rm -rf "$dest"
  mkdir -p "$dest"

  xcrun actool \
    --output-format human-readable-text \
    --notices \
    --warnings \
    --compress-pngs \
    --enable-on-demand-resources NO \
    --output-partial-info-plist "$partial" \
    --platform iphoneos \
    --minimum-deployment-target "$MINIMUM_IOS" \
    --target-device iphone \
    --target-device ipad \
    --compile "$dest" \
    "$assets"

  if [[ ! -f "$dest/Assets.car" ]]; then
    echo "error: actool did not produce Assets.car in $dest" >&2
    rm -rf "$tmp"
    exit 1
  fi

  cat > "$dest/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>en</string>
	<key>CFBundleIdentifier</key>
	<string>org.cocoapods.LampsSDKResources</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>LampsSDKResources</string>
	<key>CFBundlePackageType</key>
	<string>BNDL</string>
	<key>CFBundleShortVersionString</key>
	<string>${VERSION}</string>
	<key>CFBundleVersion</key>
	<string>1</string>
	<key>MinimumOSVersion</key>
	<string>${MINIMUM_IOS}</string>
</dict>
</plist>
EOF
  rm -rf "$tmp"
}

echo "==> Root: $ROOT"
echo "==> Output: $OUT"

rm -rf "$OUT" "$ARCHIVES"
mkdir -p "$OUT" "$ARCHIVES"

compile_resource_bundle "$OUT/LampsSDKResources.bundle"

cd "$DIST"
echo "==> pod install (Distribution)"
pod install

WORKSPACE="$DIST/XCBuildHost.xcworkspace"
if [[ ! -d "$WORKSPACE" ]]; then
  echo "error: missing $WORKSPACE after pod install" >&2
  exit 1
fi

COMMON_SETTINGS=(
  SKIP_INSTALL=NO
  BUILD_LIBRARY_FOR_DISTRIBUTION=YES
  ONLY_ACTIVE_ARCH=NO
  CODE_SIGNING_ALLOWED=NO
  CODE_SIGN_IDENTITY=
  CODE_SIGNING_REQUIRED=NO
)

archive_scheme() {
  local scheme="$1"
  local dest_name="$2"
  local destination="$3"
  local archive_path="$ARCHIVES/${scheme}-${dest_name}.xcarchive"

  echo "==> Archive $scheme ($dest_name)"
  xcodebuild archive \
    -workspace "$WORKSPACE" \
    -scheme "$scheme" \
    -destination "$destination" \
    -archivePath "$archive_path" \
    -configuration Release \
    "${COMMON_SETTINGS[@]}"
}

find_framework() {
  local archive_path="$1"
  local name="$2"
  local path
  path="$(find "$archive_path/Products" -name "${name}.framework" -type d 2>/dev/null | head -n 1 || true)"
  if [[ -z "$path" ]]; then
    echo "error: ${name}.framework not found in $archive_path" >&2
    find "$archive_path/Products" -type d -name '*.framework' 2>/dev/null || true
    ls -laR "$archive_path/Products" 2>/dev/null | head -80 || true
    exit 1
  fi
  echo "$path"
}

build_xcframework() {
  local name="$1"
  archive_scheme "$name" "ios" "generic/platform=iOS"
  archive_scheme "$name" "ios-simulator" "generic/platform=iOS Simulator"

  local fw_ios fw_sim
  fw_ios="$(find_framework "$ARCHIVES/${name}-ios.xcarchive" "$name")"
  fw_sim="$(find_framework "$ARCHIVES/${name}-ios-simulator.xcarchive" "$name")"
  validate_framework "$fw_ios"
  validate_framework "$fw_sim"

  echo "==> create-xcframework $name"
  rm -rf "$OUT/${name}.xcframework"
  xcodebuild -create-xcframework \
    -framework "$fw_ios" \
    -framework "$fw_sim" \
    -output "$OUT/${name}.xcframework"
}

xcodebuild -workspace "$WORKSPACE" -list

for scheme in LampsSDK LampsPay LampsCSJAdapter LampsGDTAdapter LampsNoahAdapter LampsTakuAdapter LampsAlipayAdapter LampsWeChatAdapter LampsDevTools; do
  build_xcframework "$scheme"
done

RELEASE="$OUT/LampsSDK-iOS-${VERSION}"
rm -rf "$RELEASE"
mkdir -p "$RELEASE/Adapters" "$RELEASE/DevTools" "$RELEASE/ThirdParty"

cp -R "$OUT/LampsSDK.xcframework" "$RELEASE/"
cp -R "$OUT/LampsPay.xcframework" "$RELEASE/"
cp -R "$OUT/LampsSDKResources.bundle" "$RELEASE/"
cp -R "$OUT/LampsCSJAdapter.xcframework" "$RELEASE/Adapters/"
cp -R "$OUT/LampsGDTAdapter.xcframework" "$RELEASE/Adapters/"
cp -R "$OUT/LampsNoahAdapter.xcframework" "$RELEASE/Adapters/"
cp -R "$OUT/LampsTakuAdapter.xcframework" "$RELEASE/Adapters/"
cp -R "$OUT/LampsAlipayAdapter.xcframework" "$RELEASE/Adapters/"
cp -R "$OUT/LampsWeChatAdapter.xcframework" "$RELEASE/Adapters/"
cp -R "$OUT/LampsDevTools.xcframework" "$RELEASE/DevTools/"

# 同步到仓库 Binary 目录，供 LampsSDK.podspec use_binary = true 引用
BINARY_DIR="$ROOT/LampsSDK/Binary"
echo "==> Sync to $BINARY_DIR"
mkdir -p "$BINARY_DIR/Adapters" "$BINARY_DIR/DevTools"
rm -rf "$BINARY_DIR/LampsSDK.xcframework"
rm -rf "$BINARY_DIR/LampsPay.xcframework"
rm -rf "$BINARY_DIR/LampsSDKResources.bundle"
rm -rf "$BINARY_DIR/Adapters/LampsCSJAdapter.xcframework"
rm -rf "$BINARY_DIR/Adapters/LampsGDTAdapter.xcframework"
rm -rf "$BINARY_DIR/Adapters/LampsNoahAdapter.xcframework"
rm -rf "$BINARY_DIR/Adapters/LampsTakuAdapter.xcframework"
rm -rf "$BINARY_DIR/Adapters/LampsAlipayAdapter.xcframework"
rm -rf "$BINARY_DIR/Adapters/LampsWeChatAdapter.xcframework"
rm -rf "$BINARY_DIR/DevTools/LampsDevTools.xcframework"
cp -R "$OUT/LampsSDK.xcframework" "$BINARY_DIR/"
cp -R "$OUT/LampsPay.xcframework" "$BINARY_DIR/"
cp -R "$OUT/LampsSDKResources.bundle" "$BINARY_DIR/"
cp -R "$OUT/LampsCSJAdapter.xcframework" "$BINARY_DIR/Adapters/"
cp -R "$OUT/LampsGDTAdapter.xcframework" "$BINARY_DIR/Adapters/"
cp -R "$OUT/LampsNoahAdapter.xcframework" "$BINARY_DIR/Adapters/"
cp -R "$OUT/LampsTakuAdapter.xcframework" "$BINARY_DIR/Adapters/"
cp -R "$OUT/LampsAlipayAdapter.xcframework" "$BINARY_DIR/Adapters/"
cp -R "$OUT/LampsWeChatAdapter.xcframework" "$BINARY_DIR/Adapters/"
cp -R "$OUT/LampsDevTools.xcframework" "$BINARY_DIR/DevTools/"

if [[ -d "$ROOT/LampsSDK/Vendor/Noah" ]]; then
  mkdir -p "$RELEASE/ThirdParty/Noah"
  rsync -a --exclude '.git' "$ROOT/LampsSDK/Vendor/Noah/" "$RELEASE/ThirdParty/Noah/"
fi

PODS_ROOT="$DIST/Pods"
if [[ -d "$PODS_ROOT/Ads-CN" ]]; then
  mkdir -p "$RELEASE/ThirdParty/Ads-CN"
  rsync -a "$PODS_ROOT/Ads-CN/" "$RELEASE/ThirdParty/Ads-CN/" || true
fi
if [[ -d "$PODS_ROOT/GDTMobSDK" ]]; then
  mkdir -p "$RELEASE/ThirdParty/GDTMobSDK"
  rsync -a "$PODS_ROOT/GDTMobSDK/" "$RELEASE/ThirdParty/GDTMobSDK/" || true
fi
if [[ -d "$PODS_ROOT/AnyThinkiOS" ]]; then
  mkdir -p "$RELEASE/ThirdParty/AnyThinkiOS"
  rsync -a "$PODS_ROOT/AnyThinkiOS/" "$RELEASE/ThirdParty/AnyThinkiOS/" || true
fi

cat > "$RELEASE/VERSIONS.txt" <<EOF
LampsSDK=$VERSION
BuiltAt=$(date -u +%Y-%m-%dT%H:%M:%SZ)
Xcode=$(head -n 1 <<< "$XCODE_VERSION")
XcodeBuild=$XCODE_BUILD
SwiftCompiler=$(head -n 1 <<< "$SWIFT_COMPILER")
MinimumOSVersion=$MINIMUM_IOS
Note=对齐宿主广告 SDK 主版本；详见 README-手动集成.md / scripts/FRAMEWORK_INTEGRATION.md
EOF

if [[ -f "$DIST/Podfile.lock" ]]; then
  {
    echo ""
    echo "--- Podfile.lock (Distribution) ---"
    grep -E '^\s+- (Ads-CN|BUAdSDK|GDTMobSDK|GDTDevTool|AlipaySDK-iOS|WechatOpenSDK|AnyThinkiOS|LampsSDK|LampsPay|LampsCSJ|LampsGDT|LampsNoah|LampsTaku|LampsAlipay|LampsWeChat|LampsDevTools)' "$DIST/Podfile.lock" || true
  } >> "$RELEASE/VERSIONS.txt"
fi

cp "$ROOT/scripts/FRAMEWORK_INTEGRATION.md" "$RELEASE/README-手动集成.md"

echo ""
echo "==> Done"
ls -la "$OUT"/*.xcframework "$OUT"/*.bundle
echo "Release folder: $RELEASE"
