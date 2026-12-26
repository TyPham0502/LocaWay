import Foundation

/// iOS đổi cổng ghép đôi theo thời gian nên phải dò qua Bonjour.
/// Kết quả có thể lẫn thiết bị khác cùng Wi-Fi; điều đó vô hại vì app chỉ thử các cổng này trên địa chỉ của chính máy.
@MainActor
final class PortFinder: NSObject, NetServiceBrowserDelegate, NetServiceDelegate {
    private let browser = NetServiceBrowser()
    private var services: [NetService] = []
    private var ports: [UInt16] = []

    func find(seconds: Double = 3) async -> [UInt16] {
        browser.delegate = self
        browser.searchForServices(ofType: "_remotepairing._tcp.", inDomain: "local.")
        try? await Task.sleep(for: .seconds(seconds))
        browser.stop()
        services.forEach { $0.stop() }
        return ports
    }

    // Bonjour gọi lại trên run loop chính, nơi browser được khởi động.
    nonisolated func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        MainActor.assumeIsolated {
            services.append(service)
            service.delegate = self
            service.resolve(withTimeout: 3)
        }
    }

    nonisolated func netServiceDidResolveAddress(_ sender: NetService) {
        MainActor.assumeIsolated {
            guard let port = UInt16(exactly: sender.port), port > 0, !ports.contains(port) else { return }
            ports.append(port)
        }
    }
}
