# LocaWay: ghi chú cho AI viết code

App iPhone đổi vị trí của cả máy qua dịch vụ nhà phát triển của iOS. **Người dùng muốn cài app chứ không sửa code thì theo [AGENTS.md](AGENTS.md).** Cấu trúc và cách hoạt động nằm trong [docs/phat-trien.md](docs/phat-trien.md); đọc tệp đó trước khi sửa `App/`, `Lite/` hay `Tunnel/`.

## Lệnh hay dùng

Build và test chỉ chạy được trên Mac có Xcode.

```bash
./scripts/kiem-tra.command              # build cả hai bản, chạy test, kiểm tra bản dịch, chụp màn hình vào build/kiem-tra/
./cai-dat.command --check               # xem Xcode, iPhone, tài khoản; không thay đổi gì
./cai-dat.command --saved --kind lite   # build rồi cài lên iPhone đang cắm cáp
./scripts/dong-goi.sh                   # tạo .ipa và LocaWay Setup trong dist/
(cd SetupWindows && cargo test --locked)
```

Dự án Xcode được tạo từ `project.yml`. Đừng sửa `LocaWay.xcodeproj`; sửa `project.yml` rồi chạy lại một trong các lệnh trên.

## Hai bản từ một bộ code

- `LocaWay`: có VPN trong `Tunnel/`, cần tài khoản trả phí.
- `LocaWayLite`: biên dịch với cờ `LITE`, thay `App/LoopbackVPN.swift` bằng `Lite/`.
- Khác nhau về câu chữ hay luồng đi thì ưu tiên `SetupMethod.usesWireGuard`. Chỉ dùng `#if LITE` khi code chỉ có ở một bản. Sửa `App/` thì phải build cả hai.

## Không được đổi

- `PairingHost`, `PairingHandoff` và hằng số tương ứng trong `SetupWindows/src/phone.rs`: đổi là khóa ghép đôi của người dùng hỏng.
- Tên tệp chạy `LocaWay` và `LocaWayLite`: LocaWay Setup tìm app theo tên này.
- Mã app của người khác: chỉ đổi trong `Local.xcconfig`, không ghi cứng vào code.

## Cách viết

- Ghi chú và câu trên giao diện bằng tiếng Việt, ngắn, nói lý do chứ không kể lại code.
- Câu mới trên giao diện phải có đủ 5 ngôn ngữ trong `App/Localizable.xcstrings`.
- `Setup/` và `SetupWindows/` phải giữ cùng quy trình: sửa một bên thì sửa cả bên kia.
- Đổi cách cài, tên tệp hay câu báo lỗi thì sửa cả `AGENTS.md`, `README.md`, `README.en.md` và hai hướng dẫn trong `docs/`.
- Không chép code từ StikDebug hay dự án khác vào; chỉ tham khảo cách làm.

## An toàn

- Không commit, in ra hay gửi đi tệp ghép đôi, `LocaWay.conf`, `Local.xcconfig`, thư viện trong `Vendor/` hay gói của Apple.
- Đừng chạy `devicectl device copy to` với `--remove-existing-content true`: lệnh này xóa cả dữ liệu của app.
- Chưa thử trên iPhone thật thì nói rõ là chưa thử. Test trên Simulator không kiểm tra được ghép đôi, VPN và đổi vị trí thật.
