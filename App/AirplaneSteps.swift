import SwiftUI

/// Các bước phải làm khi iOS không cho kết nối bằng 4G/5G. Bước đang cần làm được tô đậm.
struct AirplaneSteps: View {
    let isAirplaneOn: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("iPhone chưa cho kết nối bằng 4G/5G", systemImage: "airplane").font(.subheadline.bold())
            step(1, "Vuốt từ góc trên bên phải xuống, bấm hình máy bay để bật", isDone: isAirplaneOn, isCurrent: !isAirplaneOn)
            step(2, "Quay lại đây chờ vài giây, app tự kết nối", isCurrent: isAirplaneOn)
            step(3, "Khi app báo đã đổi xong, tắt Chế độ máy bay")
            Text("Mẹo: mở LocaWay lúc có Wi-Fi trước khi ra ngoài thì không cần làm các bước này.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
    }

    private func step(_ number: Int, _ text: LocalizedStringKey, isDone: Bool = false, isCurrent: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: isDone ? "checkmark.circle.fill" : isCurrent ? "\(number).circle.fill" : "\(number).circle")
                .foregroundStyle(isDone ? .green : isCurrent ? Color.accentColor : .secondary)
            Text(text).fontWeight(isCurrent ? .semibold : .regular).foregroundStyle(isCurrent ? .primary : .secondary)
        }
        .font(.footnote)
        .accessibilityElement(children: .combine)
    }
}
