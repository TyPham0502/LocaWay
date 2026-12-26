import Foundation

/// Gói dịch vụ nhà phát triển của Apple, chỉ cần khi iPhone chưa có sẵn dịch vụ đổi vị trí. iOS 26.1 có sẵn; các bản khác chưa rõ.
/// Tệp do ImageDownloader tải về, hoặc chép từ Xcode bằng scripts/push-ddi.sh; không đóng kèm app vì thuộc bản quyền Apple.
enum DeveloperImage {
    /// - classic: gắn qua `mobile_image_mounter`, đã chạy trên iOS 26.1.
    /// - cryptex: gắn qua `cryptexd`. Bộ này không chia theo chip, nên dùng được cả với iPhone đời mới mà bộ cũ không có.
    enum Kind { case classic, cryptex }

    /// StikDebug dùng cryptex từ iOS 26.4. LocaWay chưa thử được mốc này trên máy thật.
    static func kind(for method: SetupMethod) -> Kind {
        (method.version.majorVersion, method.version.minorVersion) >= (26, 4) ? .cryptex : .classic
    }

    static var kind: Kind {
        #if DEBUG
        // Thử kiểu gói khác với bản iOS đang chạy: mở app với "-package cryptex" hoặc "-package classic".
        switch UserDefaults.standard.string(forKey: "package") {
        case "cryptex": return .cryptex
        case "classic": return .classic
        default: break
        }
        #endif
        return kind(for: .current)
    }

    static func folder(_ kind: Kind) -> URL {
        URL.applicationSupportDirectory.appending(path: kind == .classic ? "DDI" : "DDI-Cryptex")
    }

    /// Tên tệp của kiểu cryptex phải khớp với đường dẫn ghi trong BuildManifest.
    static func files(_ kind: Kind) -> [String] {
        switch kind {
        case .classic: return ["image.dmg", "image.trustcache", "BuildManifest.plist"]
        case .cryptex: return ["Image.dmg", "Image.dmg.trustcache", "Image.dmg.root_hash", "Image.dmg.cryptex_info", "BuildManifest.plist"]
        }
    }

    static func exists(_ kind: Kind) -> Bool {
        files(kind).allSatisfy { FileManager.default.fileExists(atPath: folder(kind).appending(path: $0).path) }
    }

    static var missing: LinkError {
        LinkError(message: String(localized: "Thiếu gói dịch vụ của Apple."), kind: .missingImage, tunnelOpened: true)
    }

    static func read(_ name: String, _ kind: Kind) throws -> Data {
        do { return try Data(contentsOf: folder(kind).appending(path: name), options: .mappedIfSafe) } catch { throw missing }
    }
}
