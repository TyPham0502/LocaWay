#!/bin/bash
# Bấm đúp để build, chạy test và chụp trang hướng dẫn iOS 27 trên một Simulator tạm.
# Kết quả nằm trong build/kiem-tra/. Không commit, không tải gì lên TestFlight, không đụng tới iPhone thật.
set -uo pipefail
cd "$(dirname "$0")/.."
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
source scripts/chung.sh
OUT=build/kiem-tra
mkdir -p "$OUT"
LOG=$OUT/test.log
RESULT=$OUT/ket-qua.txt
: > "$LOG"
: > "$RESULT"
DEVICE=""
say() { echo "$1" | tee -a "$RESULT"; }
cleanup() { [ -z "$DEVICE" ] || xcrun simctl delete "$DEVICE" >/dev/null 2>&1; }
trap cleanup EXIT
stop() { say "CHƯA ĐƯỢC: $1"; exit 1; }

xcodebuild -version >> "$LOG" 2>&1 || stop "Chưa có Xcode, hoặc Xcode chưa được chọn. Xem $LOG"
find_xcodegen >> "$LOG" 2>&1 || stop "Không tải được xcodegen. Xem $LOG"
[ -d Vendor/IDevice.xcframework ] || ./scripts/fetch-idevice.sh >> "$LOG" 2>&1 || stop "Không tải được thư viện. Xem $LOG"

echo "1/3 Đang tạo dự án Xcode..."
"$XCODEGEN" generate >> "$LOG" 2>&1 || stop "xcodegen lỗi. Xem $LOG"

# Bản iOS mới nhất có sẵn, và một iPhone chạy được bản đó.
PICK=$(xcrun simctl list runtimes --json 2>> "$LOG" | python3 -c '
import json, sys
runs = [r for r in json.load(sys.stdin)["runtimes"] if r.get("isAvailable") and "SimRuntime.iOS" in r["identifier"]]
runs.sort(key=lambda r: [int(n) for n in r["version"].split(".")])
if runs:
    phones = [d["identifier"] for d in runs[-1].get("supportedDeviceTypes", []) if d.get("productFamily") == "iPhone"]
    if phones: print(phones[-1], runs[-1]["identifier"])
' 2>> "$LOG")
[ -n "$PICK" ] || stop "Xcode chưa có Simulator iOS. Mở Xcode > Settings > Components để tải."
DEVICE=$(xcrun simctl create "LocaWay kiem tra" $PICK 2>> "$LOG") || stop "Không tạo được Simulator. Xem $LOG"
say "Simulator: $PICK"

echo "2/3 Đang build và chạy test, có thể mất vài phút..."
xcodebuild test -project LocaWay.xcodeproj -scheme LocaWay -destination "id=$DEVICE" \
  -derivedDataPath build-sim CODE_SIGNING_ALLOWED=NO >> "$LOG" 2>&1
CODE=$?
grep -E "error:|Executed [0-9]+ test|TEST (SUCCEEDED|FAILED)|BUILD FAILED" "$LOG" | sort -u | tail -40 | tee -a "$RESULT"
[ $CODE -eq 0 ] && say "TEST ĐẠT" || say "TEST CHƯA ĐẠT"
if xcodebuild build -project LocaWay.xcodeproj -scheme LocaWayLite -destination "id=$DEVICE" \
  -derivedDataPath build-sim CODE_SIGNING_ALLOWED=NO > "$OUT/ban-nhe.log" 2>&1; then
  say "BẢN LITE: BUILD ĐẠT"
else
  grep "error:" "$OUT/ban-nhe.log" | sort -u | head -20 | tee -a "$RESULT"
  say "BẢN LITE: BUILD CHƯA ĐẠT"
fi
python3 scripts/check-strings.py 2>&1 | tee -a "$RESULT"

echo "3/3 Đang chụp trang hướng dẫn..."
APP=build-sim/Build/Products/Debug-iphonesimulator/LocaWay.app
ID=$(setting LOCAWAY_ID)
if [ -d "$APP" ]; then
  xcrun simctl bootstatus "$DEVICE" -b >> "$LOG" 2>&1
  xcrun simctl install "$DEVICE" "$APP" >> "$LOG" 2>&1
  # Từ chối quyền vị trí để app không tự bắt đầu ghép đôi, nhờ vậy không có hộp thoại che màn hình.
  xcrun simctl privacy "$DEVICE" revoke location $ID >> "$LOG" 2>&1
  shot() {
    local name=$1 lang=$2
    shift 2
    xcrun simctl launch --terminate-running-process "$DEVICE" $ID -guideios 27 -AppleLanguages "($lang)" "$@" >> "$LOG" 2>&1
    sleep 6
    xcrun simctl io "$DEVICE" screenshot "$OUT/$name.png" >> "$LOG" 2>&1 || say "Không chụp được $name"
  }
  shot 1-quyen-vi vi -guidestep 0
  shot 2-dang-bat-vi vi -guidestep 1
  shot 3-dang-tat-vi vi -guidestep 1 -guidedevmode off
  shot 4-dang-bat-en en -guidestep 1
  shot 5-dang-tat-en en -guidestep 1 -guidedevmode off
  APP=build-sim/Build/Products/Debug-iphonesimulator/LocaWayLite.app
  ID=$(setting LOCAWAY_ID).lite
  if [ -d "$APP" ]; then
    xcrun simctl install "$DEVICE" "$APP" >> "$LOG" 2>&1
    shot 6-ban-nhe-vi vi -guidestep 1
    shot 7-ban-nhe-en en -guidestep 1
  fi
else
  say "Chưa có app để chụp."
fi
echo
say "XONG. Quay lại Claude và nhắn: xong"
