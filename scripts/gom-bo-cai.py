#!/usr/bin/env python3
"""Gom kết quả đóng gói trong dist/ thành các tệp để đăng ở Releases, đặt trong dist/tai-len/.
Mỗi loại máy tính chỉ phải tải một tệp .zip, bên trong đánh số theo thứ tự dùng.
Chạy sau scripts/dong-goi.sh; phần Windows cần dist/LocaWay-Setup-Windows.exe."""
import hashlib, pathlib, shutil, sys, zipfile

root = pathlib.Path(__file__).resolve().parent.parent
dist = root / "dist"
out = dist / "tai-len"

VI = """LocaWay Lite - đọc trước khi cài

{first}

1. Cài Sideloadly trên MÁY TÍNH, tải ở https://sideloadly.io{itunes}
2. Cắm iPhone vào máy tính bằng cáp, mở khóa, chọn Tin cậy.
3. Mở Sideloadly, kéo tệp "1-LocaWay-Lite.ipa" vào, nhập Apple ID, bấm Start.
   Nên dùng một Apple ID miễn phí phụ.
4. Trên iPhone: Cài đặt > Cài đặt chung > VPN & Quản lý thiết bị > chọn Apple ID > Tin cậy.
5. Trên iPhone: Cài đặt > Quyền riêng tư & Bảo mật > Chế độ nhà phát triển > bật, khởi động lại.
6. iOS 17.4 đến 26: vẫn cắm cáp, mở "{setup}", chờ báo Đã ghép đôi xong.
   iOS 27 trở lên: bỏ qua bước này, ghép đôi ngay trong app.
7. Mở LocaWay Lite trên iPhone và làm theo hướng dẫn. App sẽ chỉ cách thêm VPN vào
   app WireGuard miễn phí; bạn không phải tự nhập gì.

{blocked}

Sau 7 ngày app không mở được là bình thường: làm lại bước 2 và 3 với đúng Apple ID cũ.
ĐỪNG XÓA APP, để giữ dữ liệu và khóa ghép đôi.

Hướng dẫn đầy đủ có ảnh: tệp docs/HUONG-DAN.md ở trang LocaWay trên GitHub.
Nhờ AI giúp: gửi cho AI tệp này và nói bạn đang ở bước mấy, màn hình báo gì.
Đừng gửi mật khẩu Apple ID hay tệp ghép đôi cho bất kỳ ai, kể cả AI.
"""
EN = """LocaWay Lite - read this first

{first}

1. Install Sideloadly on the COMPUTER from https://sideloadly.io{itunes}
2. Connect the iPhone with a cable, unlock it and choose Trust.
3. Open Sideloadly, drag in "1-LocaWay-Lite.ipa", enter your Apple ID and click Start.
   A secondary free Apple ID is best.
4. On the iPhone: Settings > General > VPN & Device Management > your Apple ID > Trust.
5. On the iPhone: Settings > Privacy & Security > Developer Mode > on, then restart.
6. iOS 17.4 to 26: keep the cable connected, open "{setup}" and wait until pairing is done.
   iOS 27 or later: skip this step and pair inside the app.
7. Open LocaWay Lite on the iPhone and follow the guide. It shows how to add the VPN to the
   free WireGuard app; there is nothing to type.

{blocked}

After 7 days the app stops opening. This is normal: repeat steps 2 and 3 with the same Apple ID.
DON'T DELETE THE APP, so your data and pairing stay.

Full guide with pictures: docs/GUIDE.en.md on LocaWay's GitHub page.
Using an AI assistant: give it this file and say which step you are on and what the screen shows.
Never send your Apple ID password or pairing file to anyone, including an AI.
"""
SYSTEMS = {
    "Windows": {
        "setup": "2-LocaWay-Setup.exe",
        "vi": {"first": "Dành cho máy tính Windows. Giải nén hết tệp .zip ra một thư mục rồi mới dùng.",
               "itunes": "\n   và cài iTunes tải từ trang của Apple.",
               "blocked": 'Windows chặn không cho mở "2-LocaWay-Setup.exe": bấm More info > Run anyway.\nNếu báo có mã độc thì đừng mở, hãy tải lại từ đúng trang LocaWay trên GitHub.'},
        "en": {"first": "For Windows PCs. Extract the whole .zip to a folder before you start.",
               "itunes": "\n   and install iTunes from Apple's website.",
               "blocked": 'If Windows blocks "2-LocaWay-Setup.exe": click More info > Run anyway.\nIf it reports malware, don\'t open it; download again from LocaWay\'s GitHub page.'},
    },
    "Mac": {
        "setup": "2-LocaWay Setup.app",
        "vi": {"first": "Dành cho máy Mac, macOS 13 trở lên.", "itunes": "",
               "blocked": 'Mac chặn không cho mở "2-LocaWay Setup": bấm Xong, đừng bấm Chuyển vào thùng rác.\nRồi vào Cài đặt hệ thống > Quyền riêng tư & Bảo mật, kéo xuống, bấm Vẫn mở.\nNếu báo có mã độc thì đừng mở, hãy tải lại từ đúng trang LocaWay trên GitHub.'},
        "en": {"first": "For Macs with macOS 13 or later.", "itunes": "",
               "blocked": 'If your Mac blocks "2-LocaWay Setup": click Done, not Move to Trash.\nThen open System Settings > Privacy & Security, scroll down and click Open Anyway.\nIf it reports malware, don\'t open it; download again from LocaWay\'s GitHub page.'},
    },
}


def bundle(system):
    info, folder = SYSTEMS[system], f"LocaWay-{system}"
    with zipfile.ZipFile(out / f"{folder}.zip", "w", zipfile.ZIP_DEFLATED) as target:
        def text(name, content):
            # Dấu xuống dòng kiểu Windows và BOM để Notepad đọc đúng tiếng Việt.
            data = content.replace("\n", "\r\n").encode("utf-8-sig") if system == "Windows" else content.encode()
            target.writestr(f"{folder}/{name}", data)
        text("0-DOC-TRUOC.txt", VI.format(setup=info["setup"], **info["vi"]))
        text("0-READ-ME-FIRST.txt", EN.format(setup=info["setup"], **info["en"]))
        target.write(dist / "LocaWay-Lite.ipa", f"{folder}/1-LocaWay-Lite.ipa")
        if system == "Windows":
            target.write(dist / "LocaWay-Setup-Windows.exe", f"{folder}/{info['setup']}")
        else:
            # Chép nguyên quyền và liên kết của app, nếu không chữ ký sẽ hỏng.
            with zipfile.ZipFile(dist / "LocaWay-Setup-Mac.zip") as source:
                for item in source.infolist():
                    if item.filename.startswith("__MACOSX") or "/._" in item.filename:
                        continue
                    data = source.read(item)
                    item.filename = f"{folder}/" + item.filename.replace("LocaWay Setup.app", info["setup"], 1)
                    target.writestr(item, data)
        for name in ("LICENSE", "THIRD-PARTY.md", "THIRD-PARTY-LICENSES.txt"):
            target.write(root / name, f"{folder}/giay-phep/{name}")


needed = ["LocaWay-Lite.ipa", "LocaWay.ipa", "LocaWay-Setup-Mac.zip", "LocaWay-Setup-Windows.exe"]
missing = [name for name in needed if not (dist / name).exists()]
if missing:
    sys.exit("Thiếu trong dist/: " + ", ".join(missing))
out.mkdir(parents=True, exist_ok=True)
for system in SYSTEMS:
    bundle(system)
shutil.copyfile(dist / "LocaWay-Lite.ipa", out / "LocaWay-Lite.ipa")
shutil.copyfile(dist / "LocaWay.ipa", out / "LocaWay-Full.ipa")
published = ["LocaWay-Windows.zip", "LocaWay-Mac.zip", "LocaWay-Lite.ipa", "LocaWay-Full.ipa"]
lines = [f"{hashlib.sha256((out / name).read_bytes()).hexdigest()}  {name}" for name in published]
(out / "SHA256.txt").write_text("\n".join(lines) + "\n")
print("Xong, đăng các tệp này trong dist/tai-len/: " + ", ".join(published + ["SHA256.txt"]))
