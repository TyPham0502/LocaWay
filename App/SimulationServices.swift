import Foundation

protocol LocationLink: AnyObject, Sendable {
    func connect(pairing: Data, endpoints: [Endpoint], onPreparing: @escaping @Sendable () -> Void) async throws -> Endpoint
    func set(latitude: Double, longitude: Double, timeout: Double) async throws
    /// Trả iPhone về vị trí thật nhưng vẫn giữ kênh.
    func clear() async throws
    func abandon()
}

@MainActor
protocol VPNControl: AnyObject {
    /// Người dùng đã cho phép VPN này và không chọn VPN khác, nên bật lên không hỏi gì và không giành chỗ của ai.
    func canStartQuietly() async -> Bool
    func start() async throws
    func stop()
}

@MainActor
protocol AlertSending: AnyObject {
    func requestPermission() async
    func lost()
    func recovered()
    func gaveUp()
    func renewWatchdog()
    func cancelWatchdog()
}

extension LocationLink {
    func set(latitude: Double, longitude: Double) async throws { try await set(latitude: latitude, longitude: longitude, timeout: 10) }
}

/// Những thứ chạm tới hệ thống, tách ra để test được các tình huống rớt mạng mà không cần iPhone thật.
@MainActor
struct SimulationServices {
    var makeLink: () -> LocationLink
    var vpn: VPNControl
    var alerts: AlertSending
    /// Nhận khóa mới do máy tính vừa chép vào; trả về true khi có.
    var receiveKey: () -> Bool
    var hasPairing: () -> Bool
    var developerModeIsOff: () -> Bool
    var downloadImage: () async throws -> Void
    var loadPairing: () throws -> Data
    var advertisedPorts: () async -> [UInt16]
    var openEndpoints: ([UInt16]) async -> [Endpoint]
    var scanPorts: () async -> [UInt16]
    /// Đổi khi iPhone có thêm hoặc mất Wi-Fi, 4G/5G.
    var networkChanges: () -> Int
    /// iOS đang cho mở kết nối mới, tức là không phải chỉ có 4G/5G.
    var canOpenChannel: () -> Bool
    var now: () -> Date
    var sleep: (Double) async throws -> Void

    static var current: SimulationServices {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "demo") { return demo }
        #endif
        return live
    }

    static var live: SimulationServices {
        SimulationServices(
            makeLink: { DeviceLink() },
            vpn: LoopbackVPN(),
            alerts: Alerts(),
            receiveKey: { PairingStore.takeFromComputer() },
            hasPairing: {
                PairingStore.updateMarker()
                return PairingStore.exists
            },
            developerModeIsOff: { DeveloperMode.isOn == false },
            downloadImage: { try await ImageDownloader.shared.run() },
            loadPairing: { try PairingStore.load() },
            advertisedPorts: { await PortFinder().find() },
            openEndpoints: { await PortScanner.openEndpoints(ports: $0) },
            scanPorts: { await PortScanner.openPorts() },
            networkChanges: { NetworkWatcher.shared.changes },
            canOpenChannel: { NetworkWatcher.shared.hasWiFi == true || NetworkWatcher.shared.hasCellular == false },
            now: { Date() },
            sleep: { try await Task.sleep(for: .seconds($0)) })
    }
}
