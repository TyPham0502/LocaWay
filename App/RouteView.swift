import MapKit
import SwiftUI
import UniformTypeIdentifiers

/// Soạn tuyến: chọn điểm đi, điểm đến hoặc nhập GPX, rồi chọn tốc độ.
struct RouteView: View {
    @ObservedObject var draft: RouteDraft
    @ObservedObject var places: PlaceStore
    let picked: Place?
    let reported: CLLocation?
    let region: MKCoordinateRegion?
    let canStart: Bool
    let onStart: (Route) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var editing: EditedStop?
    @State private var importing = false

    /// Ô đang được chọn nơi; giữ đúng mã của ô để kết quả không rơi vào ô khác.
    private struct EditedStop: Identifiable {
        let id: RouteStop.ID
        let title: String
    }

    var body: some View {
        NavigationStack {
            List {
                if let route = draft.route { preview(route) }
                if let name = draft.importedName { importedSection(name) } else { stopsSection; modeSection }
                speedSection
            }
            .listSectionSpacing(16)
            .safeAreaInset(edge: .bottom) { startBar }
            .navigationTitle("Tuyến đường")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Đóng") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    if draft.importedName == nil { Button("Nhập GPX") { importing = true } }
                }
            }
            .onAppear { draft.prepare(picked: picked, current: currentPlace) }
            .task(id: draft.planKey) { await draft.plan() }
            .sheet(item: $editing, onDismiss: draft.dropEmptyMiddleStops) { stop in
                PlacesView(places: places, region: region, origin: reported, title: stop.title, shortcuts: shortcuts) { c, name in
                    let place = Place(name: name ?? Place.text(for: c), latitude: c.latitude, longitude: c.longitude)
                    draft.set(place, for: stop.id, isCurrentLocation: name == Self.currentName)
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [UTType(filenameExtension: "gpx") ?? .xml, .xml]) {
                draft.importGPX($0)
            }
        }
    }

    private static let currentName = String(localized: "Vị trí hiện tại")

    private var currentPlace: Place? {
        reported.map { Place(name: Self.currentName, latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude) }
    }

    private var shortcuts: [PlacesView.Shortcut] {
        var list: [PlacesView.Shortcut] = []
        if let currentPlace { list.append(.init(title: Self.currentName, icon: "location.fill", place: currentPlace)) }
        if let picked { list.append(.init(title: String(localized: "Điểm đang chọn trên bản đồ"), icon: "mappin", place: picked)) }
        return list
    }

    private func preview(_ route: Route) -> some View {
        Section {
            Map(initialPosition: .automatic, interactionModes: []) {
                MapPolyline(coordinates: route.points).stroke(Color.accentColor, lineWidth: 5)
                Marker("Điểm đi", systemImage: "circle.fill", coordinate: route.points[0]).tint(.gray)
                Marker("Điểm đến", systemImage: "flag.fill", coordinate: route.points[route.points.count - 1]).tint(Color.accentColor)
            }
            .frame(height: 170)
            .overlay(alignment: .topLeading) { BrandBadge().padding(8) }
            // Bản đồ chỉ tự căn khung lúc tạo, nên tuyến đổi thì tạo lại.
            .id(draft.planKey)
            .listRowInsets(EdgeInsets())
            .accessibilityLabel("Bản đồ tuyến đường")
        }
    }

    // MARK: Điểm dừng

    private var stopsSection: some View {
        Section {
            ForEach(Array(draft.stops.enumerated()), id: \.element.id) { index, stop in stopRow(stop, index) }
                .onMove(perform: draft.move)
            HStack {
                Button {
                    editing = EditedStop(id: draft.addStop(), title: String(localized: "Chọn điểm dừng"))
                } label: { HStack(spacing: 6) { Image(systemName: "plus"); Text("Thêm điểm dừng") } }
                Spacer()
                Button(action: draft.reverse) { HStack(spacing: 6) { Image(systemName: "arrow.up.arrow.down"); Text("Đảo chiều") } }
                    .disabled(draft.stops.allSatisfy { $0.place == nil })
            }
            .font(.subheadline.weight(.medium))
            .buttonStyle(.borderless)
        } footer: {
            if draft.stops.count > 2 { Text("Nhấn giữ một điểm rồi kéo để đổi thứ tự.") }
        }
    }

    private func stopRow(_ stop: RouteStop, _ index: Int) -> some View {
        let role = role(of: index)
        return HStack(spacing: 14) {
            timeline(index)
            Button { editing = EditedStop(id: stop.id, title: role.pick) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(role.name).font(.caption).foregroundStyle(.secondary)
                    Text(stop.place?.name ?? String(localized: "Chạm để chọn"))
                        .fontWeight(stop.place == nil ? .regular : .semibold)
                        .foregroundStyle(stop.place == nil ? Color.accentColor : .primary)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if stop.place != nil {
                Button(role.clear, systemImage: "xmark.circle.fill") { draft.clear(stop.id) }
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.tertiary)
                    .buttonStyle(.borderless)
                    .frame(width: 44, height: 44)
            }
        }
        .listRowInsets(EdgeInsets(top: 0, leading: 18, bottom: 0, trailing: 6))
    }

    /// Viết trọn từng câu thay vì ghép chữ, vì mỗi ngôn ngữ có trật tự từ khác nhau.
    private func role(of index: Int) -> (name: String, pick: String, clear: String) {
        if index == 0 {
            return (String(localized: "Điểm đi"), String(localized: "Chọn điểm đi"), String(localized: "Xóa điểm đi"))
        }
        if index == draft.stops.count - 1 {
            return (String(localized: "Điểm đến"), String(localized: "Chọn điểm đến"), String(localized: "Xóa điểm đến"))
        }
        return (String(localized: "Điểm dừng \(index)"), String(localized: "Chọn điểm dừng"), String(localized: "Xóa điểm dừng \(index)"))
    }

    /// Đường nối các điểm, chạy suốt chiều cao của hàng để liền mạch với hàng trên và dưới.
    private func timeline(_ index: Int) -> some View {
        let isFirst = index == 0, isLast = index == draft.stops.count - 1
        return ZStack {
            VStack(spacing: 0) {
                Rectangle().fill(isFirst ? .clear : Color.accentColor.opacity(0.3))
                Rectangle().fill(isLast ? .clear : Color.accentColor.opacity(0.3))
            }
            .frame(width: 2)
            Image(systemName: isLast ? "flag.circle.fill" : isFirst ? "circle.circle.fill" : "circle.fill")
                .font(isFirst || isLast ? .title3 : .caption2)
                .foregroundStyle(Color.accentColor)
                .background(Circle().fill(Color(.secondarySystemGroupedBackground)))
        }
        .frame(width: 24)
        .accessibilityHidden(true)
    }

    private func importedSection(_ name: String) -> some View {
        Section("File GPX") {
            Label(name, systemImage: "point.topleft.down.to.point.bottomright.curvepath")
            Button("Bỏ file này", role: .destructive) { draft.removeImported() }
        }
    }

    // MARK: Cách đi và tốc độ

    private var modeSection: some View {
        Section("Đi theo") {
            HStack(spacing: 8) {
                ForEach(TravelMode.allCases) { mode in
                    tile(mode.title, icon: mode.icon, selected: draft.mode == mode) { draft.mode = mode }
                }
            }
            .listRowInsets(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10))
        }
    }

    private var speedSection: some View {
        Section("Tốc độ") {
            HStack(spacing: 8) {
                ForEach(SpeedPreset.allCases) { preset in
                    tile(preset.title, icon: preset.icon, selected: draft.speed == preset.rawValue) { draft.speed = preset.rawValue }
                }
            }
            .listRowInsets(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10))
            .listRowSeparator(.hidden)
            HStack(spacing: 12) {
                Slider(value: Binding(get: { draft.speed }, set: { draft.speed = $0.rounded() }), in: 1...150) { Text("Tốc độ") }
                    .accessibilityValue("\(Int(draft.speed)) km/giờ")
                Text("\(Int(draft.speed)) km/giờ").monospacedDigit().fontWeight(.semibold).frame(minWidth: 88, alignment: .trailing)
            }
            .listRowSeparator(.hidden)
            Toggle(isOn: $draft.turnsBack) {
                Text("Đi lại liên tục")
                Text("Tới cuối tuyến thì quay đầu").font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func tile(_ title: String, icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.title3).frame(height: 24)
                Text(title).font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .padding(.horizontal, 4)
            .foregroundStyle(selected ? Color.white : .primary)
            .background(selected ? Color.accentColor : Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Thanh bắt đầu

    /// Luôn nằm ở đáy để không bị danh sách điểm dừng đẩy khỏi màn hình.
    private var startBar: some View {
        VStack(spacing: 10) {
            if draft.isLoading { HStack { ProgressView(); Text("Đang tìm đường…").foregroundStyle(.secondary) } }
            if let message = draft.message {
                Text(message).font(.callout).foregroundStyle(.red)
                if draft.suggestsStraight {
                    Button("Đi theo đường thẳng", systemImage: TravelMode.straight.icon) { draft.mode = .straight }
                        .buttonStyle(.bordered)
                }
            }
            if let route = draft.route {
                HStack {
                    Label(RouteText.distance(route.length), systemImage: "ruler")
                    Spacer()
                    Label(RouteText.time(route.length / (draft.speed / 3.6)), systemImage: "clock")
                }
                .font(.headline).monospacedDigit()
                if !canStart {
                    Text("Chưa bắt đầu được: xem mục Tình trạng, hoặc chờ app kết nối xong.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            Button {
                if let route = draft.route { onStart(route) }
                dismiss()
            } label: {
                Text("Bắt đầu di chuyển").bold().frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(draft.route == nil || !canStart)
        }
        .padding()
        .background(.bar)
    }
}
