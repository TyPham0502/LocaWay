import Foundation
import NetworkExtension

/// Bật và tắt VPN nội bộ đi kèm app. Lần đầu iOS sẽ hỏi người dùng cho phép thêm cấu hình VPN.
@MainActor
final class LoopbackVPN: VPNControl {
    /// Tính từ mã app, vì công cụ tự ký có thể đổi mã app.
    private static let providerID = (Bundle.main.bundleIdentifier ?? "") + ".tunnel"
    private var manager: NETunnelProviderManager?

    func start() async throws {
        let manager = try await loadOrCreate()
        self.manager = manager
        if manager.connection.status == .connected { return }
        try manager.connection.startVPNTunnel()

        // VPN báo trạng thái không đồng bộ; chờ tối đa 10 giây.
        var sawConnecting = false
        for _ in 0..<50 {
            try await Task.sleep(for: .milliseconds(200))
            switch manager.connection.status {
            case .connected: return
            case .connecting, .reasserting: sawConnecting = true
            case .disconnected where sawConnecting: throw LinkError(message: String(localized: "VPN nội bộ vừa bật đã tắt"), kind: .vpn)
            case .invalid: throw LinkError(message: String(localized: "Cấu hình VPN nội bộ không hợp lệ"), kind: .vpn)
            default: break
            }
        }
        throw LinkError(message: String(localized: "VPN nội bộ không bật được sau 10 giây"), kind: .vpn)
    }

    func canStartQuietly() async -> Bool {
        let saved = try? await NETunnelProviderManager.loadAllFromPreferences()
        return saved?.first?.isEnabled == true
    }

    /// Đã được người dùng cho phép thêm cấu hình VPN hay chưa.
    static func isInstalled() async -> Bool {
        let saved = try? await NETunnelProviderManager.loadAllFromPreferences()
        return saved?.isEmpty == false
    }

    /// Xin phép thêm cấu hình VPN trước, để lần đổi vị trí đầu tiên không bị hỏi giữa chừng.
    static func install() async -> Bool { (try? await LoopbackVPN().loadOrCreate()) != nil }

    func stop() {
        manager?.connection.stopVPNTunnel()
    }

    private func loadOrCreate() async throws -> NETunnelProviderManager {
        let saved = try await NETunnelProviderManager.loadAllFromPreferences()
        let manager = saved.first ?? NETunnelProviderManager()
        // Người dùng có thể đã chọn VPN khác, khi đó cấu hình này bị tắt và phải bật lại.
        if saved.isEmpty || !manager.isEnabled {
            let tunnel = NETunnelProviderProtocol()
            tunnel.providerBundleIdentifier = Self.providerID
            tunnel.serverAddress = String(localized: "Chỉ trong iPhone này")
            manager.protocolConfiguration = tunnel
            manager.localizedDescription = "LocaWay"
            manager.isEnabled = true
            try await manager.saveToPreferences()
            // iOS báo cấu hình cũ nếu không nạp lại sau lần lưu đầu.
            try await manager.loadFromPreferences()
        }
        return manager
    }
}
