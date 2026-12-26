import CryptoKit
import Foundation
import UIKit

/// Tải gói dịch vụ của Apple khi iPhone không có Mac để chép.
/// Kho tải không phải của Apple, nên chỉ nhận đúng tệp đã đối chiếu với bản trong Xcode 27C47:
/// cả hai bộ giống từng byte, trừ manifest chỉ khác tên tệp. Đổi phiên bản thì phải đối chiếu lại.
@MainActor
final class ImageDownloader {
    struct Item: Sendable {
        let url: URL
        let name: String
        let sha256: String
    }

    static let shared = ImageDownloader()

    private let items: [Item]
    private let folder: URL
    private let retryDelay: Duration
    private static let stagingPrefix = "tmp-DDI-"

    init(items: [Item] = ImageDownloader.apple(DeveloperImage.kind), folder: URL = DeveloperImage.folder(DeveloperImage.kind), retryDelay: Duration = .seconds(2)) {
        self.items = items
        self.folder = folder
        self.retryDelay = retryDelay
    }

    nonisolated static func apple(_ kind: DeveloperImage.Kind) -> [Item] {
        let root = URL(string: "https://raw.githubusercontent.com/doronz88/DeveloperDiskImage/76b9671e92e25ee2edd461ddf2e16de42b5fde5a/PersonalizedImages/")!
        if kind == .cryptex {
            let base = root.appending(path: "Xcode_iOS_DDI_Cryptex")
            return [
                ("Image.dmg", "e4b0de4bdf85edaacd01da60813e19aace08c727acb4ceb0e5309c7a3d2d8cea"),
                ("Image.dmg.trustcache", "d679b8aba65c3b38a0effb50c6e64865bcf83501bf614e212bd1343731b540ba"),
                ("Image.dmg.root_hash", "757685da3dbc0d572682359ae9fb6ddcc53bf46f9af178359d55a03c6d40f500"),
                ("Image.dmg.cryptex_info", "d4cc2a0ac05e7df055e508a121188f046e0c811fb51df3196b47fa6d27631dfc"),
                ("BuildManifest.plist", "82dfaea6380c3c4e4c9f2d367b0f8524d3ccf3669ad5ce7d4a4f84b9daed61cb"),
            ].map { Item(url: base.appending(path: $0.0), name: $0.0, sha256: $0.1) }
        }
        let base = root.appending(path: "Xcode_iOS_DDI_Personalized")
        return [
            Item(url: base.appending(path: "Image.dmg"), name: "image.dmg",
                 sha256: "90e3ceb3dfb331f1336a8825a033057ca9472ed7a327bb9aedf86caf734bc51e"),
            Item(url: base.appending(path: "Image.dmg.trustcache"), name: "image.trustcache",
                 sha256: "9a37d231c13a26745a40d5f786c57dc6b7ea9de4243fd196aba02cbd576370f5"),
            Item(url: base.appending(path: "BuildManifest.plist"), name: "BuildManifest.plist",
                 sha256: "9fee1f773fae2c81f313d4e04872a756d4cce2896354d6321e6d66fbb9b91816"),
        ]
    }

    func run() async throws {
        // Giữ app chạy thêm một lúc khi người dùng sang Cài đặt giữa chừng.
        let background = UIApplication.shared.beginBackgroundTask()
        defer { UIApplication.shared.endBackgroundTask(background) }
        let parent = folder.deletingLastPathComponent()
        for name in (try? FileManager.default.contentsOfDirectory(atPath: parent.path)) ?? [] where name.hasPrefix(Self.stagingPrefix) {
            // Phần tải dở của lần trước, khi app bị tắt giữa chừng.
            try? FileManager.default.removeItem(at: parent.appending(path: name))
        }
        let staging = parent.appending(path: Self.stagingPrefix + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: staging) }
        do {
            try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
            for item in items {
                let target = staging.appending(path: item.name)
                try FileManager.default.moveItem(at: try await fetch(item.url), to: target)
                guard try Self.hash(of: target) == item.sha256 else {
                    throw LinkError(message: String(localized: "Tệp tải về không đúng bản đã kiểm tra nên app không dùng."))
                }
            }
            // Chỉ thay khi đủ mọi tệp, để không bao giờ có gói nửa cũ nửa mới.
            if FileManager.default.fileExists(atPath: folder.path) {
                _ = try FileManager.default.replaceItemAt(folder, withItemAt: staging)
            } else {
                try FileManager.default.moveItem(at: staging, to: folder)
            }
            var target = folder
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? target.setResourceValues(values)
        } catch {
            if error is CancellationError || (error as? URLError)?.code == .cancelled { throw CancellationError() }
            debugLog("tải gói lỗi: \(error.localizedDescription)")
            throw LinkError(message: error.localizedDescription, kind: .mount, tunnelOpened: true)
        }
    }

    /// Mạng rớt thoáng qua thì tự thử lại, tệp đã xong không phải tải lại.
    private func fetch(_ url: URL) async throws -> URL {
        var delay = retryDelay
        for attempt in 1... {
            do {
                let (file, response) = try await URLSession.shared.download(from: url)
                if let http = response as? HTTPURLResponse, http.statusCode != 200 { throw URLError(.badServerResponse) }
                return file
            } catch let error as URLError where error.code != .cancelled && attempt < 4 {
                debugLog("tải gói rớt lần \(attempt): \(error.localizedDescription)")
                try await Task.sleep(for: delay)
                delay *= 2
            }
        }
        throw URLError(.unknown)
    }

    private nonisolated static func hash(of file: URL) throws -> String {
        SHA256.hash(data: try Data(contentsOf: file, options: .mappedIfSafe)).map { String(format: "%02x", $0) }.joined()
    }
}
