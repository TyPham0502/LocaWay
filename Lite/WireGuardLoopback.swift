import CryptoKit
import Foundation

/// Bản Lite không có VPN bên trong, vì Apple ID miễn phí không ký được. Người dùng bật VPN trong app WireGuard,
/// còn app trả lời WireGuard ngay trên iPhone, xem LoopbackServer.
typealias LoopbackVPN = WireGuardLoopback

@MainActor
final class WireGuardLoopback: VPNControl {
    private static let server = LoopbackServer(key: key("loopbackServerKey"), remote: key("loopbackClientKey").publicKey)
    /// Đã thấy gói tin quay về ít nhất một lần, nên lần sau không cần chờ lâu.
    private static var hasWorked = false

    /// WireGuard có thể mất vài giây để bắt tay lần đầu, nhất là khi app vừa được mở lại.
    func start() async throws {
        let limit = Date().addingTimeInterval(Self.hasWorked ? 2 : 10)
        var attempt = 0
        repeat {
            try Task.checkCancellation()
            if await Self.reflects(fresh: attempt == 1) { return }
            attempt += 1
            // WireGuard chưa bật thì chờ thêm cũng vô ích.
            if attempt > 2, !LoopbackServer.hasTunnel() { break }
        } while Date() < limit
        throw LinkError(message: String(localized: "Gói tin gửi qua VPN không quay về iPhone"), kind: .vpn)
    }

    func canStartQuietly() async -> Bool { await Self.isInstalled() }

    /// Không tắt được WireGuard thay người dùng, và cổng nghe trong máy để mở cũng không tốn gì.
    func stop() {}

    static func isInstalled() async -> Bool {
        for attempt in 0..<4 {
            if await reflects(fresh: attempt == 1) { return true }
            if !LoopbackServer.hasTunnel() { return false }
        }
        return false
    }

    /// iPhone không cho app tự thêm VPN vào WireGuard; người dùng làm theo trang hướng dẫn.
    static func install() async -> Bool { await isInstalled() }

    private static func reflects(fresh: Bool) async -> Bool {
        do { try server.start(fresh: fresh) } catch { debugLog("cổng cho WireGuard: \(error.localizedDescription)") }
        let isReady = await Task.detached(priority: .userInitiated) { LoopbackServer.reflects(wait: 1) }.value
        if isReady, !hasWorked { debugLog("VPN ngoài: gói tin quay về đúng") }
        if isReady { hasWorked = true }
        return isReady
    }

    // MARK: Tệp cấu hình

    /// Tên tệp cũng là tên hiện trong WireGuard.
    static func writeConfiguration() throws -> URL {
        let url = URL.temporaryDirectory.appending(path: "LocaWay.conf")
        let text = """
        [Interface]
        PrivateKey = \(key("loopbackClientKey").rawRepresentation.base64EncodedString())
        Address = \(LoopbackAddress.device)/32

        [Peer]
        PublicKey = \(key("loopbackServerKey").publicKey.rawRepresentation.base64EncodedString())
        AllowedIPs = \(LoopbackAddress.peer)/32
        Endpoint = 127.0.0.1:\(LoopbackServer.port)

        """
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// Tạo một lần rồi giữ lại, vì đổi khóa thì cấu hình đã thêm vào WireGuard sẽ hỏng.
    /// Khóa chỉ dùng cho đường nối trong máy, không phải khóa ghép đôi.
    private static func key(_ name: String) -> WireGuardPeer.PrivateKey {
        if let saved = UserDefaults.standard.data(forKey: name), let key = try? WireGuardPeer.PrivateKey(rawRepresentation: saved) { return key }
        let key = WireGuardPeer.PrivateKey()
        UserDefaults.standard.set(key.rawRepresentation, forKey: name)
        return key
    }
}
