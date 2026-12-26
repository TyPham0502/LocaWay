import XCTest
@testable import LocaWay

final class SetupTests: XCTestCase {
    private func method(_ major: Int, _ minor: Int = 0) -> SetupMethod {
        SetupMethod(version: OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0))
    }

    func testOnlyIOS27AndLaterPairsOnDevice() {
        for old in [method(17, 4), method(18, 7), method(26, 1), method(26, 7)] {
            XCTAssertFalse(old.steps().contains(.pairOnDevice), old.name)
            XCTAssertTrue(old.steps().contains(.mac), old.name)
        }
        for new in [method(27), method(27, 3), method(28)] {
            XCTAssertTrue(new.steps().contains(.pairOnDevice), new.name)
            XCTAssertFalse(new.steps().contains(.mac), "Không cần máy tính")
            XCTAssertTrue(new.steps(viaComputer: true).contains(.mac))
            // Báo ghép xong qua thông báo nên phải xin quyền trước khi ghép.
            XCTAssertLessThan(new.steps().firstIndex(of: .permissions)!, new.steps().firstIndex(of: .pairOnDevice)!)
        }
        for any in [method(17, 4), method(26), method(27)] {
            XCTAssertEqual(any.steps().first, .permissions)
            XCTAssertEqual(any.steps().count, 3, "Thiết lập phải gọn")
            XCTAssertEqual(any.steps().last, .finish)
        }
    }

    func testSkipsPairingStepsWhenAlreadyPaired() {
        for any in [method(17, 4), method(26, 1), method(27)] {
            XCTAssertEqual(any.steps(paired: true), [.permissions, .finish])
        }
    }

    func testLiteAsksForWireGuardBeforePairing() {
        for any in [method(17, 4), method(26, 1), method(27)] {
            XCTAssertEqual(Array(any.steps(wireGuard: true).prefix(2)), [.permissions, .wireGuard])
            XCTAssertEqual(any.steps(wireGuard: true).filter { $0 != .wireGuard }, any.steps(wireGuard: false))
            XCTAssertEqual(any.steps(paired: true, wireGuard: true), [.permissions, .wireGuard, .finish])
        }
    }

    func testOnlyTestedVersionsAreProven() {
        for tested in [method(26, 1), method(27, 3)] { XCTAssertTrue(tested.isProven, tested.name) }
        for other in [method(17, 4), method(18, 7), method(26, 4), method(27, 1), method(28)] { XCTAssertFalse(other.isProven, other.name) }
    }

    func testRecognizesOwnAddressOnly() {
        XCTAssertTrue(LocalAddress.isThisDevice(ipv4("127.0.0.1")))
        XCTAssertFalse(LocalAddress.isThisDevice(ipv4("203.0.113.9")))
        XCTAssertTrue(LocalAddress.isThisDevice(ipv6("::1")))
        XCTAssertTrue(LocalAddress.isThisDevice(ipv6("::ffff:127.0.0.1")))
        XCTAssertFalse(LocalAddress.isThisDevice(ipv6("2001:db8::1")))
    }

    func testPairingSessionStopsWhenCancelled() async throws {
        let session = try PairingSession()
        XCTAssertFalse(session.serviceName.isEmpty)
        XCTAssertFalse(session.records.isEmpty)
        XCTAssertGreaterThan(session.port, 0)
        _ = Task { try await Task.sleep(for: .milliseconds(200)); session.cancel() }
        do {
            _ = try await session.accept {}
            XCTFail("Phải dừng khi bị hủy")
        } catch { XCTAssertTrue(error is CancellationError, "\(error)") }
    }

    private func ipv4(_ text: String) -> sockaddr_storage {
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        inet_pton(AF_INET, text, &address.sin_addr)
        var storage = sockaddr_storage()
        memcpy(&storage, &address, MemoryLayout<sockaddr_in>.size)
        return storage
    }

    private func ipv6(_ text: String) -> sockaddr_storage {
        var address = sockaddr_in6()
        address.sin6_family = sa_family_t(AF_INET6)
        inet_pton(AF_INET6, text, &address.sin6_addr)
        var storage = sockaddr_storage()
        memcpy(&storage, &address, MemoryLayout<sockaddr_in6>.size)
        return storage
    }
}

final class PairingHandoffTests: XCTestCase {
    func testMarkerFollowsPairing() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let marker = folder.appending(path: PairingHandoff.markerName).path
        for paired in [true, true, false, false] {
            PairingStore.updateMarker(in: folder, paired: paired)
            XCTAssertEqual(FileManager.default.fileExists(atPath: marker), paired)
        }
    }

    func testBrokenFileFromComputerIsRemovedAndNotSaved() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: PairingHandoff.fileName)
        try Data("hỏng".utf8).write(to: file)
        let before = PairingStore.exists
        PairingStore.takeFromComputer(in: folder)
        XCTAssertEqual(PairingStore.exists, before)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }
}
