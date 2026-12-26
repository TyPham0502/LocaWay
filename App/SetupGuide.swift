import SwiftUI
import UserNotifications

/// Hướng dẫn thiết lập từng bước cho người mới. Các bước đổi theo bản iOS của máy, xem SetupMethod.
struct SetupGuide: View {
    @ObservedObject var model: SimulationModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var pairing = OnDevicePairing()
    @ObservedObject private var network = NetworkWatcher.shared
    @State private var index = 0
    @State private var viaComputer = false
    @State private var hasVPN = false
    @State private var vpnFailed = false
    @State private var isAsking = false
    /// Đã hỏi hết một lượt; quyền nào còn thiếu thì cho hỏi lại riêng.
    @State private var hasAsked = false
    @State private var notifications: UNAuthorizationStatus = .notDetermined
    /// Giữ giá trị lúc mở, vì đổi giữa chừng sẽ làm lệch số trang.
    @State private var alreadyPaired: Bool
    private let method = SetupMethod.current
    @State private var hadPairing: Bool
    @State private var keysAtStart: Int
    /// Cột số và biểu tượng phải rộng ra theo cỡ chữ của người dùng.
    @ScaledMetric(relativeTo: .footnote) private var badgeSize = 24
    @ScaledMetric private var iconWidth = 30

    /// Mở thẳng trang ghép đôi khi iPhone đã từ chối khóa cũ.
    private let startsAtPairing: Bool

    init(model: SimulationModel, alreadyPaired: Bool = false, startsAtPairing: Bool = false) {
        self.startsAtPairing = startsAtPairing
        self.model = model
        _alreadyPaired = State(initialValue: alreadyPaired)
        _hadPairing = State(initialValue: model.hasPairing)
        _keysAtStart = State(initialValue: model.keysReceived)
        #if DEBUG
        // Xem thử một trang: mở app với "-guidestep 2" (đếm từ 0).
        _index = State(initialValue: UserDefaults.standard.integer(forKey: "guidestep"))
        #endif
        if startsAtPairing { _index = State(initialValue: Self.pairingIndex) }
    }

    /// Mở hướng dẫn khi đã có khóa, tức là để ghép lại; khóa cũ không được tính là xong.
    private var isRepairing: Bool { hadPairing && !alreadyPaired }
    /// Đã ghép đôi và chỉ mở xem lại, nên phải đi tiếp được mà không cần ghép lại.
    private var isReviewing: Bool { isRepairing && !startsAtPairing && pairing.state == .idle }
    private var hasNewKey: Bool { model.keysReceived > keysAtStart || (!hadPairing && model.hasPairing) }

    private static var pairingIndex: Int { SetupMethod.current.steps().firstIndex { [.pairOnDevice, .mac].contains($0) } ?? 0 }
    private var steps: [SetupMethod.Step] { method.steps(viaComputer: viaComputer, paired: alreadyPaired) }
    private var step: SetupMethod.Step { steps[index] }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) { page }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(index)
            .safeAreaInset(edge: .bottom) { bottomBar }
            .toolbar {
                if index > 0, !isAsking {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Quay lại", systemImage: "chevron.left") { index -= 1 }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if step != .finish { Button("Để sau") { dismiss() } }
                }
            }
        }
        .interactiveDismissDisabled()
        // Tệp do máy Mac chép vào lúc app đang mở, nên phải tự xem lại.
        .task {
            while !Task.isCancelled {
                model.refreshSetup()
                try? await Task.sleep(for: .seconds(2))
            }
        }
        .task {
            await refreshPermissions()
            resumeAtPairing()
            startPairingIfReady()
        }
        .task(id: scenePhase) {
            await refreshPermissions()
            // Người dùng có thể vừa bật Mạng cục bộ trong Cài đặt, nên thử lại ngay thay vì chờ lượt sau.
            if scenePhase == .active { pairing.retryAdvertising() }
        }
        .onChange(of: index) {
            pairing.stop()
            // Quay lại bước ghép đôi thì bỏ lựa chọn dùng máy tính trước đó.
            if step == .pairOnDevice { viaComputer = false }
            startPairingIfReady()
        }
        #if LITE
        // Người dùng có thể bật VPN mà không rời hẳn app, nên phải tự xem lại.
        .task(id: index) {
            while !Task.isCancelled, step == .wireGuard {
                hasVPN = await LoopbackVPN.isInstalled()
                try? await Task.sleep(for: .seconds(2))
            }
        }
        #endif
        .onChange(of: model.keysReceived) {
            // Mac vừa ghép đôi xong thì sang thẳng bước sau, người dùng khỏi phải bấm.
            if step == .mac { next() } else if step == .permissions { alreadyPaired = true }
        }
        .onChange(of: pairing.isRunning) { model.keepAliveForPairing(pairing.isRunning) }
        .onDisappear { pairing.stop() }
    }

    @ViewBuilder private var page: some View {
        switch step {
        case .mac:
            picture("iphone", "cable.connector", "laptopcomputer")
            heading("Nối iPhone với Mac", "LocaWay Setup trên Mac sẽ ghép đôi giúp bạn.")
            card {
                numbered(1, "Cắm cáp vào Mac và mở khóa iPhone. Nếu iPhone hỏi thì chọn Tin cậy.")
                numbered(2, "Mở LocaWay Setup trên Mac và làm theo các bước ở đó. iPhone có thể phải khởi động lại một lần.")
                if isRepairing {
                    numbered(3, "Khi Mac báo đã ghép đôi rồi, bấm Ghép đôi lại.")
                }
            }
            card {
                check(isRepairing ? "Khóa ghép đôi mới" : "Tệp ghép đôi", hasNewKey)
            }
            hint(hasNewKey ? "Đã đủ, bạn rút cáp được rồi."
                 : "Mac không thấy iPhone? Hãy thử cáp khác, vì có loại cáp chỉ sạc mà không truyền dữ liệu.")
        case .wireGuard:
            #if LITE
            picture("iphone", "lock.shield", "arrow.triangle.2.circlepath")
            heading("Bật VPN nối về iPhone", "Bản Lite cần một VPN để nối với chính iPhone này. Cách dễ nhất là app WireGuard miễn phí, không có gì gửi ra ngoài.")
            card { WireGuardSteps(isOn: hasVPN) }
            hint("Mỗi lúc iPhone chỉ bật được một VPN. VPN đổi IP thông thường không dùng được với LocaWay, hãy tắt đi trước.")
            #else
            EmptyView()
            #endif
        case .permissions:
            BrandLogo(size: 72)
            #if LITE
            heading("Thiết lập LocaWay", "Bấm một nút ở dưới, iPhone hỏi lần lượt hai quyền. Bạn chọn Cho phép từng cái.")
            #else
            heading("Thiết lập LocaWay", "Bấm một nút ở dưới, iPhone hỏi lần lượt ba quyền. Bạn chọn Cho phép từng cái.")
            #endif
            card {
                permission("Vị trí", "Để xem iPhone đang báo ở đâu và để app chạy tiếp ở nền.",
                           granted: model.canReadLocation, canAsk: !model.locationDenied, ask: askLocation)
                Divider()
                permission("Thông báo", "Để báo khi vị trí mô phỏng bị ngắt.",
                           granted: notifications == .authorized, canAsk: notifications != .denied, ask: askNotifications)
                #if !LITE
                Divider()
                permission("VPN nội bộ", "Chỉ nối app với chính iPhone này, không gửi dữ liệu ra ngoài. iPhone sẽ hỏi mật mã.",
                           granted: hasVPN, canAsk: true, ask: askVPN)
                #endif
            }
            if vpnFailed, !hasVPN, !SetupMethod.usesWireGuard { hint("Chưa thêm được VPN. Bạn có thể cho phép sau, khi bấm Đổi vị trí.") }
            if model.locationDenied || notifications == .denied {
                Link("Mở Cài đặt của LocaWay", destination: URL(string: UIApplication.openSettingsURLString)!)
            }
            if !method.pairsOnDevice, !alreadyPaired {
                card {
                    Text("Bước sau cần").font(.headline)
                    need("Máy Mac có LocaWay Setup", "laptopcomputer")
                    need("Cáp nối iPhone với Mac", "cable.connector")
                }
            }
            hint("Khi có Wi-Fi, LocaWay có thể tự tải gói dịch vụ của Apple, khoảng 20 MB, từ GitHub. Chỉ tải một lần.")
            hint("Nếu iPhone hỏi quyền Mạng cục bộ, bạn cũng chọn Cho phép.")
            if !method.isProven {
                hint("LocaWay mới được thử trên iOS 26.1 và 27.3, nên trên máy này có thể có bước hơi khác.")
            }
        case .pairOnDevice:
            picture("iphone", "key.fill", "gearshape.fill")
            heading("Ghép đôi ngay trên iPhone", "Để iPhone chấp nhận lệnh đổi vị trí từ LocaWay.")
            pairingPage
        case .finish:
            BrandLogo(size: 72)
            heading(model.needsSetup ? "Còn thiếu vài bước" : "Đã sẵn sàng",
                    model.needsSetup ? "Bạn vẫn xem được bản đồ. Khi muốn đổi vị trí, hãy bấm Thiết lập iPhone để làm tiếp." : "Cách dùng hằng ngày:")
            if !model.needsSetup {
                card {
                    numbered(1, "Chạm một nơi trên bản đồ hoặc tìm theo tên.")
                    numbered(2, "Bấm Đổi vị trí. Mọi app trên iPhone sẽ thấy vị trí đó.")
                    numbered(3, "Bấm Khôi phục để về vị trí thật.")
                }
                #if LITE
                hint("Trước khi đổi vị trí, hãy kết nối Wi-Fi và bật LocaWay trong app WireGuard.")
                #else
                hint("Mở LocaWay lúc có Wi-Fi để app kết nối sẵn, sau đó dùng được cả khi chỉ có 4G/5G.")
                #endif
                hint("Nếu xóa LocaWay hoặc đổi mật mã iPhone, bạn phải thiết lập lại.")
            }
        }
    }

    @ViewBuilder private var pairingPage: some View {
        if case .failed(let detail) = pairing.state {
            VStack(alignment: .leading, spacing: 4) {
                Text("Chưa ghép đôi được. Hãy thử lại.").foregroundStyle(.red)
                Text(verbatim: detail).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            }
        }
        pairingWarning
        switch pairing.state {
        case .waiting:
            HStack(spacing: 10) {
                ProgressView()
                // iPhone hỏi quyền mạng ngay lúc này, nên chưa vội bảo người dùng rời app.
                Text(pairing.isVisible == true
                     ? "Đang chờ. Bây giờ hãy mở app Cài đặt."
                     : "Đang chuẩn bị. Nếu iPhone hỏi quyền Mạng cục bộ, hãy chọn Cho phép.").bold()
            }
        case .confirming:
            HStack(spacing: 10) {
                ProgressView()
                Text("Đang ghép đôi. Nếu Cài đặt hỏi mã, nhập 000000.").bold()
            }
        default: EmptyView()
        }
        if pairing.state == .done || isReviewing {
            card { check("Đã ghép đôi", true) }
        }
        if pairing.state != .done, !isReviewing {
            card {
                numbered(1, "Mở Cài đặt > Quyền riêng tư & Bảo mật, kéo xuống cuối, chọn Chế độ nhà phát triển.")
                if DeveloperMode.isOn == false {
                    numbered(2, "Bật lên rồi khởi động lại iPhone.")
                    numbered(3, "Mở khóa iPhone. Nếu được hỏi có bật Chế độ nhà phát triển không, hãy đồng ý và nhập mật mã.")
                    numbered(4, "Mở lại LocaWay để ghép đôi.")
                } else {
                    numbered(2, "Kéo xuống, bấm dòng có tên LocaWay. Nếu được hỏi mật mã iPhone thì nhập mật mã; nếu được hỏi mã ghép đôi 6 số thì nhập 000000.")
                    numbered(3, "Ghép xong thì quay lại LocaWay.")
                }
            }
            if DeveloperMode.isOn == false {
                hint("Không thấy Chế độ nhà phát triển? Trong lúc LocaWay đang chờ, hãy tắt hẳn Cài đặt rồi mở lại.")
            } else {
                hint("Không thấy dòng LocaWay? Hãy mở Cài đặt của LocaWay, bật Mạng cục bộ rồi quay lại đây.")
            }
        }
        ShareLogButton().font(.footnote)
    }

    /// Chỉ hiện một việc cần sửa mỗi lúc, việc nào chặn trước thì hiện trước.
    @ViewBuilder private var pairingWarning: some View {
        if model.locationDenied {
            warning("Hãy cho phép vị trí trước, nếu không LocaWay sẽ bị dừng khi bạn sang Cài đặt.", "location.slash", opensSettings: true)
        } else if network.hasWiFi == false {
            warning("Hãy kết nối Wi-Fi. Chỉ có 4G/5G thì Cài đặt có thể không thấy LocaWay.", "wifi.slash")
        } else if pairing.isVisible == false {
            warning("Cài đặt chưa thấy LocaWay. Hãy mở Cài đặt của LocaWay, bật Mạng cục bộ rồi quay lại đây.", "network.slash", opensSettings: true)
        }
    }

    private func warning(_ text: LocalizedStringKey, _ icon: String, opensSettings: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(text, systemImage: icon).foregroundStyle(.orange)
            if opensSettings { Link("Mở Cài đặt của LocaWay", destination: URL(string: UIApplication.openSettingsURLString)!) }
        }
    }

    /// Đã cho phép đủ quyền từ trước (ví dụ vừa khởi động lại iPhone để bật Chế độ nhà phát triển) thì vào thẳng bước ghép đôi.
    private func resumeAtPairing() {
        guard index == 0, !model.hasPairing, hasAllPermissions else { return }
        // Bản Lite chưa bật VPN thì dừng ở trang WireGuard.
        index = hasVPN ? Self.pairingIndex : 1
    }

    /// Tới trang ghép đôi là bắt đầu luôn, đỡ một lần bấm. Người chỉ mở xem lại hướng dẫn thì phải tự bấm.
    private func startPairingIfReady() {
        guard step == .pairOnDevice, pairing.state == .idle, !isRepairing || startsAtPairing,
              !model.locationDenied, !model.isBusy, model.state != .active else { return }
        startPairing()
    }

    private func next() {
        index += 1
    }

    private func startPairing() {
        Task {
            // Ghép xong thì báo qua thông báo, vì lúc đó người dùng đang ở trong app Cài đặt.
            await Alerts().requestPermission()
            await pairing.run()
            model.refreshSetup()
            if pairing.state == .done, step == .pairOnDevice { next() }
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 14) {
            HStack(spacing: 6) {
                ForEach(steps.indices, id: \.self) { position in
                    Capsule().fill(position == index ? Color.accentColor : .secondary.opacity(0.3))
                        .frame(width: position == index ? 20 : 7, height: 7)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Bước \(index + 1) trên \(steps.count)")
            if step == .pairOnDevice, pairing.state != .done {
                if pairing.isRunning {
                    Button(role: .cancel) { pairing.stop() } label: { Text("Hủy").frame(maxWidth: .infinity) }
                        .buttonStyle(.bordered)
                } else if isReviewing {
                    Button { next() } label: { Text("Tiếp tục").bold().frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent)
                    Button("Ghép đôi lại", action: startPairing)
                        .controlSize(.regular)
                        .disabled(model.isBusy || model.state == .active)
                } else {
                    Button(action: startPairing) { Text("Bắt đầu ghép đôi").bold().frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent)
                        .disabled(model.isBusy || model.state == .active)
                }
                if !isReviewing {
                    Button("Dùng máy Mac thay thế") {
                        viaComputer = true
                        index += 1
                    }
                    .controlSize(.regular)
                }
            } else if step == .permissions, !hasAllPermissions, !hasAsked {
                Button { Task { await askAll() } } label: { Text("Cho phép tất cả").bold().frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent)
                    .disabled(isAsking)
            } else {
                Button {
                    if step == .finish { dismiss() } else { next() }
                } label: {
                    Text(step == .finish ? (model.needsSetup ? "Xong" : "Bắt đầu dùng") : (step == .mac && !hasNewKey) || (step == .wireGuard && !hasVPN) ? "Bỏ qua bước này" : "Tiếp tục")
                        .bold().frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .controlSize(.large)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(.bar)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func heading(_ title: LocalizedStringKey, _ text: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.title.bold()).accessibilityAddTraits(.isHeader)
            Text(text).foregroundStyle(.secondary)
        }
    }

    private func picture(_ left: String, _ middle: String, _ right: String) -> some View {
        HStack(spacing: 18) {
            Image(systemName: left).font(.system(size: 44))
            Image(systemName: middle).font(.system(size: 28)).foregroundStyle(.secondary)
            Image(systemName: right).font(.system(size: 44))
        }
        .foregroundStyle(Color.accentColor)
        .frame(maxWidth: .infinity, minHeight: 110)
        .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 24))
        .accessibilityHidden(true)
    }

    private func card(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 14, content: content)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
    }

    private func numbered(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(verbatim: "\(number)").font(.footnote.bold()).foregroundStyle(.white)
                .frame(width: badgeSize, height: badgeSize)
                .background(Color.accentColor, in: Circle())
                .fixedSize()
            Text(text)
        }
        .accessibilityElement(children: .combine)
    }

    private func need(_ text: LocalizedStringKey, _ icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(Color.accentColor).frame(width: iconWidth)
            Text(text)
        }
    }

    private func hint(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.footnote).foregroundStyle(.secondary)
    }

    private func check(_ title: LocalizedStringKey, _ done: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle.dotted").foregroundStyle(done ? .green : .secondary)
            Text(title)
            Spacer()
            Text(done ? "Đã có" : "Đang chờ").font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func permission(_ title: LocalizedStringKey, _ reason: LocalizedStringKey, granted: Bool, canAsk: Bool, ask: @escaping () async -> Void) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).bold()
                Text(reason).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            if granted {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityLabel("Đã cho phép")
            } else if hasAsked, canAsk, !isAsking {
                Button("Cho phép") { Task { await ask() } }.buttonStyle(.bordered)
            } else {
                Image(systemName: hasAsked && !canAsk ? "xmark.circle" : "circle.dotted").foregroundStyle(.secondary).accessibilityLabel("Chưa cho phép")
            }
        }
    }

    private var hasAllPermissions: Bool { model.canReadLocation && notifications == .authorized && (hasVPN || SetupMethod.usesWireGuard) }

    /// Hỏi lần lượt, vì iOS chỉ hiện được một hộp thoại mỗi lúc.
    private func askAll() async {
        isAsking = true
        await askLocation()
        await askNotifications()
        if !SetupMethod.usesWireGuard { await askVPN() }
        isAsking = false
        hasAsked = true
        if hasAllPermissions, step == .permissions { next() }
    }

    private func askLocation() async {
        guard !model.canReadLocation, !model.locationDenied else { return }
        model.requestLocation()
        // iOS báo câu trả lời qua model chứ không trả về ở đây; có hạn chờ để nút không kẹt mãi.
        for _ in 0..<600 where !model.canReadLocation && !model.locationDenied {
            try? await Task.sleep(for: .milliseconds(200))
        }
    }

    private func askNotifications() async {
        await Alerts().requestPermission()
        await refreshPermissions()
    }

    private func askVPN() async {
        if !hasVPN { vpnFailed = await !LoopbackVPN.install() }
        await refreshPermissions()
    }

    private func refreshPermissions() async {
        // Trong bản Lite, kiểm tra VPN mất tới vài giây nên phải để sau.
        notifications = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        hasVPN = await LoopbackVPN.isInstalled()
    }
}
