import Foundation

/// Ngôn ngữ người dùng chọn riêng cho app. Dùng cùng khóa với mục Ngôn ngữ trong Cài đặt của iOS nên hai nơi luôn khớp nhau.
enum AppLanguage {
    private static let key = "AppleLanguages"
    static let all = ["vi", "en", "zh-Hans", "ja", "ko"]

    /// Tên viết bằng chính ngôn ngữ đó, để người lỡ chọn nhầm vẫn tìm lại được.
    static func name(_ code: String) -> String {
        let locale = Locale(identifier: code)
        return locale.localizedString(forIdentifier: code)?.capitalized(with: locale) ?? code
    }

    /// nil là theo ngôn ngữ của iPhone. Chỉ có tác dụng từ lần mở app sau.
    static var chosen: String? {
        get {
            // Đọc riêng phần của app, vì đọc thường sẽ trả về cả danh sách ngôn ngữ của iPhone.
            let saved = Bundle.main.bundleIdentifier.flatMap { UserDefaults.standard.persistentDomain(forName: $0) }?[key] as? [String]
            return saved.flatMap { Bundle.preferredLocalizations(from: all, forPreferences: $0).first }
        }
        set {
            if let newValue { UserDefaults.standard.set([newValue], forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
        }
    }
}
