import CoreLocation
import XCTest
@testable import LocaWay

/// Trạng thái chung của "iPhone giả": test bật tắt từng thứ để dựng tình huống rớt mạng.
@MainActor
private final class FakeDevice {
    var clock = Date(timeIntervalSince1970: 0)
    var advertised: [UInt16] = [51775]
    var scanned: [UInt16] = []
    var channelOpen = true
    var pairingMissing = false
    var paired = true
    var newKey = false
    var networkChanges = 0
    var developerModeIsOff = false
    var vpnError: Error?
    var connectError: Error?
    var links: [FakeLink] = []
    var downloads = 0
    var keepsMissing = false
    var onDownload: (() async throws -> Void)?
    let vpn = FakeVPN()
    let alerts = FakeAlerts()
    /// Chạy mỗi lần app chờ; nhận tổng số giây đã trôi qua.
    var onTick: ((TimeInterval) async -> Void)?

    var liveLink: FakeLink { links.last! }

    var services: SimulationServices {
        SimulationServices(
            makeLink: { let link = FakeLink(device: self); self.links.append(link); return link },
            vpn: vpn,
            alerts: alerts,
            receiveKey: { defer { self.newKey = false }; return self.newKey },
            hasPairing: { self.paired },
            developerModeIsOff: { self.developerModeIsOff },
            downloadImage: {
                self.downloads += 1
                try await self.onDownload?()
                if !self.keepsMissing { self.connectError = nil }
            },
            loadPairing: {
                if self.pairingMissing { throw CocoaError(.fileReadNoSuchFile) }
                return Data([1])
            },
            advertisedPorts: { self.advertised },
            openEndpoints: { ports in self.channelOpen ? ports.map { Endpoint(host: "10.7.0.1", port: $0) } : [] },
            scanPorts: { self.scanned },
            networkChanges: { self.networkChanges },
            canOpenChannel: { self.channelOpen },
            now: { self.clock },
            sleep: { seconds in
                try Task.checkCancellation()
                self.clock += seconds
                // Nhường lượt thật để test kịp quan sát, nếu không vòng lặp chạy một mạch.
                try await Task.sleep(for: .milliseconds(1))
                await self.onTick?(self.clock.timeIntervalSince1970)
                try Task.checkCancellation()
            })
    }
}

private final class FakeLink: LocationLink, @unchecked Sendable {
    let device: FakeDevice
    @MainActor var points: [CLLocationCoordinate2D] = []
    @MainActor var dead = false
    @MainActor var cleared = false
    @MainActor var abandoned = false
    @MainActor var connected = false

    init(device: FakeDevice) { self.device = device }

    @MainActor func connect(pairing: Data, endpoints: [Endpoint], onPreparing: @escaping @Sendable () -> Void) async throws -> Endpoint {
        if let error = device.connectError { throw error }
        connected = true
        return endpoints[0]
    }

    @MainActor func set(latitude: Double, longitude: Double, timeout: Double) async throws {
        if dead || !connected { throw LinkError(message: "chết", kind: .noResponse) }
        points.append(CLLocationCoordinate2D(latitude: latitude, longitude: longitude))
    }

    @MainActor func clear() async throws {
        if dead { throw LinkError(message: "chết", kind: .noResponse) }
        cleared = true
    }

    func abandon() { Task { @MainActor in abandoned = true } }
}

@MainActor
private final class FakeVPN: VPNControl {
    var running = false
    var error: Error?
    var otherVPNChosen = false
    func canStartQuietly() async -> Bool { !otherVPNChosen }
    func start() async throws {
        if let error { throw error }
        running = true
    }
    func stop() { running = false }
}

@MainActor
private final class FakeAlerts: AlertSending {
    var sent: [String] = []
    var watchdogArmed = false
    func requestPermission() async {}
    func lost() { sent.append("mất") }
    func recovered() { sent.append("có lại") }
    func gaveUp() { sent.append("bỏ cuộc") }
    func renewWatchdog() { watchdogArmed = true }
    func cancelWatchdog() { watchdogArmed = false }
}

@MainActor
final class SimulationModelTests: XCTestCase {
    private var device: FakeDevice!
    private var model: SimulationModel!

    override func setUp() async throws {
        UserDefaults.standard.removeObject(forKey: "lastPairingPort")
        device = FakeDevice()
        model = SimulationModel(services: device.services)
        model.pick(CLLocationCoordinate2D(latitude: 10, longitude: 106))
    }

    func testNoticesFilesCopiedWhileAppIsOpen() {
        device.paired = false
        let model = SimulationModel(services: device.services)
        XCTAssertTrue(model.needsSetup)
        device.paired = true
        model.refreshSetup()
        XCTAssertFalse(model.needsSetup)
    }

    /// Ghép lại khi đã có khóa cũ: chỉ khóa mới từ máy tính mới được tính là xong.
    func testCountsNewKeyEvenWhenAlreadyPaired() {
        model.refreshSetup()
        XCTAssertEqual(model.keysReceived, 0)
        device.newKey = true
        model.refreshSetup()
        model.refreshSetup()
        XCTAssertEqual(model.keysReceived, 1)
        XCTAssertTrue(model.hasPairing)
    }

    override func tearDown() async throws {
        await model.restore()
        device.onTick = nil
    }

    private func wait(_ what: String, line: UInt = #line, until condition: () -> Bool) async {
        for _ in 0..<3000 {
            if condition() { return }
            try? await Task.sleep(for: .milliseconds(1))
        }
        XCTFail("Hết giờ chờ: \(what). Trạng thái: \(model.state)", line: line)
    }

    private var failure: UserFacingError? {
        if case .failed(let error) = model.state { return error }
        return nil
    }

    func testApplyThenRestore() async {
        await model.apply()
        XCTAssertEqual(model.state, .active)
        XCTAssertEqual(device.liveLink.points.first?.latitude, 10)
        let used = device.liveLink
        await wait("hẹn thông báo") { self.device.alerts.watchdogArmed }

        await model.restore()
        XCTAssertEqual(model.state, .idle)
        XCTAssertTrue(used.cleared)
        XCTAssertTrue(device.vpn.running, "Giữ kênh để lần sau khỏi kết nối lại")
        XCTAssertFalse(device.alerts.watchdogArmed, "Khôi phục xong thì không được báo nhầm là app đã dừng")
    }

    /// Chỉ có 4G/5G thì iOS không cho mở kênh mới, nên khôi phục xong phải còn dùng lại được kênh cũ.
    func testAppliesAgainOnCellularAfterRestore() async {
        await model.apply()
        let used = device.liveLink
        await model.restore()
        device.channelOpen = false
        await model.apply()
        XCTAssertEqual(model.state, .active)
        XCTAssertTrue(device.liveLink === used)
        XCTAssertEqual(device.clock.timeIntervalSince1970, 0, accuracy: 10)
    }

    /// Mở app lúc có Wi-Fi rồi ra ngoài: lần đổi đầu tiên cũng không được vướng 4G/5G.
    func testFirstApplyOnCellularAfterPreparingOnWiFi() async {
        model.prepareChannel()
        await wait("kết nối sẵn") { self.model.channelReady }
        XCTAssertEqual(model.state, .idle)
        XCTAssertTrue(device.liveLink.points.isEmpty, "Kết nối sẵn không được đổi vị trí")
        device.channelOpen = false
        await model.apply()
        XCTAssertEqual(model.state, .active)
        XCTAssertEqual(device.links.count, 1)
    }

    func testApplyWaitsForPreparing() async {
        model.prepareChannel()
        await model.apply()
        XCTAssertEqual(model.state, .active)
        XCTAssertEqual(device.links.count, 1, "Không mở hai kênh cùng lúc")
    }

    func testPreparingStaysQuiet() async {
        device.vpn.otherVPNChosen = true
        model.prepareChannel()
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertFalse(device.vpn.running, "Không giành chỗ của VPN người dùng đang chọn")
        device.vpn.otherVPNChosen = false
        device.connectError = LinkError(message: "x", kind: .tunnel)
        model.prepareChannel()
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(model.state, .idle, "Người dùng chưa bấm gì thì không báo lỗi")
        XCTAssertFalse(device.vpn.running)
    }

    func testPreparingDownloadsMissingService() async {
        device.connectError = missingImage
        model.prepareChannel()
        await wait("tải và kết nối sẵn") { self.model.channelReady }
        XCTAssertEqual(device.downloads, 1)
        XCTAssertEqual(model.state, .idle)
    }

    func testCanCancelDownloadStartedWhilePreparing() async {
        device.connectError = missingImage
        device.onDownload = { try await Task.sleep(for: .seconds(30)) }
        model.prepareChannel()
        await wait("đang tải ngầm") { self.device.downloads == 1 }
        let applying = Task { await model.apply() }
        await wait("hiện đang tải") { self.model.state == .downloading }
        await model.restore()
        await applying.value
        XCTAssertEqual(model.state, .idle)
        XCTAssertEqual(device.downloads, 1, "Đã hủy thì không tải lại")
    }

    func testSendsAgainWhenPhoneFallsBackToRealLocation() async {
        let real = CLLocation(coordinate: CLLocationCoordinate2D(latitude: 1, longitude: 1), altitude: 0, horizontalAccuracy: 5, verticalAccuracy: 5, timestamp: Date())
        model.locationManager(CLLocationManager(), didUpdateLocations: [real])
        XCTAssertTrue(device.liveLink.points.isEmpty, "Không mô phỏng thì không đặt gì")
        device.onTick = { _ in try? await Task.sleep(for: .seconds(5)) } // Chặn lượt gửi định kỳ.
        await model.apply()
        model.locationManager(CLLocationManager(), didUpdateLocations: [real])
        model.locationManager(CLLocationManager(), didUpdateLocations: [real])
        await wait("đặt lại") { self.device.liveLink.points.count == 2 }
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(device.liveLink.points.count, 2, "Không gửi dồn dập")
        XCTAssertEqual(device.liveLink.points.last?.latitude, 10)
    }

    func testKeepsChannelInBackgroundThenLetsGo() async {
        model.prepareChannel()
        await wait("kết nối sẵn") { self.model.channelReady }
        model.enterBackground()
        await wait("đã qua một phút") { self.device.clock.timeIntervalSince1970 > 60 }
        device.liveLink.dead = true
        await wait("tự mở lại kênh khi còn Wi-Fi") { self.device.links.count == 2 && self.model.channelReady }
        XCTAssertEqual(model.state, .idle)
        model.enterForeground()
        let stopped = device.clock
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertLessThanOrEqual(device.clock.timeIntervalSince(stopped), 20, "Về lại app thì thôi vòng giữ kênh")
    }

    func testDeadChannelOnCellularIsNotShownAsReady() async {
        model.prepareChannel()
        await wait("kết nối sẵn") { self.model.channelReady }
        device.liveLink.dead = true
        device.channelOpen = false
        model.prepareChannel()
        await wait("biết kênh đã đóng") { !self.model.channelReady }
    }

    func testRefusedKeyOffersPairingAgain() {
        XCTAssertTrue(UserFacingError(LinkError(message: "x", kind: .tunnel)).needsPairing)
        XCTAssertFalse(UserFacingError(LinkError(message: "x", kind: .noResponse)).needsPairing)
    }

    func testReconnectsWhenKeptChannelDied() async {
        await model.apply()
        let used = device.liveLink
        await model.restore()
        used.dead = true
        await model.apply()
        XCTAssertEqual(model.state, .active)
        XCTAssertFalse(device.liveLink === used)
    }

    func testShortDropReconnectsQuietly() async {
        await model.apply()
        let first = device.liveLink
        first.dead = true
        await wait("kết nối lại") { self.device.liveLink !== first && !self.device.liveLink.points.isEmpty && self.model.state == .active }
        XCTAssertEqual(device.liveLink.points.last?.latitude, 10)
        XCTAssertTrue(device.alerts.sent.isEmpty, "Rớt ngắn thì không làm phiền")
    }

    func testLongDropAlertsOnceThenRecovers() async {
        await model.apply()
        device.channelOpen = false
        device.liveLink.dead = true
        let start = device.clock.timeIntervalSince1970
        device.onTick = { [device] now in if now - start > 200 { device?.channelOpen = true } }
        await wait("báo có lại") { self.device.alerts.sent.contains("có lại") }
        XCTAssertEqual(device.alerts.sent, ["mất", "có lại"])
        XCTAssertEqual(model.state, .active)
    }

    /// Rớt lâu thì app giãn nhịp thử tới 30 giây; bật Chế độ máy bay giữa chừng vẫn phải bắt được ngay.
    func testNetworkChangeRetriesAtOnce() async {
        await model.apply()
        device.channelOpen = false
        device.liveLink.dead = true
        var changedAt: TimeInterval?
        device.onTick = { [device] now in
            guard let device, now > 200, changedAt == nil else { return }
            changedAt = now
            device.channelOpen = true
            device.networkChanges += 1
        }
        await wait("có lại") { changedAt != nil && self.model.state == .active }
        XCTAssertLessThan(device.clock.timeIntervalSince1970 - (changedAt ?? 0), 10)
    }

    func testGivesUpAfterLimit() async {
        await model.apply()
        device.channelOpen = false
        device.liveLink.dead = true
        await wait("bỏ cuộc") { self.failure != nil }
        XCTAssertEqual(device.alerts.sent, ["mất", "bỏ cuộc"])
        XCTAssertFalse(device.vpn.running)
        XCTAssertFalse(device.alerts.watchdogArmed)
        XCTAssertGreaterThanOrEqual(device.clock.timeIntervalSince1970, 30 * 60)
    }

    func testStopWhileReconnecting() async {
        await model.apply()
        device.channelOpen = false
        device.liveLink.dead = true
        await wait("đang kết nối lại") { self.model.state == .reconnecting }
        await model.restore()
        XCTAssertEqual(model.state, .idle)
        device.channelOpen = true
        try? await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(model.state, .idle, "Đã bấm Dừng thì không được tự giả lập lại")
        XCTAssertFalse(device.vpn.running)
        XCTAssertTrue(device.liveLink.points.isEmpty)
    }

    func testChangePointWhileActiveKeepsLink() async {
        await model.apply()
        let link = device.liveLink
        model.pick(CLLocationCoordinate2D(latitude: 21, longitude: 105))
        await model.apply()
        XCTAssertTrue(device.liveLink === link)
        await wait("giữ điểm mới") { link.points.count >= 4 }
        XCTAssertEqual(link.points.last?.latitude, 21)
    }

    func testChangePointOnDeadLinkReconnectsToNewPoint() async {
        await model.apply()
        device.liveLink.dead = true
        model.pick(CLLocationCoordinate2D(latitude: 21, longitude: 105))
        await model.apply()
        await wait("kết nối lại ở điểm mới") { self.device.liveLink.points.last?.latitude == 21 && self.model.state == .active }
    }

    func testTapWithoutApplyDoesNotMoveSimulation() async {
        await model.apply()
        let link = device.liveLink
        model.pick(CLLocationCoordinate2D(latitude: 21, longitude: 105))
        let before = link.points.count
        await wait("gửi lại vị trí") { link.points.count >= before + 3 }
        XCTAssertEqual(link.points.last?.latitude, 10, "Mới chạm điểm khác, chưa bấm Đổi vị trí")
    }

    func testWaitsForChannelThenConnects() async {
        device.channelOpen = false
        device.onTick = { [device] now in if now > 20 { device?.channelOpen = true } }
        await model.apply()
        XCTAssertEqual(model.state, .active)
        XCTAssertGreaterThan(device.clock.timeIntervalSince1970, 20)
    }

    func testCancelWhileWaitingForChannel() async {
        device.channelOpen = false
        let task = Task { await model.apply() }
        await wait("đang chờ kênh") { self.model.state == .waitingForChannel }
        await model.restore()
        await task.value
        XCTAssertEqual(model.state, .idle)
        XCTAssertFalse(device.vpn.running)
    }

    func testChannelNeverOpens() async {
        device.channelOpen = false
        await model.apply()
        XCTAssertEqual(failure?.summary.contains("Chế độ máy bay"), true)
        XCTAssertFalse(device.vpn.running)
    }

    func testRefusedPairingAsksToPairAgainQuickly() async {
        device.connectError = LinkError(message: "từ chối", kind: .tunnel)
        await model.apply()
        XCTAssertEqual(failure?.summary.contains("ghép đôi lại"), true)
        XCTAssertLessThan(device.clock.timeIntervalSince1970, 10)
        XCTAssertFalse(device.vpn.running)
    }

    func testOneRefusalIsRetried() async {
        device.connectError = LinkError(message: "từ chối", kind: .tunnel)
        device.onTick = { [device] _ in device?.connectError = nil }
        await model.apply()
        XCTAssertEqual(model.state, .active)
    }

    /// Không có Bonjour thì cổng quét được có thể là của dịch vụ khác, nên bị từ chối chưa nói lên điều gì.
    func testRefusalOnScannedPortDoesNotBlamePairing() async {
        device.advertised = []
        device.scanned = [50000]
        device.connectError = LinkError(message: "từ chối", kind: .tunnel)
        await model.apply()
        XCTAssertEqual(failure?.summary.contains("Wi-Fi"), true)
    }

    func testDeveloperModeOffStopsBeforeVPN() async {
        device.developerModeIsOff = true
        await model.apply()
        XCTAssertEqual(failure?.summary.contains("Chế độ nhà phát triển đang tắt"), true)
        XCTAssertFalse(device.vpn.running)
    }

    func testRestoreOnDeadLinkStillStops() async {
        await model.apply()
        device.liveLink.dead = true
        await model.restore()
        XCTAssertNotEqual(model.state, .active)
        XCTAssertFalse(device.vpn.running)
    }

    func testMountErrorExplainsInternet() async {
        device.connectError = LinkError(message: "TSS 500", kind: .mount, tunnelOpened: true)
        await model.apply()
        XCTAssertEqual(failure?.summary.contains("Internet"), true)
        XCTAssertEqual(failure?.detail, "TSS 500")
    }

    private var missingImage: LinkError { LinkError(message: "thiếu", kind: .missingImage, tunnelOpened: true) }

    func testDownloadsImageOnlyWhenPhoneLacksService() async {
        await model.apply()
        XCTAssertEqual(device.downloads, 0)
        await model.restore()
        device.liveLink.dead = true // Kênh được giữ sau khi khôi phục; phải chết thì app mới kết nối lại.
        device.connectError = missingImage
        await model.apply()
        XCTAssertEqual(device.downloads, 1)
        XCTAssertEqual(model.state, .active)
    }

    func testDownloadFailureExplainsInternet() async {
        device.connectError = missingImage
        device.onDownload = { throw LinkError(message: "mất mạng", kind: .mount, tunnelOpened: true) }
        await model.apply()
        XCTAssertEqual(failure?.summary.contains("Internet"), true)
        XCTAssertEqual(device.downloads, 1)
        XCTAssertFalse(device.vpn.running)
    }

    func testDoesNotDownloadForeverWhenImageStaysMissing() async {
        device.connectError = missingImage
        device.keepsMissing = true
        await model.apply()
        XCTAssertEqual(device.downloads, 1)
        XCTAssertNotNil(failure)
    }

    func testCancelWhileDownloading() async {
        device.connectError = missingImage
        device.onDownload = { try await Task.sleep(for: .seconds(30)) }
        let applying = Task { await model.apply() }
        while model.state != .downloading { try? await Task.sleep(for: .milliseconds(5)) }
        await model.restore()
        await applying.value
        XCTAssertEqual(model.state, .idle)
        XCTAssertFalse(device.vpn.running)
    }

    func testVPNErrorStopsEarly() async {
        device.vpn.error = LinkError(message: "x", kind: .vpn)
        await model.apply()
        XCTAssertEqual(failure?.summary.contains("VPN"), true)
        XCTAssertFalse(device.liveLink.connected)
    }

    func testFallsBackToScanWhenPortUnknown() async {
        device.advertised = []
        device.scanned = [60001]
        await model.apply()
        XCTAssertEqual(model.state, .active)
        XCTAssertEqual(UserDefaults.standard.integer(forKey: "lastPairingPort"), 60001)
    }

    // MARK: Tuyến đường

    private var route: Route {
        Route(points: [CLLocationCoordinate2D(latitude: 10, longitude: 106), CLLocationCoordinate2D(latitude: 10.01, longitude: 106)])!
    }

    func testRouteMovesAndHoldsAtEnd() async {
        await model.startRoute(route, speed: 100, turnsBack: false)
        await wait("tới nơi") { self.model.playback?.isFinished == true }
        let points = device.liveLink.points
        XCTAssertEqual(points.first?.latitude, 10)
        XCTAssertEqual(points.map(\.latitude), points.map(\.latitude).sorted(), "Không được đi giật lùi")
        let count = points.count
        await wait("vẫn giữ vị trí cuối") { self.device.liveLink.points.count > count + 2 }
        XCTAssertEqual(device.liveLink.points.last?.latitude, 10.01)
        XCTAssertEqual(model.state, .active)
    }

    func testPauseHoldsPosition() async {
        await model.startRoute(route, speed: 5, turnsBack: false)
        await wait("đã đi") { (self.model.playback?.distance ?? 0) > 5 }
        model.togglePause()
        let paused = model.target?.latitude
        let count = device.liveLink.points.count
        await wait("vẫn gửi vị trí") { self.device.liveLink.points.count > count + 3 }
        XCTAssertEqual(model.target?.latitude, paused)
        model.togglePause()
        await wait("đi tiếp") { (self.model.target?.latitude ?? 0) > paused ?? 0 }
    }

    func testRouteResumesAfterDrop() async {
        await model.startRoute(route, speed: 5, turnsBack: false)
        await wait("đã đi") { (self.model.playback?.distance ?? 0) > 5 }
        let distance = model.playback?.distance ?? 0
        let first = device.liveLink
        first.dead = true
        await wait("kết nối lại") { self.device.liveLink !== first && self.device.liveLink.points.count > 3 }
        let resumed = device.liveLink.points.first?.latitude ?? 0
        XCTAssertEqual(resumed, route.position(at: distance).latitude, accuracy: 0.0001, "Nối lại ở chỗ đang đi, không nhảy cóc")
        XCTAssertEqual(model.state, .active)
    }

    func testPickingPointEndsRoute() async {
        await model.startRoute(route, speed: 5, turnsBack: true)
        model.pick(CLLocationCoordinate2D(latitude: 21, longitude: 105))
        await model.apply()
        XCTAssertNil(model.playback)
        await wait("giữ điểm mới") { self.device.liveLink.points.suffix(3).allSatisfy { $0.latitude == 21 } }
    }

    func testStartingRouteClearsPickedPoint() async {
        model.pick(CLLocationCoordinate2D(latitude: 21, longitude: 105), name: "Hà Nội")
        await model.startRoute(route, speed: 5, turnsBack: false)
        XCTAssertNil(model.picked)
        XCTAssertNil(model.pickedName)
        XCTAssertEqual(model.state, .active)
    }

    func testRestoreEndsRoute() async {
        await model.startRoute(route, speed: 5, turnsBack: true)
        await model.restore()
        XCTAssertNil(model.playback)
        XCTAssertEqual(model.state, .idle)
    }
}
