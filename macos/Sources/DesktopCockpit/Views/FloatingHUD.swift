import SwiftUI

/// 高对比悬浮毛玻璃卡片
struct FloatingGlassCard<Content: View>: View {
    var width: CGFloat? = nil
    var maxHeight: CGFloat? = nil
    var equalHeight: CGFloat? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .frame(width: width, alignment: .topLeading)
            .frame(height: equalHeight, alignment: .center)
            .frame(maxHeight: maxHeight, alignment: .top)
            .background(
                RoundedRectangle(cornerRadius: CockpitTheme.floatingCardRadius, style: .continuous)
                    .fill(Color.white.opacity(0.88))
                    .background(
                        RoundedRectangle(cornerRadius: CockpitTheme.floatingCardRadius, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
                    .shadow(color: .black.opacity(0.08), radius: 24, x: 0, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CockpitTheme.floatingCardRadius, style: .continuous)
                    .strokeBorder(CockpitToken.borderLight, lineWidth: 0.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: CockpitTheme.floatingCardRadius, style: .continuous))
    }
}

struct FloatingDarkGlassCard<Content: View>: View {
    var width: CGFloat? = nil
    var maxHeight: CGFloat? = nil
    var equalHeight: CGFloat? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .frame(width: width, alignment: .topLeading)
            .frame(height: equalHeight, alignment: .center)
            .frame(maxHeight: maxHeight, alignment: .top)
            .background(
                RoundedRectangle(cornerRadius: CockpitTheme.floatingCardRadius, style: .continuous)
                    .fill(CockpitToken.surfaceRaised)
                    .background(
                        RoundedRectangle(cornerRadius: CockpitTheme.floatingCardRadius, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
                    .shadow(color: CockpitToken.shadowCard, radius: 24, x: 0, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CockpitTheme.floatingCardRadius, style: .continuous)
                    .strokeBorder(CockpitToken.borderSoft, lineWidth: 0.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: CockpitTheme.floatingCardRadius, style: .continuous))
            .foregroundStyle(CockpitToken.textPrimary)
    }
}

struct FloatingCapsuleButton: View {
    let title: String
    let symbol: String
    var dark: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(dark ? CockpitToken.textPrimary : Color.primary)
            .padding(.horizontal, 10)
            .frame(height: CockpitTheme.controlHeight)
            .background(
                Capsule(style: .continuous)
                    .fill(dark ? CockpitToken.surfaceHover : Color.white.opacity(0.88))
                    .shadow(color: CockpitToken.shadowSoft, radius: 8, y: 2)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(dark ? CockpitToken.borderSoft : CockpitToken.borderLight, lineWidth: 0.5)
            )
        }
        .tacticalInteractive()
    }
}
