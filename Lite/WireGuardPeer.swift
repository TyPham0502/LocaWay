import CryptoKit
import Foundation

/// Đầu bên kia của app WireGuard, viết theo tài liệu giao thức tại wireguard.com/protocol.
/// WireGuard không tự trả gói tin về máy được, nên app đóng vai máy chủ ngay trên iPhone và gửi trả từng gói.
/// Lớp này chỉ tính toán, không mở kết nối; không an toàn khi gọi từ nhiều luồng.
final class WireGuardPeer {
    typealias PrivateKey = Curve25519.KeyAgreement.PrivateKey
    typealias PublicKey = Curve25519.KeyAgreement.PublicKey

    private struct Session {
        let sendKey: [UInt8]
        let receiveKey: [UInt8]
        let remoteIndex: UInt32
        var counter: UInt64 = 0
    }

    private struct Pending {
        let ephemeral: PrivateKey
        let chain: [UInt8]
        let hash: [UInt8]
        let sentAt: Date
    }

    private struct Invalid: Error {}

    private let key: PrivateKey
    private let remote: PublicKey
    private var sessions: [UInt32: Session] = [:]
    /// Phiên cũ còn dùng trong lúc đổi khóa, nên chỉ bỏ khi đã có vài phiên mới hơn.
    private var recent: [UInt32] = []
    private var pending: [UInt32: Pending] = [:]

    private static let protocolHash = Blake2s.hash(Array("Noise_IKpsk2_25519_ChaChaPoly_BLAKE2s".utf8))
    private static let startHash = Blake2s.hash(protocolHash + Array("WireGuard v1 zx2c4 Jason@zx2c4.com".utf8))
    private static let macLabel = Array("mac1----".utf8)

    init(key: PrivateKey, remote: PublicKey) {
        self.key = key
        self.remote = remote
    }

    /// Nhận một gói UDP từ WireGuard, trả về các gói phải gửi lại.
    func receive(_ packet: [UInt8], now: Date = Date()) -> [[UInt8]] {
        do {
            switch (packet.first, packet.count) {
            case (1, 148): return [try answer(packet)]
            case (2, 92): return [try finish(packet)]
            case (4, 32...): return try reflect(packet, now: now)
            default: return []
            }
        } catch {
            return []
        }
    }

    // MARK: Bắt tay

    /// WireGuard mở phiên trước, đây là trường hợp thường gặp.
    private func answer(_ packet: [UInt8]) throws -> [UInt8] {
        guard Array(packet[116..<132]) == Self.mac(packet[..<116], to: key.publicKey) else { throw Invalid() }
        let remoteIndex = Self.number(packet[4..<8])
        let theirs = try PublicKey(rawRepresentation: Data(packet[8..<40]))
        var hash = Blake2s.hash(Self.startHash + key.publicKey.bytes)
        var chain = Blake2s.keys(1, chain: Self.protocolHash, input: theirs.bytes)[0]
        hash = Blake2s.hash(hash + theirs.bytes)

        var derived = Blake2s.keys(2, chain: chain, input: try key.shared(with: theirs))
        guard try Self.open(packet[40..<88], key: derived[1], hash: hash) == remote.bytes else { throw Invalid() }
        hash = Blake2s.hash(hash + packet[40..<88])
        derived = Blake2s.keys(2, chain: derived[0], input: try key.shared(with: remote))
        _ = try Self.open(packet[88..<116], key: derived[1], hash: hash)
        hash = Blake2s.hash(hash + packet[88..<116])

        let ephemeral = PrivateKey()
        let ours = ephemeral.publicKey.bytes
        chain = Blake2s.keys(1, chain: derived[0], input: ours)[0]
        hash = Blake2s.hash(hash + ours)
        chain = Blake2s.keys(1, chain: chain, input: try ephemeral.shared(with: theirs))[0]
        chain = Blake2s.keys(1, chain: chain, input: try ephemeral.shared(with: remote))[0]
        derived = Blake2s.keys(3, chain: chain, input: [UInt8](repeating: 0, count: 32))
        hash = Blake2s.hash(hash + derived[1])
        let proof = try Self.seal([], key: derived[2], hash: hash)

        let index = UInt32.random(in: 1...UInt32.max)
        let keys = Blake2s.keys(2, chain: derived[0], input: [])
        remember(Session(sendKey: keys[1], receiveKey: keys[0], remoteIndex: remoteIndex), at: index)
        let body = [2, 0, 0, 0] + Self.bytes(index) + Self.bytes(remoteIndex) + ours + proof
        return body + Self.mac(body[...], to: remote) + [UInt8](repeating: 0, count: 16)
    }

    /// Mở phiên từ phía app. Cần khi app vừa mở lại mà WireGuard còn dùng phiên cũ: nếu cứ im lặng thì khoảng 15 giây sau nó mới bắt tay lại.
    private func start(now: Date) throws -> [UInt8] {
        let ephemeral = PrivateKey()
        let ours = ephemeral.publicKey.bytes
        var hash = Blake2s.hash(Self.startHash + remote.bytes)
        let chain = Blake2s.keys(1, chain: Self.protocolHash, input: ours)[0]
        hash = Blake2s.hash(hash + ours)
        var derived = Blake2s.keys(2, chain: chain, input: try ephemeral.shared(with: remote))
        let identity = try Self.seal(key.publicKey.bytes, key: derived[1], hash: hash)
        hash = Blake2s.hash(hash + identity)
        derived = Blake2s.keys(2, chain: derived[0], input: try key.shared(with: remote))
        let time = try Self.seal(Self.timestamp(now), key: derived[1], hash: hash)
        hash = Blake2s.hash(hash + time)

        let index = UInt32.random(in: 1...UInt32.max)
        pending = pending.filter { now.timeIntervalSince($0.value.sentAt) < 10 }
        pending[index] = Pending(ephemeral: ephemeral, chain: derived[0], hash: hash, sentAt: now)
        let body = [1, 0, 0, 0] + Self.bytes(index) + ours + identity + time
        return body + Self.mac(body[...], to: remote) + [UInt8](repeating: 0, count: 16)
    }

    private func finish(_ packet: [UInt8]) throws -> [UInt8] {
        let index = Self.number(packet[8..<12])
        guard let started = pending[index],
              Array(packet[60..<76]) == Self.mac(packet[..<60], to: key.publicKey) else { throw Invalid() }
        let theirs = try PublicKey(rawRepresentation: Data(packet[12..<44]))
        var chain = Blake2s.keys(1, chain: started.chain, input: theirs.bytes)[0]
        var hash = Blake2s.hash(started.hash + theirs.bytes)
        chain = Blake2s.keys(1, chain: chain, input: try started.ephemeral.shared(with: theirs))[0]
        chain = Blake2s.keys(1, chain: chain, input: try key.shared(with: theirs))[0]
        let derived = Blake2s.keys(3, chain: chain, input: [UInt8](repeating: 0, count: 32))
        hash = Blake2s.hash(hash + derived[1])
        _ = try Self.open(packet[44..<60], key: derived[2], hash: hash)

        pending[index] = nil
        let keys = Blake2s.keys(2, chain: derived[0], input: [])
        remember(Session(sendKey: keys[0], receiveKey: keys[1], remoteIndex: Self.number(packet[4..<8])), at: index)
        // Bên kia chỉ dùng phiên mới sau khi nhận được một gói của phiên đó; gói rỗng là đủ.
        return try send([], at: index)
    }

    private func remember(_ session: Session, at index: UInt32) {
        sessions[index] = session
        recent.append(index)
        while recent.count > 4 { sessions[recent.removeFirst()] = nil }
    }

    // MARK: Gói tin

    private func reflect(_ packet: [UInt8], now: Date) throws -> [[UInt8]] {
        let index = Self.number(packet[4..<8])
        guard let session = sessions[index] else {
            // Mỗi 2 giây chỉ mời một lần.
            guard !pending.values.contains(where: { now.timeIntervalSince($0.sentAt) < 2 }) else { return [] }
            return [try start(now: now)]
        }
        let counter = packet[8..<16].reversed().reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
        let inner = try Self.open(packet[16...], key: session.receiveKey, counter: counter)
        guard let answer = Self.swapped(inner) else { return [] }
        return [try send(answer, at: index)]
    }

    func send(_ content: [UInt8], at index: UInt32) throws -> [UInt8] {
        guard var session = sessions[index] else { throw Invalid() }
        let padded = content + [UInt8](repeating: 0, count: (16 - content.count % 16) % 16)
        let sealed = try Self.seal(padded, key: session.sendKey, counter: session.counter)
        let packet = [4, 0, 0, 0] + Self.bytes(session.remoteIndex) + Self.bytes(session.counter) + sealed
        session.counter += 1
        sessions[index] = session
        return packet
    }

    /// Đổi chỗ địa chỉ nguồn và đích của IPv4, như PacketTunnelProvider. Tổng kiểm tra là phép cộng nên không đổi.
    private static func swapped(_ packet: [UInt8]) -> [UInt8]? {
        guard packet.count >= 20, packet[0] >> 4 == 4 else { return nil }
        let length = Int(packet[2]) << 8 | Int(packet[3])
        guard (20...packet.count).contains(length) else { return nil }
        var bytes = Array(packet[..<length])
        for offset in 12..<16 { bytes.swapAt(offset, offset + 4) }
        return bytes
    }

    // MARK: Công cụ

    private static func mac(_ message: ArraySlice<UInt8>, to receiver: PublicKey) -> [UInt8] {
        Blake2s.hash(Array(message), key: Blake2s.hash(macLabel + receiver.bytes), length: 16)
    }

    private static func nonce(_ counter: UInt64) throws -> ChaChaPoly.Nonce {
        try ChaChaPoly.Nonce(data: Data([0, 0, 0, 0] + bytes(counter)))
    }

    private static func seal(_ content: [UInt8], key: [UInt8], counter: UInt64 = 0, hash: [UInt8] = []) throws -> [UInt8] {
        let box = try ChaChaPoly.seal(Data(content), using: SymmetricKey(data: Data(key)), nonce: nonce(counter), authenticating: Data(hash))
        return Array(box.ciphertext) + Array(box.tag)
    }

    private static func open(_ sealed: ArraySlice<UInt8>, key: [UInt8], counter: UInt64 = 0, hash: [UInt8] = []) throws -> [UInt8] {
        let box = try ChaChaPoly.SealedBox(nonce: nonce(counter), ciphertext: Data(sealed.dropLast(16)), tag: Data(sealed.suffix(16)))
        return Array(try ChaChaPoly.open(box, using: SymmetricKey(data: Data(key)), authenticating: Data(hash)))
    }

    private static func number(_ bytes: ArraySlice<UInt8>) -> UInt32 { bytes.reversed().reduce(0) { $0 << 8 | UInt32($1) } }

    private static func bytes<T: FixedWidthInteger>(_ value: T) -> [UInt8] {
        (0..<MemoryLayout<T>.size).map { UInt8(truncatingIfNeeded: value >> T($0 * 8)) }
    }

    /// Dạng TAI64N. Bên kia từ chối lời mời có giờ không mới hơn lần trước.
    private static func timestamp(_ now: Date) -> [UInt8] {
        let time = now.timeIntervalSince1970
        let seconds = UInt64(time)
        let nanoseconds = UInt32((time - Double(seconds)) * 1_000_000_000)
        return bytes((4_611_686_018_427_387_914 + seconds).byteSwapped) + bytes(nanoseconds.byteSwapped)
    }
}

private extension Curve25519.KeyAgreement.PublicKey {
    var bytes: [UInt8] { Array(rawRepresentation) }
}

private extension Curve25519.KeyAgreement.PrivateKey {
    func shared(with other: Curve25519.KeyAgreement.PublicKey) throws -> [UInt8] {
        try sharedSecretFromKeyAgreement(with: other).withUnsafeBytes { Array($0) }
    }
}
