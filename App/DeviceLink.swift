import Foundation
#if canImport(IDevice)
import IDevice
#endif

/// Kênh tới dịch vụ nhà phát triển của chính iPhone.
/// Vị trí giả chỉ tồn tại khi kênh còn mở, nên phải giữ đối tượng này suốt lúc giả lập.
/// Các hàm C chặn luồng, vì vậy mọi thao tác chạy trên một hàng đợi riêng.
final class DeviceLink: LocationLink, @unchecked Sendable {

    private let queue = DispatchQueue(label: "locaway.link")

    /// Hàm C có thể treo khi kênh chết âm thầm và không hủy được.
    /// Quá hạn thì báo lỗi ngay; nơi gọi phải bỏ đối tượng này, vì hàng đợi có thể vẫn kẹt.
    private func run<T>(timeout: Double, _ work: @escaping () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            let once = Once(continuation)
            queue.async { once.resume(Result { try work() }) }
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                once.resume(.failure(LinkError(message: String(localized: "Quá \(Int(timeout)) giây không có phản hồi"), kind: .noResponse)))
            }
        }
    }

    private final class Once<T>: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<T, Error>?

        init(_ continuation: CheckedContinuation<T, Error>) { self.continuation = continuation }

        func resume(_ result: Result<T, Error>) {
            lock.lock()
            let waiting = continuation
            continuation = nil
            lock.unlock()
            waiting?.resume(with: result)
        }
    }

#if canImport(IDevice)
    static let isAvailable = true

    private var adapter: OpaquePointer?
    private var handshake: OpaquePointer?
    private var server: OpaquePointer?
    private var simulator: OpaquePointer?

    static func check(_ step: String, kind: LinkError.Kind = .other, _ error: UnsafeMutablePointer<IdeviceFfiError>?) throws {
        guard let error else { return }
        defer { idevice_error_free(error) }
        let detail = error.pointee.message.map { String(cString: $0) } ?? String(localized: "không rõ")
        throw LinkError(message: String(localized: "\(step): \(detail) (mã \(error.pointee.code))"), kind: kind)
    }

    private static func openPairing(_ data: Data) throws -> OpaquePointer {
        var file: OpaquePointer?
        try data.withUnsafeBytes { raw in
            try check(String(localized: "Đọc tệp ghép đôi"), rp_pairing_file_from_bytes(
                raw.bindMemory(to: UInt8.self).baseAddress, UInt(raw.count), &file))
        }
        guard let file else { throw LinkError(message: String(localized: "Tệp ghép đôi rỗng")) }
        return file
    }

    static func validatePairing(_ data: Data) throws {
        rp_pairing_file_free(try openPairing(data))
    }

    /// Thử lần lượt và trả về đường đã kết nối được.
    func connect(pairing: Data, endpoints: [Endpoint], onPreparing: @escaping @Sendable () -> Void) async throws -> Endpoint {
        try await run(timeout: 90) { [self] in
            close()
            var lastError: Error = LinkError(message: String(localized: "Không tìm thấy cổng ghép đôi"))
            for endpoint in endpoints {
                do {
                    debugLog("thử tunnel \(endpoint.label)")
                    let updated = try attachTunnel(pairing: pairing, endpoint: endpoint)
                    if try !developerServiceAvailable() {
                        debugLog("thiếu dịch vụ nhà phát triển, gắn gói")
                        onPreparing()
                        var mountError: Error?
                        do { try mountDeveloperImage() } catch {
                            guard (error as? LinkError)?.kind == .mount else { throw error }
                            // Gói có thể đã nằm sẵn trong máy từ lần trước, nên xem dịch vụ có lên không rồi mới báo lỗi.
                            debugLog("gắn gói lỗi: \(error.localizedDescription)")
                            mountError = error
                        }
                        // Danh sách dịch vụ chỉ được gửi lúc bắt tay, nên phải mở tunnel mới để thấy dịch vụ vừa gắn.
                        // Dịch vụ có thể cần vài giây mới lên, nhất là với kiểu cryptex.
                        var isUp = false
                        for attempt in 1...(mountError == nil ? 8 : 1) {
                            close()
                            _ = try attachTunnel(pairing: updated, endpoint: endpoint)
                            isUp = try rsdHasDeveloperService()
                            if isUp { break }
                            debugLog("dịch vụ chưa lên, lần \(attempt)")
                            Thread.sleep(forTimeInterval: 1)
                        }
                        if !isUp {
                            throw mountError ?? LinkError(message: String(localized: "Đã gắn gói nhưng dịch vụ nhà phát triển không chạy"), kind: .serviceMissing)
                        }
                    }
                    debugLog("tunnel xong, mở dịch vụ nhà phát triển")
                    try Self.check(String(localized: "Mở dịch vụ nhà phát triển"), remote_server_connect_rsd(adapter, handshake, &server))
                    try Self.check(String(localized: "Mở kênh vị trí"), location_simulation_new(server, &simulator))
                    return endpoint
                } catch {
                    debugLog("\(endpoint.label) lỗi: \(error.localizedDescription)")
                    let tunnelOpened = adapter != nil || (error as? LinkError)?.tunnelOpened == true
                    lastError = error
                    close()
                    if tunnelOpened {
                        throw LinkError(message: error.localizedDescription, kind: (error as? LinkError)?.kind ?? .other, tunnelOpened: true)
                    }
                }
            }
            throw lastError
        }
    }

    private func attachTunnel(pairing: Data, endpoint: Endpoint) throws -> Data {
        let tunnel = try Self.openTunnel(pairing: pairing, endpoint: endpoint)
        adapter = tunnel.adapter
        handshake = tunnel.handshake
        // Thư viện có thể cập nhật thông tin ghép đôi ngay trong lúc kết nối.
        try PairingStore.save(tunnel.pairing)
        return tunnel.pairing
    }

    private func developerServiceAvailable() throws -> Bool {
        #if DEBUG
        // iOS 26.1 luôn có sẵn dịch vụ, nên cần cách ép để thử bước tải và gắn gói.
        if UserDefaults.standard.bool(forKey: "forcemount") { return false }
        #endif
        return try rsdHasDeveloperService()
    }

    private func rsdHasDeveloperService() throws -> Bool {
        var available = false
        try Self.check(String(localized: "Kiểm tra dịch vụ nhà phát triển"),
                       rsd_service_available(handshake, "com.apple.instruments.dtservicehub", &available))
        return available
    }

    /// Lần đầu cần mạng: Apple ký gói riêng cho từng máy, thư viện gửi mã chip của iPhone tới máy chủ của Apple.
    private func mountDeveloperImage() throws {
        let kind = DeveloperImage.kind
        guard DeveloperImage.exists(kind) else { throw DeveloperImage.missing }
        switch kind {
        case .classic: try mountClassicImage()
        case .cryptex: try installCryptexImage()
        }
        debugLog("đã gắn gói kiểu \(kind)")
    }

    private func installCryptexImage() throws {
        var assets: OpaquePointer?
        try Self.check(String(localized: "Đọc gói dịch vụ"), kind: .mount, cryptex1_assets_load(DeveloperImage.folder(.cryptex).path, &assets))
        defer { cryptex1_assets_free(assets) }
        try Self.check(String(localized: "Gắn gói dịch vụ nhà phát triển"), kind: .mount, cryptexd_install_ddi(adapter, handshake, assets, nil))
    }

    private func mountClassicImage() throws {
        let image = try DeveloperImage.read("image.dmg", .classic)
        let trustCache = try DeveloperImage.read("image.trustcache", .classic)
        let manifest = try DeveloperImage.read("BuildManifest.plist", .classic)
        let chipID = try readChipID()
        var mounter: OpaquePointer?
        try Self.check(String(localized: "Mở dịch vụ gắn gói"), image_mounter_connect_rsd(adapter, handshake, &mounter))
        defer { if let mounter { image_mounter_free(mounter) } }
        try image.withUnsafeBytes { image in
            try trustCache.withUnsafeBytes { trust in
                try manifest.withUnsafeBytes { manifest in
                    try Self.check(String(localized: "Gắn gói dịch vụ nhà phát triển"), kind: .mount, image_mounter_mount_personalized_rsd(
                        mounter, adapter, handshake,
                        image.bindMemory(to: UInt8.self).baseAddress, image.count,
                        trust.bindMemory(to: UInt8.self).baseAddress, trust.count,
                        manifest.bindMemory(to: UInt8.self).baseAddress, manifest.count,
                        nil, chipID))
                }
            }
        }
    }

    private func readChipID() throws -> UInt64 {
        var lockdown: OpaquePointer?
        try Self.check(String(localized: "Đọc thông tin máy"), lockdownd_connect_rsd(adapter, handshake, &lockdown))
        defer { if let lockdown { lockdownd_client_free(lockdown) } }
        var value: plist_t?
        try Self.check(String(localized: "Đọc mã chip"), lockdownd_get_value(lockdown, "UniqueChipID", nil, &value))
        defer { if let value { plist_free(value) } }
        var chipID: UInt64 = 0
        plist_get_uint_val(value, &chipID)
        guard chipID != 0 else { throw LinkError(message: String(localized: "Không đọc được mã chip"), tunnelOpened: true) }
        return chipID
    }

    private struct Tunnel {
        let adapter: OpaquePointer?
        let handshake: OpaquePointer?
        let pairing: Data
    }

    /// Kết quả chung giữa luồng kết nối và luồng chờ; bên nào tới sau thì tự dọn.
    private final class Attempt: @unchecked Sendable {
        let lock = NSLock()
        var result: Result<Tunnel, Error>?
        var abandoned = false
    }

    /// Thư viện chờ phản hồi không giới hạn, nên một cổng im lặng sẽ làm treo app.
    /// Không hủy được hàm C đang chạy, vì vậy chạy ở luồng riêng rồi bỏ qua nếu quá lâu.
    private static func openTunnel(pairing: Data, endpoint: Endpoint, timeout: Double = 8) throws -> Tunnel {
        let attempt = Attempt()
        let done = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            let result = Result { try createTunnel(pairing: pairing, endpoint: endpoint) }
            attempt.lock.lock()
            attempt.result = result
            let abandoned = attempt.abandoned
            attempt.lock.unlock()
            if abandoned, case .success(let tunnel) = result {
                rsd_handshake_free(tunnel.handshake)
                adapter_free(tunnel.adapter)
            }
            done.signal()
        }
        _ = done.wait(timeout: .now() + timeout)
        attempt.lock.lock()
        defer { attempt.lock.unlock() }
        guard let result = attempt.result else {
            attempt.abandoned = true
            throw LinkError(message: String(localized: "\(endpoint.label) không phản hồi"), kind: .channelClosed)
        }
        return try result.get()
    }

    private static func createTunnel(pairing: Data, endpoint: Endpoint) throws -> Tunnel {
        let file = try openPairing(pairing)
        defer { rp_pairing_file_free(file) }
        var adapter: OpaquePointer?
        var handshake: OpaquePointer?
        try endpoint.withSocketAddress { address, length in
            try check(String(localized: "Tạo tunnel (\(endpoint.label))"), kind: .tunnel, tunnel_create_rppairing(
                address, length, PairingHost.name, file, nil, nil, &adapter, &handshake))
        }
        var bytes: UnsafeMutablePointer<UInt8>?
        var count: UInt = 0
        try check(String(localized: "Lưu tệp ghép đôi"), rp_pairing_file_to_bytes(file, &bytes, &count))
        defer { if let bytes { idevice_data_free(bytes, count) } }
        let updated = bytes.map { Data(bytes: $0, count: Int(count)) } ?? pairing
        return Tunnel(adapter: adapter, handshake: handshake, pairing: updated)
    }

    func set(latitude: Double, longitude: Double, timeout: Double) async throws {
        try await run(timeout: timeout) { [self] in
            guard let simulator else { throw LinkError(message: String(localized: "Chưa kết nối")) }
            try Self.check(String(localized: "Đổi vị trí"), location_simulation_set(simulator, latitude, longitude))
        }
    }

    func clear() async throws {
        try await run(timeout: 10) { [self] in
            guard let simulator else { return }
            try Self.check(String(localized: "Khôi phục vị trí"), location_simulation_clear(simulator))
        }
    }

    /// Đóng ở nền, không chờ. Nếu hàng đợi đang kẹt thì việc đóng diễn ra khi nó thoát ra.
    func abandon() {
        queue.async { [self] in close() }
    }

    /// Giải phóng ngược thứ tự mở: kênh vị trí còn trỏ vào server, server còn trỏ vào tunnel.
    private func close() {
        if let simulator { location_simulation_free(simulator) }
        if let server { remote_server_free(server) }
        if let handshake { rsd_handshake_free(handshake) }
        if let adapter { adapter_free(adapter) }
        simulator = nil
        server = nil
        handshake = nil
        adapter = nil
    }

    deinit { close() }
#else
    static let isAvailable = false
    private static let missing = LinkError(message: String(localized: "Bản build này chưa có thư viện idevice"))

    static func validatePairing(_ data: Data) throws { throw missing }
    func connect(pairing: Data, endpoints: [Endpoint], onPreparing: @escaping @Sendable () -> Void) async throws -> Endpoint { throw Self.missing }
    func set(latitude: Double, longitude: Double, timeout: Double) async throws { throw Self.missing }
    func clear() async throws {}
    func abandon() {}
#endif
}
