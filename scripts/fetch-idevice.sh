#!/bin/bash
# Tải thư viện idevice (MIT) đúng phiên bản và kiểm tra mã băm trước khi giải nén.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=v0.1.68
SHA=c9eccdd1942de756d746a2569d93302774ab0eff1cff314ec8118f768b3d8dc7
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
curl -fL -o "$TMP/lib.zip" "https://github.com/jkcoxson/idevice/releases/download/$VERSION/idevice-xcframework-$VERSION.zip"
echo "$SHA  $TMP/lib.zip" | shasum -a 256 -c -
mkdir "$TMP/out"
unzip -q "$TMP/lib.zip" -d "$TMP/out"
FOUND=$(find "$TMP/out" -type d -name 'IDevice.xcframework' | head -1)
[ -n "$FOUND" ] || { echo "Không thấy IDevice.xcframework trong gói"; exit 1; }
mkdir -p Vendor
rm -rf Vendor/IDevice.xcframework
mv "$FOUND" Vendor/
echo "Xong: Vendor/IDevice.xcframework"
