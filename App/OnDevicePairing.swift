#if canImport(IDevice)
import IDevice
#endif
import Foundation
import Network
import UIKit

/// Ghép đôi ngay trên iPhone, từ iOS 27: app tự rao tên mình như một máy tính, người dùng chọn tên đó trong Cài đặt
/// là xong. Dùng kiểu không cần mã, như StikDebug đang làm trên iOS 27; app chỉ nhận kết nối từ chính iPhone này.
@MainActor
final class OnDevicePairing: ObservableObject {
    enum State: Equatable { case idle, waiting, confirming, done, failed(String) }

    @Published private(set) var state: State = .idle {
        didSet { debugLog("ghép đôi: \(state)") }
    }
    private var session: PairingSession?
    private var advertiser: Advertiser?
    /// Tên LocaWay đã hiện trên mạng nội bộ để Cài đặt thấy chưa; nil khi còn đang kiểm tra.
    @Published private(set) var isVisible: Bool?
    private var backgroundTask = UIBackgroundTaskIdentifier.invalid

    var isRunning: Bool {
        switch state {
        case .waiting, .confirming: return true
        default: return false
        }
    }

    /// Chờ tới khi ghép xong, lỗi, hết giờ hoặc bị dừng.
    func run() async {
        guard !isRunning else { return }
        state = .waiting
        isVisible = nil
        backgroundTask = UIApplication.shared.beginBackgroundTask()
        do {
            let session = try PairingSession()
            self.session = session
            let advertiser = Advertiser(session) { [weak self] in self?.isVisible = $0 }
            advertiser.start()
            self.advertiser = advertiser
            let file = try await session.accept { [weak self] in
                Task { @MainActor in
                    guard let self, self.isRunning else { return }
                    self.state = .confirming
                }
            }
            try PairingStore.save(file)
            finish(.done)
            Alerts.paired()
        } catch is CancellationError {
            finish(.idle)
        } catch {
            debugLog("ghép đôi trên máy lỗi: \(error.localizedDescription)")
            finish(.failed(error.localizedDescription))
            if UIApplication.shared.applicationState != .active { Alerts.pairingFailed() }
        }
    }

    func stop() { session?.cancel() }

    /// Gọi khi người dùng quay lại app. Tên đã hiện hoặc đang ghép dở thì không đụng tới.
    func retryAdvertising() {
        if state == .waiting { advertiser?.retryNow() }
    }

    private func finish(_ result: State) {
        advertiser?.stop()
        advertiser = nil
        isVisible = nil
        session = nil
        state = result
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }
}

/// Phát tên LocaWay ra mạng nội bộ rồi tự dò lại đúng tên đó, như cách app Cài đặt tìm.
/// Tên phát lúc iPhone còn đang hỏi quyền mạng thì có thể không hiện ra, nên chưa thấy là phát lại.
@MainActor
private final class Advertiser: NSObject, NetServiceDelegate {
    private static let type = "_remotepairing-pairable-host._tcp"
    private let service: NetService
    private let browser = NWBrowser(for: .bonjour(type: Advertiser.type, domain: nil), using: .tcp)
    private let onChange: (Bool) -> Void
    private var isVisible = false
    private var retry: Task<Void, Never>?

    init(_ session: PairingSession, onChange: @escaping (Bool) -> Void) {
        self.onChange = onChange
        service = NetService(domain: "local.", type: Self.type + ".", name: session.serviceName, port: Int32(session.port))
        super.init()
        service.setTXTRecord(NetService.data(fromTXTRecord: session.records))
        service.delegate = self
    }

    func start() {
        let name = service.name
        browser.stateUpdateHandler = { state in
            // Người dùng từ chối quyền mạng nội bộ thì trạng thái là waiting kèm lỗi.
            switch state {
            case .waiting(let error), .failed(let error): debugLog("ghép đôi: dò mạng nội bộ lỗi \(error)")
            default: break
            }
        }
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            let found = results.contains {
                guard case .service(let other, _, _, _) = $0.endpoint else { return false }
                return other == name
            }
            MainActor.assumeIsolated { self?.update(found) }
        }
        browser.start(queue: .main)
        service.publish()
        retry = Task { [weak self] in
            // Giãn dần, để nếu chỉ việc tự dò bị lỗi thì tên trong Cài đặt không chớp tắt liên tục.
            var delay = 6.0
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(delay))
                delay = min(delay * 2, 60)
                guard let self, !Task.isCancelled else { return }
                if self.isVisible { continue }
                debugLog("ghép đôi: chưa thấy tên trên mạng nội bộ, phát lại")
                self.onChange(false)
                self.service.stop()
                self.service.publish()
            }
        }
    }

    func retryNow() {
        guard !isVisible else { return }
        debugLog("ghép đôi: quay lại app, phát lại tên")
        service.stop()
        service.publish()
    }

    func stop() {
        retry?.cancel()
        browser.cancel()
        service.stop()
    }

    private func update(_ found: Bool) {
        guard found != isVisible else { return }
        isVisible = found
        debugLog("ghép đôi: tên trên mạng nội bộ \(found ? "đã hiện" : "đã mất")")
        if found { onChange(true) }
    }

    nonisolated func netService(_ sender: NetService, didNotPublish errorDict: [String: NSNumber]) {
        debugLog("ghép đôi: không phát được tên, lỗi \(errorDict[NetService.errorCode]?.intValue ?? 0)")
    }
}

/// Phần chạm tới socket và thư viện. Mỗi lần ghép đôi dùng một phiên mới với khóa mới.
final class PairingSession: @unchecked Sendable {
    let serviceName: String
    let records: [String: Data]
    let port: UInt16

    private let listener: Int32
    private let lock = NSLock()
    private var cancelled = false
    private var client: Int32 = -1
    private var confirming = false
    private var expired = false
    private static let limit: TimeInterval = 10 * 60
    private static let confirmLimit: TimeInterval = 2 * 60

    #if canImport(IDevice)
    private let host: OpaquePointer

    init() throws {
        var handle: OpaquePointer?
        var name: UnsafeMutablePointer<CChar>?
        var bytes: UnsafeMutablePointer<UInt8>?
        var count: UInt = 0
        try DeviceLink.check(String(localized: "Chuẩn bị ghép đôi"), pairable_host_prepare(PairingHost.name, nil, true, &handle, &name, &bytes, &count, nil))
        defer {
            if let name { idevice_string_free(name) }
            if let bytes { idevice_data_free(bytes, count) }
        }
        guard let handle, let name, let bytes else { throw LinkError(message: String(localized: "Không mở được kênh ghép đôi")) }
        do {
            let list = try PropertyListSerialization.propertyList(from: Data(bytes: bytes, count: Int(count)), format: nil) as? [String: Any] ?? [:]
            records = list.compactMapValues { $0 as? Data ?? ($0 as? String).map { Data($0.utf8) } }
            (listener, port) = try Self.listen()
        } catch {
            pairable_host_free(handle)
            throw error
        }
        host = handle
        serviceName = String(cString: name)
    }

    deinit {
        close(listener)
        pairable_host_free(host)
    }

    func accept(onConfirming: @escaping @Sendable () -> Void) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async { [self] in
                continuation.resume(with: Result { try pair(onConfirming: onConfirming) })
            }
        }
    }

    /// iPhone có thể mở rồi đóng một kết nối thăm dò, nên lỗi trước bước xác nhận thì chờ kết nối tiếp theo.
    private func pair(onConfirming: @escaping @Sendable () -> Void) throws -> Data {
        let deadline = Date().addingTimeInterval(Self.limit)
        while true {
            let socket = try waitForThisPhone(until: deadline)
            do {
                return try pair(over: socket, onConfirming: onConfirming)
            } catch let error as LinkError where !lock.withLock({ confirming || cancelled }) {
                debugLog("kết nối ghép đôi đóng trước bước xác nhận: \(error.localizedDescription)")
            }
        }
    }

    /// Người dùng bỏ dở lúc xác nhận trong Cài đặt thì cắt kết nối, nếu không lệnh của thư viện chờ mãi.
    private func confirmingStarted() {
        lock.withLock { confirming = true }
        DispatchQueue.global().asyncAfter(deadline: .now() + Self.confirmLimit) { [weak self] in
            guard let self else { return }
            lock.withLock {
                guard self.client >= 0, !self.cancelled else { return }
                self.expired = true
                shutdown(self.client, SHUT_RDWR)
            }
        }
    }

    private func pair(over socket: Int32, onConfirming: @escaping @Sendable () -> Void) throws -> Data {
        defer {
            lock.withLock { client = -1 }
            close(socket)
        }
        let box = Unmanaged.passRetained(CallBox { [weak self] in
            self?.confirmingStarted()
            onConfirming()
        })
        defer { box.release() }
        var file: OpaquePointer?
        do {
            try DeviceLink.check(String(localized: "Ghép đôi"), pairable_host_accept_fd(host, socket, { _, context in
                guard let context else { return }
                Unmanaged<CallBox>.fromOpaque(context).takeUnretainedValue().call()
            }, box.toOpaque(), nil, &file))
        } catch {
            if isCancelled { throw CancellationError() }
            if lock.withLock({ expired }) { throw LinkError(message: String(localized: "Ghép đôi quá lâu nên đã dừng.")) }
            throw error
        }
        guard let file else { throw LinkError(message: String(localized: "Tệp ghép đôi rỗng")) }
        defer { rp_pairing_file_free(file) }
        var bytes: UnsafeMutablePointer<UInt8>?
        var count: UInt = 0
        try DeviceLink.check(String(localized: "Lưu tệp ghép đôi"), rp_pairing_file_to_bytes(file, &bytes, &count))
        guard let bytes else { throw LinkError(message: String(localized: "Tệp ghép đôi rỗng")) }
        defer { idevice_data_free(bytes, count) }
        return Data(bytes: bytes, count: Int(count))
    }
    #else
    init() throws { throw LinkError(message: String(localized: "Không mở được kênh ghép đôi")) }
    func accept(onConfirming: @escaping @Sendable () -> Void) async throws -> Data { throw CancellationError() }
    #endif

    func cancel() {
        lock.withLock {
            cancelled = true
            // Đang ghép dở thì cắt kết nối để lệnh của thư viện thoát ra.
            if client >= 0 { shutdown(client, SHUT_RDWR) }
        }
    }

    private var isCancelled: Bool { lock.withLock { cancelled } }

    /// Máy khác cùng Wi-Fi cũng thấy tên LocaWay, nên chỉ nhận kết nối đến từ chính iPhone này.
    private func waitForThisPhone(until deadline: Date) throws -> Int32 {
        while Date() < deadline {
            if isCancelled { throw CancellationError() }
            var poller = pollfd(fd: listener, events: Int16(POLLIN), revents: 0)
            guard poll(&poller, 1, 500) > 0 else { continue }
            var address = sockaddr_storage()
            var length = socklen_t(MemoryLayout<sockaddr_storage>.size)
            let socket = withUnsafeMutablePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.accept(listener, $0, &length) }
            }
            guard socket >= 0 else { continue }
            var on: Int32 = 1
            setsockopt(socket, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
            guard LocalAddress.isThisDevice(address) else {
                debugLog("bỏ kết nối ghép đôi từ máy khác")
                close(socket)
                continue
            }
            let stopped = lock.withLock { () -> Bool in
                if !cancelled { client = socket }
                return cancelled
            }
            if stopped {
                close(socket)
                throw CancellationError()
            }
            debugLog("ghép đôi: Cài đặt đã kết nối tới app")
            return socket
        }
        throw LinkError(message: String(localized: "Hết giờ chờ ghép đôi"))
    }

    /// Một socket nhận cả IPv4 và IPv6, cổng do hệ thống chọn.
    private static func listen() throws -> (Int32, UInt16) {
        let failure = LinkError(message: String(localized: "Không mở được kênh ghép đôi"))
        let socket = Darwin.socket(AF_INET6, SOCK_STREAM, 0)
        guard socket >= 0 else { throw failure }
        var off: Int32 = 0
        setsockopt(socket, IPPROTO_IPV6, IPV6_V6ONLY, &off, socklen_t(MemoryLayout<Int32>.size))
        var address = sockaddr_in6()
        address.sin6_len = UInt8(MemoryLayout<sockaddr_in6>.size)
        address.sin6_family = sa_family_t(AF_INET6)
        address.sin6_addr = in6addr_any
        var length = socklen_t(MemoryLayout<sockaddr_in6>.size)
        let ok = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(socket, $0, length) == 0 && Darwin.listen(socket, 4) == 0 && getsockname(socket, $0, &length) == 0
            }
        }
        guard ok else {
            close(socket)
            throw failure
        }
        return (socket, UInt16(bigEndian: address.sin6_port))
    }
}

private final class CallBox {
    let call: @Sendable () -> Void
    init(_ call: @escaping @Sendable () -> Void) { self.call = call }
}

enum DeveloperMode {
    /// Trả về nil khi không đọc được, để không báo nhầm.
    static var isOn: Bool? {
        #if DEBUG
        // Xem thử trang hướng dẫn lúc đang tắt: mở app với "-guidedevmode off".
        if UserDefaults.standard.string(forKey: "guidedevmode") == "off" { return false }
        #endif
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("security.mac.amfi.developer_mode_status", &value, &size, nil, 0) == 0 else { return nil }
        return value != 0
    }
}

enum LocalAddress {
    /// Địa chỉ gửi có thuộc một cổng mạng của chính máy này không.
    static func isThisDevice(_ peer: sockaddr_storage) -> Bool {
        guard let peer = bytes(of: peer) else { return false }
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return false }
        defer { freeifaddrs(list) }
        return sequence(first: list, next: { $0?.pointee.ifa_next }).contains { entry in
            guard let address = entry?.pointee.ifa_addr, [AF_INET, AF_INET6].contains(Int32(address.pointee.sa_family)) else { return false }
            var storage = sockaddr_storage()
            memcpy(&storage, address, Int(address.pointee.sa_len))
            return bytes(of: storage) == peer
        }
    }

    /// 16 byte địa chỉ; IPv4 được đưa về dạng ::ffff:a.b.c.d để so sánh chung.
    private static func bytes(of address: sockaddr_storage) -> [UInt8]? {
        var address = address
        return withUnsafePointer(to: &address) { pointer -> [UInt8]? in
            switch Int32(pointer.pointee.ss_family) {
            case AF_INET:
                let v4 = pointer.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
                return [UInt8](repeating: 0, count: 10) + [0xff, 0xff] + withUnsafeBytes(of: v4) { Array($0) }
            case AF_INET6:
                let v6 = pointer.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { $0.pointee.sin6_addr }
                var result = withUnsafeBytes(of: v6) { Array($0) }
                // Hệ thống có thể nhét số cổng mạng vào byte 2 và 3 của địa chỉ fe80.
                if result[0] == 0xfe, result[1] & 0xc0 == 0x80 { result[2] = 0; result[3] = 0 }
                return result
            default: return nil
            }
        }
    }
}
