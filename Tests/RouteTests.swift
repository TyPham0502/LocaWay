import CoreLocation
import XCTest
@testable import LocaWay

final class RouteTests: XCTestCase {
    private func point(_ latitude: Double, _ longitude: Double) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    func testInterpolatesAlongSegments() throws {
        let route = try XCTUnwrap(Route(points: [point(10, 106), point(10.01, 106), point(10.01, 106.01)]))
        XCTAssertEqual(route.position(at: -5).latitude, 10)
        XCTAssertEqual(route.position(at: route.length + 5).longitude, 106.01)
        let firstLeg = CLLocation(latitude: 10, longitude: 106).distance(from: CLLocation(latitude: 10.01, longitude: 106))
        XCTAssertEqual(route.position(at: firstLeg / 2).latitude, 10.005, accuracy: 1e-6)
        XCTAssertEqual(route.position(at: firstLeg).longitude, 106, accuracy: 1e-6)
        let last = route.position(at: firstLeg + (route.length - firstLeg) / 2)
        XCTAssertEqual(last.longitude, 106.005, accuracy: 1e-6)
    }

    func testRejectsDegenerateRoutes() {
        XCTAssertNil(Route(points: []))
        XCTAssertNil(Route(points: [point(10, 106)]))
        XCTAssertNil(Route(points: [point(10, 106), point(10, 106)]))
        XCTAssertNil(Route(points: [point(10, 106), kCLLocationCoordinate2DInvalid]))
        XCTAssertEqual(Route(points: [point(10, 106), point(10, 106), point(11, 106)])?.points.count, 2)
    }

    func testPlaybackStopsAtEnd() throws {
        var playback = RoutePlayback(route: try XCTUnwrap(Route(points: [point(10, 106), point(10.001, 106)])), speed: 36, turnsBack: false)
        playback.advance(by: 2)
        XCTAssertEqual(playback.distance, 20, accuracy: 1e-9)
        playback.isPaused = true
        playback.advance(by: 100)
        XCTAssertEqual(playback.distance, 20, accuracy: 1e-9)
        playback.isPaused = false
        playback.advance(by: 1000)
        XCTAssertTrue(playback.isFinished)
        XCTAssertEqual(playback.position.latitude, 10.001)
    }

    func testPlaybackTurnsBack() throws {
        let route = try XCTUnwrap(Route(points: [point(10, 106), point(10.001, 106)]))
        var playback = RoutePlayback(route: route, speed: 36, turnsBack: true)
        playback.advance(by: (route.length + 30) / 10)
        XCTAssertTrue(playback.goingBack)
        XCTAssertEqual(playback.distance, route.length - 30, accuracy: 1e-6)
        playback.advance(by: route.length / 10)
        XCTAssertFalse(playback.goingBack)
        XCTAssertEqual(playback.distance, 30, accuracy: 1e-6)
        XCTAssertFalse(playback.isFinished)
        // Tuyến rất ngắn so với bước đi vẫn không được văng ra ngoài.
        for _ in 0..<50 {
            playback.advance(by: 37)
            XCTAssertTrue((0...route.length).contains(playback.distance))
        }
    }

    func testGPX() throws {
        func parse(_ body: String) throws -> [CLLocationCoordinate2D] {
            try GPX.points(in: Data("<?xml version=\"1.0\"?><gpx>\(body)</gpx>".utf8))
        }
        let waypoints = "<wpt lat=\"1\" lon=\"1\"/><wpt lat=\"2\" lon=\"2\"/>"
        let track = "<trk><trkseg><trkpt lat=\"10\" lon=\"106\"><ele>5</ele></trkpt><trkpt lat=\"11\" lon=\"107\"/></trkseg></trk>"
        XCTAssertEqual(try parse(waypoints + track).map(\.latitude), [10, 11])
        XCTAssertEqual(try parse(waypoints).map(\.latitude), [1, 2])
        XCTAssertThrowsError(try parse("<wpt lat=\"1\" lon=\"1\"/>"))
        XCTAssertThrowsError(try GPX.points(in: Data("không phải gpx".utf8)))
    }

    func testTexts() {
        XCTAssertEqual(RouteText.distance(950), "950 m")
        XCTAssertEqual(RouteText.distance(12340), "12.3 km")
        XCTAssertEqual(RouteText.time(20), "1 phút")
        XCTAssertEqual(RouteText.time(3900), "1 giờ 5 phút")
    }
}

@MainActor
final class RouteDraftTests: XCTestCase {
    private func place(_ name: String) -> Place { Place(name: name, latitude: 10, longitude: 106) }
    private func names(_ draft: RouteDraft) -> [String?] { draft.stops.map { $0.place?.name } }

    func testPickingOneStopLeavesOthersAlone() {
        let draft = RouteDraft()
        draft.set(place("A"), for: draft.stops[0].id)
        draft.set(place("B"), for: draft.stops[1].id)
        XCTAssertEqual(names(draft), ["A", "B"])
        draft.set(place("C"), for: draft.stops[1].id)
        XCTAssertEqual(names(draft), ["A", "C"], "Chọn lại điểm đến không được đụng tới điểm đi")
    }

    func testAddClearAndReverse() {
        let draft = RouteDraft()
        draft.set(place("A"), for: draft.stops[0].id)
        draft.set(place("B"), for: draft.stops[1].id)
        let middle = draft.addStop()
        XCTAssertEqual(names(draft), ["A", nil, "B"])
        draft.dropEmptyMiddleStops()
        XCTAssertEqual(names(draft), ["A", "B"])
        draft.set(place("lạc"), for: middle)
        XCTAssertEqual(names(draft), ["A", "B"], "Ô đã bỏ thì không nhận kết quả nữa")
        draft.set(place("M"), for: draft.addStop())
        draft.reverse()
        XCTAssertEqual(names(draft), ["B", "M", "A"])
        draft.clear(draft.stops[1].id)
        draft.clear(draft.stops[0].id)
        XCTAssertEqual(names(draft), [nil, "A"], "Luôn còn hai ô")
    }

    private func place(_ name: String, _ latitude: Double, _ longitude: Double) -> Place {
        Place(name: name, latitude: latitude, longitude: longitude)
    }

    func testNewMapPointReplacesOldDestination() {
        let draft = RouteDraft()
        let here = place("Đây", 10.80, 106.71), paris = place("Paris", 48.85, 2.35), near = place("Gần", 10.77, 106.69)
        draft.prepare(picked: paris, current: here)
        XCTAssertEqual(names(draft), ["Đây", "Paris"])
        draft.prepare(picked: near, current: here)
        XCTAssertEqual(names(draft), ["Đây", "Gần"], "Điểm mới trên bản đồ phải thay điểm đến cũ")

        draft.set(place("Tự chọn", 10.70, 106.60), for: draft.stops[1].id)
        draft.prepare(picked: near, current: here)
        XCTAssertEqual(names(draft), ["Đây", "Tự chọn"], "Không ghi đè điểm người dùng vừa sửa")
    }

    func testMapPointLeavesMultiStopRouteAlone() {
        let draft = RouteDraft()
        draft.prepare(picked: place("B", 10.77, 106.69), current: place("A", 10.80, 106.71))
        draft.set(place("M", 10.78, 106.70), for: draft.addStop())
        draft.prepare(picked: place("C", 10.60, 106.50), current: nil)
        XCTAssertEqual(names(draft), ["A", "M", "B"])
    }

    func testCurrentLocationIsRefreshed() {
        let draft = RouteDraft()
        draft.prepare(picked: place("B", 10.77, 106.69), current: place("Đây", 48.85, 2.35))
        draft.prepare(picked: nil, current: place("Đây", 10.80, 106.71))
        XCTAssertEqual(draft.stops[0].place?.latitude, 10.80)
    }

    /// Từ TP.HCM tới San Francisco: đi qua Thái Bình Dương, không vòng qua châu Âu.
    func testStraightLineTakesShortWayAcrossDateLine() throws {
        let line = RouteDraft.straightLine([.init(latitude: 10.77, longitude: 106.70), .init(latitude: 37.77, longitude: -122.42)])
        let route = try XCTUnwrap(Route(points: line))
        XCTAssertEqual(route.length, 12_600_000, accuracy: 200_000)
        for step in 0...2000 {
            let longitude = route.position(at: route.length * Double(step) / 2000).longitude
            XCTAssertTrue(longitude > 106 || longitude < -122, "Đi lạc tới kinh độ \(longitude)")
        }
    }

    func testAddressPartsSkipRepeats() {
        XCTAssertEqual(AddressFinder.parts(["134 Calmette", "Calmette", nil, "", "P. Bến Thành", "Việt Nam"]),
                       ["134 Calmette", "P. Bến Thành", "Việt Nam"])
    }
}
