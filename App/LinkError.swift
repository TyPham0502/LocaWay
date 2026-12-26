import Foundation
import NetworkExtension

struct LinkError: LocalizedError {
    enum Kind { case other, noResponse, tunnel, mount, missingImage, vpn, channelClosed, serviceMissing, developerModeOff }

    let message: String
    var kind: Kind = .other
    /// Đã vào được tunnel, nên lỗi nằm ở bước sau và thử cổng khác không giúp gì.
    var tunnelOpened = false
    var errorDescription: String? { message }
}

/// Lỗi để hiện cho người dùng: câu nói phải làm gì, còn chi tiết kỹ thuật để riêng cho lúc cần tìm nguyên nhân.
struct UserFacingError: Equatable {
    let summary: String
    let detail: String
    /// Khóa ghép đôi hỏng, chỉ ghép lại mới sửa được.
    let needsPairing: Bool

    init(_ error: Error) {
        detail = error.localizedDescription
        needsPairing = (error as? LinkError)?.kind == .tunnel
        summary = Self.summary(for: error)
    }

    private static func summary(for error: Error) -> String {
        if let link = error as? LinkError {
            switch link.kind {
            case .noResponse: return String(localized: "iPhone không phản hồi. Hãy thử lại; nếu vẫn lỗi thì khởi động lại máy.")
            case .tunnel: return String(localized: "iPhone không chấp nhận kết nối. Hãy ghép đôi lại.")
            case .mount, .missingImage: return String(localized: "Chưa chuẩn bị được dịch vụ nhà phát triển. Hãy kết nối Wi-Fi có Internet rồi thử lại.")
            #if LITE
            case .vpn: return String(localized: "VPN chưa chạy đúng. Hãy bật LocaWay trong app WireGuard, hoặc VPN bạn đã dùng được, rồi thử lại.")
            #else
            case .vpn: return String(localized: "Không bật được VPN nội bộ. Hãy tắt VPN khác rồi thử lại.")
            #endif
            case .channelClosed: return String(localized: "Chưa kết nối được. Hãy bật Wi-Fi hoặc Chế độ máy bay rồi thử lại.")
            case .serviceMissing: return String(localized: "Dịch vụ nhà phát triển chưa chạy. Hãy tắt Chế độ nhà phát triển, bật lại rồi khởi động lại iPhone.")
            case .developerModeOff: return String(localized: "Chế độ nhà phát triển đang tắt. Hãy bật trong Cài đặt > Quyền riêng tư & Bảo mật, khởi động lại iPhone rồi thử lại.")
            case .other: return String(localized: "Có lỗi khi đổi vị trí. Hãy thử lại.")
            }
        }
        if (error as NSError).domain == NEVPNErrorDomain {
            return String(localized: "App chưa được phép dùng VPN. Hãy bấm Đổi vị trí và chọn Cho phép khi iOS hỏi.")
        }
        return String(localized: "Có lỗi khi đổi vị trí. Hãy thử lại.")
    }
}
