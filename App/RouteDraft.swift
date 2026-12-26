import MapKit
import Network
import SwiftUI

enum TravelMode: String, CaseIterable, Identifiable {
    case drive, walk, straight
    var id: Self { self }
    var title: String {
        switch self {
        case .drive: return String(localized: "Đường ô tô")
        case .walk: return String(localized: "Đường đi bộ")
        case .straight: return String(localized: "Đường thẳng")
        }
    }
    var icon: String {
        switch self {
        case .drive: return "car.fill"
        case .walk: return "figure.walk"
        case .straight: return "line.diagonal"
        }
    }
}

/// Một ô trong tuyến; chưa chọn nơi nào thì `place` là nil.
struct RouteStop: Identifiable {
    let id = UUID()
    var place: Place?
    /// Người dùng chọn "Vị trí hiện tại", nên tọa độ phải được cập nhật mỗi lần mở lại.
    var isCurrentLocation = false
}

enum SpeedPreset: Double, CaseIterable, Identifiable {
    case walk = 5, bicycle = 15, motorbike = 35, car = 50
    var id: Self { self }
    var title: String {
        switch self {
        case .walk: return String(localized: "Đi bộ")
        case .bicycle: return String(localized: "Xe đạp")
        case .motorbike: return String(localized: "Xe máy")
        case .car: return String(localized: "Ô tô")
        }
    }
    var icon: String {
        switch self {
        case .walk: return "figure.walk"
        case .bicycle: return "bicycle"
        case .motorbike: return UIImage(systemName: "motorcycle.fill") == nil ? "scooter" : "motorcycle.fill"
        case .car: return "car.fill"
        }
    }
}

/// Tuyến đang soạn. Giữ ngoài màn hình soạn để đóng ra mở lại không mất.
@MainActor
final class RouteDraft: ObservableObject {
    /// Luôn có ít nhất hai ô: điểm đi ở đầu, điểm đến ở cuối.
    @Published private(set) var stops = [RouteStop(), RouteStop()]
    @Published var mode: TravelMode = .drive
    @Published var speed: Double = SpeedPreset.motorbike.rawValue
    @Published var turnsBack = false
    @Published private(set) var route: Route?
    @Published private(set) var importedName: String?
    @Published private(set) var isLoading = false
    @Published private(set) var message: String?
    /// Lỗi lần này sẽ hết nếu đi đường thẳng.
    @Published private(set) var suggestsStraight = false

    /// Đổi khi phải tính lại tuyến.
    var planKey: String { places.map(\.id.uuidString).joined() + mode.rawValue + (importedName ?? "") }

    private var places: [Place] { stops.compactMap(\.place) }

    /// Điểm trên bản đồ đã được đưa vào tuyến ở lần mở trước, để không ghi đè lại khi người dùng đã sửa.
    private var lastOffered: Place?

    func set(_ place: Place, for id: RouteStop.ID, isCurrentLocation: Bool = false) {
        guard let index = stops.firstIndex(where: { $0.id == id }) else { return }
        stops[index].place = place
        stops[index].isCurrentLocation = isCurrentLocation
    }

    /// Gọi mỗi lần mở màn hình tuyến. Tuyến được giữ lại từ lần trước, nên phải cập nhật vị trí hiện tại
    /// và đưa điểm vừa chọn trên bản đồ vào làm điểm đến; nếu không, tuyến cũ bị lỗi sẽ lỗi mãi.
    func prepare(picked: Place?, current: Place?) {
        guard importedName == nil else { return }
        if let current {
            for index in stops.indices where stops[index].isCurrentLocation && stops[index].place?.isSamePlace(as: current.coordinate) != true {
                stops[index].place = current
            }
        }
        guard let picked, lastOffered?.isSamePlace(as: picked.coordinate) != true else { return }
        lastOffered = picked
        // Tuyến nhiều điểm dừng là do người dùng tự xếp, không tự ý đổi.
        guard stops.count == 2, !stops.contains(where: { $0.place?.isSamePlace(as: picked.coordinate) == true }) else { return }
        stops[1] = RouteStop(place: picked)
        if stops[0].place == nil, let current, !current.isSamePlace(as: picked.coordinate) {
            stops[0] = RouteStop(place: current, isCurrentLocation: true)
        }
    }

    /// Thêm ô trống ngay trước điểm đến và trả về mã của nó.
    func addStop() -> RouteStop.ID {
        let stop = RouteStop()
        stops.insert(stop, at: stops.count - 1)
        return stop.id
    }

    /// Bỏ hẳn điểm dừng; điểm đi và điểm đến cuối cùng thì chỉ xóa trống.
    func clear(_ id: RouteStop.ID) {
        guard let index = stops.firstIndex(where: { $0.id == id }) else { return }
        if stops.count > 2 { stops.remove(at: index) } else { stops[index] = RouteStop() }
    }

    /// Bỏ các điểm dừng thêm vào mà người dùng đóng ra không chọn nơi nào.
    func dropEmptyMiddleStops() {
        let last = stops.count - 1
        stops = stops.enumerated().filter { $0.offset == 0 || $0.offset == last || $0.element.place != nil }.map(\.element)
    }

    func move(from source: IndexSet, to target: Int) { stops.move(fromOffsets: source, toOffset: target) }
    func reverse() { stops.reverse() }

    func importGPX(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let imported = Route(points: try GPX.points(in: Data(contentsOf: url))) else {
                throw LinkError(message: String(localized: "File GPX không có đường đi nào."))
            }
            importedName = url.deletingPathExtension().lastPathComponent
            route = imported
            message = nil
        } catch {
            suggestsStraight = false
            message = (error as? LinkError)?.message ?? String(localized: "Không mở được file.")
        }
    }

    func removeImported() {
        importedName = nil
        route = nil
        message = nil
    }

    func plan() async {
        guard importedName == nil else { return }
        route = nil
        message = nil
        suggestsStraight = false
        isLoading = false
        let places = places
        guard places.count >= 2 else { return }
        if mode == .straight {
            route = Route(points: Self.straightLine(places.map(\.coordinate)))
            if route == nil { message = String(localized: "Các điểm dừng đang trùng nhau.") }
            return
        }
        isLoading = true
        do {
            var points: [CLLocationCoordinate2D] = []
            for (start, end) in zip(places, places.dropFirst()) {
                let request = MKDirections.Request()
                request.source = MKMapItem(placemark: MKPlacemark(coordinate: start.coordinate))
                request.destination = MKMapItem(placemark: MKPlacemark(coordinate: end.coordinate))
                request.transportType = mode == .walk ? .walking : .automobile
                let response = try await MKDirections(request: request).calculate()
                guard !Task.isCancelled else { return }
                guard let line = response.routes.first?.polyline else { throw MKError(.directionsNotFound) }
                var leg = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid, count: line.pointCount)
                line.getCoordinates(&leg, range: NSRange(location: 0, length: line.pointCount))
                points += leg
            }
            route = Route(points: points)
            if route == nil { message = String(localized: "Các điểm dừng đang trùng nhau.") }
        } catch {
            guard !Task.isCancelled else { return }
            // Tuyến ra nước ngoài bị trả về cùng mã với lỗi máy chủ, nên phải tự xem máy có mạng hay không.
            let online = await Self.isOnline()
            guard !Task.isCancelled else { return }
            if (error as? MKError)?.code == .loadingThrottled {
                message = String(localized: "Apple Maps đang giới hạn số lần tìm đường. Hãy chờ khoảng một phút rồi thử lại.")
            } else if online {
                message = String(localized: "Apple Maps không có đường đi giữa các điểm này, thường do quá xa hoặc bị ngăn cách bởi biển.")
            } else {
                message = String(localized: "Không tìm được đường vì iPhone đang không có Internet.")
            }
            suggestsStraight = true
        }
        isLoading = false
    }

    /// Đường ngắn nhất trên mặt cầu; nối thẳng hai điểm xa nhau theo kinh độ có thể đi vòng cả trái đất.
    static func straightLine(_ points: [CLLocationCoordinate2D]) -> [CLLocationCoordinate2D] {
        let line = MKGeodesicPolyline(coordinates: points, count: points.count)
        var result = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid, count: line.pointCount)
        line.getCoordinates(&result, range: NSRange(location: 0, length: line.pointCount))
        return result
    }

    /// Phải có Wi-Fi hoặc mạng di động; VPN nội bộ của app không tính là có mạng.
    private static func isOnline() async -> Bool {
        let paths = AsyncStream<NWPath> { continuation in
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { continuation.yield($0) }
            continuation.onTermination = { _ in monitor.cancel() }
            monitor.start(queue: .global())
        }
        for await path in paths {
            return path.status == .satisfied && [.wifi, .cellular, .wiredEthernet].contains { path.usesInterfaceType($0) }
        }
        return false
    }
}

enum RouteText {
    static func distance(_ meters: Double) -> String {
        meters < 1000 ? "\(Int(meters.rounded())) m" : String(format: "%.1f km", meters / 1000)
    }

    static func time(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded(.up))
        return minutes < 60 ? String(localized: "\(max(minutes, 1)) phút") : String(localized: "\(minutes / 60) giờ \(minutes % 60) phút")
    }
}
