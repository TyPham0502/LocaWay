import CoreLocation
import Foundation

@MainActor
final class SimulationModel: NSObject, ObservableObject, CLLocationManagerDelegate {
    enum State: Equatable {
        case idle, connecting, waitingForChannel, preparing, downloading, active, reconnecting, restoring
        case failed(UserFacingError)
    }

    @Published private(set) var state: State = .idle {
        didSet {
            debugLog("\(state)")
        }
    }
    @Published private(set) var hasPairing: Bool
    /// Tăng mỗi lần nhận khóa từ máy tính, để biết đã ghép lại xong dù trước đó đã có khóa.
    @Published private(set) var keysReceived = 0
    /// Chỉ cần tệp ghép đôi; iPhone thiếu gói dịch vụ thì app tự tải lúc kết nối.
    var needsSetup: Bool { !hasPairing }
    /// Vị trí iOS thực sự báo cho app, dùng để kiểm chứng việc giả lập có hiệu lực.
    @Published private(set) var reported: CLLocation?
    @Published private(set) var canReadLocation = false
    @Published private(set) var locationDenied = false
    @Published private(set) var picked: CLLocationCoordinate2D?
    @Published private(set) var pickedName: String?
    /// Gọi mỗi khi bắt đầu giả lập một điểm, để lưu vào danh sách gần đây.
    var onApplied: ((CLLocationCoordinate2D, String?) -> Void)?

    private let services: SimulationServices
    private var link: LocationLink
    /// Điểm đang giả lập; khác với `picked` khi người dùng chạm điểm mới mà chưa bấm đổi.
    @Published private(set) var target: CLLocationCoordinate2D?
    /// Khác nil khi đang đi theo tuyến.
    @Published private(set) var playback: RoutePlayback?
    private let locationManager = CLLocationManager()
    private var holdTask: Task<Void, Never>?
    private var waitCancelled = false
    /// Kênh còn mở sau khi khôi phục. Khi chỉ có 4G/5G, iOS từ chối kết nối mới nhưng kênh đã mở vẫn dùng được,
    /// nên giữ lại để lần đổi sau không phải bật Chế độ máy bay.
    @Published private(set) var channelReady = false
    private var prepareTask: Task<Void, Never>?
    private var idleTask: Task<Void, Never>?
    private var restoredAt = Date.distantPast
    private var resentAt = Date.distantPast
    private var downloadTask: Task<Void, Error>?
    private var lastScanError: Error?
    /// Cổng của dịch vụ khác, đã thử và không trả lời đúng; bỏ qua trong lần chờ này.
    private var rejectedPorts: Set<UInt16> = []
    private var lastAdvertised: [UInt16] = []
    /// Số lần liên tiếp iPhone nhận kết nối ở đúng cổng ghép đôi rồi từ chối.
    private var refusals = 0
    private static let refusalLimit = 3
    private static let portKey = "lastPairingPort"

    var isBusy: Bool { [.connecting, .waitingForChannel, .preparing, .downloading, .reconnecting, .restoring].contains(state) }

    /// Đang phải mở kết nối mới, thứ mà iOS từ chối khi chỉ có 4G/5G.
    var needsNewChannel: Bool { [.connecting, .waitingForChannel, .reconnecting].contains(state) }

    init(services: SimulationServices) {
        self.services = services
        link = services.makeLink()
        _ = services.receiveKey()
        hasPairing = services.hasPairing()
        super.init()
        locationManager.delegate = self
    }

    func pick(_ coordinate: CLLocationCoordinate2D, name: String? = nil) {
        picked = coordinate
        pickedName = name
    }

    /// Xem lại tệp trên máy, vì Mac có thể chép vào lúc app đang mở.
    func refreshSetup() {
        if services.receiveKey() { keysReceived += 1 }
        let pairing = services.hasPairing()
        if hasPairing != pairing { hasPairing = pairing }
    }

    func requestLocation() { locationManager.requestWhenInUseAuthorization() }

    /// Giữ app chạy khi người dùng sang Cài đặt nhập mã; không đụng tới khi đang mô phỏng.
    func keepAliveForPairing(_ on: Bool) {
        guard target == nil else { return }
        keepRunningInBackground(on)
    }

    func start() {
        requestLocation()
        debugLog("Chế độ nhà phát triển: \(DeveloperMode.isOn.map { $0 ? "bật" : "tắt" } ?? "không rõ")")
        #if DEBUG
        // Tự kiểm thử qua cáp: truyền "-autotest vĩ,kinh [-delay giây]" khi mở app.
        if let value = UserDefaults.standard.string(forKey: "autotest") {
            let parts = value.split(separator: ",").compactMap { Double($0) }
            if parts.count == 2 {
                pick(CLLocationCoordinate2D(latitude: parts[0], longitude: parts[1]))
                let delay = UserDefaults.standard.double(forKey: "delay")
                Task {
                    try? await Task.sleep(for: .seconds(delay))
                    await apply()
                    let limit = UserDefaults.standard.double(forKey: "restoreafter")
                    guard limit > 0 else { return }
                    try? await Task.sleep(for: .seconds(limit))
                    logDistance(to: parts, "trước khi khôi phục")
                    await restore()
                    for _ in 1...4 {
                        try? await Task.sleep(for: .seconds(8))
                        logDistance(to: parts, "sau khi khôi phục")
                    }
                    // "-again giây": đổi lại lần nữa sau khi khôi phục, để thử kênh được giữ.
                    let again = UserDefaults.standard.double(forKey: "again")
                    guard again > 0 else { return }
                    try? await Task.sleep(for: .seconds(again))
                    await apply()
                    try? await Task.sleep(for: .seconds(3))
                    await restore()
                }
            }
        }
        #endif
    }

    /// Mở kênh sẵn lúc iOS còn cho phép, để ra ngoài chỉ có 4G/5G vẫn đổi được vị trí ngay.
    /// iPhone thiếu gói dịch vụ thì tải luôn, để lần đổi vị trí đầu tiên không phải chờ.
    /// Việc này chạy ngầm: lỗi gì thì thôi, khi người dùng bấm Đổi vị trí app sẽ báo rõ.
    func prepareChannel() {
        guard state == .idle, prepareTask == nil, hasPairing, channelReady || services.canOpenChannel(),
              !services.developerModeIsOff() else { return }
        prepareTask = Task {
            defer { prepareTask = nil }
            if channelReady {
                if (try? await link.clear()) != nil { return }
                debugLog("kết nối sẵn: kênh cũ đã đóng")
                replaceLink()
            }
            guard services.canOpenChannel(), await services.vpn.canStartQuietly() else { return }
            do {
                do {
                    try await connectQuietly()
                } catch let error as LinkError where error.kind == .missingImage {
                    try await downloadQuietly()
                    try await connectQuietly()
                }
                debugLog("kết nối sẵn: xong")
            } catch {
                debugLog("kết nối sẵn: \(error.localizedDescription)")
                replaceLink()
                // Người dùng có thể vừa bấm Đổi vị trí; khi đó VPN đang cần dùng.
                if state == .idle { services.vpn.stop() }
            }
        }
    }

    /// iOS cho app ngủ khi rời ra nền, và khoảng 30 giây sau iPhone đóng kênh. Vì vậy giữ app thức một thời gian,
    /// để kênh mở lúc có Wi-Fi còn dùng được khi ra ngoài. Dùng định vị thô cho đỡ tốn pin.
    func enterBackground() {
        guard state == .idle, channelReady || prepareTask != nil, idleTask == nil else { return }
        locationManager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        keepRunningInBackground(true)
        debugLog("giữ kênh ở nền")
        idleTask = Task {
            let limit = services.now().addingTimeInterval(Self.idleLimit)
            while !Task.isCancelled, state == .idle, services.now() < limit {
                try? await services.sleep(20)
                prepareChannel()
                await prepareTask?.value
            }
            guard !Task.isCancelled, state == .idle else { return }
            debugLog("thôi giữ kênh ở nền")
            keepRunningInBackground(false)
        }
    }

    func enterForeground() {
        guard let idleTask else { return }
        idleTask.cancel()
        self.idleTask = nil
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        if state == .idle { keepRunningInBackground(false) }
    }

    private static let idleLimit: TimeInterval = 2 * 60 * 60

    private func connectQuietly() async throws {
        try await services.vpn.start()
        lastAdvertised = await services.advertisedPorts()
        let endpoints = await services.openEndpoints(lastAdvertised)
        guard !endpoints.isEmpty else { throw LinkError(message: "chưa có đường", kind: .channelClosed) }
        let used = try await link.connect(pairing: services.loadPairing(), endpoints: endpoints) {}
        UserDefaults.standard.set(Int(used.port), forKey: Self.portKey)
        channelReady = true
    }

    private func downloadQuietly() async throws {
        let task = Task { [services] in try await services.downloadImage() }
        downloadTask = task
        defer { downloadTask = nil }
        // Người dùng bấm Đổi vị trí trong lúc này thì phải thấy là đang tải.
        if state == .connecting { state = .downloading }
        try await task.value
        if task.isCancelled { throw CancellationError() }
    }

    func importPairing(_ result: Result<URL, Error>) {
        do {
            try PairingStore.importFile(at: result.get())
            hasPairing = true
            state = .idle
        } catch {
            state = .failed(UserFacingError(error))
        }
    }

    func apply() async {
        guard let point = picked else { return }
        let name = pickedName
        if await begin(at: point, playback: nil) { onApplied?(point, name) }
    }

    func startRoute(_ route: Route, speed: Double, turnsBack: Bool) async {
        let playback = RoutePlayback(route: route, speed: speed, turnsBack: turnsBack)
        if await begin(at: playback.position, playback: playback) {
            // Bỏ điểm cũ để nút đổi vị trí không hiện ra, tránh bấm nhầm làm mất tuyến.
            picked = nil
            pickedName = nil
        }
    }

    func togglePause() { playback?.isPaused.toggle() }
    func setSpeed(_ speed: Double) { playback?.speed = speed }

    @discardableResult
    private func begin(at point: CLLocationCoordinate2D, playback newPlayback: RoutePlayback?) async -> Bool {
        guard !isBusy else { return false }
        let wasActive = state == .active
        holdTask?.cancel()
        playback = newPlayback
        target = point
        state = .connecting
        do {
            if wasActive {
                try await link.set(latitude: point.latitude, longitude: point.longitude)
            } else {
                if services.developerModeIsOff() {
                    throw LinkError(message: String(localized: "Chế độ nhà phát triển đang tắt"), kind: .developerModeOff)
                }
                // Phải xin trước khi kết nối: người dùng có thể khóa máy hay sang Cài đặt bật Chế độ máy bay,
                // lúc đó iOS treo app và việc kết nối đứng im.
                keepRunningInBackground(true)
                waitCancelled = false
                if downloadTask != nil { state = .downloading }
                await prepareTask?.value
                if waitCancelled { throw CancellationError() }
                state = .connecting
                if try await !reuseChannel(at: point) {
                    try await services.vpn.start()
                    try await openChannel()
                    try await link.set(latitude: point.latitude, longitude: point.longitude)
                }
            }
        } catch {
            guard wasActive else {
                fail(error)
                return false
            }
            // Kênh cũ đã chết lúc chọn điểm mới: vòng giữ vị trí sẽ gặp lại lỗi này và tự kết nối lại.
            debugLog("đổi điểm lỗi: \(error.localizedDescription)")
        }
        keepRunningInBackground(true)
        state = .active
        hold()
        await services.alerts.requestPermission()
        return true
    }

    /// Kênh cũ có thể đã chết lúc app bị iOS treo; khi đó trả về false để kết nối lại từ đầu.
    private func reuseChannel(at point: CLLocationCoordinate2D) async throws -> Bool {
        guard channelReady else { return false }
        do {
            try await link.set(latitude: point.latitude, longitude: point.longitude, timeout: 4)
            debugLog("dùng lại kênh đang mở")
            return true
        } catch {
            debugLog("kênh cũ đã đóng: \(error.localizedDescription)")
            replaceLink()
            return false
        }
    }

    /// Khi chỉ có mạng di động, iOS từ chối kết nối mới; kết nối đã mở thì vẫn giữ được khi đổi mạng.
    /// Vì vậy giữ VPN và thử lại, để người dùng tắt mạng di động trong chốc lát.
    private func openChannel() async throws {
        let pairing = try services.loadPairing()
        lastScanError = nil
        rejectedPorts = []
        refusals = 0
        if try await connectOnce(pairing: pairing) { return }
        waitCancelled = false
        state = .waitingForChannel
        let deadline = services.now().addingTimeInterval(120)
        var attempt = 0
        while services.now() < deadline {
            // Thử dày bằng cổng đã biết để Chế độ máy bay chỉ phải bật một hai giây; thỉnh thoảng mới dò lại, mất 3 giây.
            try await services.sleep(1)
            attempt += 1
            if waitCancelled { throw CancellationError() }
            // Đổi mạng có thể làm VPN tắt; bật lại được thì tốt, không thì vòng sau thử tiếp.
            try? await services.vpn.start()
            if try await connectOnce(pairing: pairing, knownPorts: attempt % 10 == 0 ? [] : lastAdvertised) {
                if waitCancelled { throw CancellationError() }
                return
            }
            // Đúng cổng mà cứ bị từ chối thì khóa ghép đôi đã hỏng, chờ thêm hay đổi mạng đều vô ích.
            if refusals >= Self.refusalLimit, let lastScanError { throw lastScanError }
        }
        let detail = lastScanError.map { " " + String(localized: "Chi tiết: \($0.localizedDescription)") } ?? ""
        throw LinkError(message: String(localized: "Không mở được kênh kết nối. Hãy bật Wi-Fi rồi thử lại.\(detail)"), kind: .channelClosed)
    }

    /// Trả về false khi chưa có đường nào kết nối được, để nơi gọi chờ rồi thử lại.
    private func connectOnce(pairing: Data, knownPorts: [UInt16] = [], downloaded: Bool = false) async throws -> Bool {
        var ports = knownPorts
        if ports.isEmpty {
            ports = await services.advertisedPorts()
            lastAdvertised = ports
            debugLog("Bonjour: \(ports)")
        }
        let advertised = !ports.isEmpty
        let saved = UInt16(clamping: UserDefaults.standard.integer(forKey: Self.portKey))
        if saved > 0, !ports.contains(saved) { ports.append(saved) }

        var endpoints = await services.openEndpoints(ports)
        if endpoints.isEmpty, !advertised {
            // Cổng cũ hết hiệu lực sau khi khởi động lại máy, phải quét tìm cổng mới.
            // Đã biết cổng từ Bonjour mà vẫn bị từ chối thì do mạng, quét chỉ trúng dịch vụ khác.
            ports = await services.scanPorts().filter { !rejectedPorts.contains($0) }
            endpoints = await services.openEndpoints(ports)
        }
        debugLog("đường đang mở: \(endpoints.map(\.label))")
        guard !endpoints.isEmpty else {
            refusals = 0
            return false
        }

        // Người dùng có thể đã bấm dừng trong lúc dò cổng.
        try Task.checkCancellation()
        let current = link
        do {
            let used = try await current.connect(pairing: pairing, endpoints: endpoints) { [weak self] in
                Task { @MainActor in
                    guard let self, [.connecting, .waitingForChannel].contains(self.state) else { return }
                    self.state = .preparing
                }
            }
            if Task.isCancelled {
                current.abandon()
                throw CancellationError()
            }
            debugLog("kết nối qua \(used.label)")
            UserDefaults.standard.set(Int(used.port), forKey: Self.portKey)
            channelReady = true
            return true
        } catch let error as LinkError where error.kind == .missingImage && !downloaded {
            // Có bản iOS sẵn dịch vụ đổi vị trí (đã thấy ở 26.1), nên chỉ tải gói khi iPhone thật sự thiếu.
            try await downloadImage()
            return try await connectOnce(pairing: pairing, downloaded: true)
        } catch let error as LinkError where error.tunnelOpened || error.kind == .noResponse {
            throw error
        } catch let error as CancellationError {
            throw error
        } catch {
            // Giữ lỗi để hiện nếu chờ mãi không được.
            lastScanError = error
            refusals = advertised && (error as? LinkError)?.kind == .tunnel ? refusals + 1 : 0
            rejectedPorts.formUnion(endpoints.map(\.port))
            return false
        }
    }

    private func downloadImage() async throws {
        let before = state
        if before != .reconnecting { state = .downloading }
        let task = Task { [services] in try await services.downloadImage() }
        downloadTask = task
        defer { downloadTask = nil }
        // Đang kết nối lại thì nút dừng hủy tác vụ bên ngoài, nên phải chuyển lệnh hủy vào việc tải.
        try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
        try Task.checkCancellation()
        if task.isCancelled { throw CancellationError() }
        if before != .reconnecting { state = .preparing }
    }

    func restore() async {
        switch state {
        case .downloading:
            waitCancelled = true
            downloadTask?.cancel()
        case .waitingForChannel:
            waitCancelled = true
        case .reconnecting:
            // Kênh đã mất nên không còn gì để khôi phục, chỉ cần thôi kết nối lại.
            shutDown()
            state = .idle
        case .active:
            holdTask?.cancel()
            state = .restoring
            do {
                try await link.clear()
                endSimulation()
                refreshReported()
                state = .idle
            } catch {
                fail(error)
            }
        default:
            break
        }
    }

    /// Gửi lại đều đặn để phát hiện mất kết nối; nếu không, app vẫn báo "đang giả lập" khi vị trí đã về thật.
    private func hold() {
        holdTask?.cancel()
        holdTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                services.alerts.renewWatchdog()
                do {
                    let before = self.services.now()
                    // Đang đi thì cập nhật mỗi giây cho mượt; đứng yên thì chỉ cần giữ kết nối.
                    try await self.services.sleep(self.playback?.isMoving == true ? 1 : 5)
                    // iOS có thể treo app một lúc; không nhảy cóc bù quãng đường đã lỡ.
                    self.advanceRoute(by: min(self.services.now().timeIntervalSince(before), 3))
                    guard let target = self.target else { return }
                    self.dropLinkIfTesting()
                    try await self.link.set(latitude: target.latitude, longitude: target.longitude)
                } catch {
                    if Task.isCancelled { return }
                    debugLog("mất kết nối: \(error.localizedDescription)")
                    guard let target = self.target, await self.reconnect(to: target) else { return }
                }
            }
        }
    }

    private func advanceRoute(by seconds: TimeInterval) {
        guard var moving = playback, moving.isMoving else { return }
        moving.advance(by: seconds)
        playback = moving
        target = moving.position
    }

    /// Trả về false khi bị hủy hoặc đã bỏ cuộc.
    private func reconnect(to target: CLLocationCoordinate2D) async -> Bool {
        state = .reconnecting
        let lostAt = services.now()
        var alerted = false
        var delay = 1.0
        var networkChanged = false
        var lastError: Error = LinkError(message: String(localized: "Mất kết nối"), kind: .channelClosed)
        lastScanError = nil
        rejectedPorts = []
        replaceLink()

        while services.now().timeIntervalSince(lostAt) < Self.reconnectLimit {
            services.alerts.renewWatchdog()
            do {
                try Task.checkCancellation()
                try await services.vpn.start()
                if try await connectOnce(pairing: services.loadPairing(), knownPorts: networkChanged ? lastAdvertised : []) {
                    try await link.set(latitude: target.latitude, longitude: target.longitude)
                    try Task.checkCancellation()
                    state = .active
                    if alerted { services.alerts.recovered() }
                    return true
                }
            } catch {
                if Task.isCancelled { return false }
                debugLog("kết nối lại lỗi: \(error.localizedDescription)")
                lastError = error
                replaceLink()
            }
            // Rớt vài giây rồi có lại thì không cần làm phiền người dùng.
            if !alerted, services.now().timeIntervalSince(lostAt) > 10 {
                alerted = true
                services.alerts.lost()
            }
            networkChanged = await pause(delay)
            if Task.isCancelled { return false }
            delay = networkChanged ? 1 : min(delay * 2, 30)
        }
        services.alerts.gaveUp()
        fail(lastError)
        return false
    }

    /// Chờ, nhưng thôi chờ ngay khi mạng đổi: người dùng có thể chỉ bật Chế độ máy bay hay Wi-Fi trong vài giây.
    private func pause(_ seconds: Double) async -> Bool {
        let before = services.networkChanges()
        var left = seconds
        while left > 0, !Task.isCancelled {
            try? await services.sleep(min(left, 1))
            if services.networkChanges() != before { return true }
            left -= 1
        }
        return false
    }

    private static let reconnectLimit: TimeInterval = 30 * 60

    private func fail(_ error: Error) {
        shutDown()
        state = error is CancellationError ? .idle : .failed(UserFacingError(error))
    }

    private func shutDown() {
        endSimulation()
        replaceLink()
        services.vpn.stop()
    }

    /// Thôi mô phỏng nhưng giữ kênh và VPN. VPN tự tắt khi lâu không dùng, xem PacketTunnelProvider.
    private func endSimulation() {
        holdTask?.cancel()
        target = nil
        playback = nil
        keepRunningInBackground(false)
        services.alerts.cancelWatchdog()
    }

    /// Máy nằm yên thì iOS có thể lâu mới gửi vị trí mới, làm app cứ hiện điểm giả sau khi đã khôi phục.
    /// Bỏ vị trí cũ và yêu cầu đo lại ngay.
    private func refreshReported() {
        restoredAt = Date()
        reported = nil
        guard canReadLocation else { return }
        locationManager.stopUpdatingLocation()
        locationManager.startUpdatingLocation()
    }

    /// Khoảng 30 giây sau khi app bị tắt, iPhone mới dọn kết nối cũ và xóa luôn vị trí giả mà lần mở app sau vừa đặt.
    /// Thấy iPhone báo vị trí thật lúc đang mô phỏng thì đặt lại ngay, không chờ lượt gửi định kỳ.
    private func resendTarget() {
        guard state == .active, let target, services.now().timeIntervalSince(resentAt) >= 1 else { return }
        resentAt = services.now()
        debugLog("đặt lại vị trí giả")
        // Lỗi thì thôi, lượt gửi định kỳ sẽ gặp lại và tự kết nối lại.
        Task { [link] in try? await link.set(latitude: target.latitude, longitude: target.longitude) }
    }

    /// Đường nối cũ có thể đang kẹt trong một lệnh không trả lời, nên bỏ hẳn thay vì dùng lại.
    private func replaceLink() {
        channelReady = false
        link.abandon()
        link = services.makeLink()
    }

    /// Bản thử: truyền "-dropafter giây" để tự cắt kết nối một lần, kiểm tra việc tự kết nối lại.
    private func dropLinkIfTesting() {
        #if DEBUG
        let limit = UserDefaults.standard.double(forKey: "dropafter")
        guard limit > 0, !testDropped, ProcessInfo.processInfo.systemUptime - launchedAt > limit else { return }
        testDropped = true
        debugLog("cắt kết nối để thử")
        link.abandon()
        #endif
    }

    #if DEBUG
    /// Chỉ ghi khoảng cách tới điểm giả, không ghi tọa độ thật vào nhật ký.
    private func logDistance(to point: [Double], _ moment: String) {
        guard let reported else { return debugLog("\(moment): chưa có vị trí") }
        let meters = reported.distance(from: CLLocation(latitude: point[0], longitude: point[1]))
        let simulated = reported.sourceInformation?.isSimulatedBySoftware == true
        debugLog("\(moment): cách điểm giả \(Int(meters)) m, giả lập: \(simulated), đo cách đây \(Int(-reported.timestamp.timeIntervalSinceNow)) giây")
    }

    private var testDropped = false
    private let launchedAt = ProcessInfo.processInfo.systemUptime
    #endif

    private func keepRunningInBackground(_ on: Bool) {
        locationManager.allowsBackgroundLocationUpdates = on
        locationManager.pausesLocationUpdatesAutomatically = !on
        locationManager.showsBackgroundLocationIndicator = on
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated {
            locationDenied = [.denied, .restricted].contains(manager.authorizationStatus)
            canReadLocation = [.authorizedWhenInUse, .authorizedAlways].contains(manager.authorizationStatus)
            if canReadLocation {
                manager.startUpdatingLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated {
            guard let latest = locations.last else { return }
            // iOS có thể gửi lại điểm giả còn nhớ từ trước lúc khôi phục.
            if latest.timestamp < restoredAt, latest.sourceInformation?.isSimulatedBySoftware == true { return }
            let isSimulated = latest.sourceInformation?.isSimulatedBySoftware == true
            if isSimulated != (reported?.sourceInformation?.isSimulatedBySoftware == true) {
                debugLog("iPhone đang báo vị trí \(isSimulated ? "giả" : "thật")")
            }
            reported = latest
            if !isSimulated { resendTarget() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Mất sóng GPS tạm thời là bình thường; iOS tự gửi lại vị trí khi có.
    }
}
