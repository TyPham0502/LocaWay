import CoreLocation
import XCTest
@testable import LocaWay

final class PlaceInputTests: XCTestCase {
    private func check(_ text: String, _ latitude: Double, _ longitude: Double, line: UInt = #line) {
        let c = PlaceInput.coordinate(in: text)
        XCTAssertEqual(c?.latitude ?? .nan, latitude, accuracy: 1e-6, text, line: line)
        XCTAssertEqual(c?.longitude ?? .nan, longitude, accuracy: 1e-6, text, line: line)
    }

    func testPlainCoordinates() {
        check("10.7769,106.7009", 10.7769, 106.7009)
        check("  10.7769 ; 106.7009 \n", 10.7769, 106.7009)
        check("(10.7769 106.7009)", 10.7769, 106.7009)
        check("-33.8568, 151.2153", -33.8568, 151.2153)
    }

    func testMapLinks() {
        check("https://www.google.com/maps/@10.77,106.70,15z", 10.77, 106.70)
        check("https://www.google.com/maps?q=10.77,106.70", 10.77, 106.70)
        check("https://www.google.com.vn/maps/search/?api=1&query=10.77%2C106.70", 10.77, 106.70)
        check("https://www.google.com/maps/search/10.77,+106.70?entry=x", 10.77, 106.70)
        check("https://maps.apple.com/?ll=21.0285,105.8542&q=H%E1%BB%93", 21.0285, 105.8542)
        check("https://maps.apple.com/place?coordinate=21.0285,105.8542&name=A", 21.0285, 105.8542)
        check("Xem chỗ này https://maps.google.com/?q=10.77,106.70", 10.77, 106.70)
    }

    func testPlacePinWinsOverCamera() {
        check("https://www.google.com/maps/place/A/@10.1,106.1,17z/data=!3m1!4b1!4m6!3m5!8m2!3d10.7721!4d106.6983", 10.7721, 106.6983)
    }

    func testRejectsNonCoordinates() {
        for text in ["", "Chợ Bến Thành", "123 Lê Lợi", "95.0, 106.0", "10.5, 200", "12 34 56", "https://example.com/?q=10.77,106.70",
                     "https://google.com.evil.example/maps?q=10,106"] {
            XCTAssertNil(PlaceInput.coordinate(in: text), text)
        }
    }

    func testShortLinks() {
        XCTAssertNotNil(PlaceInput.shortLink(in: "https://maps.app.goo.gl/AbC123"))
        XCTAssertNotNil(PlaceInput.shortLink(in: "https://goo.gl/maps/AbC"))
        XCTAssertNil(PlaceInput.shortLink(in: "https://goo.gl/xyz"))
        XCTAssertNil(PlaceInput.shortLink(in: "https://example.com/maps.app.goo.gl"))
    }
}

@MainActor
final class PlaceStoreTests: XCTestCase {
    private let suite = "PlaceStoreTests"
    private var defaults: UserDefaults!
    private let home = CLLocationCoordinate2D(latitude: 10, longitude: 106)

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    func testFavoritesSurviveRestart() {
        let store = PlaceStore(defaults: defaults)
        store.addFavorite(name: " Nhà ", at: home)
        store.rename(store.favorites[0], to: "Nhà mới")
        XCTAssertEqual(PlaceStore(defaults: defaults).favorites.map(\.name), ["Nhà mới"])
    }

    func testNoDuplicateFavoriteNearby() {
        let store = PlaceStore(defaults: defaults)
        store.addFavorite(name: "A", at: home)
        store.addFavorite(name: "B", at: CLLocationCoordinate2D(latitude: 10.00003, longitude: 106))
        store.addFavorite(name: "", at: CLLocationCoordinate2D(latitude: 10.01, longitude: 106))
        XCTAssertEqual(store.favorites.map(\.name), ["A", "10.01000, 106.00000"])
        store.removeFavorite(store.favorites[0])
        XCTAssertNil(store.favorite(at: home))
    }

    func testRecentsOrderLimitAndName() {
        let store = PlaceStore(defaults: defaults)
        for i in 0..<12 { store.addRecent(name: "P\(i)", at: CLLocationCoordinate2D(latitude: Double(i), longitude: 0)) }
        XCTAssertEqual(store.recents.count, 10)
        XCTAssertEqual(store.recents.first?.name, "P11")
        store.addRecent(name: nil, at: CLLocationCoordinate2D(latitude: 5, longitude: 0))
        XCTAssertEqual(store.recents.first?.name, "P5", "Dùng lại điểm cũ thì giữ tên, đưa lên đầu")
        XCTAssertEqual(store.recents.count, 10)
    }

    func testCorruptDataStartsEmpty() {
        defaults.set(Data("hỏng".utf8), forKey: "favorites")
        XCTAssertTrue(PlaceStore(defaults: defaults).favorites.isEmpty)
    }
}
