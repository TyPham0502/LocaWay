import CoreLocation
import Foundation

/// Đọc các điểm trong file GPX. Ưu tiên đường đã ghi (trk), rồi tuyến (rte), cuối cùng là điểm đánh dấu (wpt).
enum GPX {
    static func points(in data: Data) throws -> [CLLocationCoordinate2D] {
        let reader = Reader()
        let parser = XMLParser(data: data)
        parser.delegate = reader
        guard parser.parse() else { throw LinkError(message: String(localized: "File GPX bị lỗi, không đọc được.")) }
        let found = [reader.track, reader.route, reader.waypoints].first { $0.count >= 2 }
        guard let found else { throw LinkError(message: String(localized: "File GPX không có đường đi nào.")) }
        return found
    }

    private final class Reader: NSObject, XMLParserDelegate {
        var track: [CLLocationCoordinate2D] = []
        var route: [CLLocationCoordinate2D] = []
        var waypoints: [CLLocationCoordinate2D] = []

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]) {
            guard let latitude = attributes["lat"].flatMap(Double.init), let longitude = attributes["lon"].flatMap(Double.init) else { return }
            let point = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
            guard CLLocationCoordinate2DIsValid(point) else { return }
            // Một số app ghi tên thẻ kèm tiền tố, ví dụ "gpx:trkpt".
            switch name.split(separator: ":").last {
            case "trkpt": track.append(point)
            case "rtept": route.append(point)
            case "wpt": waypoints.append(point)
            default: break
            }
        }
    }
}
