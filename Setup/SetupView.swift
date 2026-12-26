import SwiftUI

struct SetupView: View {
    @StateObject private var model = SetupModel()

    var body: some View {
        VStack(spacing: 20) {
            Image("Logo").resizable().frame(width: 76, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous)).accessibilityHidden(true)
            VStack(spacing: 6) {
                Text(title).font(.title2.bold())
                Text(message).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            if !steps.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(steps.indices, id: \.self) { index in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(verbatim: "\(index + 1)").font(.caption.bold()).foregroundStyle(.white)
                                .frame(width: 20, height: 20).background(Color.accentColor, in: Circle())
                            Text(steps[index]).fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 14))
            }
            footer.frame(height: 32).padding(.top, 4)
        }
        .padding(28)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
        .tint(.accentColor)
        .task { await model.watch() }
        #if DEBUG
        .task {
            // Lưu ảnh cửa sổ để kiểm tra giao diện: mở app với "-snapshot /đường/dẫn.png".
            guard let path = UserDefaults.standard.string(forKey: "snapshot") else { return }
            try? await Task.sleep(for: .seconds(4))
            guard let view = NSApp.windows.first?.contentView, let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: image)
            try? image.representation(using: .png, properties: [:])?.write(to: URL(filePath: path))
            NSApp.terminate(nil)
        }
        #endif
    }

    @ViewBuilder private var footer: some View {
        switch model.state {
        case .searching, .several, .blocked, .sent:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Đang chờ, xong sẽ tự chuyển bước.").foregroundStyle(.secondary)
            }
        case .pairing: ProgressView()
        case .paired(let phone):
            Button { model.pair(phone) } label: { Text("Ghép đôi lại").frame(minWidth: 160) }.controlSize(.large)
        case .failed(let phone?, _): button("Thử lại", phone)
        case .failed(nil, _): ProgressView().controlSize(.small)
        case .finished:
            Button { NSApp.terminate(nil) } label: { Text("Đóng").frame(minWidth: 160) }
                .controlSize(.large).keyboardShortcut(.defaultAction)
        }
    }

    private func button(_ title: LocalizedStringKey, _ phone: Phone) -> some View {
        Button { model.pair(phone) } label: { Text(title).bold().frame(minWidth: 160) }
            .buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(.defaultAction)
    }

    private var title: LocalizedStringKey {
        switch model.state {
        case .searching: return "Cắm iPhone vào Mac"
        case .several: return "Chỉ cắm một iPhone"
        case .blocked(let phone):
            switch phone.trouble {
            case .notTrusted, nil: return "Cho iPhone tin cậy máy Mac này"
            case .tooOld: return "iPhone cần cập nhật"
            case .developerModeOff: return "Bật Chế độ nhà phát triển"
            case .appMissing: return "iPhone chưa có LocaWay"
            }
        case .paired(let phone): return "\(phone.name) đã ghép đôi rồi"
        case .pairing: return "Đang ghép đôi…"
        case .sent: return "Mở LocaWay trên iPhone"
        case .finished: return "Đã ghép đôi xong"
        case .failed: return "Chưa ghép đôi được"
        }
    }

    private var message: LocalizedStringKey {
        switch model.state {
        case .searching: return "Dùng cáp truyền được dữ liệu và mở khóa iPhone."
        case .several: return "Hãy rút bớt, để lại iPhone muốn dùng LocaWay."
        case .blocked(let phone):
            switch phone.trouble {
            case .notTrusted, nil: return "Bước này chỉ cần làm một lần với mỗi máy Mac."
            case .tooOld: return "iPhone đang chạy iOS \(phone.version). LocaWay cần iOS 17.4 trở lên."
            case .developerModeOff: return "iOS yêu cầu bật mục này thì LocaWay mới đổi được vị trí."
            case .appMissing: return "Hãy cài LocaWay trên iPhone rồi quay lại đây."
            }
        case .paired: return "Bạn chỉ cần mở LocaWay trên iPhone. Hãy ghép lại nếu bạn vừa đổi mật mã iPhone hoặc LocaWay báo cần ghép đôi lại."
        case .pairing: return "Giữ iPhone mở khóa và đừng rút cáp."
        case .sent: return "LocaWay sẽ nhận khóa ghép đôi ngay khi được mở."
        case .finished: return "Bạn rút cáp được rồi. Làm tiếp các bước còn lại trên iPhone."
        case .failed(_, let detail): return "Hãy mở khóa iPhone, kiểm tra cáp rồi thử lại.\n\(detail)"
        }
    }

    private var steps: [LocalizedStringKey] {
        guard case .blocked(let phone) = model.state else { return [] }
        switch phone.trouble {
        case .notTrusted: return ["Mở khóa iPhone.", "Khi iPhone hỏi, chọn Tin cậy và nhập mật mã.", "Nếu iPhone không hỏi, mở Finder trên Mac, chọn iPhone ở cột bên trái rồi bấm Tin cậy."]
        case .developerModeOff: return ["Trên iPhone, mở Cài đặt > Quyền riêng tư & Bảo mật > Chế độ nhà phát triển.", "Bật lên rồi khởi động lại iPhone khi được hỏi.", "Mở khóa iPhone và xác nhận bật."]
        default: return []
        }
    }
}
