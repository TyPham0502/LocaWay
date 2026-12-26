import CoreLocation
import Foundation

/// Một đường đi gồm nhiều điểm nối nhau, tra được vị trí theo quãng đường đã đi.
struct Route {
    let points: [CLLocationCoordinate2D]
    /// Quãng đường (mét) từ đầu tuyến tới từng điểm.
    private let distances: [Double]

    var length: Double { distances.last ?? 0 }

    /// Trả về nil khi không đủ hai điểm khác nhau để thành một tuyến.
    init?(points: [CLLocationCoordinate2D]) {
        var kept: [CLLocationCoordinate2D] = []
        var distances: [Double] = []
        for point in points where CLLocationCoordinate2DIsValid(point) {
            guard let last = kept.last else {
                kept.append(point)
                distances.append(0)
                continue
            }
            let step = CLLocation(latitude: last.latitude, longitude: last.longitude)
                .distance(from: CLLocation(latitude: point.latitude, longitude: point.longitude))
            // Điểm trùng nhau làm phép chia khi nội suy bị lỗi.
            guard step > 0.01 else { continue }
            kept.append(point)
            distances.append(distances[distances.count - 1] + step)
        }
        guard kept.count >= 2 else { return nil }
        self.points = kept
        self.distances = distances
    }

    func position(at distance: Double) -> CLLocationCoordinate2D {
        if distance <= 0 { return points[0] }
        if distance >= length { return points[points.count - 1] }
        // Tìm nhị phân điểm đầu tiên nằm sau quãng đường này; file GPX có thể có hàng chục nghìn điểm.
        var low = 1, high = distances.count - 1
        while low < high {
            let middle = (low + high) / 2
            if distances[middle] < distance { low = middle + 1 } else { high = middle }
        }
        let start = points[low - 1], end = points[low]
        let part = (distance - distances[low - 1]) / (distances[low] - distances[low - 1])
        // Đi qua đường đổi ngày thì kinh độ nhảy từ 180 sang -180; lấy phía ngắn để không chạy ngược vòng trái đất.
        let turn = (end.longitude - start.longitude).remainder(dividingBy: 360)
        return CLLocationCoordinate2D(latitude: start.latitude + (end.latitude - start.latitude) * part,
                                      longitude: (start.longitude + turn * part).remainder(dividingBy: 360))
    }
}

/// Trạng thái đang đi trên một tuyến.
struct RoutePlayback {
    let route: Route
    /// km/giờ
    var speed: Double
    /// Tới cuối tuyến thì quay đầu đi ngược lại, thay vì dừng.
    var turnsBack: Bool
    var isPaused = false
    private(set) var distance: Double = 0
    private(set) var goingBack = false

    init(route: Route, speed: Double, turnsBack: Bool) {
        self.route = route
        self.speed = speed
        self.turnsBack = turnsBack
    }

    var position: CLLocationCoordinate2D { route.position(at: distance) }
    var isFinished: Bool { !turnsBack && !goingBack && distance >= route.length }
    var isMoving: Bool { !isPaused && !isFinished }
    var remaining: Double { goingBack ? distance : route.length - distance }
    var remainingTime: TimeInterval { remaining / (speed / 3.6) }

    mutating func advance(by seconds: TimeInterval) {
        guard isMoving, seconds > 0 else { return }
        let step = speed / 3.6 * seconds
        if goingBack {
            distance -= step
            if distance <= 0 {
                distance = turnsBack ? min(-distance, route.length) : 0
                goingBack = false
            }
        } else {
            distance += step
            if distance >= route.length {
                distance = turnsBack ? max(2 * route.length - distance, 0) : route.length
                goingBack = turnsBack
            }
        }
    }
}
