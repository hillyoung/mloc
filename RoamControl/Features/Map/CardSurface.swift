import SwiftUI

/// 底部浮层的统一底：系统玻璃。
///
/// 照 Scripting 版底部面板的做法：圆角 24，投影朝上。
/// 选点卡片与路线卡片共用，免得两张卡的质感对不上。
struct CardSurface: ViewModifier {
    func body(content: Content) -> some View {
        content
            .wlocGlass(in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: .black.opacity(0.15), radius: 20, y: -5)
    }
}

extension View {
    func cardSurface() -> some View {
        modifier(CardSurface())
    }

    /// iOS 26 用系统玻璃，旧系统用材质兜底。
    @ViewBuilder
    func wlocGlass<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape)
        }
    }
}
