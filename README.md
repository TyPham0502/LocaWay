<img src="App/Assets.xcassets/Logo.imageset/logo.png" width="96" alt="">

# LocaWay

App iPhone đổi vị trí của cả máy: chọn một nơi trên bản đồ, bấm **Đổi vị trí**, xong thì bấm **Khôi phục**. Cũng có thể cho vị trí di chuyển theo tuyến đường. Miễn phí, mã nguồn mở, không quảng cáo, không thu thập dữ liệu.

[English](README.en.md)

### 👉 [Hướng dẫn cài từng bước cho người mới](docs/HUONG-DAN.md)

> **Chỉ tải LocaWay ở mục Releases của kho này.** Tệp ghép đôi là chìa khóa điều khiển iPhone của bạn: đừng gửi cho ai, kể cả người tự nhận là hỗ trợ LocaWay.

## Bắt đầu nhanh

Dành cho người dùng Apple ID miễn phí. Lần đầu mất khoảng 15 đến 30 phút.

1. **Tải** `LocaWay-Windows.zip` hoặc `LocaWay-Mac.zip` ở [Releases](../../releases/latest), giải nén.
2. **Cài app:** cắm iPhone vào máy tính, dùng Sideloadly để cài `1-LocaWay-Lite.ipa`.
3. **Cho phép app chạy:** trên iPhone, chọn **Tin cậy** Apple ID của bạn và bật **Chế độ nhà phát triển**.
4. **Ghép đôi:** iOS 17.4 đến 26 thì mở LocaWay Setup trên máy tính; iOS 27 trở lên thì làm ngay trên iPhone.
5. **Bật VPN:** trong app, bấm **Thêm vào WireGuard**, rồi bật **LocaWay** trong app WireGuard.
6. **Dùng:** chọn một nơi trên bản đồ, bấm **Đổi vị trí**. Xong thì bấm **Khôi phục**.

Từng bước có giải thích: [hướng dẫn cho người mới](docs/HUONG-DAN.md).

**Bốn điều cần nhớ**

- App hết hạn sau **7 ngày** là bình thường. Cài đè lại bằng đúng Apple ID cũ, **đừng xóa app**.
- Đang đổi vị trí thì **đừng vuốt tắt LocaWay**, vì iPhone sẽ trở về vị trí thật.
- Dùng xong nhớ bấm **Khôi phục**, vì chỉ đường, Tìm và cuộc gọi khẩn cấp có thể dùng sai vị trí.
- Không gửi mật khẩu Apple ID, tệp ghép đôi hay `LocaWay.conf` cho bất kỳ ai.

## Tải về

Mỗi người chỉ cần tải **một tệp**, ở trang [Releases mới nhất](../../releases/latest):

| Máy tính của bạn | Tải tệp này |
|---|---|
| Windows | **`LocaWay-Windows.zip`** |
| Mac | **`LocaWay-Mac.zip`** |

Giải nén ra sẽ thấy các tệp đã đánh số theo thứ tự dùng: đọc `0-DOC-TRUOC.txt`, cài `1-LocaWay-Lite.ipa`, rồi mở `2-LocaWay-Setup`.

Hai tệp còn lại trong Releases: `LocaWay-Lite.ipa` dùng khi chỉ cần gia hạn hoặc cập nhật app, `LocaWay-Full.ipa` dành cho tài khoản Apple Developer trả phí.

## Nhờ AI cài giúp

Gửi câu này cho ChatGPT, Claude, Gemini hoặc trợ lý AI bạn hay dùng, kèm **link trang GitHub này**:

```text
Hãy đọc tệp AGENTS.md trong kho GitHub này rồi hướng dẫn tôi cài LocaWay Lite lên iPhone.
Tôi không rành kỹ thuật: hãy hỏi bản iOS và loại máy tính của tôi trước, sau đó chỉ từng bước một
và chờ tôi báo kết quả rồi mới sang bước tiếp theo.
```

AI không mở được link thì gửi thẳng tệp [AGENTS.md](AGENTS.md) cho nó. AI chạy được lệnh trên Mac của bạn (như Claude Code, Codex, Cursor) có thể tự cài bằng `cai-dat.command`. **Đừng đưa mật khẩu Apple ID, mật mã iPhone hay tệp ghép đôi cho AI.**

## Chọn bản nào

| | LocaWay | LocaWay Lite |
|---|---|---|
| Tài khoản cần có | Apple Developer trả phí, 99 USD mỗi năm | Apple ID bình thường, miễn phí |
| Dùng được bao lâu | Khoảng 1 năm rồi cài lại | **7 ngày rồi cài lại** |
| VPN | Nằm sẵn trong app | Bật trong app WireGuard miễn phí, hoặc VPN khác trả gói tin về máy |
| Khi chỉ có 4G/5G | Dùng được; nếu chưa kết nối sẵn lúc có Wi-Fi thì phải bật Chế độ máy bay vài giây | Phải có Wi-Fi lúc kết nối |
| Đã thử trên máy thật | iOS 26.1 và 27.3 | iOS 26.1 |

Cần iPhone chạy iOS 17.4 trở lên, một máy tính và cáp truyền được dữ liệu.

## Khác nhau theo bản iOS

Cách cài app giống nhau trên mọi bản iOS. Chỉ khác bước **ghép đôi**:

| | iOS 17.4 đến 26 | iOS 27 trở lên |
|---|---|---|
| Cài app | Cần máy tính và cáp | Cần máy tính và cáp |
| Ghép đôi | Qua cáp: `cai-dat.command` hoặc LocaWay Setup làm giúp | Ngay trên iPhone, không cần cáp; hoặc qua cáp như bên trái |
| LocaWay đã thử | iOS 26.1 | iOS 27.3 |
| LocaWay Lite đã thử | iOS 26.1 | **Chưa thử** |

**Ghép đôi ngay trên iPhone (iOS 27 trở lên):** kết nối Wi-Fi, mở LocaWay tới trang ghép đôi và để app chờ. Mở **Cài đặt > Quyền riêng tư & Bảo mật > Chế độ nhà phát triển**, kéo xuống, bấm dòng có tên LocaWay, rồi quay lại app. Nếu được hỏi mã 6 số thì nhập `000000`.

## Chuẩn bị iPhone

Làm một lần, dù cài theo cách nào:

1. Cắm iPhone vào máy tính, mở khóa, chọn **Tin cậy** nếu được hỏi.
2. Mở **Cài đặt > Quyền riêng tư & Bảo mật > Chế độ nhà phát triển**, bật lên rồi khởi động lại iPhone. Không thấy mục này thì mở LocaWay Setup (hoặc Xcode) lúc đang cắm cáp, mục sẽ hiện ra.

## Cách 1: tự cài trên Mac, không phải gõ lệnh

Cách này đã thử với cả Apple ID miễn phí và tài khoản trả phí.

1. Cài **Xcode** từ App Store và mở lên một lần. Vào **Xcode > Settings > Accounts**, bấm **+**, đăng nhập Apple ID.
2. Ở trang này bấm **Code > Download ZIP**, giải nén.
3. Cắm iPhone, mở khóa máy, rồi bấm đúp **`cai-dat.command`**. Mac chặn không cho mở thì xem [mục bên dưới](#máy-tính-chặn-không-cho-mở).
4. Có nhiều tài khoản thì gõ **số** của tài khoản muốn dùng. Apple ID miễn phí có ghi chữ "miễn phí", và app tự chọn bản Lite.
5. Mac hỏi mật khẩu để dùng khóa ký thì nhập **mật khẩu máy Mac** và chọn **Luôn cho phép**.
6. Chờ tới khi hiện **XONG**. Lần đầu có thể mất vài phút.
7. Làm tiếp mục [Mở app lần đầu](#mở-app-lần-đầu).

Hết 7 ngày thì cắm cáp và bấm đúp lại tệp đó, chọn cùng tài khoản.

## Cách 2: cài tệp có sẵn trên Windows hoặc Mac

> Đã thử trên Mac với Apple ID miễn phí. **Trên Windows chưa được thử**; nếu bạn làm được hoặc bị kẹt, hãy báo ở mục Issues.

Cần [Sideloadly](https://sideloadly.io), phần mềm của bên khác dùng để ký và cài app bằng Apple ID của bạn. **Cài Sideloadly trên máy tính, không phải trên iPhone.** Nó cần Apple ID và mật khẩu, nên hãy dùng một Apple ID phụ.

1. Tải `LocaWay-Windows.zip` hoặc `LocaWay-Mac.zip` ở [Releases](../../releases/latest) rồi giải nén.
2. Cài Sideloadly từ đúng trang của họ. Trên Windows cần thêm iTunes tải từ trang của Apple.
3. Cắm iPhone, kéo tệp `1-LocaWay-Lite.ipa` vào Sideloadly, nhập Apple ID rồi bấm **Start**. Có tài khoản trả phí thì có thể dùng `LocaWay-Full.ipa`, nhưng **tệp này chưa được thử cài bằng Sideloadly**.
4. Vẫn cắm cáp và mở khóa iPhone, mở tệp số 2, **LocaWay Setup**, và chờ tới khi báo đã ghép đôi xong. iPhone chạy iOS 27 trở lên có thể bỏ qua bước này và ghép đôi ngay trong app.
5. Làm tiếp mục [Mở app lần đầu](#mở-app-lần-đầu).

## Mở app lần đầu

1. iPhone báo **nhà phát triển không được tin cậy** là bình thường. Bấm **Hủy**, mở **Cài đặt > Cài đặt chung > VPN & Quản lý thiết bị**, chọn Apple ID đã dùng để cài, bấm **Tin cậy** hai lần. Bước này cần Internet.
2. Mở app, bấm **Cho phép tất cả** và đồng ý từng quyền.
3. Với bản Lite, thêm VPN như [mục VPN](#vpn-cho-bản-lite) hướng dẫn.
4. Chọn một nơi trên bản đồ, bấm **Đổi vị trí**, rồi mở app Bản đồ để kiểm tra.

## Máy tính chặn không cho mở

Các tệp của LocaWay không có chữ ký của nhà phát hành, nên máy tính cảnh báo khi mở lần đầu.

| Thông báo | Nên làm |
|---|---|
| Mac: "không thể xác minh" hoặc "không rõ nhà phát triển" | Bấm **Xong**, **đừng bấm Chuyển vào thùng rác**. Mở **Cài đặt hệ thống > Quyền riêng tư & Bảo mật**, kéo xuống, bấm **Vẫn mở** |
| Windows: "Windows protected your PC" | Bấm **More info > Run anyway** |
| Bất kỳ máy nào: "chứa phần mềm độc hại" hoặc "sẽ làm hỏng máy tính" | **Đừng mở.** Xóa tệp, tải lại từ đúng trang này; vẫn bị thì báo ở mục Issues |

Chỉ mở khi bạn tải từ đúng kho này. Tệp `SHA256.txt` trong Releases giúp kiểm tra tệp tải về có bị sửa không.

## VPN cho bản Lite

LocaWay Lite cần một VPN trả gói tin gửi tới `10.7.0.1` về chính iPhone. **Không bắt buộc phải là WireGuard**, nhưng đó là cách dễ nhất vì app tự tạo sẵn cấu hình.

| Loại VPN | Dùng được không |
|---|---|
| WireGuard, thêm bằng nút trong app | Được, khuyên dùng |
| VPN khác có trả gói tin về máy | Được, nếu trong app hiện **"VPN đang bật và chạy đúng"** |
| VPN đổi IP, chặn quảng cáo hoặc của công ty | Không. Hãy tắt đi, vì iPhone chỉ bật được một VPN mỗi lúc |

**Thêm vào WireGuard, chỉ làm một lần, không phải tự nhập gì:**

1. Cài app [WireGuard](https://apps.apple.com/app/wireguard/id1441195209) từ App Store.
2. Trong LocaWay Lite, mở **Tình trạng > Cách thêm VPN vào WireGuard**, bấm **Thêm vào WireGuard**, chọn **WireGuard** trong bảng chia sẻ, rồi bấm **Cho phép** và nhập mật mã iPhone.
3. Mở WireGuard, bật công tắc **LocaWay**. Quay lại LocaWay Lite, chờ khoảng 10 giây tới khi mục VPN có dấu xanh.

Không thấy WireGuard trong bảng chia sẻ thì chọn **Lưu vào Tệp**. Sau đó mở WireGuard, bấm **+**, chọn **Create from file or archive**, rồi chọn `LocaWay.conf`.

## Dùng hằng ngày

1. Kết nối Wi-Fi. Với bản Lite, bật **LocaWay** trong app WireGuard, hoặc VPN bạn đã dùng được.
2. Chạm một nơi trên bản đồ, hoặc tìm theo tên, tọa độ, link Google Maps hay Apple Maps.
3. Bấm **Đổi vị trí**. Xong thì bấm **Khôi phục**.

Đừng vuốt tắt app lúc đang đổi vị trí, vì iPhone sẽ trở về vị trí thật.

## Gặp lỗi

| Hiện tượng | Cách xử lý |
|---|---|
| App không mở được sau 7 ngày | Cài lại đúng cách đã dùng, cùng Apple ID. **Đừng xóa app**, dữ liệu và khóa ghép đôi sẽ còn |
| "Nhà phát triển không được tin cậy" | Xem [Mở app lần đầu](#mở-app-lần-đầu) |
| Báo VPN chưa chạy (bản Lite) | Mở WireGuard, bật LocaWay. Tắt VPN khác, vì iPhone chỉ bật được một VPN mỗi lúc |
| Có hai app LocaWay Lite giống nhau | Do cài bằng hai tài khoản hoặc hai cách khác nhau. Mỗi app cần thêm vào WireGuard riêng. Giữ app mới, xóa app cũ |
| Đang dùng cả LocaWay và LocaWay Lite | Đừng đổi vị trí bằng hai app cùng lúc, vì chúng giành VPN của nhau |
| Không có LocaWay trong WireGuard | Trong app: **Tình trạng > Cách thêm VPN vào WireGuard** |
| WireGuard báo "name already exists" | Thường do vừa cài lại app. Xóa dòng LocaWay cũ trong WireGuard, rồi thêm lại từ app |
| Báo cần ghép đôi lại | Thường do vừa đổi mật mã iPhone. Mở LocaWay Setup, bấm **Ghép đôi lại** |
| Chờ kết nối mãi | Tắt rồi bật lại Wi-Fi. Vẫn không được thì khởi động lại iPhone |
| Không cài được app | Apple ID miễn phí chỉ cho 3 app tự cài trên mỗi iPhone |

Vẫn lỗi thì mở **Tình trạng > Gửi nhật ký**, đọc qua nội dung rồi gửi kèm ở mục **Issues**. Nhật ký không có vị trí hay khóa ghép đôi.

## Nên biết trước

- Mỗi bản iOS mới có thể làm app ngừng chạy. Nên chờ người khác thử trước khi cập nhật iPhone.
- LocaWay Lite còn mới, mới thử trên một iPhone chạy iOS 26.1. Bản iOS khác có thể chưa chạy; bạn thử được hay không đều nên báo ở mục Issues.
- App khác có thể nhận ra vị trí đã bị thay đổi, và địa chỉ IP không đổi theo. Nhiều dịch vụ cấm đổi vị trí và có thể khóa tài khoản của bạn.
- Khi đang đổi vị trí, chỉ đường, Tìm và cuộc gọi khẩn cấp có thể dùng sai vị trí. Hãy khôi phục khi không cần nữa.
- Nếu iPhone thiếu gói dịch vụ nhà phát triển của Apple, app tải gói này từ một kho của bên thứ ba trên GitHub và kiểm tra mã băm. Kho đó không phải của Apple.
- Đừng dùng LocaWay để lừa đảo hay làm hại người khác. LocaWay không liên quan tới Apple.

## Cho người viết code

Cách hoạt động, cách test và cách ra bản mới: [docs/phat-trien.md](docs/phat-trien.md).

## Giấy phép

LocaWay dùng giấy phép [GPL-3.0](LICENSE): bạn được dùng, sửa và chia sẻ; nếu phát hành bản đã sửa thì cũng phải công khai mã nguồn theo giấy phép này. Phần mềm được cung cấp nguyên trạng, không bảo hành. Các thư viện đi kèm: [THIRD-PARTY.md](THIRD-PARTY.md).
