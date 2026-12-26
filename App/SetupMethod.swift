import Foundation

/// Các bước thiết lập khác nhau theo bản iOS.
/// - 17.4 đến 26: máy tính phải tạo tệp ghép đôi qua cáp.
/// - 27 trở lên: iPhone tự ghép đôi được, trong Cài đặt > Chế độ nhà phát triển.
/// iPhone nào thiếu gói dịch vụ thì app tự tải lúc đổi vị trí. Dưới 17.4 dùng giao thức khác nên app không hỗ trợ.
struct SetupMethod: Equatable {
    enum Step: Hashable { case permissions, wireGuard, pairOnDevice, mac, finish }

    #if LITE
    static let usesWireGuard = true
    #else
    static let usesWireGuard = false
    #endif

    let version: OperatingSystemVersion

    static var current: SetupMethod {
        #if DEBUG
        // Xem thử hướng dẫn của bản iOS khác: mở app với "-guideios 27".
        let major = UserDefaults.standard.integer(forKey: "guideios")
        if major > 0 { return SetupMethod(version: OperatingSystemVersion(majorVersion: major, minorVersion: 0, patchVersion: 0)) }
        #endif
        return SetupMethod(version: ProcessInfo.processInfo.operatingSystemVersion)
    }

    var pairsOnDevice: Bool { version.majorVersion >= 27 }

    /// Bản iOS đã đổi vị trí thành công trên máy thật.
    var isProven: Bool { [[26, 1], [27, 3]].contains([version.majorVersion, version.minorVersion]) }

    var name: String { "\(version.majorVersion).\(version.minorVersion)" }

    /// `viaComputer`: iPhone ghép đôi trên máy được nhưng người dùng chọn làm qua cáp.
    /// `paired`: đã có khóa trước khi mở app lần đầu, nên chỉ còn phần quyền.
    /// `wireGuard`: bản Lite cần người dùng tự bật VPN trong app WireGuard.
    func steps(viaComputer: Bool = false, paired: Bool = false, wireGuard: Bool = usesWireGuard) -> [Step] {
        let first: [Step] = [.permissions] + (wireGuard ? [.wireGuard] : [])
        if paired { return first + [.finish] }
        // Ghép đôi trên máy cần thông báo để gọi người dùng quay lại và quyền vị trí để app không bị treo, nên hỏi quyền trước.
        guard pairsOnDevice else { return first + [.mac, .finish] }
        return first + [.pairOnDevice] + (viaComputer ? [.mac] : []) + [.finish]
    }

    static func == (a: SetupMethod, b: SetupMethod) -> Bool { a.name == b.name }
}
