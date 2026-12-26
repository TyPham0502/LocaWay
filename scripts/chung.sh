# Phần dùng chung của các tệp lệnh. Nạp bằng: source scripts/chung.sh, khi đang đứng ở thư mục gốc của dự án.

# Đọc một giá trị trong Local.xcconfig, không có thì lấy trong Config.xcconfig.
setting() { cat Local.xcconfig Config.xcconfig 2>/dev/null | sed -n "s/^$1 *= *//p" | head -1; }

# Đặt XCODEGEN: dùng bản đã cài trên máy, không có thì tải đúng phiên bản và kiểm tra mã băm.
find_xcodegen() {
  XCODEGEN=$(command -v xcodegen || true)
  [ -z "$XCODEGEN" ] || return 0
  XCODEGEN=$PWD/tools/xcodegen/bin/xcodegen
  [ ! -x "$XCODEGEN" ] || return 0
  local version=2.49.1 sha=85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b zip
  mkdir -p tools
  zip=$(mktemp)
  curl -fsSL -o "$zip" "https://github.com/yonaskolb/XcodeGen/releases/download/$version/xcodegen.zip" &&
    echo "$sha  $zip" | shasum -a 256 -c - >/dev/null && unzip -qo "$zip" -d tools
  local code=$?
  rm -f "$zip"
  return $code
}
