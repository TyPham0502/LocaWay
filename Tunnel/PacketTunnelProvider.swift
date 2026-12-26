import NetworkExtension
import os

/// VPN chỉ phản chiếu gói tin trong máy, không gửi gì ra ngoài.
/// iOS từ chối kết nối ghép đôi từ chính nó, nên gói tin phải trông như đến từ một máy khác.
final class PacketTunnelProvider: NEPacketTunnelProvider {
    /// App giữ VPN để kết nối sẵn từ lúc có Wi-Fi còn dùng được khi ra ngoài; cả buổi không có gói tin nào thì tự tắt.
    private static let idleLimit: TimeInterval = 8 * 60 * 60
    private let lastPacket = OSAllocatedUnfairLock(initialState: Date())
    private var idleTimer: DispatchSourceTimer?

    override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        let ipv4 = NEIPv4Settings(addresses: [LoopbackAddress.device], subnetMasks: ["255.255.255.255"])
        // Chỉ nhận đúng một địa chỉ; mạng bình thường của iPhone không đi qua đây.
        ipv4.includedRoutes = [NEIPv4Route(destinationAddress: LoopbackAddress.peer, subnetMask: "255.255.255.255")]

        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: LoopbackAddress.peer)
        settings.ipv4Settings = ipv4
        settings.mtu = 1500
        setTunnelNetworkSettings(settings) { [weak self] error in
            if error == nil {
                self?.reflect()
                self?.watchIdle()
            }
            completionHandler(error)
        }
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        idleTimer?.cancel()
        completionHandler()
    }

    private func watchIdle() {
        lastPacket.withLock { $0 = Date() }
        let timer = DispatchSource.makeTimerSource(queue: .global())
        timer.schedule(deadline: .now() + 60, repeating: 60)
        timer.setEventHandler { [weak self] in
            guard let self, Date().timeIntervalSince(self.lastPacket.withLock { $0 }) > Self.idleLimit else { return }
            self.cancelTunnelWithError(nil)
        }
        timer.resume()
        idleTimer = timer
    }

    private func reflect() {
        packetFlow.readPackets { [weak self] packets, protocols in
            guard let self else { return }
            self.lastPacket.withLock { $0 = Date() }
            self.packetFlow.writePackets(packets.map(Self.swapAddresses), withProtocols: protocols)
            self.reflect()
        }
    }

    /// Đổi chỗ địa chỉ nguồn (byte 12–15) và đích (16–19) của IPv4.
    /// Tổng kiểm tra là phép cộng nên không đổi, khỏi phải tính lại.
    private static func swapAddresses(_ packet: Data) -> Data {
        var bytes = [UInt8](packet)
        guard bytes.count >= 20, bytes[0] >> 4 == 4 else { return packet }
        for offset in 12..<16 { bytes.swapAt(offset, offset + 4) }
        return Data(bytes)
    }
}
