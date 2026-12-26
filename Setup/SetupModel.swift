import Foundation

@MainActor
final class SetupModel: ObservableObject {
    enum State: Equatable {
        case searching, several
        case blocked(Phone)
        case paired(Phone)
        case pairing(Phone)
        case sent(Phone)
        case finished(Phone)
        case failed(Phone?, String)
    }

    @Published private(set) var state: State = .searching {
        didSet {
            #if DEBUG
            print("trạng thái:", state)
            fflush(stdout)
            #endif
        }
    }
    private var revealed: Set<String> = []
    /// iPhone đang khóa màn hình không cho mở app, nên lần mở lỗi thì vòng sau thử lại.
    private var opened = false
    #if DEBUG
    private var failedOnce = false
    #endif

    /// Xem lại iPhone hai giây một lần cho tới khi cửa sổ đóng.
    func watch() async {
        #if DEBUG
        if let demo = Self.demo { state = demo; return }
        // Thử ghép lại mà không cần bấm nút: "-repair YES".
        if UserDefaults.standard.bool(forKey: "repair"), case .paired(let phone) = await look() { pair(phone) }
        #endif
        while !Task.isCancelled {
            await refresh()
            try? await Task.sleep(for: .seconds(2))
        }
    }

    private func refresh() async {
        switch state {
        case .pairing: return
        case .sent(let phone):
            // Rút cáp thì thôi chờ, vì không còn đọc được iPhone nữa.
            if let phones = try? await Self.background(PhoneLink.wiredPhones), !phones.contains(where: { $0.udid == phone.udid }) {
                if state == .sent(phone) { state = .searching }
                return
            }
            if let took = try? await Self.background({ try PhoneLink.appTookKey(phone) }), took {
                if state == .sent(phone) { state = .finished(phone) }
            } else if !opened {
                await open(phone)
            }
            return
        case .finished(let phone), .failed(let phone?, _):
            // Giữ kết quả trên màn hình tới khi rút cáp.
            guard let phones = try? await Self.background(PhoneLink.wiredPhones), !phones.contains(where: { $0.udid == phone.udid }) else { return }
        default: break
        }
        let next = await look()
        // Người dùng có thể đã bấm ghép đôi lại trong lúc đang đọc máy.
        if case .pairing = state { return }
        if case .pairing(let phone) = next { return pair(phone) }
        if state != next { state = next }
        if case .blocked(let phone) = next, phone.trouble == .developerModeOff, revealed.insert(phone.udid).inserted {
            try? await Self.background { try PhoneLink.revealDeveloperMode(phone) }
        }
    }

    private func look() async -> State {
        do {
            let phones = try await Self.background(PhoneLink.wiredPhones)
            guard let first = phones.first else { return .searching }
            guard phones.count == 1 else { return .several }
            let phone = try await Self.background { try PhoneLink.inspect(first) }
            if phone.trouble != nil { return .blocked(phone) }
            // Cắm cáp là ghép luôn; máy đã ghép thì chỉ ghép lại khi người dùng bấm.
            return phone.paired ? .paired(phone) : .pairing(phone)
        } catch {
            return .failed(nil, error.localizedDescription)
        }
    }

    func pair(_ phone: Phone) {
        state = .pairing(phone)
        Task {
            do {
                #if DEBUG
                // Xem màn hình lỗi mà không đụng tới iPhone: thêm "-failpair YES".
                if UserDefaults.standard.bool(forKey: "failpair") { throw SetupError(message: "failpair") }
                #endif
                try await Self.background { try PhoneLink.pair(phone) }
                opened = false
                state = .sent(phone)
            } catch {
                state = .failed(phone, error.localizedDescription)
            }
        }
    }

    /// Không mở được thì màn hình đang nhắc người dùng tự mở.
    private func open(_ phone: Phone) async {
        #if DEBUG
        // Giả lỗi ở lần đầu để xem có tự thử lại không: "-failopen YES".
        if UserDefaults.standard.bool(forKey: "failopen"), !failedOnce {
            failedOnce = true
            print("mở LocaWay: lỗi giả")
            return
        }
        #endif
        do {
            try await Self.background { try PhoneLink.openApp(phone) }
            opened = true
        } catch {
            print("chưa mở được LocaWay: \(error.localizedDescription)")
        }
    }

    private static func background<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async { continuation.resume(with: Result(catching: work)) }
        }
    }

    #if DEBUG
    /// Xem từng màn hình mà không cần iPhone: mở app với "-demo off", "-demo ready"...
    private static var demo: State? {
        var phone = Phone(udid: "demo", connection: 0, name: "iPhone", version: "26.1")
        func blocked(_ trouble: Phone.Trouble) -> State { phone.trouble = trouble; return .blocked(phone) }
        switch UserDefaults.standard.string(forKey: "demo") {
        case "searching": return .searching
        case "trust": return blocked(.notTrusted)
        case "off": return blocked(.developerModeOff)
        case "missing": return blocked(.appMissing)
        case "paired": return .paired(phone)
        case "pairing": return .pairing(phone)
        case "sent": return .sent(phone)
        case "finished": return .finished(phone)
        case "failed": return .failed(phone, "demo (1)")
        default: return nil
        }
    }
    #endif
}
