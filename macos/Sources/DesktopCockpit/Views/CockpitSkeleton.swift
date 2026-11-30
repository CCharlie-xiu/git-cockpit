import SwiftUI

/// 高精度骨架块：匹配真实行高 / 图标圆圈，带自然 Shimmer
struct CockpitSkeletonBlock: View {
    var width: CGFloat? = nil
    var height: CGFloat
    var corner: CGFloat = 4
    var circle: Bool = false

    @State private var phase: CGFloat = -1

    var body: some View {
        Group {
            if circle {
                Circle()
                    .fill(CockpitToken.skeletonBase)
                    .frame(width: height, height: height)
                    .overlay(shimmerMask(Circle()))
                    .clipShape(Circle())
            } else {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(CockpitToken.skeletonBase)
                    .frame(width: width, height: height)
                    .overlay(shimmerMask(RoundedRectangle(cornerRadius: corner, style: .continuous)))
                    .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            }
        }
        .onAppear {
            withAnimation(.linear(duration: CockpitTheme.shimmerDuration).repeatForever(autoreverses: false)) {
                phase = 1.35
            }
        }
    }

    private func shimmerMask<S: Shape>(_ shape: S) -> some View {
        shape.fill(
            LinearGradient(
                stops: [
                    .init(color: .clear, location: max(0, phase - 0.35)),
                    .init(color: CockpitToken.skeletonHighlight, location: phase),
                    .init(color: .clear, location: min(1, phase + 0.35))
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
    }
}

/// POI 列表行骨架：圆圈 + 标题行 + 副标题行（严格对齐真实 rowHeight）
struct POIRowSkeleton: View {
    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            CockpitSkeletonBlock(height: CockpitTheme.iconCircle, circle: true)
            VStack(alignment: .leading, spacing: 6) {
                CockpitSkeletonBlock(width: 120, height: 12, corner: 3)
                CockpitSkeletonBlock(width: 88, height: 10, corner: 3)
                CockpitSkeletonBlock(width: 160, height: 10, corner: 3)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(height: CockpitTheme.rowHeight, alignment: .center)
    }
}

struct POIListSkeleton: View {
    var rows: Int = 6

    var body: some View {
        VStack(spacing: 2) {
            ForEach(0..<rows, id: \.self) { _ in
                POIRowSkeleton()
            }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 10)
        .accessibilityLabel("加载中")
    }
}

struct CommitChipSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CockpitSkeletonBlock(width: 150, height: 11, corner: 3)
            CockpitSkeletonBlock(width: 150, height: 11, corner: 3)
            CockpitSkeletonBlock(width: 96, height: 10, corner: 3)
        }
        .padding(10)
        .frame(width: 180, height: 72, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(CockpitToken.surface)
        )
    }
}
