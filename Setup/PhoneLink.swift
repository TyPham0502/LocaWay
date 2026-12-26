import Foundation
import IDevice

struct SetupError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Một bản LocaWay trên iPhone. Tìm theo tên tệp chạy chứ không theo mã app, vì mỗi người tự ký có một mã khác nhau.
struct InstalledApp: Equatable {
    let id: String
    /// Tên máy phải ghi trong khóa của bản này.
    let host: String

    /// `LocationSimu` là tên của các bản cũ.
    static let hosts = ["LocaWay": PairingHost.full, "LocationSimu": PairingHost.full, "LocaWayLite": PairingHost.lite]
}

struct Phone: Equatable {
    enum Trouble: Equatable { case notTrusted, tooOld, developerModeOff, appMissing }

    let udid: String
    let connection: UInt32
    var name = ""
    var version = ""
    var trouble: Trouble?
    var app: InstalledApp?
    /// LocaWay trên máy này đã có khóa.
    var paired = false

    static func supports(_ version: String) -> Bool {
        version.compare("17.4", options: .numeric) != .orderedAscending
    }
}

/// Mọi lệnh ở đây đều chờ iPhone trả lời, nên không gọi từ luồng giao diện.
enum PhoneLink {
    static func wiredPhones() throws -> [Phone] {
        let mux = try openMux()
        defer { idevice_usbmuxd_connection_free(mux) }
        var list: UnsafeMutablePointer<OpaquePointer?>?
        var count: Int32 = 0
        try check(idevice_usbmuxd_get_devices(mux, &list, &count))
        defer { idevice_usbmuxd_device_list_free(list, count) }
        return (0..<Int(count)).compactMap { index in
            // Loại 1 là cắm cáp; máy thấy qua Wi-Fi thì bỏ qua.
            guard let device = list?[index], idevice_usbmuxd_device_get_connection_type(device) == 1,
                  let udid = idevice_usbmuxd_device_get_udid(device) else { return nil }
            defer { idevice_string_free(udid) }
            return Phone(udid: String(cString: udid), connection: idevice_usbmuxd_device_get_device_id(device))
        }
    }

    static func inspect(_ phone: Phone) throws -> Phone {
        var phone = phone
        let mux = try openMux()
        defer { idevice_usbmuxd_connection_free(mux) }
        var record: OpaquePointer?
        guard succeeded(idevice_usbmuxd_get_pair_record(mux, phone.udid, &record)), let record else {
            phone.trouble = .notTrusted
            return phone
        }
        defer { idevice_pairing_file_free(record) }

        let provider = try openProvider(phone)
        defer { idevice_provider_free(provider) }
        var lockdown: OpaquePointer?
        try check(lockdownd_connect(provider, &lockdown))
        defer { lockdownd_client_free(lockdown) }
        phone.name = string(lockdown, "DeviceName") ?? "iPhone"
        phone.version = string(lockdown, "ProductVersion") ?? ""
        guard Phone.supports(phone.version) else {
            phone.trouble = .tooOld
            return phone
        }
        guard succeeded(lockdownd_start_session(lockdown, record)) else {
            phone.trouble = .notTrusted
            return phone
        }
        if developerMode(lockdown) == false {
            phone.trouble = .developerModeOff
        } else {
            let apps = try installedApps(provider)
            // Có cả hai bản thì lo bản chưa ghép đôi trước.
            let waiting = apps.first { (try? hasFile(PairingHandoff.markerName, $0, provider)) != true }
            phone.app = waiting ?? apps.first
            phone.paired = waiting == nil
            if apps.isEmpty { phone.trouble = .appMissing }
        }
        return phone
    }

    /// iPhone chưa từng nối với Xcode không có mục Chế độ nhà phát triển, lệnh này làm mục đó hiện ra.
    static func revealDeveloperMode(_ phone: Phone) throws {
        let provider = try openProvider(phone)
        defer { idevice_provider_free(provider) }
        var amfi: OpaquePointer?
        try check(amfi_connect(provider, &amfi))
        defer { amfi_client_free(amfi) }
        try check(amfi_reveal_developer_mode_option_in_ui(amfi))
    }

    /// Tạo khóa rồi đưa thẳng vào LocaWay. Khóa điều khiển được iPhone nên không ghi ra ổ đĩa của Mac.
    static func pair(_ phone: Phone) throws {
        let provider = try openProvider(phone)
        defer { idevice_provider_free(provider) }
        // Mở app trước, để không tạo khóa mới rồi mới biết là không chép được.
        let app = try app(on: phone)
        let files = try openAppFiles(app, provider)
        defer { afc_client_free(files) }

        var link: OpaquePointer?
        try check(remote_pairing_lockdown_connect(provider, app.host, &link))
        defer { remote_pairing_lockdown_free(link) }
        var key: OpaquePointer?
        try check(rp_pairing_file_generate(app.host, &key))
        defer { rp_pairing_file_free(key) }
        try check(remote_pairing_lockdown_connect_pairing(link, key, nil))
        var bytes: UnsafeMutablePointer<UInt8>?
        var count: UInt = 0
        try check(rp_pairing_file_to_bytes(key, &bytes, &count))
        defer { idevice_data_free(bytes, count) }

        // Ghi tên tạm rồi mới đổi tên, để LocaWay không đọc phải tệp dở.
        let target = "/Documents/" + PairingHandoff.fileName, draft = target + ".tmp"
        var file: OpaquePointer?
        try check(afc_file_open(files, draft, AfcWrOnly, &file))
        let written = afc_file_write(file, bytes, Int(count))
        let closed = afc_file_close(file)
        try check(written)
        try check(closed)
        _ = succeeded(afc_remove_path(files, target))
        try check(afc_rename_path(files, draft, target))
    }

    /// LocaWay xóa tệp ngay khi nhận, nên tệp biến mất nghĩa là app đã có khóa.
    static func appTookKey(_ phone: Phone) throws -> Bool {
        let provider = try openProvider(phone)
        defer { idevice_provider_free(provider) }
        return try !hasFile(PairingHandoff.fileName, app(on: phone), provider)
    }

    /// Đưa LocaWay lên màn hình để người dùng làm tiếp. Dùng dịch vụ có sẵn trong iOS (đã thấy ở 26.1); máy nào thiếu thì báo lỗi.
    static func openApp(_ phone: Phone) throws {
        let provider = try openProvider(phone)
        defer { idevice_provider_free(provider) }
        var proxy: OpaquePointer?
        try check(core_device_proxy_connect(provider, &proxy))
        var port: UInt16 = 0
        let portError = core_device_proxy_get_server_rsd_port(proxy, &port)
        // Thư viện nhận luôn proxy ở bước này nên không giải phóng riêng.
        var adapter: OpaquePointer?
        let adapterError = core_device_proxy_create_tcp_adapter(proxy, &adapter)
        try check(portError)
        try check(adapterError)
        defer { adapter_free(adapter) }
        var stream: OpaquePointer?
        try check(adapter_connect(adapter, port, &stream))
        var handshake: OpaquePointer?
        try check(rsd_handshake_new(stream, &handshake))
        defer { rsd_handshake_free(handshake) }
        var server: OpaquePointer?
        try check(remote_server_connect_rsd(adapter, handshake, &server))
        defer { remote_server_free(server) }
        var control: OpaquePointer?
        try check(process_control_new(server, &control))
        defer { process_control_free(control) }
        var pid: UInt64 = 0
        // Không tắt app đang chạy, vì có thể đang giả lập vị trí.
        try check(process_control_launch_app(control, app(on: phone).id, nil, 0, nil, 0, false, false, &pid))
    }

    private static func app(on phone: Phone) throws -> InstalledApp {
        guard let app = phone.app else { throw SetupError(message: "LocaWay?") }
        return app
    }

    private static func hasFile(_ name: String, _ app: InstalledApp, _ provider: OpaquePointer) throws -> Bool {
        let files = try openAppFiles(app, provider)
        defer { afc_client_free(files) }
        var info = AfcFileInfo()
        guard succeeded(afc_get_file_info(files, "/Documents/" + name, &info)) else { return false }
        afc_file_info_free(&info)
        return true
    }

    private static func openAppFiles(_ app: InstalledApp, _ provider: OpaquePointer) throws -> OpaquePointer {
        var arrest: OpaquePointer?
        try check(house_arrest_client_connect(provider, &arrest))
        var files: OpaquePointer?
        guard succeeded(house_arrest_vend_documents(arrest, app.id, &files)), let files else {
            throw SetupError(message: String(localized: "Bản LocaWay trên iPhone đã cũ. Hãy cập nhật app rồi thử lại."))
        }
        return files
    }

    private static func openMux() throws -> OpaquePointer {
        var mux: OpaquePointer?
        try check(idevice_usbmuxd_new_default_connection(0, &mux))
        guard let mux else { throw SetupError(message: "usbmuxd") }
        return mux
    }

    private static func openProvider(_ phone: Phone) throws -> OpaquePointer {
        var address: OpaquePointer?
        try check(idevice_usbmuxd_default_addr_new(&address))
        var provider: OpaquePointer?
        // Thư viện nhận luôn địa chỉ này nên không giải phóng ở đây.
        try check(usbmuxd_provider_new(address, 0, phone.udid, phone.connection, "locaway", &provider))
        guard let provider else { throw SetupError(message: "usbmuxd") }
        return provider
    }

    private static func string(_ lockdown: OpaquePointer?, _ key: String) -> String? {
        var node: plist_t?
        guard succeeded(lockdownd_get_value(lockdown, key, nil, &node)), let node else { return nil }
        defer { plist_free(node) }
        return string(node)
    }

    private static func string(_ node: plist_t) -> String? {
        var text: UnsafeMutablePointer<CChar>?
        plist_get_string_val(node, &text)
        guard let text else { return nil }
        defer { plist_mem_free(text) }
        return String(cString: text)
    }

    /// nil khi không đọc được, để không chặn nhầm.
    private static func developerMode(_ lockdown: OpaquePointer?) -> Bool? {
        var node: plist_t?
        guard succeeded(lockdownd_get_value(lockdown, "DeveloperModeStatus", "com.apple.security.mac.amfi", &node)), let node else { return nil }
        defer { plist_free(node) }
        var on: UInt8 = 0
        plist_get_bool_val(node, &on)
        return on != 0
    }

    private static func installedApps(_ provider: OpaquePointer) throws -> [InstalledApp] {
        var proxy: OpaquePointer?
        try check(installation_proxy_connect(provider, &proxy))
        defer { installation_proxy_client_free(proxy) }
        var result: UnsafeMutableRawPointer?
        var count = 0
        try check(installation_proxy_get_apps(proxy, "User", nil, 0, &result, &count))
        guard let result else { return [] }
        let list = result.assumingMemoryBound(to: plist_t?.self)
        var apps: [InstalledApp] = []
        for index in 0..<count {
            guard let item = list[index] else { continue }
            defer { plist_free(item) }
            // Hai giá trị này thuộc về item nên không giải phóng riêng.
            guard let program = plist_dict_get_item(item, "CFBundleExecutable").flatMap(string),
                  let host = InstalledApp.hosts[program],
                  let id = plist_dict_get_item(item, "CFBundleIdentifier").flatMap(string) else { continue }
            apps.append(InstalledApp(id: id, host: host))
        }
        return apps.sorted { $0.id < $1.id }
    }

    private static func succeeded(_ error: UnsafeMutablePointer<IdeviceFfiError>?) -> Bool {
        guard let error else { return true }
        idevice_error_free(error)
        return false
    }

    private static func check(_ error: UnsafeMutablePointer<IdeviceFfiError>?) throws {
        guard let error else { return }
        defer { idevice_error_free(error) }
        let text = error.pointee.message.map { String(cString: $0) } ?? "?"
        throw SetupError(message: "\(text) (\(error.pointee.code))")
    }
}
