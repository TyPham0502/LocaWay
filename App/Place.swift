import CoreLocation
import Foundation

struct Place: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    let latitude: Double
    let longitude: Double

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
    var coordinateText: String { Self.text(for: coordinate) }

    static func text(for c: CLLocationCoordinate2D) -> String {
        String(format: "%.5f, %.5f", c.latitude, c.longitude)
    }

    /// Lệch dưới khoảng 10 m thì coi là cùng một chỗ, để chạm lại bản đồ không sinh bản trùng.
    func isSamePlace(as other: CLLocationCoordinate2D) -> Bool {
        CLLocation(latitude: latitude, longitude: longitude)
            .distance(from: CLLocation(latitude: other.latitude, longitude: other.longitude)) < 10
    }
}

/// Điểm yêu thích và gần đây, chỉ lưu trên máy.
@MainActor
final class PlaceStore: ObservableObject {
    @Published private(set) var favorites: [Place] { didSet { save(favorites, "favorites") } }
    @Published private(set) var recents: [Place] { didSet { save(recents, "recents") } }

    private static let recentLimit = 10
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        favorites = Self.load(defaults, "favorites")
        recents = Self.load(defaults, "recents")
    }

    func favorite(at coordinate: CLLocationCoordinate2D) -> Place? {
        favorites.first { $0.isSamePlace(as: coordinate) }
    }

    func addFavorite(name: String, at coordinate: CLLocationCoordinate2D) {
        guard favorite(at: coordinate) == nil else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = trimmed.isEmpty ? Place.text(for: coordinate) : trimmed
        favorites.append(Place(name: title, latitude: coordinate.latitude, longitude: coordinate.longitude))
    }

    func removeFavorite(_ place: Place) { favorites.removeAll { $0.id == place.id } }
    func removeRecent(_ place: Place) { recents.removeAll { $0.id == place.id } }

    func rename(_ place: Place, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = favorites.firstIndex(where: { $0.id == place.id }) else { return }
        favorites[index].name = trimmed
    }

    func addRecent(name: String?, at coordinate: CLLocationCoordinate2D) {
        var list = recents
        let known = name ?? favorite(at: coordinate)?.name ?? list.first { $0.isSamePlace(as: coordinate) }?.name
        list.removeAll { $0.isSamePlace(as: coordinate) }
        list.insert(Place(name: known ?? Place.text(for: coordinate), latitude: coordinate.latitude, longitude: coordinate.longitude), at: 0)
        recents = Array(list.prefix(Self.recentLimit))
    }

    private static func load(_ defaults: UserDefaults, _ key: String) -> [Place] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([Place].self, from: data)) ?? []
    }

    private func save(_ places: [Place], _ key: String) {
        defaults.set(try? JSONEncoder().encode(places), forKey: key)
    }
}
