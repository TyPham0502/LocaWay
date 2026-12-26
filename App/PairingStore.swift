import Foundation

/// Tệp ghép đôi là chìa khóa điều khiển iPhone, nên chỉ nằm trong vùng riêng của app và không vào bản sao lưu.
enum PairingStore {
    private static var url: URL {
        URL.applicationSupportDirectory.appending(path: "pairing.plist")
    }

    static var exists: Bool { FileManager.default.fileExists(atPath: url.path) }

    static func load() throws -> Data { try Data(contentsOf: url) }

    static func save(_ data: Data) throws {
        try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        // Cần đọc lại được khi máy khóa vì app còn chạy nền.
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        var target = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try target.setResourceValues(values)
    }

    /// Nhận khóa do LocaWay Setup đặt vào Documents. Tệp hỏng cũng xóa, vì để lại chỉ gây lỗi lặp lại.
    @discardableResult
    static func takeFromComputer(in folder: URL = .documentsDirectory) -> Bool {
        let source = folder.appending(path: PairingHandoff.fileName)
        guard let data = try? Data(contentsOf: source) else { return false }
        defer { try? FileManager.default.removeItem(at: source) }
        do {
            try DeviceLink.validatePairing(data)
            try save(data)
            return true
        } catch {
            debugLog("tệp ghép đôi từ máy tính không dùng được: \(error.localizedDescription)")
            return false
        }
    }

    static func updateMarker(in folder: URL = .documentsDirectory, paired: Bool = exists) {
        let marker = folder.appending(path: PairingHandoff.markerName)
        guard FileManager.default.fileExists(atPath: marker.path) != paired else { return }
        if paired { try? Data().write(to: marker) } else { try? FileManager.default.removeItem(at: marker) }
    }

    static func importFile(at source: URL) throws {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: source)
        try DeviceLink.validatePairing(data)
        try save(data)
    }
}
