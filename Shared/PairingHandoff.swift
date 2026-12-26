import Foundation

/// LocaWay Setup trên Mac đặt khóa vào thư mục Documents của app, app nhận rồi xóa ngay.
enum PairingHandoff {
    static let fileName = "locaway-pairing.plist"
    /// Tệp rỗng để LocaWay Setup biết app đã có khóa, khỏi ghép lại mỗi lần cắm cáp. Xóa app thì tệp này mất theo.
    static let markerName = "locaway-paired"
}

/// Tên máy trong khóa ghép đôi. iPhone nhận ra khóa theo tên này, nên đổi tên app cũng không được đổi nó:
/// khóa đang dùng sẽ hỏng. Bản Lite có tên riêng để hai bản cài cạnh nhau không giành khóa của nhau.
enum PairingHost {
    static let full = "Locaway"
    static let lite = "LocaWay Lite"

    #if LITE
    static let name = lite
    #else
    static let name = full
    #endif
}
