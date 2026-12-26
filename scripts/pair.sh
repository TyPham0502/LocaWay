#!/bin/bash
# Tạo tệp ghép đôi cho iPhone đang cắm cáp rồi chép thẳng vào app LocaWay. Dùng: pair.sh <UDID> [mã app] [tên máy]
# Tệp là chìa khóa điều khiển iPhone, nên chỉ nằm trong thư mục tạm riêng và bị xóa ngay khi xong.
set -euo pipefail
UDID=${1:?Thiếu UDID của iPhone}
# Phải trùng PairingHost trong Shared/PairingHandoff.swift.
HOST=${3:-Locaway}
cd "$(dirname "$0")/.."
source scripts/chung.sh
APP=${2:-$(setting LOCAWAY_ID)}
LIB="$PWD/Vendor/IDevice.xcframework/macos-arm64_x86_64"
[ -f "$LIB/idevice-macos.a" ] || { echo "Chưa có thư viện, chạy scripts/fetch-idevice.sh trước"; exit 1; }
umask 077
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/pair.c" <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "idevice.h"
static void check(const char *step, struct IdeviceFfiError *e) {
    if (!e) return;
    fprintf(stderr, "%s: %s (mã %d)\n", step, e->message ? e->message : "không rõ", e->code);
    exit(1);
}
int main(int argc, char **argv) {
    const char *udid = argv[1], *host = argv[3];
    struct UsbmuxdConnectionHandle *mux; struct UsbmuxdDeviceHandle **list; int count = 0; long id = -1;
    check("Kết nối usbmuxd", idevice_usbmuxd_new_default_connection(0, &mux));
    check("Đọc danh sách máy", idevice_usbmuxd_get_devices(mux, &list, &count));
    for (int i = 0; i < count; i++)
        if (!strcmp(idevice_usbmuxd_device_get_udid(list[i]), udid) && idevice_usbmuxd_device_get_connection_type(list[i]) == 1)
            id = idevice_usbmuxd_device_get_device_id(list[i]);
    if (id < 0) { fprintf(stderr, "Chưa thấy iPhone qua cáp. Hãy cắm cáp, mở khóa máy và chọn Tin cậy nếu được hỏi.\n"); return 2; }
    struct UsbmuxdAddrHandle *addr; struct IdeviceProviderHandle *provider;
    struct RemotePairingLockdownHandle *link; struct RpPairingFileHandle *file;
    check("Địa chỉ usbmuxd", idevice_usbmuxd_default_addr_new(&addr));
    check("Chọn iPhone", usbmuxd_provider_new(addr, 0, udid, (uint32_t)id, "locaway", &provider));
    check("Mở dịch vụ ghép đôi", remote_pairing_lockdown_connect(provider, host, &link));
    check("Tạo khóa", rp_pairing_file_generate(host, &file));
    check("Ghép đôi", remote_pairing_lockdown_connect_pairing(link, file, NULL));
    check("Ghi tệp", rp_pairing_file_write(file, argv[2]));
    return 0;
}
C
xcrun clang -w -arch "$(uname -m)" -I "$LIB/Headers" "$TMP/pair.c" "$LIB/idevice-macos.a" -o "$TMP/pair" \
  -framework Security -framework SystemConfiguration -framework CoreFoundation -framework Foundation -framework IOKit -lc++ -liconv -lresolv
"$TMP/pair" "$UDID" "$TMP/pairing.plist" "$HOST"
xcrun devicectl device copy to --device "$UDID" --domain-type appDataContainer --domain-identifier "$APP" \
  --source "$TMP/pairing.plist" --destination "Library/Application Support/pairing.plist" >/dev/null
echo "Đã ghép đôi và chép tệp vào app"
