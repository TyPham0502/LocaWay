import CoreLocation
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

/// Cho biết app đang thiếu gì để đổi được vị trí, và phải làm gì với từng mục.
struct StatusView: View {
    @ObservedObject var model: SimulationModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var importing = false
    @State private var showingGuide = false
    @State private var hasVPN = false
    @ObservedObject private var network = NetworkWatcher.shared
    @State private var notifications: UNAuthorizationStatus = .notDetermined

    @State private var language = AppLanguage.chosen
    /// Giữ giá trị lần đầu mở màn hình này, tức là trước mọi thay đổi, để chỉ nhắc mở lại app khi thật sự có đổi.
    private static let languageAtLaunch = AppLanguage.chosen

    var body: some View {
        NavigationStack {
            List {
                Section("Bắt buộc") {
                    Button("Xem hướng dẫn thiết lập", systemImage: "wand.and.stars") { showingGuide = true }
                    row("Tệp ghép đôi", ok: model.hasPairing,
                        good: "Đã có", bad: "Chưa có, hãy mở hướng dẫn thiết lập")
                    Button(model.hasPairing ? "Thay tệp ghép đôi" : "Nhập tệp ghép đôi") { importing = true }
                        .disabled(model.isBusy || model.state == .active)
                    if let isOn = DeveloperMode.isOn {
                        row("Chế độ nhà phát triển", ok: isOn,
                            good: "Đang bật", bad: "Bật trong Cài đặt > Quyền riêng tư & Bảo mật, rồi khởi động lại iPhone")
                    }
                    #if LITE
                    row("VPN nối về iPhone", ok: hasVPN,
                        good: "Đang bật và chạy đúng", bad: "Mở app WireGuard và bật LocaWay, hoặc bật VPN bạn đã dùng được")
                    DisclosureGroup("Cách thêm VPN vào WireGuard") { WireGuardSteps(isOn: hasVPN) }
                    #else
                    row("VPN nội bộ", ok: hasVPN,
                        good: "Đã được cho phép", bad: "Bấm Đổi vị trí và chọn Cho phép khi iOS hỏi")
                    #endif
                }
                Section("Nên có") {
                    row("Wi-Fi", ok: network.hasWiFi ?? true,
                        good: network.hasWiFi == nil ? "Đang kiểm tra" : "Đang kết nối",
                        bad: missingWiFi)
                    #if !LITE
                    NavigationLink("Phím tắt cho 4G/5G (tùy chọn)") { AirplaneShortcutGuide() }
                    #endif
                    row("Quyền vị trí", ok: model.canReadLocation,
                        good: "Đã cho phép, app giữ được khi chạy nền", bad: "Cần để app tiếp tục hoạt động khi chạy nền")
                    row("Thông báo", ok: notifications == .authorized,
                        good: "Sẽ báo khi vị trí mô phỏng bị ngắt", bad: notifications == .notDetermined ? "App sẽ hỏi sau lần đổi vị trí đầu tiên" : "Bật trong Cài đặt để được báo khi vị trí mô phỏng bị ngắt")
                    if !model.canReadLocation || notifications == .denied {
                        Link("Mở Cài đặt của LocaWay", destination: URL(string: UIApplication.openSettingsURLString)!)
                    }
                }
                Section {
                    Picker("Ngôn ngữ", selection: $language) {
                        Text("Theo iPhone").tag(String?.none)
                        ForEach(AppLanguage.all, id: \.self) { Text(verbatim: AppLanguage.name($0)).tag(String?.some($0)) }
                    }
                    .onChange(of: language) { AppLanguage.chosen = language }
                } footer: {
                    if language != Self.languageAtLaunch {
                        Text("Đóng hẳn app rồi mở lại để đổi ngôn ngữ. Nếu đang mô phỏng thì hãy khôi phục vị trí trước.")
                    }
                }
                Section {
                    ShareLogButton()
                } footer: {
                    Text("Dùng khi LocaWay bị lỗi. Nhật ký chỉ có thông tin kỹ thuật, không có vị trí hay khóa ghép đôi.")
                }
                Section {
                    VStack(spacing: 8) {
                        BrandLogo(size: 64)
                        Text(verbatim: "LocaWay").font(.headline)
                        Text("Phiên bản \(version)").font(.footnote).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
                .listRowBackground(Color.clear)
            }
            .navigationTitle("Tình trạng")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Xong") { dismiss() } }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.propertyList, .data]) {
                model.importPairing($0)
            }
            .fullScreenCover(isPresented: $showingGuide) { Task { await refresh() } } content: { SetupGuide(model: model) }
            .task(id: scenePhase) { await refresh() }
        }
    }

    private var missingWiFi: LocalizedStringKey {
        if model.channelReady { return "Đã kết nối sẵn, đổi vị trí được ngay cả khi chỉ có 4G/5G" }
        return SetupMethod.usesWireGuard ? "Bản Lite cần Wi-Fi mỗi khi kết nối" : "Vẫn dùng được: bật Chế độ máy bay lúc đổi vị trí, đổi xong thì tắt"
    }

    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    private func row(_ title: LocalizedStringKey, ok: Bool, good: LocalizedStringKey, bad: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(ok ? .green : .orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(ok ? good : bad).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func refresh() async {
        model.refreshSetup()
        notifications = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        hasVPN = await LoopbackVPN.isInstalled()
    }
}
