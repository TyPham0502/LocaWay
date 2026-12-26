import XCTest
@testable import LocaWay

/// Mỗi ngôn ngữ phải có đủ câu, và giữ đúng các chỗ điền số, tên; sai chỗ điền có thể làm app đóng đột ngột.
final class LocalizationTests: XCTestCase {
    private let languages = ["en", "vi", "zh-Hans", "ja", "ko"]

    private func strings(_ language: String, _ table: String) throws -> [String: String] {
        let url = try XCTUnwrap(Bundle.main.url(forResource: table, withExtension: "strings", subdirectory: nil, localization: language),
                                "Thiếu \(table) cho \(language)")
        return try XCTUnwrap(NSDictionary(contentsOf: url) as? [String: String])
    }

    func testAppHasFiveLanguagesAndFallsBackToEnglish() {
        XCTAssertEqual(Set(Bundle.main.localizations).subtracting(["Base"]), Set(languages))
        XCTAssertEqual(Bundle.main.developmentLocalization, "en")
        XCTAssertEqual(Bundle.preferredLocalizations(from: Bundle.main.localizations, forPreferences: ["fr"]).first, "en")
    }

    func testEveryLanguageHasEverySentence() throws {
        for table in ["Localizable", "InfoPlist"] {
            let source = try strings("vi", table)
            XCTAssertFalse(source.isEmpty)
            for language in languages {
                let translated = try strings(language, table)
                XCTAssertEqual(Set(translated.keys), Set(source.keys), "\(table) \(language)")
                for (key, value) in translated {
                    XCTAssertFalse(value.isEmpty, "\(language): \(key)")
                    if table == "Localizable" { XCTAssertEqual(placeholders(value), placeholders(key), "\(language): \(key)") }
                }
            }
        }
    }

    private func placeholders(_ text: String) -> [String] {
        text.matches(of: /%(lld|@|d)/).map { String($0.output.0) }
    }
}
