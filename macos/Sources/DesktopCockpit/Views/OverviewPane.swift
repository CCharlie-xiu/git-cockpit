import SwiftUI

struct OverviewPane: View {
    @ObservedObject var catalog: AppCatalog

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("git驾驶舱")
                        .font(.system(size: CockpitTheme.titleSize, weight: .bold))
                    Text("常驻桌面层控制台 · 应用清单与运行态一览")
                        .font(.system(size: CockpitTheme.bodySize))
                        .foregroundStyle(.secondary)
                }

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12)
                    ],
                    spacing: 12
                ) {
                    MetricCard(
                        title: "已安装应用",
                        value: "\(catalog.installedCount)",
                        caption: "Applications 扫描",
                        symbol: "square.stack.3d.up"
                    )
                    MetricCard(
                        title: "运行中",
                        value: "\(catalog.runningCount)",
                        caption: "regular activation",
                        symbol: "bolt.horizontal.circle"
                    )
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        MetricCard(
                            title: "本地时间",
                            value: timeString(context.date),
                            caption: "tabular nums",
                            symbol: "clock"
                        )
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("最近可用")
                        .font(.system(size: CockpitTheme.bodySize, weight: .semibold))

                    let preview = Array(catalog.apps.prefix(8))
                    if preview.isEmpty {
                        Text(catalog.isLoading ? "正在扫描…" : "暂无应用")
                            .font(.system(size: CockpitTheme.captionSize))
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 12)
                    } else {
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 88, maximum: 110), spacing: 10)],
                            spacing: 10
                        ) {
                            ForEach(preview) { app in
                                AppTile(app: app) {
                                    catalog.launch(app)
                                }
                            }
                        }
                    }
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: CockpitTheme.cardRadius, style: .continuous)
                        .fill(CockpitTheme.contentBackgroundPure)
                        .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 2)
                        .shadow(color: .black.opacity(0.03), radius: 1, x: 0, y: 0)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: CockpitTheme.cardRadius, style: .continuous)
                        .strokeBorder(CockpitTheme.hairline, lineWidth: 1)
                )
            }
            .padding(20)
        }
        .background(CockpitTheme.contentBackground)
    }

    private func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }
}

private struct MetricCard: View {
    let title: String
    let value: String
    let caption: String
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            Text(value)
                .font(.system(size: 24, weight: .semibold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: CockpitTheme.bodySize, weight: .medium))
                Text(caption)
                    .font(.system(size: CockpitTheme.captionSize))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: CockpitTheme.cardRadius, style: .continuous)
                .fill(CockpitTheme.contentBackgroundPure)
                .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 2)
                .shadow(color: .black.opacity(0.03), radius: 1, x: 0, y: 0)
        )
        .overlay(
            RoundedRectangle(cornerRadius: CockpitTheme.cardRadius, style: .continuous)
                .strokeBorder(CockpitTheme.hairline, lineWidth: 1)
        )
    }
}
