# Hướng dẫn cài và dùng LocaWay từng bước

Muốn có AI chỉ từng bước? Xem [Nhờ AI cài giúp](../README.md#nhờ-ai-cài-giúp).

Dành cho người chưa từng tự cài app lên iPhone. Lần đầu mất khoảng 15 đến 30 phút, sau đó dùng hằng ngày chỉ cần bấm vài nút.

Trang này hướng dẫn **LocaWay Lite**, bản dùng được với Apple ID miễn phí.

## Bạn cần có

- iPhone chạy **iOS 17.4 trở lên**. Xem ở **Cài đặt > Cài đặt chung > Giới thiệu**.
- Một máy tính Windows hoặc Mac, và cáp nối iPhone với máy tính. Có loại cáp chỉ sạc, không truyền dữ liệu; nếu máy tính không thấy iPhone thì đổi cáp.
- Một **Apple ID miễn phí**. Nên tạo một Apple ID phụ thay vì dùng tài khoản chính.
- Wi-Fi.

## Chọn đường đi

| iPhone của bạn | Làm các phần |
|---|---|
| iOS 27 trở lên | **1, 2, 3A, 4, 5** |
| iOS 17.4 đến 26 | **1, 2, 3B, 4, 5** |
| Bản iOS nào cũng được, nếu bạn có Mac cài Xcode | [Cách làm trên Mac có Xcode](#nếu-bạn-có-mac-cài-xcode) thay cho phần 1 và 3, rồi làm phần 2, 4, 5 |

> Tới lúc này LocaWay Lite đã thử trên iOS 26.1 với máy Mac. Trên **iOS 27** và trên **Windows** thì chưa có ai xác nhận. Bạn làm được hay bị kẹt, hãy báo ở mục **Issues**.

---

## Phần 1. Cài app bằng máy tính

1. Trên **máy tính**, mở trang [Releases mới nhất](../../../releases/latest), tải **một tệp**: `LocaWay-Windows.zip` cho Windows, hoặc `LocaWay-Mac.zip` cho Mac.
2. Giải nén tệp vừa tải. Bên trong có các tệp đánh số theo thứ tự dùng.
3. Tải và cài [Sideloadly](https://sideloadly.io) trên **máy tính**, không phải trên iPhone. Trên Windows, cài thêm iTunes tải từ trang của Apple.
4. Cắm iPhone vào máy tính, mở khóa. iPhone hỏi **Tin cậy máy tính này?** thì chọn **Tin cậy** và nhập mật mã.
5. Mở Sideloadly, kéo tệp `1-LocaWay-Lite.ipa` vào cửa sổ.
6. Nhập Apple ID miễn phí, bấm **Start**. Apple có thể gửi mã xác nhận về thiết bị của bạn; nhập mã đó vào Sideloadly.

**Xong khi:** Sideloadly báo **Done** và trên iPhone có biểu tượng **LocaWay Lite**.

Máy tính chặn không cho mở Sideloadly hoặc LocaWay Setup? Xem [Máy tính chặn không cho mở](../README.md#máy-tính-chặn-không-cho-mở).

## Phần 2. Cho phép app chạy trên iPhone

**Tin cậy tài khoản**

1. Bấm vào LocaWay Lite. iPhone báo nhà phát triển không được tin cậy, đây là bình thường. Bấm **Hủy**.
2. Mở **Cài đặt > Cài đặt chung > VPN & Quản lý thiết bị**.
3. Bấm vào Apple ID bạn vừa dùng, bấm **Tin cậy**, rồi **Tin cậy** lần nữa. Bước này cần Internet.

**Bật Chế độ nhà phát triển**

4. Mở **Cài đặt > Quyền riêng tư & Bảo mật**, kéo xuống cuối, bấm **Chế độ nhà phát triển**.
5. Bật lên, chọn **Khởi động lại**.
6. Mở khóa iPhone. Khi được hỏi, chọn **Bật** và nhập mật mã.

Không thấy mục **Chế độ nhà phát triển**: cắm iPhone vào máy tính, mở khóa, rồi mở tệp số 2, **LocaWay Setup**. Chờ vài giây, tắt hẳn app Cài đặt rồi mở lại, mục này sẽ hiện ra.

**Mở app và cấp quyền**

7. Mở LocaWay Lite, bấm **Cho phép tất cả**, rồi chọn **Cho phép** ở từng câu hỏi. iPhone hỏi về **Mạng cục bộ** thì cũng cho phép.

**Xong khi:** app chuyển sang trang **Bật VPN nối về iPhone**. Bạn làm phần 4 trước rồi quay lại phần 3 cũng được; app sẽ dẫn đúng thứ tự.

## Phần 3. Ghép đôi

Ghép đôi là để iPhone chấp nhận lệnh đổi vị trí từ LocaWay. Chỉ làm một lần, trừ khi bạn đổi mật mã iPhone hoặc xóa app.

### 3A. iOS 27 trở lên: ngay trên iPhone, không cần cáp

1. Kết nối Wi-Fi.
2. Trong LocaWay Lite, đi tới trang **Ghép đôi ngay trên iPhone**. App tự chờ; nếu không thì bấm **Bắt đầu ghép đôi**.
3. Chuyển sang app **Cài đặt > Quyền riêng tư & Bảo mật > Chế độ nhà phát triển**, kéo xuống, bấm dòng có tên **LocaWay**.
4. Được hỏi mật mã iPhone thì nhập mật mã. Được hỏi mã ghép đôi 6 số thì nhập `000000`.
5. Quay lại LocaWay Lite.

**Xong khi:** app hiện **Đã ghép đôi**.

Không thấy dòng LocaWay: mở **Cài đặt** của LocaWay Lite, bật **Mạng cục bộ**, quay lại app chờ vài giây rồi xem lại.

### 3B. iOS 17.4 đến 26: qua cáp, bằng LocaWay Setup

1. Cắm iPhone vào máy tính và mở khóa.
2. Trong thư mục đã giải nén, mở tệp số 2: **`2-LocaWay-Setup.exe`** trên Windows, hoặc **`2-LocaWay Setup`** trên Mac.
3. Chờ. LocaWay Setup tự ghép đôi rồi tự mở app trên iPhone. Nếu nó nhắc **Mở LocaWay trên iPhone** thì bạn tự mở app.

**Xong khi:** LocaWay Setup báo **Đã ghép đôi xong**. Rút cáp được rồi.

## Phần 4. Bật VPN bằng WireGuard

LocaWay Lite cần một VPN để iPhone tự nói chuyện với chính nó. Không có dữ liệu nào gửi ra ngoài. **Bạn không phải tự nhập gì.**

<img src="anh/vpn-vi.png" width="260" alt="Trang Bật VPN nối về iPhone trong LocaWay Lite">

1. Cài app **WireGuard** từ [App Store](https://apps.apple.com/app/wireguard/id1441195209).
2. Trong LocaWay Lite, ở trang trên (hoặc **Tình trạng > Cách thêm VPN vào WireGuard**), bấm **Thêm vào WireGuard**.
3. Chọn **WireGuard** trong bảng hiện ra.
4. iPhone hỏi thêm cấu hình VPN: chọn **Cho phép** và nhập mật mã.
5. Mở WireGuard, bật công tắc bên cạnh **LocaWay**.
6. Quay lại LocaWay Lite, chờ khoảng 10 giây.

**Xong khi:** app hiện **VPN đang bật và chạy đúng**, có dấu tích xanh.

| Bị kẹt | Làm gì |
|---|---|
| Không thấy WireGuard trong bảng | Chọn **Lưu vào Tệp**. Mở WireGuard, bấm **+**, chọn **Create from file or archive**, chọn `LocaWay.conf` |
| Báo **name already exists** | Trong WireGuard, xóa dòng LocaWay cũ, rồi thêm lại |
| Không có dấu tích xanh | Tắt VPN khác. Tắt rồi bật lại LocaWay trong WireGuard |

## Phần 5. Đổi vị trí

1. Kết nối Wi-Fi và bật **LocaWay** trong WireGuard.
2. Mở LocaWay Lite, chạm một nơi trên bản đồ, hoặc tìm theo tên, tọa độ, hay dán link bản đồ.
3. Bấm **Đổi vị trí**. Lần đầu có thể mất lâu hơn vì app phải chuẩn bị iPhone.
4. Mở app Bản đồ của Apple để kiểm tra.
5. Dùng xong thì bấm **Khôi phục**.

**Đi theo tuyến:** bấm nút tuyến đường cạnh tên địa điểm, chọn điểm đi và điểm đến, chọn tốc độ rồi bắt đầu.

Khi đang đổi vị trí, bạn có thể khóa màn hình hoặc chuyển sang app khác, nhưng **đừng vuốt tắt LocaWay**: tắt app thì iPhone trở về vị trí thật.

---

## Sau 7 ngày: gia hạn

Apple giới hạn app cài bằng Apple ID miễn phí ở 7 ngày. Hết hạn thì app không mở được; đây không phải lỗi.

1. **Đừng xóa app.**
2. Cắm iPhone vào máy tính, mở Sideloadly, kéo `LocaWay-Lite.ipa` vào, dùng **đúng Apple ID lần trước**, bấm **Start**.

App được cài đè lên, thường không phải ghép đôi hay thêm WireGuard lại. Muốn đỡ phiền thì gia hạn trước ngày hết hạn.

**Cập nhật bản mới** cũng làm như vậy, chỉ cần tải tệp `LocaWay-Lite.ipa` mới ở Releases.

## Nếu bạn có Mac cài Xcode

1. Mở **Xcode > Settings > Accounts**, bấm **+**, đăng nhập Apple ID.
2. Ở trang chính của kho, bấm **Code > Download ZIP** và giải nén.
3. Cắm iPhone, mở khóa. Bật **Chế độ nhà phát triển** như phần 2, bước 4 đến 6.
4. Bấm đúp **`cai-dat.command`**. Có nhiều tài khoản thì gõ số của dòng ghi **miễn phí**.
5. Mac hỏi mật khẩu để dùng khóa ký thì nhập mật khẩu máy Mac, chọn **Luôn cho phép**.

**Xong khi:** cửa sổ hiện **XONG**. Tệp này đã ghép đôi luôn cho mọi bản iOS, nên bạn bỏ qua phần 3. Sau 7 ngày thì bấm đúp lại tệp đó.

## Gỡ LocaWay

1. Mở LocaWay Lite, bấm **Khôi phục**.
2. Xóa app LocaWay Lite.
3. Trong WireGuard, xóa dòng **LocaWay**, hoặc xóa luôn app WireGuard nếu không dùng.
4. Tắt **Chế độ nhà phát triển** nếu bạn không cần cho việc khác.

## Vẫn bị kẹt

Xem thêm [bảng lỗi thường gặp](../README.md#gặp-lỗi). Nếu cần nhờ giúp, vào mục **Issues** và ghi:

- Đời iPhone và bản iOS
- Máy tính Windows hay Mac
- Bạn kẹt ở phần mấy, bước mấy, màn hình báo gì
- Tệp nhật ký: trong app, **Tình trạng > Gửi nhật ký**

**Đừng gửi** tệp ghép đôi, mật khẩu Apple ID hay ảnh có vị trí thật của bạn.
