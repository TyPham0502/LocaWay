import MapKit
import SwiftUI

struct ContentView: View {
    @ObservedObject var model: SimulationModel
    @ObservedObject var places: PlaceStore
    @ObservedObject var draft: RouteDraft
    @State private var camera: MapCameraPosition = .region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 10.7769, longitude: 106.7009),
        latitudinalMeters: 6000, longitudinalMeters: 6000))
    @State private var visibleRegion: MKCoordinateRegion?
    @StateObject private var address = AddressFinder()
    @Namespace private var mapScope
    @State private var showingStatus = false
    @ObservedObject private var network = NetworkWatcher.shared
    @ObservedObject private var shortcut = AirplaneShortcut.shared
    @State private var showingGuide = false
    @State private var isRepairing = false
    @AppStorage("guideSeen") private var guideSeen = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingPlaces = false
    @State private var showingRoute = false
    @State private var namingFavorite = false
    @State private var favoriteName = ""

    var body: some View {
        MapReader { proxy in
            Map(position: $camera, scope: mapScope) {
                UserAnnotation()
                if let route = model.playback?.route ?? draft.route {
                    MapPolyline(coordinates: route.points).stroke(Color.accentColor, lineWidth: 5)
                }
                // Gọi thẳng tên màu vì bản đồ đã đổi màu nhấn sang xanh cho chấm vị trí.
                // Màu tím luôn là vị trí giả; chấm xanh là vị trí iPhone đang báo.
                if let target = model.target, isHolding {
                    Marker("Đang mô phỏng ở đây", systemImage: "location.fill", coordinate: target).tint(Color("AccentColor"))
                } else if let target = model.target, !isTargetPicked {
                    Marker("Chờ kết nối", systemImage: "wifi.slash", coordinate: target).tint(.gray)
                }
                if let picked = model.picked, !(isHolding && isTargetPicked) {
                    Marker(model.pickedName ?? address.short ?? String(localized: "Vị trí đã chọn"), coordinate: picked).tint(.gray)
                }
            }
            // Nút được đặt riêng ở góc dưới, vừa tầm ngón tay cái.
            .mapControls {}
            .tint(.blue)
            .onMapCameraChange { visibleRegion = $0.region }
            .onTapGesture { point in
                if let coordinate = proxy.convert(point, from: .local) { model.pick(coordinate) }
            }
        }
        .safeAreaInset(edge: .top) { searchBar }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 12) {
                HStack(alignment: .bottom) {
                    BrandBadge()
                    Spacer()
                    VStack(spacing: 10) {
                        MapCompass(scope: mapScope)
                        MapUserLocationButton(scope: mapScope)
                    }
                    .buttonBorderShape(.circle)
                }
                .padding(.horizontal, 4)
                panel
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 14)
        }
        .mapScope(mapScope)
        .task(id: model.picked.map { "\($0.latitude),\($0.longitude)" }) { await address.look(up: model.picked) }
        .sheet(isPresented: $showingPlaces) {
            PlacesView(places: places, region: visibleRegion, origin: model.reported) { coordinate, name in
                model.pick(coordinate, name: name)
                camera = .region(MKCoordinateRegion(center: coordinate, latitudinalMeters: 1500, longitudinalMeters: 1500))
            }
        }
        .sheet(isPresented: $showingRoute) {
            RouteView(draft: draft, places: places, picked: pickedPlace, reported: model.reported, region: visibleRegion,
                      canStart: DeviceLink.isAvailable && model.hasPairing && !model.isBusy) { route in
                camera = .rect(MKPolyline(coordinates: route.points, count: route.points.count).boundingMapRect.insetBy(dx: -2000, dy: -2000))
                Task { await model.startRoute(route, speed: draft.speed, turnsBack: draft.turnsBack) }
            }
        }
        .alert("Lưu điểm yêu thích", isPresented: $namingFavorite) {
            TextField("Tên, ví dụ: Nhà", text: $favoriteName)
            Button("Lưu") {
                if let picked = model.picked { places.addFavorite(name: favoriteName, at: picked) }
            }
            Button("Hủy", role: .cancel) {}
        }
        .sheet(isPresented: $showingStatus) { StatusView(model: model) }
        .onOpenURL { shortcut.handle($0) }
        .onChange(of: model.state) {
            runShortcutIfNeeded()
        }
        .onChange(of: network.isCellularOnly) { runShortcutIfNeeded() }
        .onChange(of: network.hasWiFi, initial: true) { prepareChannel() }
        .onChange(of: network.hasCellular) { prepareChannel() }
        .onAppear { [model] in
            shortcut.needsConnection = { [weak model] in model?.needsNewChannel == true }
            model.onApplied = { places.addRecent(name: $1 ?? address.short, at: $0) }
            // Người mới xem hướng dẫn trước, rồi mới bị hỏi quyền.
            if !guideSeen { showingGuide = true } else { model.start() }
        }
        .fullScreenCover(isPresented: $showingGuide) {
            let isFirst = !guideSeen
            guideSeen = true
            isRepairing = false
            if isFirst { model.start() }
            // Vừa thiết lập xong mà còn Wi-Fi thì chuẩn bị sẵn, để lần đổi đầu tiên không phải chờ.
            prepareChannel()
        } content: { SetupGuide(model: model, alreadyPaired: !guideSeen && model.hasPairing, startsAtPairing: isRepairing) }
        .onChange(of: scenePhase) {
            debugLog("app: \(scenePhase)")
            switch scenePhase {
            case .active:
                model.enterForeground()
                model.refreshSetup()
            case .background: model.enterBackground()
            default: break
            }
            prepareChannel()
            runShortcutIfNeeded()
        }
    }

    private func prepareChannel() {
        if scenePhase == .active, !showingGuide { model.prepareChannel() }
    }

    /// Rớt mạng lúc app nằm nền thì chờ tới khi người dùng mở lại LocaWay mới chạy, vì iOS không cho app nền mở app khác.
    private func runShortcutIfNeeded() {
        guard !SetupMethod.usesWireGuard else { return }
        shortcut.runIfNeeded(isStuck: [.waitingForChannel, .reconnecting].contains(model.state),
                             isCellularOnly: network.isCellularOnly, isAppActive: scenePhase == .active)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Button { showingPlaces = true } label: {
                Label("Tìm địa điểm, tọa độ hoặc link", systemImage: "magnifyingglass")
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                    .padding(.horizontal, 14)
                    .background(.regularMaterial, in: Capsule())
            }
            .foregroundStyle(.secondary)
            Button { showingStatus = true } label: {
                Image(systemName: isReady ? "checklist" : "exclamationmark.triangle.fill")
                    .foregroundStyle(isReady ? Color.accentColor : .orange)
                    .frame(width: 48, height: 48)
                    .background(.regularMaterial, in: Circle())
            }
            .accessibilityLabel("Tình trạng")
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    private var isReady: Bool { model.hasPairing && DeveloperMode.isOn != false }

    /// iPhone đang thật sự báo vị trí giả; lúc chờ kết nối hoặc bị rớt thì không.
    private var isHolding: Bool { model.state == .active || model.state == .restoring }

    /// Điểm đang giả lập (hoặc đang chờ giả lập) chính là điểm người dùng chọn, không có điểm mới nào chờ đổi.
    private var isTargetPicked: Bool {
        guard model.playback == nil, let picked = model.picked, let target = model.target else { return false }
        return picked.latitude == target.latitude && picked.longitude == target.longitude
    }

    /// Chưa ghép đôi thì phải thiết lập trước. Thiếu gói dịch vụ thì chỉ nhắc khi đã lỗi, vì gói có thể đang được gắn sẵn.
    private var showsSetupButton: Bool {
        guard case .failed = model.state else { return !model.hasPairing }
        return model.needsSetup
    }

    private var canStop: Bool { [.active, .waitingForChannel, .downloading, .reconnecting].contains(model.state) }

    private var pickedPlace: Place? {
        model.picked.map { Place(name: model.pickedName ?? address.short ?? Place.text(for: $0), latitude: $0.latitude, longitude: $0.longitude) }
    }

    private func routeControls(_ playback: RoutePlayback) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ProgressView(value: playback.distance, total: playback.route.length)
            HStack {
                Text(playback.isFinished ? "Hết tuyến, \(RouteText.distance(playback.route.length))"
                     : "Còn \(RouteText.distance(playback.remaining)), khoảng \(RouteText.time(playback.remainingTime))")
                    .font(.footnote).monospacedDigit()
                Spacer()
                Menu("\(Int(playback.speed)) km/giờ") {
                    ForEach(SpeedPreset.allCases) { preset in
                        Button("\(preset.title), \(Int(preset.rawValue)) km/giờ") { model.setSpeed(preset.rawValue) }
                    }
                }
                .font(.footnote)
                Button(playback.isPaused ? "Đi tiếp" : "Tạm dừng", systemImage: playback.isPaused ? "play.fill" : "pause.fill") {
                    model.togglePause()
                }
                .labelStyle(.iconOnly)
                .frame(minWidth: 44, minHeight: 44)
                .disabled(playback.isFinished)
            }
        }
    }

    private var favoriteButton: some View {
        let saved = model.picked.flatMap { places.favorite(at: $0) }
        return Button(saved == nil ? "Lưu vào yêu thích" : "Bỏ khỏi yêu thích", systemImage: saved == nil ? "star" : "star.fill") {
            if let saved {
                places.removeFavorite(saved)
            } else {
                favoriteName = model.pickedName ?? address.short ?? ""
                namingFavorite = true
            }
        }
        .disabled(model.picked == nil)
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 4) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.title3.bold()).lineLimit(2)
                    if model.playback == nil, let picked = model.picked {
                        if let line = title == address.short ? address.area : address.full {
                            Text(line).font(.subheadline).lineLimit(2)
                        } else if address.isLoading {
                            Text("Đang tìm địa chỉ…").font(.subheadline).foregroundStyle(.secondary)
                        }
                        if title != Place.text(for: picked) {
                            Text(Place.text(for: picked)).font(.footnote).monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                    HStack(spacing: 6) {
                        if model.isBusy { ProgressView().controlSize(.mini) } else { Circle().fill(statusColor).frame(width: 8, height: 8) }
                        Text(statusText)
                    }
                    .font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Group {
                    favoriteButton
                    Button("Di chuyển theo tuyến", systemImage: "point.topleft.down.to.point.bottomright.curvepath") { showingRoute = true }
                }
                .labelStyle(.iconOnly)
                .font(.title3)
                .frame(width: 44, height: 44)
            }
            if case .failed(let error) = model.state {
                Text(error.summary).font(.footnote).foregroundStyle(.red)
                if error.needsPairing {
                    Button("Ghép đôi lại", systemImage: "key.fill") {
                        isRepairing = true
                        showingGuide = true
                    }
                    .buttonStyle(.bordered)
                }
                DisclosureGroup("Chi tiết kỹ thuật") {
                    Text(error.detail).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.caption).foregroundStyle(.secondary)
                ShareLogButton().font(.footnote)
            }
            if model.state == .reconnecting {
                Text("iPhone có thể đang báo vị trí thật. App đang tự kết nối lại.")
                    .font(.footnote).foregroundStyle(.orange)
            }
            if network.hasWiFi == false, [.waitingForChannel, .reconnecting].contains(model.state) {
                #if LITE
                // WireGuard tự ngừng khi iPhone mất hết mạng, nên cách bật Chế độ máy bay không dùng được.
                Text("Hãy kết nối Wi-Fi. Bản Lite không kết nối được khi chỉ có 4G/5G.").font(.footnote).foregroundStyle(.orange)
                #else
                AirplaneSteps(isAirplaneOn: network.hasCellular == false)
                #endif
            } else if model.state == .waitingForChannel {
                Text("Chưa kết nối được, app đang tự thử lại. Nếu chờ lâu, hãy tắt rồi bật lại Wi-Fi.").font(.footnote)
            }
            if !SetupMethod.usesWireGuard, network.isCellularOnly, shortcut.isReady, model.needsNewChannel, model.state != .connecting {
                Button("Chạy phím tắt LocaWay", systemImage: "airplane") { shortcut.run() }.font(.footnote)
            }
            if model.state == .active, network.hasWiFi == false, network.hasCellular == false {
                Label("Đã đổi xong. Bạn có thể tắt Chế độ máy bay.", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.bold()).foregroundStyle(.green)
            }
            if let playback = model.playback { routeControls(playback) }
            if let reported = model.reported {
                Text(reported.sourceInformation?.isSimulatedBySoftware == true
                     ? "iPhone đang báo: \(Place.text(for: reported.coordinate)) (mô phỏng)"
                     : "iPhone đang báo: \(Place.text(for: reported.coordinate))")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if showsSetupButton {
                Button { showingGuide = true } label: {
                    Label("Thiết lập iPhone", systemImage: "wand.and.stars").bold().frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            HStack {
                if canStop {
                    Button { Task { await model.restore() } } label: {
                        Text(stopTitle).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                if model.hasPairing, !(canStop && (isTargetPicked || model.picked == nil)) {
                    Button { Task { await model.apply() } } label: {
                        Text(canStop ? "Đổi sang đây" : "Đổi vị trí").bold().frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(model.picked == nil || model.isBusy)
                }
            }
            .controlSize(.large)
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .sensoryFeedback(trigger: model.state) { _, state in
            switch state {
            case .active: return .success
            case .failed, .reconnecting: return .warning
            default: return nil
            }
        }
    }

    private var title: String {
        if model.playback != nil { return String(localized: "Theo tuyến đường") }
        guard let picked = model.picked else { return String(localized: "Chọn một nơi") }
        return model.pickedName ?? address.short ?? Place.text(for: picked)
    }

    private var statusColor: Color {
        switch model.state {
        case .active: return isTargetPicked || model.playback != nil ? .accentColor : .orange
        case .failed: return .red
        default: return .gray
        }
    }

    private var statusText: String {
        if !DeviceLink.isAvailable { return String(localized: "Bản xem giao diện, chưa có thư viện kết nối") }
        switch model.state {
        case .connecting: return String(localized: "Đang kết nối…")
        case .waitingForChannel: return String(localized: "Đang chờ kết nối…")
        case .preparing: return String(localized: "Đang chuẩn bị iPhone sau khi khởi động lại…")
        case .downloading: return String(localized: "Đang tải gói dịch vụ của Apple, chỉ cần một lần…")
        case .active:
            if let playback = model.playback {
                return playback.isFinished ? String(localized: "Đã tới nơi, đang giữ vị trí") : playback.isPaused ? String(localized: "Đang tạm dừng") : String(localized: "Đang di chuyển")
            }
            return isTargetPicked ? String(localized: "iPhone đang ở đây (mô phỏng)") : String(localized: "Đang mô phỏng ở điểm khác")
        case .reconnecting: return String(localized: "Mất kết nối, đang thử lại…")
        case .restoring: return String(localized: "Đang khôi phục…")
        case .failed: return String(localized: "Chưa đổi được vị trí")
        case .idle:
            if !model.hasPairing { return String(localized: "Cần thiết lập iPhone trước khi đổi vị trí") }
            return model.picked == nil ? String(localized: "Chạm bản đồ hoặc tìm ở phía trên") : String(localized: "Chưa mô phỏng")
        }
    }

    private var stopTitle: String {
        switch model.state {
        case .waitingForChannel, .downloading: return String(localized: "Hủy")
        case .reconnecting: return String(localized: "Dừng")
        default: return String(localized: "Khôi phục")
        }
    }
}
