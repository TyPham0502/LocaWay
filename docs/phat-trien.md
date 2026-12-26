# Ghi chú cho người phát triển

## Cấu trúc

| Thư mục | Nội dung |
|---|---|
| `App/` | App iPhone. `SimulationModel` điều khiển kết nối, `DeviceLink` gọi thư viện `idevice` |
| `Tunnel/` | VPN nằm trong bản đầy đủ |
| `Lite/` | Phần thay cho VPN trong bản Lite: app đóng vai máy chủ WireGuard ngay trong máy |
| `Setup/`, `SetupWindows/` | LocaWay Setup cho Mac (Swift) và Windows (Rust). Hai bản phải giữ cùng quy trình |
| `Shared/` | Hằng số dùng chung |
| `Tests/` | Test tự động |

Dự án Xcode được tạo từ `project.yml` bằng XcodeGen, không nằm trên Git. Mã app và tài khoản ký nằm trong `Config.xcconfig`; muốn đổi thì tạo `Local.xcconfig` để ghi đè.

## Cách hoạt động

1. Máy tính (iOS 26 trở xuống) hoặc chính iPhone (iOS 27 trở lên) tạo khóa ghép đôi cho dịch vụ nhà phát triển.
2. App nối tới dịch vụ đó trên chính iPhone. iOS cắt kết nối đến từ địa chỉ của chính máy, nên gói tin phải đi vòng qua `10.7.0.1`: VPN đổi chỗ địa chỉ nguồn và đích rồi trả gói về.
3. App gửi tọa độ qua dịch vụ giả lập vị trí, và gửi lại đều đặn để biết kênh còn sống.

Bản Lite: app WireGuard gửi gói tin tới `127.0.0.1:51877`. `WireGuardPeer` giải mã, đổi chỗ địa chỉ, mã hóa lại rồi gửi về. Khi app vừa mở lại mà WireGuard còn dùng phiên cũ, app chủ động mời bắt tay lại để khỏi chờ.

## Điều đã biết về iOS

Đo trên iPhone 17, iOS 26.1.

- App bị treo ở nền thì khoảng 30 giây sau iPhone đóng kênh. Vì vậy app dùng quyền vị trí để chạy nền.
- Chỉ có 4G/5G thì kết nối mới qua VPN bị từ chối; kết nối đã mở thì vẫn giữ. Bản đầy đủ vượt qua bằng cách bật Chế độ máy bay vài giây. Bản Lite không làm vậy được, vì app WireGuard tự ngừng khi máy mất hết mạng.
- Cổng ghép đôi đổi sau mỗi lần khởi động, nên phải dò.
- iOS 26.1 có sẵn dịch vụ đổi vị trí, không cần gói dịch vụ nhà phát triển. Máy nào thiếu thì app tự tải.
- Không dùng gói kiểu `cryptexd` trên iOS 26.1: dịch vụ của iOS bị sập.

## Những thứ không được đổi

- Tên trong `PairingHost` (`Shared/PairingHandoff.swift`, `SetupWindows/src/phone.rs`): iPhone nhận ra khóa theo tên này.
- Tên tệp chạy `LocaWay` và `LocaWayLite`: LocaWay Setup dựa vào đó để tìm app, vì mỗi người ký có mã app khác nhau.

## Test

Bấm đúp `scripts/kiem-tra.command` để build cả hai bản, chạy test và chụp các trang hướng dẫn vào `build/kiem-tra/`. LocaWay Setup cho Windows: `cargo test` trong `SetupWindows/`.

Kết nối thật không test được trên Simulator. Mở app bản Debug với `-demo YES` để xem giao diện mà không cần iPhone thật; thêm `-demofail noresponse`, `-demofail wait` hoặc `-demofail drop -dropafter 5` để xem tình huống lỗi.

## Bản dịch

Có 5 ngôn ngữ: Việt, Anh, Trung giản thể, Nhật, Hàn, nằm trong `App/Localizable.xcstrings`, khóa là câu tiếng Việt. Thêm câu mới thì thêm đủ 5 ngôn ngữ, build cho Simulator rồi chạy `python3 scripts/check-strings.py`. Bản dịch Trung, Nhật, Hàn chưa được người bản xứ đọc lại.

## Ra bản mới

1. Đẩy nhãn phiên bản, ví dụ `v1.0.1`. GitHub Actions tự đóng gói và tạo một bản nháp trong Releases.
2. Tải thử các tệp trong bản nháp, cài được rồi mới bấm công khai.

Đóng gói ngay trên Mac: `./scripts/dong-goi.sh`, `./scripts/build-windows-setup.sh` (đổi tên kết quả thành `dist/LocaWay-Setup-Windows.exe`), rồi `python3 scripts/gom-bo-cai.py`. Các tệp để đăng nằm trong `dist/tai-len/`.

`AGENTS.md` là hướng dẫn cho trợ lý AI. Đổi cách cài, tên tệp hay câu báo lỗi trong `cai-dat.command` thì phải sửa cả tệp này. Các tệp `.ipa` không mang chữ ký hay tài khoản của người đóng gói. Đừng đăng tệp `.ipa` đã ký.

## Gửi báo lỗi

Đừng gửi tệp ghép đôi (`*.plist`, `*.mobiledevicepairing`), mã máy iPhone hay ảnh có vị trí thật của bạn.
