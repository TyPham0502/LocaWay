#if DEBUG
import Foundation

/// Chế độ xem thử giao diện trên Simulator: mở app với "-demo YES".
/// Mọi lệnh đều báo thành công nhưng không đổi vị trí thật, vì Simulator không có dịch vụ ghép đôi.
/// Thêm "-demofail" để xem tình huống xấu: "noresponse" (iPhone không phản hồi), "refused" (khóa ghép đôi bị từ chối), "wait" (chờ iOS mở kênh),
/// "drop" (dùng cùng "-dropafter giây": rớt rồi 30 giây sau mới nối lại được).
extension SimulationServices {
    static var demo: SimulationServices {
        var services = live
        services.makeLink = { DemoLink() }
        services.vpn = DemoVPN()
        services.receiveKey = { false }
        services.hasPairing = { true }
        services.developerModeIsOff = { false }
        services.downloadImage = {}
        services.loadPairing = { Data() }
        services.advertisedPorts = { [1] }
        let waiting = DemoLink.failure == "wait"
        services.openEndpoints = { waiting ? [] : $0.map { Endpoint(host: LoopbackAddress.peer, port: $0) } }
        return services
    }
}

private final class DemoLink: LocationLink, @unchecked Sendable {
    static let failure = UserDefaults.standard.string(forKey: "demofail")
    private static var blockedUntil = Date.distantPast
    private var closed = false

    func connect(pairing: Data, endpoints: [Endpoint], onPreparing: @escaping @Sendable () -> Void) async throws -> Endpoint {
        if Self.failure == "noresponse" { throw LinkError(message: "Hết giờ chờ khi mở tunnel (xem thử)", kind: .noResponse) }
        if Self.failure == "refused" || Date() < Self.blockedUntil { throw LinkError(message: "Bị từ chối (xem thử)", kind: .tunnel) }
        return endpoints[0]
    }
    func set(latitude: Double, longitude: Double, timeout: Double) async throws {
        if closed { throw LinkError(message: "Kênh đã đóng (xem thử)", kind: .channelClosed) }
    }
    func clear() async throws {}
    func abandon() {
        if Self.failure == "drop", !closed, Self.blockedUntil == .distantPast { Self.blockedUntil = Date().addingTimeInterval(30) }
        closed = true
    }
}

private final class DemoVPN: VPNControl {
    func canStartQuietly() async -> Bool { true }
    func start() async throws {}
    func stop() {}
}
#endif
