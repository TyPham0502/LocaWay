import Foundation
import Network

/// Một đường vào dịch vụ ghép đôi: địa chỉ của chính iPhone và cổng.
struct Endpoint: Hashable {
    let host: String
    let port: UInt16

    var label: String { "\(host):\(port)" }

    func withSocketAddress<T>(_ body: (UnsafePointer<sockaddr>, socklen_t) throws -> T) throws -> T {
        var hints = addrinfo()
        hints.ai_flags = AI_NUMERICHOST
        hints.ai_socktype = SOCK_STREAM
        var info: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, String(port), &hints, &info) == 0, let target = info?.pointee, let address = target.ai_addr else {
            throw LinkError(message: String(localized: "Địa chỉ không hợp lệ"))
        }
        defer { freeaddrinfo(info) }
        return try body(address, target.ai_addrlen)
    }
}

/// Tìm cổng ghép đôi đang mở.
/// Khi chỉ có mạng di động, iOS từ chối kết nối qua VPN dù dịch vụ vẫn chạy (đo trên iOS 26.1),
/// nên không thấy đường nào mở là chuyện bình thường, không phải lỗi.
enum PortScanner {
    /// iOS chọn cổng ghép đôi ngẫu nhiên trong dải cổng động, đổi sau mỗi lần khởi động máy.
    private static let range = 49152...65535
    /// iOS giới hạn 256 tệp mở cho mỗi app, nên quét từng nhóm nhỏ.
    private static let batchSize = 100

    /// Các cổng đang mở qua VPN nội bộ. Phải đi qua VPN vì iOS cắt mọi kết nối ghép đôi đến từ địa chỉ của chính máy.
    static func openEndpoints(ports: [UInt16]) async -> [Endpoint] {
        await Task.detached(priority: .userInitiated) {
            let all = ports.map { Endpoint(host: LoopbackAddress.peer, port: $0) }
            return stride(from: 0, to: all.count, by: batchSize).flatMap { start in
                probe(Array(all[start..<min(start + batchSize, all.count)]), wait: 0.8)
            }
        }.value
    }

    /// Địa chỉ của chính iPhone này.
    private static let thisDevice = "\(IPv4Address.loopback)"

    /// Quét trên 127.0.0.1 vì cổng đóng trả lời ngay, không phụ thuộc mạng hay VPN.
    static func openPorts() async -> [UInt16] {
        await Task.detached(priority: .userInitiated) {
            var open: [UInt16] = []
            let deadline = Date().addingTimeInterval(8)
            for start in stride(from: range.lowerBound, through: range.upperBound, by: batchSize) {
                guard Date() < deadline else { break }
                let batch = (start...min(start + batchSize - 1, range.upperBound)).map { Endpoint(host: thisDevice, port: UInt16($0)) }
                open += probe(batch, wait: 0.2).map(\.port)
            }
            return open
        }.value
    }

    private static func probe(_ endpoints: [Endpoint], wait: TimeInterval) -> [Endpoint] {
        var pending: [(endpoint: Endpoint, fd: Int32)] = []
        var open: [Endpoint] = []
        for endpoint in endpoints {
            let started: (fd: Int32, code: Int32)? = try? endpoint.withSocketAddress { address, length in
                let fd = socket(Int32(address.pointee.sa_family), SOCK_STREAM, 0)
                guard fd >= 0 else { return (fd, errno) }
                _ = fcntl(fd, F_SETFL, O_NONBLOCK)
                return (fd, connect(fd, address, length) == 0 ? 0 : errno)
            }
            guard let started, started.fd >= 0 else { continue }
            if started.code == EINPROGRESS {
                pending.append((endpoint, started.fd))
            } else {
                if started.code == 0 { open.append(endpoint) }
                close(started.fd)
            }
        }

        let deadline = Date().addingTimeInterval(wait)
        while !pending.isEmpty {
            let remaining = Int32(deadline.timeIntervalSinceNow * 1000)
            guard remaining > 0 else { break }
            var polls = pending.map { pollfd(fd: $0.fd, events: Int16(POLLOUT), revents: 0) }
            guard poll(&polls, nfds_t(polls.count), remaining) > 0 else { break }
            var waiting: [(endpoint: Endpoint, fd: Int32)] = []
            for (item, result) in zip(pending, polls) {
                guard result.revents != 0 else { waiting.append(item); continue }
                var code: Int32 = 0
                var size = socklen_t(MemoryLayout<Int32>.size)
                getsockopt(item.fd, SOL_SOCKET, SO_ERROR, &code, &size)
                if code == 0 { open.append(item.endpoint) }
                close(item.fd)
            }
            pending = waiting
        }
        pending.forEach { close($0.fd) }
        return open
    }
}
