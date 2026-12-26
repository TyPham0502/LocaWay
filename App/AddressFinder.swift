import CoreLocation
import Foundation

/// Tra địa chỉ của điểm người dùng chạm trên bản đồ.
@MainActor
final class AddressFinder: ObservableObject {
    /// Phần ngắn, ví dụ "336 Hai Bà Trưng"; dùng làm tên khi điểm chưa có tên.
    @Published private(set) var short: String?
    @Published private(set) var full: String?
    /// Địa chỉ đầy đủ trừ phần ngắn, để hiện bên dưới mà không lặp lại.
    @Published private(set) var area: String?
    @Published private(set) var isLoading = false

    /// Cùng ngôn ngữ với giao diện app, để địa chỉ không lệch với phần chữ xung quanh.
    private static let locale = Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en")

    func look(up coordinate: CLLocationCoordinate2D?) async {
        short = nil
        full = nil
        area = nil
        isLoading = coordinate != nil
        guard let coordinate else { return }
        // Chờ một chút để người dùng chạm liên tục không gửi quá nhiều yêu cầu; Apple giới hạn số lần tra.
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let found = try? await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: Self.locale).first
        guard !Task.isCancelled else { return }
        isLoading = false
        guard let found else { return }
        let parts = Self.parts([found.name, found.thoroughfare, found.subLocality, found.locality, found.administrativeArea, found.country])
        short = parts.first
        full = parts.isEmpty ? nil : parts.joined(separator: ", ")
        area = parts.count < 2 ? nil : parts.dropFirst().joined(separator: ", ")
    }

    /// Bỏ phần trống và phần đã nằm trong phần trước, ví dụ tên đường lặp lại sau số nhà.
    nonisolated static func parts(_ values: [String?]) -> [String] {
        values.compactMap { $0?.trimmingCharacters(in: .whitespaces) }.reduce(into: []) { kept, value in
            if !value.isEmpty, !kept.contains(where: { $0.localizedCaseInsensitiveContains(value) }) { kept.append(value) }
        }
    }
}
