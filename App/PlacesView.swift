import MapKit
import SwiftUI

/// Tìm địa điểm, dán tọa độ hoặc link, và chọn từ điểm yêu thích, gần đây.
struct PlacesView: View {
    @ObservedObject var places: PlaceStore
    /// Khu vực đang xem trên bản đồ, để ưu tiên kết quả ở gần.
    let region: MKCoordinateRegion?
    /// Nơi iPhone đang báo, để tính khoảng cách tới từng kết quả.
    var origin: CLLocation?
    var title = String(localized: "Chọn địa điểm")
    /// Lối chọn nhanh khi soạn tuyến: vị trí hiện tại, điểm đang chọn trên bản đồ.
    var shortcuts: [Shortcut] = []
    let onPick: (CLLocationCoordinate2D, String?) -> Void

    struct Shortcut: Identifiable {
        let title: String
        let icon: String
        let place: Place
        var id: String { title }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [Place] = []
    @State private var addresses: [UUID: String] = [:]
    @State private var message: String?
    @State private var searching = false
    @State private var renaming: Place?
    @State private var newName = ""

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            List {
                if trimmed.isEmpty { savedPlaces } else { searchResults }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Tên, tọa độ hoặc link bản đồ")
            .autocorrectionDisabled()
            .toolbar { Button("Đóng") { dismiss() } }
            .task(id: query) { await search() }
            .alert("Đổi tên", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField("Tên", text: $newName)
                Button("Lưu") { if let renaming { places.rename(renaming, to: newName) } }
                Button("Hủy", role: .cancel) {}
            }
        }
    }

    @ViewBuilder private var savedPlaces: some View {
        if !shortcuts.isEmpty {
            Section {
                ForEach(shortcuts) { shortcut in
                    Button {
                        onPick(shortcut.place.coordinate, shortcut.place.name)
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: shortcut.icon).foregroundStyle(Color.accentColor).frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(shortcut.title)
                                if shortcut.place.name != shortcut.title {
                                    Text(shortcut.place.name).font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .tint(.primary)
                }
            }
        }
        if places.favorites.isEmpty && places.recents.isEmpty && shortcuts.isEmpty {
            ContentUnavailableView("Chưa có địa điểm nào", systemImage: "star",
                                   description: Text("Tìm ở ô phía trên, hoặc chạm bản đồ rồi bấm ngôi sao để lưu."))
        }
        if !places.favorites.isEmpty {
            Section("Yêu thích") {
                ForEach(places.favorites) { place in
                    row(place, icon: "star.fill", subtitle: place.coordinateText)
                        .swipeActions {
                            Button("Xóa", role: .destructive) { places.removeFavorite(place) }
                            Button("Đổi tên") { newName = place.name; renaming = place }
                        }
                }
            }
        }
        if !places.recents.isEmpty {
            Section {
                ForEach(places.recents) { place in
                    row(place, icon: "clock", subtitle: place.coordinateText)
                        .swipeActions { Button("Xóa", role: .destructive) { places.removeRecent(place) } }
                }
            } header: { Text("Gần đây") } footer: { distanceNote }
        }
    }

    @ViewBuilder private var searchResults: some View {
        if searching { HStack { ProgressView(); Text("Đang tìm…").foregroundStyle(.secondary) } }
        if let message { Text(message).foregroundStyle(.secondary) }
        if !results.isEmpty {
            Section {
                ForEach(results) { row($0, icon: "mappin.circle.fill", subtitle: addresses[$0.id] ?? $0.coordinateText) }
            } footer: { distanceNote }
        }
    }

    @ViewBuilder private var distanceNote: some View {
        if origin != nil { Text("Khoảng cách theo đường chim bay, tính từ vị trí iPhone đang báo.") }
    }

    private func distance(to place: Place) -> String? {
        origin.map { String(localized: "Cách \(RouteText.distance($0.distance(from: CLLocation(latitude: place.latitude, longitude: place.longitude))))") }
    }

    private func row(_ place: Place, icon: String, subtitle: String) -> some View {
        Button {
            onPick(place.coordinate, place.name == place.coordinateText ? nil : place.name)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon).foregroundStyle(Color.accentColor).frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name).foregroundStyle(.primary)
                    if subtitle != place.name { Text(subtitle).font(.footnote).foregroundStyle(.secondary) }
                    if let distance = distance(to: place) {
                        Label(distance, systemImage: "arrow.triangle.turn.up.right.diamond")
                            .labelStyle(.titleOnly).font(.footnote.weight(.medium)).foregroundStyle(Color.accentColor)
                    }
                }
            }
        }
        .tint(.primary)
    }

    private func search() async {
        results = []
        addresses = [:]
        message = nil
        searching = false
        let text = trimmed
        guard !text.isEmpty else { return }
        if let coordinate = PlaceInput.coordinate(in: text) { return show(coordinate) }

        // Chờ người dùng gõ xong; gõ tiếp thì .task(id:) hủy lượt này.
        try? await Task.sleep(for: .milliseconds(400))
        guard !Task.isCancelled else { return }
        searching = true
        defer { if !Task.isCancelled { searching = false } }

        do {
            if let link = PlaceInput.shortLink(in: text) {
                let coordinate = try await PlaceInput.resolve(link)
                guard !Task.isCancelled else { return }
                if let coordinate { show(coordinate) } else { message = String(localized: "Link này không có tọa độ. Hãy thử tìm theo tên.") }
                return
            }
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = text
            if let region { request.region = region }
            let items = try await MKLocalSearch(request: request).start().mapItems
            guard !Task.isCancelled else { return }
            results = items.map { item in
                let c = item.placemark.coordinate
                let place = Place(name: item.name ?? Place.text(for: c), latitude: c.latitude, longitude: c.longitude)
                addresses[place.id] = item.placemark.title
                return place
            }
            if results.isEmpty { message = String(localized: "Không tìm thấy địa điểm nào.") }
        } catch {
            guard !Task.isCancelled else { return }
            let notFound = (error as? MKError)?.code == .placemarkNotFound
            message = notFound ? String(localized: "Không tìm thấy địa điểm nào.") : String(localized: "Không tìm được. Hãy kiểm tra Internet rồi thử lại.")
        }
    }

    private func show(_ c: CLLocationCoordinate2D) {
        results = [Place(name: Place.text(for: c), latitude: c.latitude, longitude: c.longitude)]
    }
}
