#!/bin/bash
# Đóng gói để đăng ở mục Releases: hai tệp .ipa chưa có chữ ký của ai và LocaWay Setup cho Mac. Kết quả nằm trong dist/.
# Dùng mã app chung trong Config.xcconfig, không dùng Local.xcconfig, để không lộ thông tin của người đóng gói.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/chung.sh
ID=$(sed -n 's/^LOCAWAY_ID *= *//p' Config.xcconfig)
OUT=$PWD/dist
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT" build
[ -d Vendor/IDevice.xcframework ] || ./scripts/fetch-idevice.sh
find_xcodegen
"$XCODEGEN" generate

# Bỏ thông tin gỡ lỗi, vì trong đó có đường dẫn thư mục trên máy của người đóng gói.
# Bỏ qua /Users/runner: đó là máy chủ của GitHub, và thư viện idevice dựng sẵn cũng chứa đường dẫn này.
clean() {
  xcrun strip -S -x "$1" 2>/dev/null || xcrun strip -S "$1"
  if [[ $HOME != /Users/runner ]] && LC_ALL=C grep -aqF "$HOME/" "$1"; then
    echo "CHƯA ĐƯỢC: $(basename "$1") còn đường dẫn riêng trên máy này."
    return 1
  fi
}

ipa() {
  local scheme=$1 file=$2
  xcodebuild build -project LocaWay.xcodeproj -scheme "$scheme" -configuration Release -destination 'generic/platform=iOS' \
    -derivedDataPath "$WORK/$scheme" CODE_SIGNING_ALLOWED=NO LOCAWAY_ID="$ID" DEVELOPMENT_TEAM= > "build/$scheme-release.log" 2>&1 ||
    { grep "error:" "build/$scheme-release.log" | sort -u | head -20; return 1; }
  mkdir -p "$WORK/$scheme-ipa/Payload"
  cp -R "$WORK/$scheme/Build/Products/Release-iphoneos/$scheme.app" "$WORK/$scheme-ipa/Payload/"
  local app="$WORK/$scheme-ipa/Payload/$scheme.app"
  clean "$app/$scheme"
  if [ -d "$app/PlugIns" ]; then
    clean "$app/PlugIns/LocaWayTunnel.appex/LocaWayTunnel"
    # Chữ ký tạm không tên, chỉ để công cụ cài biết app cần quyền VPN.
    codesign --force --sign - --entitlements Tunnel/Tunnel.entitlements "$app/PlugIns/LocaWayTunnel.appex"
    codesign --force --sign - --entitlements App/LocaWay.entitlements "$app"
  fi
  (cd "$WORK/$scheme-ipa" && zip -qry "$OUT/$file" Payload)
  echo "Xong: dist/$file"
}
rm -f "$OUT/LocaWay.ipa" "$OUT/LocaWay-Lite.ipa" "$OUT/LocaWay-Setup-Mac.zip"
ipa LocaWay LocaWay.ipa
ipa LocaWayLite LocaWay-Lite.ipa

xcodebuild build -project LocaWay.xcodeproj -scheme LocaWaySetup -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath "$WORK/setup" CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= LOCAWAY_ID="$ID" > build/setup-release.log 2>&1 ||
  { grep "error:" build/setup-release.log | sort -u | head -20; exit 1; }
SETUP="$WORK/setup/Build/Products/Release/LocaWay Setup.app"
clean "$SETUP/Contents/MacOS/LocaWay Setup"
codesign --force --options runtime --sign - "$SETUP"
codesign --verify --deep --strict "$SETUP"
ditto -c -k --keepParent "$SETUP" "$OUT/LocaWay-Setup-Mac.zip"
echo "Xong: dist/LocaWay-Setup-Mac.zip"
