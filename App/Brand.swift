import SwiftUI

/// Logo của app, bo góc như biểu tượng ngoài màn hình chính.
struct BrandLogo: View {
    let size: CGFloat

    var body: some View {
        Image("Logo")
            .resizable()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Huy hiệu nhỏ đặt trên bản đồ, để ảnh chụp màn hình luôn cho biết đây là app nào.
struct BrandBadge: View {
    var body: some View {
        HStack(spacing: 6) {
            BrandLogo(size: 22)
            Text(verbatim: "LocaWay").font(.footnote.weight(.semibold))
        }
        .padding(.leading, 5)
        .padding(.trailing, 10)
        .padding(.vertical, 5)
        .background(.regularMaterial, in: Capsule())
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        // Chạm xuyên qua để không che mất phần bản đồ bên dưới.
        .allowsHitTesting(false)
    }
}
