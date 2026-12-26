#!/bin/bash
# Bấm đúp để tự build LocaWay và cài lên iPhone đang cắm cáp. Chỉ cần máy Mac có Xcode đã đăng nhập tài khoản Apple.
# Nhật ký: build/cai-dat.log. Không gửi gì ra ngoài, ngoài việc Xcode xin chữ ký của Apple và tải thư viện từ GitHub.
# Chạy bằng lệnh hoặc nhờ AI chạy thì xem: ./cai-dat.command --help
set -uo pipefail
cd "$(dirname "$0")"
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
source scripts/chung.sh

usage() {
  cat <<'HELP'
Cài LocaWay lên iPhone đang cắm cáp vào Mac này.

  ./cai-dat.command                         Hỏi từng bước, giống như bấm đúp
  ./cai-dat.command --check                 Chỉ kiểm tra Xcode, iPhone và tài khoản, không thay đổi gì
  ./cai-dat.command --team MÃ --kind lite   Cài không hỏi gì; --kind là lite hoặc full
  ./cai-dat.command --saved --kind lite     Như trên, dùng tài khoản của lần trước

MÃ là mã team in ra ở --check. Tài khoản miễn phí chỉ dùng được với --kind lite.
Thành công thì kết thúc với mã 0 và dòng bắt đầu bằng XONG. Lỗi thì mã khác 0 và dòng bắt đầu bằng CHƯA ĐƯỢC.
HELP
}

AUTO= CHECK= SAVED= WANT_TEAM= WANT_KIND=
while [ $# -gt 0 ]; do
  case "$1" in
    --check) CHECK=1 ;;
    --saved) SAVED=1 ;;
    --team) WANT_TEAM=${2:-}; [ -n "$WANT_TEAM" ] || { usage; exit 2; }; shift ;;
    --kind) WANT_KIND=${2:-}; shift ;;
    --help|-h) usage; exit 0 ;;
    *) echo "Không hiểu: $1"; usage; exit 2 ;;
  esac
  AUTO=1
  shift
done
if [ -n "$AUTO" ] && [ -z "$CHECK" ]; then
  case "$WANT_KIND" in lite|full) ;; *) echo "Thiếu --kind lite hoặc --kind full"; exit 2 ;; esac
  [ -n "$WANT_TEAM$SAVED" ] || { echo "Thiếu --team MÃ hoặc --saved"; exit 2; }
fi

mkdir -p build
LOG=build/cai-dat.log
: > "$LOG"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
stop() { echo; echo "CHƯA ĐƯỢC: $1"; echo "Nhật ký: $PWD/$LOG"; exit 1; }

# In mỗi iPhone đang cắm cáp: mã máy, bản iOS, Chế độ nhà phát triển, tên.
list_phones() {
  xcrun devicectl list devices --json-output "$TMP/devices.json" >> "$LOG" 2>&1 || return 1
  python3 - "$TMP/devices.json" <<'PY'
import json, sys
for d in json.load(open(sys.argv[1]))["result"]["devices"]:
    hardware, device = d.get("hardwareProperties", {}), d.get("deviceProperties", {})
    if hardware.get("deviceType") == "iPhone" and d.get("connectionProperties", {}).get("transportType") == "wired":
        print(hardware["udid"], device.get("osVersionNumber", "?"), device.get("developerModeStatus", "?"), device.get("name", "iPhone"))
PY
}

# In mỗi tài khoản đã đăng nhập trong Xcode: mã team, 1 nếu miễn phí, tên.
list_teams() {
  defaults export com.apple.dt.Xcode "$TMP/xcode.plist" >> "$LOG" 2>&1
  python3 - "$TMP/xcode.plist" 2>> "$LOG" <<'PY'
import plistlib, sys
data = plistlib.load(open(sys.argv[1], "rb"))
found = {}
def walk(value):
    if isinstance(value, dict):
        if "teamID" in value:
            found[value["teamID"]] = (int(bool(value.get("isFreeProvisioningTeam"))), value.get("teamName", ""))
        else:
            for item in value.values(): walk(item)
    elif isinstance(value, list):
        for item in value: walk(item)
for key, value in data.items():
    if key.startswith("IDEProvisioningTeam"): walk(value)
for team, (free, name) in found.items(): print(team, free, name)
PY
}

show_teams() {
  local index=0 id free name
  while read -r id free name; do
    [ -n "$id" ] || continue
    index=$((index + 1))
    [ "$free" = 1 ] && free="miễn phí" || free="trả phí"
    echo "    $index. $name ($id, $free)"
  done <<< "$1"
}

if [ -n "$CHECK" ]; then
  READY=0
  echo "=== Kiểm tra, không thay đổi gì ==="
  if xcodebuild -version >> "$LOG" 2>&1 && xcodebuild -checkFirstLaunchStatus >> "$LOG" 2>&1; then
    echo "Xcode: sẵn sàng"
  else
    echo "Xcode: chưa sẵn sàng. Cài từ App Store, mở lên một lần và đồng ý các câu hỏi."; READY=1
  fi
  PHONES=$(list_phones)
  if [ -n "$PHONES" ]; then
    echo "iPhone đang cắm cáp:"
    while read -r _ VERSION MODE NAME; do echo "    $NAME, iOS $VERSION, Chế độ nhà phát triển: $MODE"; done <<< "$PHONES"
    [ "$(echo "$PHONES" | wc -l)" -eq 1 ] || { echo "    Phải rút bớt, chỉ để lại một iPhone."; READY=1; }
  else
    echo "iPhone: chưa thấy. Cắm cáp, mở khóa máy và chọn Tin cậy nếu được hỏi."; READY=1
  fi
  TEAMS=$(list_teams)
  if [ -n "$TEAMS" ]; then
    echo "Tài khoản Apple trong Xcode:"
    show_teams "$TEAMS"
  else
    echo "Tài khoản Apple: chưa thấy. Mở Xcode > Settings > Accounts, bấm + để đăng nhập."; READY=1
  fi
  TEAM=$(setting DEVELOPMENT_TEAM)
  [ -z "$TEAM" ] || echo "Tài khoản đã lưu từ lần trước: $TEAM"
  exit $READY
fi

echo "=== Cài LocaWay lên iPhone ==="
echo
echo "1/6 Kiểm tra Xcode..."
xcodebuild -version >> "$LOG" 2>&1 || stop "Chưa có Xcode. Cài Xcode từ App Store, mở lên một lần, rồi bấm đúp lại tệp này."
xcodebuild -checkFirstLaunchStatus >> "$LOG" 2>&1 || stop "Xcode chưa cài xong. Mở Xcode, đồng ý các câu hỏi, chờ cài xong rồi bấm đúp lại tệp này."

echo "2/6 Tìm iPhone..."
PHONES=$(list_phones) || stop "Không đọc được danh sách iPhone."
[ -n "$PHONES" ] || stop "Chưa thấy iPhone. Hãy cắm cáp, mở khóa máy và chọn Tin cậy nếu được hỏi."
[ "$(echo "$PHONES" | wc -l)" -eq 1 ] || stop "Đang cắm nhiều iPhone. Hãy chỉ để lại máy muốn cài."
read -r UDID VERSION MODE NAME <<< "$PHONES"
echo "    Thấy: $NAME, iOS $VERSION"

echo "3/6 Chọn tài khoản Apple..."
TEAMS=$(list_teams)
FREE=
TEAM=$(setting DEVELOPMENT_TEAM)
forget_team() {
  mv Local.xcconfig "Local.xcconfig.$(date +%Y%m%d-%H%M%S)" 2>/dev/null
  TEAM=
}
if [ -n "$SAVED" ] && [ -z "$WANT_TEAM" ]; then
  [ -n "$TEAM" ] || stop "Chưa có tài khoản nào được lưu. Hãy dùng --team."
elif [ -n "$WANT_TEAM" ]; then
  [ "$TEAM" = "$WANT_TEAM" ] || { [ -z "$TEAM" ] || forget_team; }
elif [ -n "$TEAM" ]; then
  read -r -p "    Dùng lại tài khoản lần trước ($TEAM)? Bấm Enter để dùng, gõ k để chọn tài khoản khác: " ANSWER
  if [ "$ANSWER" = k ] || [ "$ANSWER" = K ]; then forget_team; fi
fi
if [ -z "$TEAM" ]; then
  if [ -n "$WANT_TEAM" ]; then
    [[ "$WANT_TEAM" =~ ^[A-Z0-9]{10}$ ]] || stop "Mã team phải gồm 10 chữ hoa và số."
    TEAM=$WANT_TEAM
  elif [ -z "$TEAMS" ]; then
    echo "    Không tự tìm được tài khoản. Mở Xcode > Settings > Accounts để đăng nhập Apple ID."
    echo "    Mã team gồm 10 chữ và số. Xem ở developer.apple.com/account, hoặc trong Keychain Access,"
    echo "    mở chứng chỉ Apple Development, dòng Organizational Unit."
    read -r -p "    Gõ mã team: " TEAM
    [ -n "$TEAM" ] || stop "Chưa có mã team."
    read -r -p "    Đây là Apple ID miễn phí? Gõ c nếu đúng, Enter nếu là tài khoản trả phí: " ANSWER
    { [ "$ANSWER" = c ] || [ "$ANSWER" = C ]; } && FREE=1 || FREE=0
  else
    NUMBER=1
    if [ "$(echo "$TEAMS" | wc -l)" -gt 1 ]; then
      show_teams "$TEAMS"
      read -r -p "    Gõ số của tài khoản muốn dùng: " NUMBER
      [[ "$NUMBER" =~ ^[0-9]+$ ]] || stop "Phải gõ một số trong danh sách."
    fi
    TEAM=$(echo "$TEAMS" | sed -n "${NUMBER}p" | cut -d' ' -f1)
    [ -n "$TEAM" ] || stop "Không có số đó trong danh sách."
  fi
  # Tài khoản đã dùng trước đây thì lấy lại đúng mã app cũ, để cài đè chứ không tạo thêm một app nữa.
  OLD=$(grep -l "^DEVELOPMENT_TEAM = $TEAM\$" Local.xcconfig.* 2>/dev/null | tail -1)
  if [ -n "$OLD" ]; then
    cp "$OLD" Local.xcconfig
  else
    # Mã app phải là duy nhất trên toàn hệ thống của Apple, nên thêm phần ngẫu nhiên.
    printf 'LOCAWAY_ID = app.locaway.u%s\nDEVELOPMENT_TEAM = %s\n' "$(openssl rand -hex 4)" "$TEAM" > Local.xcconfig
  fi
fi
[ -n "$FREE" ] || FREE=$(echo "$TEAMS" | awk -v t="$TEAM" '$1==t {print $2; exit}')

echo "4/6 Chọn bản..."
if [ "$FREE" = 1 ]; then
  [ "$WANT_KIND" != full ] || stop "Apple ID miễn phí không ký được bản đầy đủ. Hãy dùng --kind lite."
  echo "    Apple ID miễn phí: dùng bản Lite, bật VPN bằng app WireGuard."
  KIND=2
elif [ -n "$WANT_KIND" ]; then
  [ "$WANT_KIND" = full ] && KIND=1 || KIND=2
else
  echo "    1. Bản đầy đủ, VPN nằm sẵn trong app. Cần tài khoản Apple Developer trả phí."
  echo "    2. Bản Lite, bật VPN bằng app WireGuard. Dùng được với Apple ID miễn phí."
  read -r -p "    Gõ 1 hoặc 2 rồi Enter: " KIND
fi
ID=$(setting LOCAWAY_ID)
case "$KIND" in
  1) SCHEME=LocaWay; NAME=LocaWay; HOST=Locaway ;;
  2) SCHEME=LocaWayLite; NAME="LocaWay Lite"; HOST="LocaWay Lite"; ID=$ID.lite ;;
  *) stop "Phải gõ 1 hoặc 2." ;;
esac

echo "5/6 Đang build và cài $NAME, lần đầu có thể mất vài phút. Hãy giữ iPhone mở khóa..."
echo "    Nếu Mac hỏi mật khẩu để dùng khóa ký, nhập mật khẩu máy Mac rồi chọn Luôn cho phép."
[ -d Vendor/IDevice.xcframework ] || ./scripts/fetch-idevice.sh >> "$LOG" 2>&1 || stop "Không tải được thư viện. Kiểm tra Internet rồi thử lại."
find_xcodegen >> "$LOG" 2>&1 || stop "Không tải được công cụ xcodegen. Kiểm tra Internet rồi thử lại."
"$XCODEGEN" generate >> "$LOG" 2>&1 || stop "Không tạo được dự án Xcode."
if ! xcodebuild build -project LocaWay.xcodeproj -scheme "$SCHEME" -destination "id=$UDID" \
  -derivedDataPath build -allowProvisioningUpdates >> "$LOG" 2>&1; then
  grep "error:" "$LOG" | sort -u | head -10
  grep -q "No Account for Team\|No signing certificate" "$LOG" && stop "Xcode chưa đăng nhập tài khoản này. Mở Xcode > Settings > Accounts."
  grep -q "is not installed\|Developer Mode disabled" "$LOG" && stop "Thiếu phần hỗ trợ iOS trong Xcode (Settings > Components), hoặc iPhone chưa bật Chế độ nhà phát triển."
  stop "Build lỗi, các dòng ở trên là lý do."
fi
xcrun devicectl device install app --device "$UDID" "build/Build/Products/Debug-iphoneos/$SCHEME.app" >> "$LOG" 2>&1 || stop "Không cài được app. Apple ID miễn phí chỉ được 3 app tự cài mỗi máy."

echo "6/6 Đang ghép đôi..."
./scripts/pair.sh "$UDID" "$ID" "$HOST" 2>&1 | tee -a "$LOG"
[ "${PIPESTATUS[0]}" -eq 0 ] || stop "Đã cài app nhưng chưa ghép đôi được. Hãy mở khóa iPhone rồi bấm đúp lại tệp này."
echo
echo "XONG. Đã cài và ghép đôi $NAME. Rút cáp được rồi."
if ! xcrun devicectl device process launch --terminate-existing --device "$UDID" "$ID" >> "$LOG" 2>&1; then
  echo "iPhone báo nhà phát triển không được tin cậy là bình thường. Mở Cài đặt > Cài đặt chung > VPN & Quản lý thiết bị,"
  echo "chọn tài khoản của bạn, bấm Tin cậy. Sau đó mở $NAME."
fi
echo "Làm tiếp theo hướng dẫn trong app."
[ "$FREE" = 1 ] && echo "Lưu ý: Apple ID miễn phí thì sau 7 ngày phải bấm đúp lại tệp này. Đừng xóa app, dữ liệu sẽ còn nguyên."
exit 0
