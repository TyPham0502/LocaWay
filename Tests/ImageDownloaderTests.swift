import CryptoKit
import XCTest
@testable import LocaWay

@MainActor
final class ImageDownloaderTests: XCTestCase {
    private var root: URL!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDown() async throws { try FileManager.default.removeItem(at: root) }

    private func item(_ name: String, _ text: String, sha256: String? = nil) throws -> ImageDownloader.Item {
        let data = Data(text.utf8), url = root.appending(path: "nguon-\(name)")
        try data.write(to: url)
        return .init(url: url, name: name,
                     sha256: sha256 ?? SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined())
    }

    private var folder: URL { root.appending(path: "DDI") }

    func testInstallsAllFilesAndReplacesOldOnes() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("cũ".utf8).write(to: folder.appending(path: "a"))
        let downloader = ImageDownloader(items: [try item("a", "mới"), try item("b", "hai")], folder: folder)
        try await downloader.run()
        XCTAssertEqual(try String(contentsOf: folder.appending(path: "a"), encoding: .utf8), "mới")
        XCTAssertEqual(try String(contentsOf: folder.appending(path: "b"), encoding: .utf8), "hai")
    }

    func testRetriesWhenDownloadDrops() async throws {
        let late = try item("a", "đến muộn")
        try FileManager.default.removeItem(at: late.url)
        let downloader = ImageDownloader(items: [late], folder: folder, retryDelay: .milliseconds(200))
        _ = Task { try await Task.sleep(for: .milliseconds(300)); try Data("đến muộn".utf8).write(to: late.url) }
        try await downloader.run()
        XCTAssertEqual(try String(contentsOf: folder.appending(path: "a"), encoding: .utf8), "đến muộn")
    }

    func testStopsRetryingAndReportsFailure() async throws {
        let gone = try item("a", "mất")
        try FileManager.default.removeItem(at: gone.url)
        let downloader = ImageDownloader(items: [gone], folder: folder, retryDelay: .milliseconds(10))
        do {
            try await downloader.run()
            XCTFail("Phải báo lỗi sau khi thử lại")
        } catch { XCTAssertEqual((error as? LinkError)?.kind, .mount) }
    }

    func testClearsLeftoversOfInterruptedDownload() async throws {
        let old = root.appending(path: "tmp-DDI-cũ")
        try FileManager.default.createDirectory(at: old, withIntermediateDirectories: true)
        try await ImageDownloader(items: [try item("a", "mới")], folder: folder).run()
        XCTAssertFalse(FileManager.default.fileExists(atPath: old.path))
    }

    func testDownloadsExactlyTheFilesEachKindNeeds() {
        for kind in [DeveloperImage.Kind.classic, .cryptex] {
            XCTAssertEqual(Set(ImageDownloader.apple(kind).map(\.name)), Set(DeveloperImage.files(kind)))
        }
        func kind(_ major: Int, _ minor: Int) -> DeveloperImage.Kind {
            DeveloperImage.kind(for: SetupMethod(version: OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0)))
        }
        XCTAssertEqual(kind(18, 6), .classic)
        XCTAssertEqual(kind(26, 3), .classic)
        XCTAssertEqual(kind(26, 4), .cryptex)
        XCTAssertEqual(kind(27, 0), .cryptex)
    }

    func testRejectsChangedFileAndInstallsNothing() async throws {
        let bad = String(repeating: "0", count: 64)
        let downloader = ImageDownloader(items: [try item("a", "đúng"), try item("b", "bị sửa", sha256: bad)], folder: folder)
        do {
            try await downloader.run()
            XCTFail("Phải từ chối tệp sai")
        } catch { XCTAssertEqual((error as? LinkError)?.kind, .mount) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.path))
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: root.path).allSatisfy { $0.hasPrefix("nguon-") }, "Phải dọn tệp dở")
    }
}
