import CoreTransferable
import SwiftUI

/// Nhật ký kỹ thuật nằm trong máy, chỉ rời khỏi iPhone khi người dùng tự bấm Gửi nhật ký.
/// Không được ghi tọa độ, mã ghép đôi hay khóa vào đây.
enum DebugLog {
    private static let file = URL.cachesDirectory.appending(path: "debug.log")
    /// Lần mở app trước đó, vì app có thể đã tự tắt đúng lúc lỗi.
    private static let previous = URL.cachesDirectory.appending(path: "debug-previous.log")
    private static let sizeLimit = 1_000_000
    private static let queue = DispatchQueue(label: "locaway.log")
    private static let handle: FileHandle? = {
        let manager = FileManager.default
        try? manager.removeItem(at: previous)
        try? manager.moveItem(at: file, to: previous)
        manager.createFile(atPath: file.path, contents: nil)
        return try? FileHandle(forWritingTo: file)
    }()

    static func write(_ message: String) {
        let time = Date.now.formatted(.iso8601.time(includingFractionalSeconds: true))
        let line = "[LocaWay \(time)] \(message)\n"
        #if DEBUG
        fputs(line, stderr)
        #endif
        queue.async {
            guard let handle, let size = try? handle.offset(), size < sizeLimit else { return }
            try? handle.write(contentsOf: Data(line.utf8))
        }
    }

    static func report() -> String {
        queue.sync {
            _ = handle
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
            let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
            var system = utsname()
            uname(&system)
            let model = withUnsafeBytes(of: &system.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            func read(_ url: URL) -> String { (try? String(contentsOf: url, encoding: .utf8)) ?? "" }
            return """
            LocaWay \(version) (\(build)), iOS \(ProcessInfo.processInfo.operatingSystemVersionString), \(model)
            Chế độ nhà phát triển: \(DeveloperMode.isOn.map { $0 ? "bật" : "tắt" } ?? "không rõ"), đã ghép đôi: \(PairingStore.exists), gói dịch vụ \(DeveloperImage.kind): \(DeveloperImage.exists(DeveloperImage.kind))

            == Lần mở này ==
            \(read(file))
            == Lần mở trước ==
            \(read(previous))
            """
        }
    }
}

func debugLog(_ message: @autoclosure () -> String) {
    DebugLog.write(message())
}

/// Đọc nhật ký đúng lúc người dùng chia sẻ, nên luôn là bản mới nhất.
private struct LogFile: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .plainText) { _ in
            let url = URL.temporaryDirectory.appending(path: "locaway-log.txt")
            try DebugLog.report().write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
    }
}

struct ShareLogButton: View {
    var body: some View {
        ShareLink(item: LogFile(), preview: SharePreview(Text(verbatim: "locaway-log.txt"))) {
            Label("Gửi nhật ký", systemImage: "square.and.arrow.up")
        }
    }
}
