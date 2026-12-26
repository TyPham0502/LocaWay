import CryptoKit
import Foundation

/// Mở cổng chỉ nghe trong máy để app WireGuard nối tới, rồi trả từng gói về qua WireGuardPeer.
final class LoopbackServer: @unchecked Sendable {
    /// Khác cổng 51820 mà các app cùng loại hay dùng, để không giành chỗ của nhau.
    static let port: UInt16 = 51877

    private let queue = DispatchQueue(label: "locaway.loopback")
    private let peer: WireGuardPeer
    private var source: DispatchSourceRead?

    init(key: Curve25519.KeyAgreement.PrivateKey, remote: Curve25519.KeyAgreement.PublicKey) {
        peer = WireGuardPeer(key: key, remote: remote)
    }

    /// `fresh`: đóng cổng cũ rồi mở lại, vì iOS có thể đã hủy cổng lúc app bị treo mà không báo.
    func start(fresh: Bool = false) throws {
        try queue.sync {
            if fresh { close() }
            guard source == nil else { return }
            let socket = try Self.open()
            let source = DispatchSource.makeReadSource(fileDescriptor: socket, queue: queue)
            source.setEventHandler { [weak self] in self?.drain(socket) }
            source.setCancelHandler { _ = sys_close(socket) }
            source.resume()
            self.source = source
        }
    }

    func stop() { queue.sync { close() } }

    private func close() {
        source?.cancel()
        source = nil
    }

    private func drain(_ socket: Int32) {
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            var sender = sockaddr_in()
            var length = socklen_t(MemoryLayout<sockaddr_in>.size)
            let count = withUnsafeMutablePointer(to: &sender) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { recvfrom(socket, &buffer, buffer.count, 0, $0, &length) }
            }
            guard count > 0 else {
                // Hết gói thì chờ lượt sau; lỗi khác là cổng đã hỏng, lần start sau sẽ mở lại.
                if count < 0, ![EAGAIN, EINTR].contains(errno) { close() }
                return
            }
            for answer in peer.receive(Array(buffer[..<count])) {
                _ = withUnsafePointer(to: &sender) {
                    $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { sendto(socket, answer, answer.count, 0, $0, length) }
                }
            }
        }
    }

    private static func open() throws -> Int32 {
        let socket = udpSocket()
        guard socket >= 0 else { throw failure() }
        var on: Int32 = 1
        setsockopt(socket, SOL_SOCKET, SO_REUSEADDR, &on, socklen_t(MemoryLayout<Int32>.size))
        var address = ipv4("127.0.0.1", port: port)
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(socket, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        guard bound == 0 else {
            let error = failure()
            _ = sys_close(socket)
            throw error
        }
        return socket
    }

    private static func failure() -> Error { NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }

    // MARK: Kiểm tra

    /// Gửi một gói tới `peer` rồi xem nó có quay lại chính cổng này không. Đúng với mọi VPN trả gói về máy, không riêng WireGuard.
    static func reflects(host: String = LoopbackAddress.peer, wait: Double) -> Bool {
        let socket = udpSocket()
        guard socket >= 0 else { return false }
        defer { _ = sys_close(socket) }
        var own = ipv4("0.0.0.0", port: 0)
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let ready = withUnsafeMutablePointer(to: &own) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(socket, $0, length) == 0 && getsockname(socket, $0, &length) == 0 }
        }
        guard ready else { return false }
        var target = ipv4(host, port: UInt16(bigEndian: own.sin_port))
        let mark = (0..<16).map { _ in UInt8.random(in: 0...255) }
        let sent = withUnsafePointer(to: &target) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { sendto(socket, mark, mark.count, 0, $0, length) }
        }
        guard sent == mark.count else { return false }
        var item = pollfd(fd: socket, events: Int16(POLLIN), revents: 0)
        guard poll(&item, 1, Int32(wait * 1000)) > 0 else { return false }
        var answer = [UInt8](repeating: 0, count: 64)
        let count = recv(socket, &answer, answer.count, 0)
        return count == mark.count && Array(answer[..<count]) == mark
    }

    /// WireGuard đang bật với đúng cấu hình của LocaWay hay không.
    static func hasTunnel() -> Bool {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return false }
        defer { freeifaddrs(list) }
        let wanted = ipv4(LoopbackAddress.device, port: 0).sin_addr.s_addr
        var next = list
        while let item = next {
            next = item.pointee.ifa_next
            guard let address = item.pointee.ifa_addr, address.pointee.sa_family == sa_family_t(AF_INET) else { continue }
            if address.withMemoryRebound(to: sockaddr_in.self, capacity: 1, { $0.pointee.sin_addr.s_addr }) == wanted { return true }
        }
        return false
    }

    private static func udpSocket() -> Int32 {
        #if canImport(Darwin)
        let descriptor = socket(AF_INET, SOCK_DGRAM, 0)
        #else
        let descriptor = socket(AF_INET, Int32(SOCK_DGRAM.rawValue), 0)
        #endif
        if descriptor >= 0 { _ = fcntl(descriptor, F_SETFL, O_NONBLOCK) }
        return descriptor
    }

    private static func ipv4(_ host: String, port: UInt16) -> sockaddr_in {
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        inet_pton(AF_INET, host, &address.sin_addr)
        return address
    }
}

/// `close` trong lớp trên trùng tên với hàm của hệ thống.
private func sys_close(_ descriptor: Int32) -> Int32 { close(descriptor) }
