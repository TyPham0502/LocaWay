import CryptoKit
import XCTest

/// Hai tệp Lite/Blake2s.swift và Lite/WireGuardPeer.swift được biên dịch thẳng vào bộ test, vì app đầy đủ không có chúng.
final class WireGuardPeerTests: XCTestCase {
    private let key = WireGuardPeer.PrivateKey()
    private let otherKey = WireGuardPeer.PrivateKey()

    func testBlake2sMatchesRFC() {
        XCTAssertEqual(Blake2s.hash(Array("abc".utf8)).map { String(format: "%02x", $0) }.joined(),
                       "508c5e8c327c14e2e1a72ba34eeb452f37458b209ed63a294d999b4c86675982")
    }

    /// App mở lại lúc WireGuard còn phiên cũ: app phải tự mời bắt tay, rồi trả gói tin với địa chỉ đã đổi chỗ.
    func testUnknownSessionStartsHandshakeThenReflects() throws {
        let app = WireGuardPeer(key: key, remote: otherKey.publicKey)
        let other = WireGuardPeer(key: otherKey, remote: key.publicKey)
        let stale = [4, 0, 0, 0, 9, 9, 9, 9] + [UInt8](repeating: 0, count: 24)
        let invite = try XCTUnwrap(app.receive(stale).first)
        XCTAssertEqual(invite.count, 148)
        XCTAssertTrue(app.receive(stale).isEmpty, "Không mời dồn dập")
        let answer = try XCTUnwrap(other.receive(invite).first)
        XCTAssertEqual(app.receive(answer).first?.count, 32, "Gói rỗng để xác nhận phiên")

        let index = answer[4..<8].reversed().reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        var packet: [UInt8] = [0x45, 0, 0, 24] + [UInt8](repeating: 0, count: 8) + [10, 7, 0, 2, 10, 7, 0, 1, 1, 2, 3, 4]
        let back = try XCTUnwrap(app.receive(try other.send(packet, at: index)).first)
        // Bên kia lại đổi chỗ lần nữa, nên gói cuối phải giống gói đầu; so độ dài là đủ vì nội dung đã được xác thực.
        XCTAssertEqual(other.receive(back).first?.count, back.count)
        packet[0] = 0x60
        XCTAssertTrue(app.receive(try other.send(packet, at: index)).isEmpty, "Chỉ trả gói IPv4")
    }

    func testRejectsStrangerAndGarbage() throws {
        let app = WireGuardPeer(key: key, remote: otherKey.publicKey)
        let stranger = WireGuardPeer(key: .init(), remote: key.publicKey)
        let invite = try XCTUnwrap(stranger.receive([4] + [UInt8](repeating: 0, count: 31)).first)
        XCTAssertTrue(app.receive(invite).isEmpty)
        for size in [0, 1, 31, 92, 148] { XCTAssertTrue(app.receive([UInt8](repeating: 1, count: size)).isEmpty) }
    }
}
