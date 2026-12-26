import Network
import SwiftUI

/// Theo dõi Wi-Fi và 4G/5G. Không theo dõi chung một đường, vì VPN nội bộ bật tắt cũng làm đường đó đổi.
@MainActor
final class NetworkWatcher: ObservableObject {
    static let shared = NetworkWatcher()

    /// nil khi chưa biết.
    @Published private(set) var hasWiFi: Bool?
    @Published private(set) var hasCellular: Bool?
    /// Tăng mỗi lần mạng đổi, để đang chờ thì thử kết nối lại ngay.
    private(set) var changes = 0

    /// iOS từ chối kết nối mới trong trường hợp này, phải bật Chế độ máy bay hoặc Wi-Fi.
    var isCellularOnly: Bool { hasWiFi == false && hasCellular == true }

    private let wifi = NWPathMonitor(requiredInterfaceType: .wifi)
    private let cellular = NWPathMonitor(requiredInterfaceType: .cellular)

    private init() {
        #if DEBUG
        // Xem thử giao diện trên Simulator: "-demonet cellular" hoặc "-demonet airplane".
        if let net = UserDefaults.standard.string(forKey: "demonet") {
            hasWiFi = false
            hasCellular = net == "cellular"
            return
        }
        #endif
        wifi.pathUpdateHandler = { [weak self] path in
            MainActor.assumeIsolated { self?.update(\.hasWiFi, path.status == .satisfied) }
        }
        cellular.pathUpdateHandler = { [weak self] path in
            MainActor.assumeIsolated { self?.update(\.hasCellular, path.status == .satisfied) }
        }
        wifi.start(queue: .main)
        cellular.start(queue: .main)
    }

    private func update(_ key: ReferenceWritableKeyPath<NetworkWatcher, Bool?>, _ value: Bool) {
        guard self[keyPath: key] != value else { return }
        self[keyPath: key] = value
        changes += 1
        func text(_ value: Bool?) -> String { value.map { $0 ? "có" : "không" } ?? "chưa rõ" }
        debugLog("mạng: Wi-Fi \(text(hasWiFi)), 4G/5G \(text(hasCellular))")
    }
}
