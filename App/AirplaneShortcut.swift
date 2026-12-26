import AppIntents
import SwiftUI

/// Khi chỉ có 4G/5G, iOS không cho mở kết nối mới trừ khi bật Chế độ máy bay. App không tự bật được,
/// nhưng phím tắt do người dùng thêm một lần thì được: bật, đợi LocaWay kết nối, rồi tắt.
@MainActor
final class AirplaneShortcut: ObservableObject {
    static let shared = AirplaneShortcut()
    static let name = "LocaWay"
    /// iOS dừng tác vụ của phím tắt sau khoảng 30 giây; phải xong trước đó để bước tắt Chế độ máy bay luôn được chạy.
    private static let waitLimit = 25.0

    enum Problem { case cannotRun, missingWait }

    /// Chỉ bật sau khi phím tắt đã chạy thử thành công.
    @Published private(set) var isReady = UserDefaults.standard.bool(forKey: "airplaneShortcutReady") {
        didSet { UserDefaults.standard.set(isReady, forKey: "airplaneShortcutReady") }
    }
    @Published private(set) var problem: Problem?
    /// App có đang cần Chế độ máy bay để kết nối không.
    var needsConnection: () -> Bool = { false }
    private var didWait = false
    /// Mỗi lần mất kết nối chỉ tự chạy một lần, để không nhảy qua lại app Phím tắt mãi.
    private var didAutoRun = false
    var open: (URL, @escaping @MainActor (Bool) -> Void) -> Void = { url, done in
        UIApplication.shared.open(url) { done($0) }
    }

    static let createURL = URL(string: "shortcuts://create-shortcut")!

    /// Gọi mỗi khi trạng thái kết nối, mạng, hoặc việc mở app thay đổi.
    func runIfNeeded(isStuck: Bool, isCellularOnly: Bool, isAppActive: Bool) {
        if !needsConnection() { didAutoRun = false }
        guard isReady, isStuck, isCellularOnly, isAppActive, !didAutoRun else { return }
        didAutoRun = true
        run()
    }

    func run() {
        didWait = false
        problem = nil
        var parts = URLComponents(string: "shortcuts://x-callback-url/run-shortcut")!
        parts.queryItems = [.init(name: "name", value: Self.name),
                            .init(name: "x-success", value: "locaway://shortcut-done"),
                            // Người dùng tự hủy thì phím tắt vẫn tốt, chỉ cần quay lại app.
                            .init(name: "x-cancel", value: "locaway://shortcut-cancelled"),
                            .init(name: "x-error", value: "locaway://shortcut-failed")]
        debugLog("phím tắt: chạy")
        open(parts.url!) { opened in
            if !opened { self.finish(ran: false) }
        }
    }

    /// Phím tắt chạy xong thì mở lại LocaWay bằng link này.
    func handle(_ url: URL) {
        switch url.host() {
        case "shortcut-done": finish(ran: true)
        case "shortcut-failed": finish(ran: false)
        default: break
        }
    }

    private func finish(ran: Bool) {
        problem = !ran ? .cannotRun : didWait ? nil : .missingWait
        isReady = problem == nil
        debugLog("phím tắt: \(problem.map { "\($0)" } ?? "xong")")
    }

    func waitUntilConnected() async {
        didWait = true
        let deadline = Date().addingTimeInterval(Self.waitLimit)
        while needsConnection(), Date() < deadline { try? await Task.sleep(for: .milliseconds(200)) }
        debugLog("phím tắt: \(needsConnection() ? "hết giờ đợi" : "đợi xong")")
    }
}

/// Bước giữa của phím tắt. Không bao giờ báo lỗi, nếu không iPhone sẽ kẹt ở Chế độ máy bay.
struct WaitForConnection: AppIntent {
    static let title: LocalizedStringResource = "Đợi LocaWay kết nối"
    static let description = IntentDescription("Đặt giữa hai bước bật và tắt Chế độ máy bay.")

    func perform() async throws -> some IntentResult {
        await AirplaneShortcut.shared.waitUntilConnected()
        return .result()
    }
}

struct AirplaneShortcutGuide: View {
    @ObservedObject private var shortcut = AirplaneShortcut.shared

    var body: some View {
        List {
            Section {
                Text("Không bắt buộc. Mở LocaWay lúc có Wi-Fi là app kết nối sẵn để dùng với 4G/5G. Nếu bạn hay kết nối lúc không có Wi-Fi, phím tắt này tự bật rồi tắt Chế độ máy bay giúp bạn.")
            }
            Section("Tạo phím tắt") {
                step(1, "Mở app Phím tắt, tạo phím tắt mới và đặt tên là LocaWay")
                step(2, "Thêm tác vụ Đặt Chế độ máy bay, chọn Bật")
                step(3, "Thêm tác vụ Đợi LocaWay kết nối")
                step(4, "Thêm lại tác vụ Đặt Chế độ máy bay, chọn Tắt")
                Link("Mở app Phím tắt", destination: AirplaneShortcut.createURL)
            }
            Section {
                Button("Chạy thử") { shortcut.run() }.bold()
                if shortcut.isReady {
                    Label("Phím tắt đã sẵn sàng", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                } else if let problem = shortcut.problem {
                    Label(problem == .cannotRun
                          ? "Không chạy được. Kiểm tra phím tắt có tên đúng là LocaWay."
                          : "Phím tắt thiếu bước Đợi LocaWay kết nối.", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            } footer: {
                Text("iPhone sẽ bật Chế độ máy bay trong chốc lát rồi tắt. Nếu iOS hỏi quyền, hãy chọn Cho phép.")
            }
        }
        .navigationTitle("Phím tắt cho 4G/5G (tùy chọn)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(verbatim: "\(number)").bold().foregroundStyle(Color.accentColor)
            Text(text)
        }
        .accessibilityElement(children: .combine)
    }
}
