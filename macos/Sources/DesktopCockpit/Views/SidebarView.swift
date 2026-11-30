import SwiftUI

enum SidebarItem: String, CaseIterable, Identifiable {
    case cockpit
    case launcher
    case running
    case windows
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cockpit: return "git驾驶舱"
        case .launcher: return "启动器"
        case .running: return "运行中"
        case .windows: return "窗口"
        case .settings: return "设置"
        }
    }

    /// 战术细线图标
    var symbol: String {
        switch self {
        case .cockpit: return "gauge.with.dots.needle.67percent"
        case .launcher: return "square.grid.2x2"
        case .running: return "target"
        case .windows: return "macwindow.on.rectangle"
        case .settings: return "gearshape"
        }
    }
}

struct SidebarView: View {
    @Binding var selection: SidebarItem
    @Binding var expanded: Bool
    let installedCount: Int
    let runningCount: Int
    var windowCount: Int = 0
    /// 地图内嵌悬浮暗黑毛玻璃导轨
    var floating: Bool = false

    /// 主航段（设置沉底）
    private var primaryItems: [SidebarItem] {
        [.cockpit, .launcher, .running, .windows]
    }

    var body: some View {
        Group {
            if floating {
                tacticalRail
            } else {
                classicSidebar
            }
        }
        .frame(width: expanded ? CockpitTheme.sidebarExpandedWidth : CockpitTheme.iconRailWidth)
        .animation(.easeInOut(duration: CockpitTheme.foldDuration), value: expanded)
        .preferredColorScheme(floating ? .dark : nil)
    }

    // MARK: - Tactical HUD rail

    private var tacticalRail: some View {
        ZStack {
            // 烟黑曜石半透明
            VisualEffectView(material: .hudWindow, blendingMode: .withinWindow)
            CockpitTheme.floatingRailFill

            VStack(spacing: 0) {
                // Top: toggle
                tacticalToggle
                    .padding(.top, 10)
                    .padding(.bottom, 8)

                // 发光发丝分割线
                ZStack {
                    Rectangle()
                        .fill(CockpitTheme.iceCyan.opacity(0.18))
                        .frame(height: 1)
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    CockpitTheme.iceCyan.opacity(0.0),
                                    CockpitTheme.iceCyanBright.opacity(0.75),
                                    CockpitTheme.iceCyan.opacity(0.0)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(height: 1)
                        .blur(radius: 0.6)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 8)

                // Primary nav
                VStack(spacing: 4) {
                    ForEach(primaryItems) { item in
                        if expanded {
                            SidebarNavRow(
                                item: item,
                                isSelected: selection == item,
                                badge: badge(for: item),
                                compact: false,
                                tactical: true
                            ) {
                                withAnimation(.easeOut(duration: CockpitTheme.hoverDuration)) {
                                    selection = item
                                }
                            }
                        } else {
                            TacticalIconButton(
                                item: item,
                                isSelected: selection == item,
                                badge: badge(for: item)
                            ) {
                                withAnimation(.easeOut(duration: CockpitTheme.hoverDuration)) {
                                    selection = item
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, expanded ? 10 : 8)

                Spacer(minLength: 8)

                // Bottom anchor: settings + online tick
                VStack(spacing: 8) {
                    if expanded {
                        SidebarNavRow(
                            item: .settings,
                            isSelected: selection == .settings,
                            badge: nil,
                            compact: false,
                            tactical: true
                        ) {
                            withAnimation(.easeOut(duration: CockpitTheme.hoverDuration)) {
                                selection = .settings
                            }
                        }
                        .padding(.horizontal, 10)
                    } else {
                        TacticalIconButton(
                            item: .settings,
                            isSelected: selection == .settings,
                            badge: nil
                        ) {
                            withAnimation(.easeOut(duration: CockpitTheme.hoverDuration)) {
                                selection = .settings
                            }
                        }
                        .padding(.horizontal, 8)
                    }

                    // 系统在线指示
                    Circle()
                        .fill(CockpitTheme.iceCyanBright)
                        .frame(width: 5, height: 5)
                        .shadow(color: CockpitTheme.iceCyan.opacity(0.9), radius: 4, y: 0)
                        .padding(.bottom, 12)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: CockpitTheme.floatingRailRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CockpitTheme.floatingRailRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            CockpitTheme.iceCyan.opacity(0.55),
                            CockpitTheme.floatingRailStrokeAlt,
                            CockpitTheme.iceCyan.opacity(0.35)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .overlay { cornerBrackets }
        .shadow(color: .black.opacity(0.4), radius: 18, x: 0, y: 8)
        .shadow(color: CockpitTheme.iceCyan.opacity(0.08), radius: 10, y: 0)
    }

    private var tacticalToggle: some View {
        Button {
            withAnimation(.easeInOut(duration: CockpitTheme.foldDuration)) {
                expanded.toggle()
            }
        } label: {
            Image(systemName: "sidebar.left")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(CockpitTheme.steelIcon.opacity(0.9))
                .frame(width: 36, height: 32)
                .contentShape(Rectangle())
        }
        .tacticalInteractive()
        .help(expanded ? "收起侧边栏" : "展开侧边栏")
        .frame(maxWidth: .infinity)
    }

    /// 上下端冰青 L 角括号
    private var cornerBrackets: some View {
        GeometryReader { geo in
            let inset: CGFloat = 5
            let arm: CGFloat = 10
            let stroke = CockpitTheme.iceCyanBright.opacity(0.7)

            // Top-left
            Path { p in
                p.move(to: CGPoint(x: inset, y: inset + arm))
                p.addLine(to: CGPoint(x: inset, y: inset))
                p.addLine(to: CGPoint(x: inset + arm, y: inset))
            }
            .stroke(stroke, style: StrokeStyle(lineWidth: 1.2, lineCap: .square, lineJoin: .miter))
            .shadow(color: CockpitTheme.iceCyan.opacity(0.65), radius: 3)

            // Top-right
            Path { p in
                p.move(to: CGPoint(x: geo.size.width - inset - arm, y: inset))
                p.addLine(to: CGPoint(x: geo.size.width - inset, y: inset))
                p.addLine(to: CGPoint(x: geo.size.width - inset, y: inset + arm))
            }
            .stroke(stroke, style: StrokeStyle(lineWidth: 1.2, lineCap: .square, lineJoin: .miter))
            .shadow(color: CockpitTheme.iceCyan.opacity(0.65), radius: 3)

            // Bottom-left
            Path { p in
                p.move(to: CGPoint(x: inset, y: geo.size.height - inset - arm))
                p.addLine(to: CGPoint(x: inset, y: geo.size.height - inset))
                p.addLine(to: CGPoint(x: inset + arm, y: geo.size.height - inset))
            }
            .stroke(stroke, style: StrokeStyle(lineWidth: 1.2, lineCap: .square, lineJoin: .miter))
            .shadow(color: CockpitTheme.iceCyan.opacity(0.65), radius: 3)

            // Bottom-right
            Path { p in
                p.move(to: CGPoint(x: geo.size.width - inset - arm, y: geo.size.height - inset))
                p.addLine(to: CGPoint(x: geo.size.width - inset, y: geo.size.height - inset))
                p.addLine(to: CGPoint(x: geo.size.width - inset, y: geo.size.height - inset - arm))
            }
            .stroke(stroke, style: StrokeStyle(lineWidth: 1.2, lineCap: .square, lineJoin: .miter))
            .shadow(color: CockpitTheme.iceCyan.opacity(0.65), radius: 3)
        }
        .allowsHitTesting(false)
    }

    // MARK: - Classic (non-floating)

    private var classicSidebar: some View {
        ZStack {
            VisualEffectView(material: .sidebar, blendingMode: .behindWindow)
            CockpitTheme.sidebarTint

            VStack(alignment: .leading, spacing: 0) {
                classicHeader
                Rectangle()
                    .fill(CockpitTheme.hairline)
                    .frame(height: 0.5)
                    .padding(.horizontal, expanded ? 12 : 10)

                VStack(spacing: 2) {
                    ForEach(SidebarItem.allCases) { item in
                        if expanded {
                            SidebarNavRow(
                                item: item,
                                isSelected: selection == item,
                                badge: badge(for: item),
                                compact: false,
                                tactical: false
                            ) {
                                selection = item
                            }
                        } else {
                            SidebarIconButton(
                                item: item,
                                isSelected: selection == item,
                                badge: badge(for: item)
                            ) {
                                selection = item
                            }
                        }
                    }
                }
                .padding(.horizontal, expanded ? 10 : 8)
                .padding(.top, 8)

                Spacer(minLength: 0)

                if expanded {
                    expandedStats
                }
            }
        }
    }

    private var classicHeader: some View {
        Group {
            if expanded {
                HStack(spacing: 8) {
                    Button {
                        withAnimation(.easeInOut(duration: CockpitTheme.foldDuration)) {
                            expanded.toggle()
                        }
                    } label: {
                        Image(systemName: "sidebar.left")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)

                    Text("git驾驶舱")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer(minLength: 0)
                }
                .padding(.leading, CockpitTheme.trafficLightInset)
                .padding(.trailing, 12)
                .frame(height: CockpitTheme.toolbarHeight)
            } else {
                HStack {
                    Spacer()
                    Button {
                        withAnimation(.easeInOut(duration: CockpitTheme.foldDuration)) {
                            expanded.toggle()
                        }
                    } label: {
                        Image(systemName: "sidebar.left")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 36, height: 28)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                .frame(height: CockpitTheme.toolbarHeight)
                .padding(.top, 28)
            }
        }
    }

    private var expandedStats: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("本机")
                .font(.system(size: CockpitTheme.captionSize, weight: .medium))
                .foregroundStyle(Color.secondary.opacity(0.8))
                .padding(.horizontal, 6)

            HStack {
                Text("已安装").font(.system(size: CockpitTheme.captionSize)).foregroundStyle(.secondary)
                Spacer()
                Text("\(installedCount)").font(CockpitTheme.monoDigit(CockpitTheme.captionSize))
            }
            .padding(.horizontal, 6)
            HStack {
                Text("运行中").font(.system(size: CockpitTheme.captionSize)).foregroundStyle(.secondary)
                Spacer()
                Text("\(runningCount)").font(CockpitTheme.monoDigit(CockpitTheme.captionSize))
            }
            .padding(.horizontal, 6)
            HStack {
                Text("窗口").font(.system(size: CockpitTheme.captionSize)).foregroundStyle(.secondary)
                Spacer()
                Text("\(windowCount)").font(CockpitTheme.monoDigit(CockpitTheme.captionSize))
            }
            .padding(.horizontal, 6)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 16)
    }

    private func badge(for item: SidebarItem) -> Int? {
        switch item {
        case .running: return runningCount
        case .windows: return windowCount
        default: return nil
        }
    }
}

// MARK: - Tactical icon button (collapsed rail)

private struct TacticalIconButton: View {
    let item: SidebarItem
    let isSelected: Bool
    let badge: Int?
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                ZStack(alignment: .leading) {
                    // 选中槽：冰青半透明 + 描边
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isSelected ? CockpitTheme.iceCyan.opacity(0.14) : (hovering ? Color.white.opacity(0.05) : Color.clear))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(
                                    isSelected ? CockpitTheme.iceCyan.opacity(0.75) : Color.clear,
                                    lineWidth: 1
                                )
                        )
                        .shadow(color: isSelected ? CockpitTheme.iceCyan.opacity(0.25) : .clear, radius: 6, y: 0)

                    // 左侧 2px 亮青强调条
                    if isSelected {
                        RoundedRectangle(cornerRadius: 1, style: .continuous)
                            .fill(CockpitTheme.iceCyanBright)
                            .frame(width: 2, height: 22)
                            .shadow(color: CockpitTheme.iceCyan.opacity(0.8), radius: 3)
                            .padding(.leading, 3)
                    }

                    Image(systemName: item.symbol)
                        .font(.system(size: 15, weight: isSelected ? .semibold : .regular))
                        .symbolRenderingMode(.monochrome)
                        .foregroundStyle(
                            isSelected
                                ? CockpitTheme.iceCyanBright
                                : CockpitTheme.steelIcon.opacity(hovering ? 0.95 : 0.72)
                        )
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                }
                .frame(height: 36)

                if let badge, badge > 0 {
                    TacticalBadge(value: badge)
                        .offset(x: 5, y: -3)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(TacticalPressableStyle())
        .tacticalHoverCursor()
        .help(item.title)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: CockpitTheme.hoverDuration), value: hovering)
        .animation(.easeOut(duration: CockpitTheme.hoverDuration), value: isSelected)
    }
}

// MARK: - Dark-glass micro badge

private struct TacticalBadge: View {
    let value: Int

    var body: some View {
        Text(value > 99 ? "99+" : "\(value)")
            .font(.system(size: 8, weight: .bold, design: .monospaced))
            .foregroundStyle(CockpitTheme.iceCyanBright)
            .padding(.horizontal, 4)
            .padding(.vertical, 1.5)
            .background(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(Color.black.opacity(0.72))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .strokeBorder(CockpitTheme.iceCyan.opacity(0.65), lineWidth: 1)
            )
            .shadow(color: CockpitTheme.iceCyan.opacity(0.25), radius: 3)
    }
}

// MARK: - Legacy compact icon (classic sidebar)

private struct SidebarIconButton: View {
    let item: SidebarItem
    let isSelected: Bool
    let badge: Int?
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: item.symbol)
                    .font(.system(size: 15, weight: isSelected ? .semibold : .regular))
                    .frame(width: 40, height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: CockpitTheme.navItemRadius, style: .continuous)
                            .fill(isSelected ? CockpitTheme.selectionFill : (hovering ? CockpitTheme.hoverFill : .clear))
                    )

                if let badge, badge > 0 {
                    Text(badge > 99 ? "99+" : "\(badge)")
                        .font(.system(size: 8, weight: .bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.accentColor))
                        .offset(x: 4, y: -2)
                }
            }
            .frame(maxWidth: .infinity)
            .foregroundStyle(isSelected ? Color.accentColor : Color.primary.opacity(0.8))
        }
        .buttonStyle(.plain)
        .help(item.title)
        .onHover { hovering = $0 }
    }
}

private struct SidebarNavRow: View {
    let item: SidebarItem
    let isSelected: Bool
    let badge: Int?
    let compact: Bool
    var tactical: Bool = false
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if tactical && isSelected {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(CockpitTheme.iceCyanBright)
                        .frame(width: 2, height: 16)
                        .shadow(color: CockpitTheme.iceCyan.opacity(0.7), radius: 2)
                }

                Image(systemName: item.symbol)
                    .font(.system(size: 13, weight: .regular))
                    .symbolRenderingMode(.monochrome)
                    .frame(width: 18, height: 18)

                Text(item.title)
                    .font(.system(size: CockpitTheme.bodySize, weight: isSelected ? .semibold : .regular))
                    .lineLimit(1)

                Spacer(minLength: 0)

                if let badge, badge > 0 {
                    if tactical {
                        TacticalBadge(value: badge)
                    } else {
                        Text("\(badge)")
                            .font(.system(size: 10, weight: .semibold).monospacedDigit())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.black.opacity(0.05)))
                    }
                }
            }
            .foregroundStyle(
                tactical
                    ? (isSelected ? CockpitTheme.iceCyanBright : CockpitTheme.steelIcon.opacity(0.85))
                    : (isSelected ? Color.accentColor : Color.primary.opacity(0.85))
            )
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: CockpitTheme.navItemRadius, style: .continuous)
                    .fill(rowFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: CockpitTheme.navItemRadius, style: .continuous)
                            .strokeBorder(
                                tactical && isSelected ? CockpitTheme.iceCyan.opacity(0.55) : Color.clear,
                                lineWidth: 1
                            )
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: CockpitTheme.navItemRadius, style: .continuous))
        }
        .buttonStyle(TacticalPressableStyle())
        .tacticalHoverCursor()
        .help(item.title)
        .onHover { hovering = $0 }
    }

    private var rowFill: Color {
        if isSelected {
            return tactical ? CockpitTheme.iceCyan.opacity(0.12) : CockpitTheme.selectionFill
        }
        if hovering {
            return tactical ? Color.white.opacity(0.05) : CockpitTheme.hoverFill
        }
        return .clear
    }
}
