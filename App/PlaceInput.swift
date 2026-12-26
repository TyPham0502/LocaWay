import CoreLocation
import Foundation

/// Hiểu tọa độ hoặc link bản đồ mà người dùng dán vào ô tìm kiếm.
enum PlaceInput {
    private static let number = #"(-?\d{1,3}(?:\.\d+)?)"#

    static func coordinate(in text: String) -> CLLocationCoordinate2D? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let link = mapLink(in: text) else {
            return match("^\\(?\(number)\\s*[,;\\s]\\s*\(number)\\)?$", text)
        }
        let address = link.absoluteString.removingPercentEncoding ?? link.absoluteString
        // !3d…!4d… là vị trí của địa điểm, còn @… chỉ là tâm khung nhìn nên xét sau cùng.
        return match("!3d\(number)!4d\(number)", address)
            ?? match("[?&](?:q|query|ll|daddr|destination|coordinate|center)=(?:loc:)?\(number),[\\s+]*\(number)", address)
            ?? match("/(?:place|search|dir)/\(number),[\\s+]*\(number)", address)
            ?? match("@\(number),\(number)", address)
    }

    /// Link rút gọn không chứa tọa độ, phải mở ra mới biết.
    static func shortLink(in text: String) -> URL? {
        guard let link = mapLink(in: text), let host = link.host()?.lowercased() else { return nil }
        return host == "maps.app.goo.gl" || (host == "goo.gl" && link.path().hasPrefix("/maps")) ? link : nil
    }

    static func resolve(_ link: URL) async throws -> CLLocationCoordinate2D? {
        var request = URLRequest(url: link, timeoutInterval: 10)
        request.httpMethod = "HEAD"
        let (_, response) = try await URLSession.shared.data(for: request)
        return response.url.flatMap { coordinate(in: $0.absoluteString) }
    }

    /// Chỉ nhận trang bản đồ của Google và Apple, để không mở link lạ người dùng lỡ dán.
    private static func mapLink(in text: String) -> URL? {
        guard let range = text.range(of: #"https?://\S+"#, options: .regularExpression),
              let link = URL(string: String(text[range])), let host = link.host()?.lowercased() else { return nil }
        let isGoogle = host.range(of: #"^(www\.|maps\.)?google\.[a-z.]{2,6}$"#, options: .regularExpression) != nil
        return isGoogle || ["maps.app.goo.gl", "goo.gl", "maps.apple.com"].contains(host) ? link : nil
    }

    private static func match(_ pattern: String, _ text: String) -> CLLocationCoordinate2D? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let found = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let first = Range(found.range(at: 1), in: text), let second = Range(found.range(at: 2), in: text),
              let latitude = Double(text[first]), let longitude = Double(text[second]) else { return nil }
        let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        return CLLocationCoordinate2DIsValid(coordinate) ? coordinate : nil
    }
}
