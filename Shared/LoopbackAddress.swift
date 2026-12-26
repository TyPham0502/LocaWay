/// Hai đầu của VPN nội bộ. App gọi tới `peer`; tunnel đổi chỗ nguồn/đích để gói tin quay lại chính iPhone.
enum LoopbackAddress {
    static let device = "10.7.0.2"
    static let peer = "10.7.0.1"
}
