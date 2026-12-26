import UserNotifications

/// Báo cho người dùng khi vị trí giả bị mất lúc app không mở trên màn hình.
@MainActor
final class Alerts: AlertSending {
    private let statusID = "status"
    private static let pairedID = "paired"
    private let watchdogID = "watchdog"
    private var lastRenewal = Date.distantPast

    func requestPermission() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    /// Lúc này người dùng đang ở trong app Cài đặt nên cần gọi họ quay lại.
    static func paired() {
        Alerts().add(pairedID, String(localized: "Đã ghép đôi"), String(localized: "Mở lại LocaWay để dùng."), nil)
    }

    static func pairingFailed() {
        Alerts().add(pairedID, String(localized: "Chưa ghép đôi được. Hãy thử lại."), String(localized: "Mở lại LocaWay để xem lý do."), nil)
    }

    func lost() {
        post(String(localized: "Đã ngừng mô phỏng vị trí"), String(localized: "iPhone có thể đang báo vị trí thật. App đang tự kết nối lại; nếu chỉ có 4G/5G, hãy mở app để xem cách xử lý."))
    }

    func recovered() {
        post(String(localized: "Đã mô phỏng lại"), String(localized: "iPhone tiếp tục báo vị trí bạn đã chọn."))
    }

    func gaveUp() {
        post(String(localized: "Đã dừng mô phỏng"), String(localized: "App không kết nối lại được. iPhone đang báo vị trí thật."))
    }

    /// Hẹn một thông báo rồi liên tục dời lại. iOS tắt hoặc treo app thì không ai dời nữa và thông báo tự hiện,
    /// vì một app đã dừng không thể tự báo.
    func renewWatchdog() {
        guard Date().timeIntervalSince(lastRenewal) > 20 else { return }
        lastRenewal = Date()
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 75, repeats: false)
        add(watchdogID, String(localized: "LocaWay đã dừng"), String(localized: "Vị trí mô phỏng có thể đã ngắt. Mở app và bấm Đổi vị trí để tiếp tục."), trigger)
    }

    func cancelWatchdog() {
        lastRenewal = .distantPast
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [watchdogID])
    }

    private func post(_ title: String, _ body: String) {
        debugLog("thông báo: \(title)")
        add(statusID, title, body, nil)
    }

    private func add(_ id: String, _ title: String, _ body: String, _ trigger: UNNotificationTrigger?) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        // Người dùng từ chối quyền thông báo thì lệnh này không có tác dụng, app vẫn chạy bình thường.
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
