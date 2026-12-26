import SwiftUI

/// VPN nào trả gói tin về máy cũng dùng được; WireGuard là cách có sẵn cấu hình.
/// Các bước thêm VPN của LocaWay vào app WireGuard, dùng trong hướng dẫn thiết lập và màn hình Tình trạng.
struct WireGuardSteps: View {
    let isOn: Bool
    @State private var file: SharedFile?

    private struct SharedFile: Identifiable {
        let url: URL
        var id: URL { url }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle.dotted").foregroundStyle(isOn ? .green : .secondary)
                Text(isOn ? "VPN đang bật và chạy đúng" : "Đang chờ bạn bật VPN")
            }
            .accessibilityElement(children: .combine)
            Text("Không bắt buộc là WireGuard. VPN khác cũng được nếu nó trả gói tin gửi tới 10.7.0.1 về chính iPhone này. Bật VPN đó lên, thấy dòng trên báo chạy đúng là dùng được.").font(.footnote).foregroundStyle(.secondary)
            Divider()
            Text("1. Cài app WireGuard, miễn phí trên App Store.")
            Link("Mở App Store", destination: URL(string: "https://apps.apple.com/app/wireguard/id1441195209")!)
                .buttonStyle(.bordered)
            Text("2. Bấm nút dưới, chọn WireGuard trong danh sách, rồi chọn Cho phép.")
            Button("Thêm vào WireGuard", systemImage: "square.and.arrow.up") {
                do { file = SharedFile(url: try WireGuardLoopback.writeConfiguration()) } catch { debugLog("tệp WireGuard: \(error.localizedDescription)") }
            }
            .buttonStyle(.bordered)
            Text("Không thấy WireGuard trong danh sách? Chọn Lưu vào Tệp. Sau đó mở WireGuard, bấm dấu +, chọn mục tạo từ tệp, rồi chọn LocaWay.conf. Bạn không phải tự nhập gì.").font(.footnote).foregroundStyle(.secondary)
            Text("WireGuard báo trùng tên (name already exists)? Xóa dòng LocaWay cũ trong WireGuard rồi thêm lại.").font(.footnote).foregroundStyle(.secondary)
            Text("3. Trong WireGuard, bật công tắc LocaWay, rồi quay lại đây.")
        }
        .sheet(item: $file) { ShareSheet(url: $0.url).presentationDetents([.medium, .large]) }
    }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
