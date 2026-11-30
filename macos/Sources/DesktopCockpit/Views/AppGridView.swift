import SwiftUI

struct AppGridView: View {
    @ObservedObject var catalog: AppCatalog
    var runningOnly: Bool = false

    private var items: [CatalogApp] {
        if runningOnly {
            let q = catalog.searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let base = catalog.apps.filter(\.isRunning)
            guard !q.isEmpty else { return base }
            return base.filter {
                $0.name.lowercased().contains(q)
                    || ($0.bundleIdentifier?.lowercased().contains(q) ?? false)
            }
        }
        return catalog.filteredApps
    }

    var body: some View {
        Group {
            if catalog.isLoading && catalog.apps.isEmpty {
                ProgressView("正在扫描应用…")
                    .font(.system(size: CockpitTheme.bodySize))
                    .tint(CockpitToken.iceCyan)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if items.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(CockpitToken.textTertiary)
                    Text(runningOnly ? "当前没有运行中的应用" : "没有匹配的应用")
                        .font(.system(size: CockpitTheme.bodySize))
                        .foregroundStyle(CockpitToken.textSecondary)
                    Text("试试清空搜索或切换分段")
                        .font(.system(size: CockpitTheme.captionSize))
                        .foregroundStyle(CockpitToken.textTertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 96, maximum: 120), spacing: 12)],
                        spacing: 12
                    ) {
                        ForEach(items) { app in
                            AppTile(app: app) {
                                catalog.launch(app)
                            }
                        }
                    }
                    .padding(20)
                }
            }
        }
        .background(CockpitTheme.contentBackground)
    }
}

struct AppTile: View {
    let app: CatalogApp
    let action: () -> Void

    @State private var hovering = false
    @State private var pressing = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    Image(nsImage: app.icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 48, height: 48)

                    if app.isRunning {
                        Circle()
                            .fill(Color(red: 52 / 255, green: 211 / 255, blue: 153 / 255))
                            .frame(width: 8, height: 8)
                            .overlay(Circle().strokeBorder(CockpitToken.canvas, lineWidth: 1.5))
                            .offset(x: 2, y: -2)
                    }
                }

                Text(app.name)
                    .font(.system(size: CockpitTheme.captionSize, weight: .medium))
                    .foregroundStyle(CockpitToken.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(height: 28, alignment: .top)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: CockpitTheme.controlRadius, style: .continuous)
                    .fill(tileFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CockpitTheme.controlRadius, style: .continuous)
                    .strokeBorder(
                        hovering ? CockpitToken.iceCyan.opacity(0.45) : Color.clear,
                        lineWidth: 1
                    )
            )
            .scaleEffect(pressing ? 0.98 : 1)
            .animation(.easeOut(duration: CockpitTheme.hoverDuration), value: hovering)
            .animation(.easeOut(duration: CockpitTheme.hoverDuration), value: pressing)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in pressing = true }
                .onEnded { _ in pressing = false }
        )
        .help(app.bundleIdentifier ?? app.url.path)
    }

    private var tileFill: Color {
        if pressing { return CockpitTheme.selectionFillActive }
        if hovering { return CockpitTheme.hoverFill }
        return CockpitTheme.contentBackgroundPure.opacity(0.55)
    }
}
