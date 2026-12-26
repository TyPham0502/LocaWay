#!/bin/bash
# Chép gói dịch vụ nhà phát triển từ Xcode trên máy này vào app LocaWay. Dùng: push-ddi.sh <UDID>
set -euo pipefail
UDID=${1:?Thiếu UDID của iPhone}
cd "$(dirname "$0")/.."
source scripts/chung.sh
APP=$(setting LOCAWAY_ID)
SRC=/Library/Developer/DeveloperDiskImages/iOS_DDI/Restore
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/DDI"
# Xcode đổi tên tệp theo phiên bản, nên đọc tên từ BuildManifest.
python3 - "$SRC" "$TMP/DDI" <<'P'
import plistlib, shutil, sys
src, dst = sys.argv[1:]
manifest = plistlib.load(open(f"{src}/BuildManifest.plist", "rb"))
parts = next(i["Manifest"] for i in manifest["BuildIdentities"] if "PersonalizedDMG" in i["Manifest"])
shutil.copyfile(f"{src}/{parts['PersonalizedDMG']['Info']['Path']}", f"{dst}/image.dmg")
shutil.copyfile(f"{src}/{parts['LoadableTrustCache']['Info']['Path']}", f"{dst}/image.trustcache")
shutil.copyfile(f"{src}/BuildManifest.plist", f"{dst}/BuildManifest.plist")
P
for f in image.dmg image.trustcache BuildManifest.plist; do
  xcrun devicectl device copy to --device "$UDID" --domain-type appDataContainer --domain-identifier "$APP" \
    --source "$TMP/DDI/$f" --destination "Library/Application Support/DDI/$f" >/dev/null
  echo "Đã chép $f"
done
