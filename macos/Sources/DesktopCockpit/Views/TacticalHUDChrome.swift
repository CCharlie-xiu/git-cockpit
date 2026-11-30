import AppKit
import SwiftUI

/// SpaceX / Jarvis / Palantir 风格战术 HUD Token（仅左侧三块浮层）
enum TacticalHUD {
    static let iceCyan = Color(red: 103 / 255, green: 232 / 255, blue: 249 / 255) // #67E8F9
    static let iceBlue = Color(red: 56 / 255, green: 189 / 255, blue: 248 / 255) // #38BDF8
    static let slateBlue = Color(red: 100 / 255, green: 116 / 255, blue: 139 / 255) // #64748B
    static let emerald = Color(red: 52 / 255, green: 211 / 255, blue: 153 / 255) // #34D399
    static let obsidian = Color(red: 8 / 255, green: 10 / 255, blue: 14 / 255).opacity(0.78)
    static let rim = LinearGradient(
        colors: [iceCyan.opacity(0.85), iceBlue.opacity(0.55), slateBlue.opacity(0.7)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let panelWidth: CGFloat = CockpitTheme.leftColumnWidth
    static let chamfer: CGFloat = 9
    static let bracketLen: CGFloat = 11
    static let bracketThick: CGFloat = 1.2
}

/// 斜切角矩形（仅右上 / 右下，左缘保持垂直对齐）
struct ChamferedRectangle: Shape {
    var chamfer: CGFloat = TacticalHUD.chamfer

    func path(in rect: CGRect) -> Path {
        let c = min(chamfer, min(rect.width, rect.height) * 0.25)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - c, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + c))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - c))
        p.addLine(to: CGPoint(x: rect.maxX - c, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// 四角 L 型精密标线
struct CornerBracketOverlay: View {
    var color: Color = TacticalHUD.iceCyan
    var len: CGFloat = TacticalHUD.bracketLen
    var thick: CGFloat = TacticalHUD.bracketThick
    var inset: CGFloat = 3

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                // TL
                Path { p in
                    p.move(to: CGPoint(x: inset, y: inset + len))
                    p.addLine(to: CGPoint(x: inset, y: inset))
                    p.addLine(to: CGPoint(x: inset + len, y: inset))
                }
                .stroke(color.opacity(0.9), style: StrokeStyle(lineWidth: thick, lineCap: .square, lineJoin: .miter))
                // TR
                Path { p in
                    p.move(to: CGPoint(x: w - inset - len, y: inset))
                    p.addLine(to: CGPoint(x: w - inset, y: inset))
                    p.addLine(to: CGPoint(x: w - inset, y: inset + len))
                }
                .stroke(color.opacity(0.85), style: StrokeStyle(lineWidth: thick, lineCap: .square, lineJoin: .miter))
                // BL
                Path { p in
                    p.move(to: CGPoint(x: inset, y: h - inset - len))
                    p.addLine(to: CGPoint(x: inset, y: h - inset))
                    p.addLine(to: CGPoint(x: inset + len, y: h - inset))
                }
                .stroke(color.opacity(0.85), style: StrokeStyle(lineWidth: thick, lineCap: .square, lineJoin: .miter))
                // BR
                Path { p in
                    p.move(to: CGPoint(x: w - inset - len, y: h - inset))
                    p.addLine(to: CGPoint(x: w - inset, y: h - inset))
                    p.addLine(to: CGPoint(x: w - inset, y: h - inset - len))
                }
                .stroke(color.opacity(0.9), style: StrokeStyle(lineWidth: thick, lineCap: .square, lineJoin: .miter))
            }
        }
        .allowsHitTesting(false)
    }
}

struct TacticalGlassPanel<Content: View>: View {
    var width: CGFloat? = TacticalHUD.panelWidth
    var maxHeight: CGFloat? = nil
    var equalHeight: CGFloat? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(width: width, height: equalHeight, alignment: .topLeading)
            .frame(maxHeight: maxHeight, alignment: .top)
            .background(
                ChamferedRectangle()
                    .fill(TacticalHUD.obsidian)
                    .background(.ultraThinMaterial, in: ChamferedRectangle())
                    .shadow(color: TacticalHUD.iceCyan.opacity(0.06), radius: 8, y: 2)
            )
            .overlay(
                ChamferedRectangle()
                    .stroke(TacticalHUD.rim, lineWidth: 1)
            )
            .overlay(CornerBracketOverlay())
            .clipShape(ChamferedRectangle())
            .foregroundStyle(CockpitToken.textPrimary)
            .frame(width: width, alignment: .topLeading)
    }
}

// MARK: - Telemetry strip

struct TacticalTelemetryBar: View {
    var projectCount: Int
    var activityCount: Int
    var pendingCount: Int
    var isLoading: Bool
    var onRefresh: () -> Void

    private let amber = Color(red: 245 / 255, green: 158 / 255, blue: 11 / 255) // #F59E0B
    @State private var refreshSpinDegrees: Double = 0

    var body: some View {
        TacticalGlassPanel(width: TacticalHUD.panelWidth, equalHeight: CockpitTheme.chromeBarHeight) {
            HStack(spacing: 0) {
                telemetryCell(
                    value: "\(projectCount)",
                    label: "资料库",
                    icon: "square.stack.3d.up.fill",
                    valueColor: Color.white.opacity(0.95),
                    iconColor: TacticalHUD.iceCyan
                )
                angledDivider
                telemetryCell(
                    value: "\(activityCount)",
                    label: "活动提交",
                    icon: "waveform.path.ecg",
                    valueColor: Color.white.opacity(0.95),
                    iconColor: TacticalHUD.iceCyan
                )
                angledDivider
                telemetryCell(
                    value: "\(pendingCount)",
                    label: "待处理",
                    icon: "exclamationmark.triangle.fill",
                    valueColor: pendingCount > 0 ? amber : Color.white.opacity(0.95),
                    iconColor: pendingCount > 0 ? amber : TacticalHUD.iceCyan
                )
                Spacer(minLength: 4)
                Button(action: onRefresh) {
                    ZStack {
                        Circle()
                            .strokeBorder(TacticalHUD.iceCyan.opacity(0.45), lineWidth: 1)
                            .frame(width: 22, height: 22)
                        Circle()
                            .strokeBorder(TacticalHUD.iceBlue.opacity(0.25), lineWidth: 0.5)
                            .frame(width: 16, height: 16)
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(TacticalHUD.iceCyan)
                            .rotationEffect(.degrees(refreshSpinDegrees))
                    }
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
                    .opacity(isLoading ? 0.85 : 1)
                }
                .tacticalInteractive()
                .disabled(isLoading)
                .help(isLoading ? "同步中…" : "刷新")
                .onChange(of: isLoading) { _, loading in
                    if loading {
                        refreshSpinDegrees = 0
                        withAnimation(.linear(duration: 0.85).repeatForever(autoreverses: false)) {
                            refreshSpinDegrees = 360
                        }
                    } else {
                        withAnimation(.easeOut(duration: 0.2)) {
                            refreshSpinDegrees = 0
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var angledDivider: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [.clear, TacticalHUD.iceCyan.opacity(0.45), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: 1, height: 22)
            .rotationEffect(.degrees(12))
            .padding(.horizontal, 10)
    }

    private func telemetryCell(
        value: String,
        label: String,
        icon: String,
        valueColor: Color,
        iconColor: Color
    ) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(iconColor.opacity(0.95))
                .shadow(color: iconColor.opacity(0.45), radius: 4)
            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                    .foregroundStyle(valueColor)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.25), value: value)
                Text(label)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(TacticalHUD.slateBlue)
                    .tracking(0.6)
            }
        }
    }
}

/// POI 列表筛选芯片：全部 / 待处理 / 核心 / LAB / 永存
struct POIFilterChipBar: View {
    @Binding var filter: POIListFilter

    var body: some View {
        HStack(spacing: 4) {
            ForEach(POIListFilter.allCases) { item in
                Button {
                    filter = item
                } label: {
                    Text(item.title)
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(
                            filter == item
                                ? TacticalHUD.iceCyan
                                : Color.white.opacity(0.42)
                        )
                        .padding(.horizontal, 6)
                        .frame(height: 18)
                        .background(
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(
                                    filter == item
                                        ? TacticalHUD.iceCyan.opacity(0.14)
                                        : Color.white.opacity(0.03)
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .strokeBorder(
                                    filter == item
                                        ? TacticalHUD.iceCyan.opacity(0.65)
                                        : TacticalHUD.slateBlue.opacity(0.28),
                                    lineWidth: 0.8
                                )
                        )
                }
                .tacticalInteractive()
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
    }
}

// MARK: - Panel header

struct TacticalPanelHeader: View {
    var title: String
    var count: Int
    var radarPulse: Bool = false
    var onFold: () -> Void

    @State private var pulse = false

    var body: some View {
        HStack(spacing: 8) {
            if radarPulse {
                Circle()
                    .fill(TacticalHUD.emerald)
                    .frame(width: 6, height: 6)
                    .shadow(color: TacticalHUD.emerald.opacity(0.9), radius: pulse ? 6 : 2)
                    .scaleEffect(pulse ? 1.15 : 1)
                    .onAppear {
                        withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                            pulse = true
                        }
                    }
            }

            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.92))
                .tracking(0.8)

            Text("\(count)")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(TacticalHUD.iceCyan)
                .padding(.horizontal, 7)
                .frame(height: 18)
                .background(
                    ChamferedRectangle(chamfer: 4)
                        .fill(TacticalHUD.iceCyan.opacity(0.12))
                )
                .overlay(
                    ChamferedRectangle(chamfer: 4)
                        .stroke(TacticalHUD.iceCyan.opacity(0.45), lineWidth: 0.8)
                )

            // micro-grid accent
            Canvas { ctx, size in
                for x in stride(from: 0, through: size.width, by: 3) {
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: 0))
                    p.addLine(to: CGPoint(x: x, y: size.height))
                    ctx.stroke(p, with: .color(TacticalHUD.iceCyan.opacity(0.18)), lineWidth: 0.5)
                }
            }
            .frame(width: 28, height: 10)
            .opacity(0.7)

            Spacer(minLength: 4)

            Button(action: onFold) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(TacticalHUD.iceCyan.opacity(0.8))
                    .frame(width: 22, height: 22)
                    .overlay(
                        Circle()
                            .strokeBorder(TacticalHUD.iceCyan.opacity(0.28), lineWidth: 0.8)
                    )
            }
            .buttonStyle(.plain)
            .help("折叠")
        }
        .padding(.horizontal, 12)
        .frame(height: 36)
        .overlay(alignment: .bottom) {
            LinearGradient(
                colors: [.clear, TacticalHUD.iceCyan.opacity(0.25), .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 0.5)
        }
    }
}

// MARK: - POI row

struct TacticalPOIRow: View, Equatable {
    let project: GitProject
    let selected: Bool
    var hovering: Bool = false
    let action: () -> Void

    static func == (lhs: TacticalPOIRow, rhs: TacticalPOIRow) -> Bool {
        lhs.project.id == rhs.project.id
            && lhs.selected == rhs.selected
            && lhs.hovering == rhs.hovering
            && lhs.project.placeLabel == rhs.project.placeLabel
            && lhs.project.lastCommit?.id == rhs.project.lastCommit?.id
            && lhs.project.branch == rhs.project.branch
            && lhs.project.rootShortLabel == rhs.project.rootShortLabel
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("◆")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(selected || hovering ? TacticalHUD.iceCyan : TacticalHUD.iceBlue.opacity(0.75))
                            .shadow(color: TacticalHUD.iceCyan.opacity(selected ? 0.7 : 0), radius: 3)

                        Text(project.name)
                            .font(.system(size: 12, weight: selected ? .semibold : .medium))
                            .foregroundStyle(Color.white.opacity(0.94))
                            .lineLimit(1)

                        Text(project.rootShortLabel)
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundStyle(TacticalHUD.iceCyan.opacity(0.88))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(
                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .fill(TacticalHUD.iceCyan.opacity(0.08))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .strokeBorder(TacticalHUD.iceCyan.opacity(0.35), lineWidth: 0.7)
                            )

                        Spacer(minLength: 4)

                        Text(trailingMeta)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(TacticalHUD.slateBlue)
                            .lineLimit(1)
                    }

                    Text(line2)
                        .font(.system(size: 10))
                        .foregroundStyle(Color.white.opacity(0.38))
                        .lineLimit(1)
                }

                if selected {
                    Image(systemName: "viewfinder")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(TacticalHUD.iceCyan)
                        .shadow(color: TacticalHUD.iceCyan.opacity(0.5), radius: 3)
                        .frame(width: 16, height: 16)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selectionBackground)
            .overlay(selectionBorder)
            .overlay(selectionBrackets)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var line2: String {
        var parts: [String] = [project.placeLabel]
        if let last = project.lastCommit {
            parts.append(last.subject)
        }
        return parts.joined(separator: " · ")
    }

    /// 有近期提交显示时钟；否则显示分支名；无 .git 仍为 —
    private var trailingMeta: String {
        if project.lastCommit != nil {
            return Self.hudClock(project.lastCommit?.date)
        }
        let b = project.branch.trimmingCharacters(in: .whitespacesAndNewlines)
        if !b.isEmpty, b != "—" { return b }
        return "—"
    }

    @ViewBuilder
    private var selectionBackground: some View {
        if selected || hovering {
            LinearGradient(
                colors: [
                    TacticalHUD.iceCyan.opacity(selected ? 0.18 : 0.08),
                    TacticalHUD.iceBlue.opacity(0.04),
                    .clear
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        } else {
            Color.clear
        }
    }

    @ViewBuilder
    private var selectionBorder: some View {
        if selected {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(TacticalHUD.iceCyan.opacity(0.65), lineWidth: 1)
                .shadow(color: TacticalHUD.iceCyan.opacity(0.35), radius: 4)
        }
    }

    @ViewBuilder
    private var selectionBrackets: some View {
        if selected {
            CornerBracketOverlay(
                color: TacticalHUD.iceCyan,
                len: 7,
                thick: 1,
                inset: 2
            )
        }
    }

    static func hudClock(_ date: Date?) -> String {
        guard let date else { return "—" }
        let cal = Calendar.current
        let tf = DateFormatter()
        tf.locale = Locale(identifier: "zh_CN")
        if cal.isDateInToday(date) {
            tf.dateFormat = "HH:mm"
            return tf.string(from: date)
        }
        if cal.isDateInYesterday(date) {
            tf.dateFormat = "昨天 HH:mm"
            return tf.string(from: date)
        }
        return GitCommit.formatRelative(date)
    }
}

// MARK: - Activity timeline row

struct TacticalActivityRow: View {
    let commit: GitCommit
    var isFirst: Bool
    var isLast: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 10) {
                timelineRail
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(commit.projectName)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(TacticalHUD.iceCyan)
                            .shadow(color: TacticalHUD.iceCyan.opacity(0.25), radius: 2)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text(TacticalPOIRow.hudClock(commit.date))
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(TacticalHUD.slateBlue)
                    }
                    Text(commit.subject)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.88))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: 6) {
                        Text("[\(commit.hash)]")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(TacticalHUD.iceBlue.opacity(0.85))
                        Text(commit.author)
                            .font(.system(size: 10))
                            .foregroundStyle(TacticalHUD.slateBlue)
                    }
                }
            }
            .padding(.vertical, 6)
            .padding(.trailing, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var timelineRail: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(isFirst ? Color.clear : TacticalHUD.iceCyan.opacity(0.22))
                .frame(width: 1, height: 6)
            Text("◆")
                .font(.system(size: 7, weight: .bold))
                .foregroundStyle(TacticalHUD.iceCyan.opacity(0.9))
            Rectangle()
                .fill(isLast ? Color.clear : TacticalHUD.iceCyan.opacity(0.22))
                .frame(width: 1)
                .frame(maxHeight: .infinity)
        }
        .frame(width: 12)
        .frame(maxHeight: .infinity)
    }
}

// MARK: - Top-right search + clock

struct TacticalSearchClockBar: View {
    @Binding var searchText: String
    var searchHint: String?
    var focusToken: Int = 0
    var resignToken: Int = 0
    var onSearchValidate: (String) -> Void

    @FocusState private var searchFocused: Bool

    var body: some View {
        HStack(spacing: 0) {
            searchSection
            angledHairline
            clockSection
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity)
        .frame(height: CockpitTheme.chromeBarHeight)
        .background(
            ChamferedRectangle(chamfer: 8)
                .fill(TacticalHUD.obsidian)
                .background(.ultraThinMaterial, in: ChamferedRectangle(chamfer: 8))
                .shadow(color: TacticalHUD.iceCyan.opacity(0.1), radius: 12, y: 3)
        )
        .overlay(
            ChamferedRectangle(chamfer: 8)
                .stroke(TacticalHUD.rim, lineWidth: 1)
        )
        .overlay(
            CornerBracketOverlay(color: TacticalHUD.iceCyan, len: 9, thick: 1.1, inset: 3)
        )
        .clipShape(ChamferedRectangle(chamfer: 8))
        .onChange(of: focusToken) { _, _ in
            searchFocused = true
        }
        .onChange(of: resignToken) { _, _ in
            searchFocused = false
        }
    }

    private var searchSection: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(TacticalHUD.iceCyan.opacity(0.9))
                .shadow(color: TacticalHUD.iceCyan.opacity(0.35), radius: 3)

            TextField("搜索项目 / 基地 / 远程", text: $searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.92))
                .frame(maxWidth: .infinity)
                .focused($searchFocused)
                .onChange(of: searchText) { _, q in
                    onSearchValidate(q)
                }

            if let searchHint {
                Text(searchHint)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(
                        searchHint.contains("无")
                            ? Color.orange.opacity(0.9)
                            : TacticalHUD.iceCyan
                    )
                    .lineLimit(1)
                    .layoutPriority(1)
                    .transition(.opacity)
            }

            Text("⌘K")
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color.white.opacity(0.55))
                .padding(.horizontal, 5)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(Color.black.opacity(0.35))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(TacticalHUD.slateBlue.opacity(0.45), lineWidth: 0.8)
                )
        }
        .padding(.horizontal, 9)
        .frame(maxWidth: .infinity)
        .frame(height: 28)
        .background(
            ChamferedRectangle(chamfer: 4)
                .fill(Color.black.opacity(0.32))
        )
        .overlay(
            ChamferedRectangle(chamfer: 4)
                .stroke(
                    searchHint?.contains("无") == true
                        ? Color.orange.opacity(0.45)
                        : TacticalHUD.iceCyan.opacity(0.28),
                    lineWidth: 0.9
                )
        )
    }

    private var angledHairline: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [.clear, TacticalHUD.iceCyan.opacity(0.65), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: 1, height: 22)
            .rotationEffect(.degrees(14))
            .shadow(color: TacticalHUD.iceCyan.opacity(0.3), radius: 2)
            .padding(.horizontal, 10)
    }

    private var clockSection: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(TacticalHUD.emerald)
                .frame(width: 5, height: 5)
                .shadow(color: TacticalHUD.emerald.opacity(0.85), radius: 4)
                .overlay(
                    Circle()
                        .stroke(TacticalHUD.iceCyan.opacity(0.35), lineWidth: 0.6)
                        .scaleEffect(1.8)
                        .opacity(0.7)
                )

            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(Self.timeString(context.date))
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(Color.white.opacity(0.95))
            }
        }
        .padding(.trailing, 2)
    }

    private static func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }
}

// MARK: - Detail dock HUD buttons

struct TacticalHUDActionButton: View {
    var title: String
    var icon: String?
    var style: Style = .primary
    var action: () -> Void

    enum Style {
        case primary   // 访达：冰青发光
        case muted     // 远程：暗石板
        case ghost     // ×：极简
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: style == .ghost ? 10 : 10, weight: .semibold))
                }
                if !title.isEmpty {
                    Text(title)
                        .font(.system(size: 11, weight: .semibold))
                }
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, style == .ghost ? 0 : 11)
            .frame(width: style == .ghost ? 28 : nil, height: 28)
            .background(background)
            .overlay(border)
            .shadow(color: style == .primary ? TacticalHUD.iceCyan.opacity(0.28) : .clear, radius: 6, y: 0)
        }
        .tacticalInteractive()
    }

    private var foreground: Color {
        switch style {
        case .primary: return Color.white.opacity(0.96)
        case .muted: return Color.white.opacity(0.42)
        case .ghost: return Color.white.opacity(0.72)
        }
    }

    @ViewBuilder
    private var background: some View {
        switch style {
        case .primary:
            ChamferedRectangle(chamfer: 4)
                .fill(TacticalHUD.iceCyan.opacity(0.12))
        case .muted:
            ChamferedRectangle(chamfer: 4)
                .fill(Color.white.opacity(0.035))
        case .ghost:
            ChamferedRectangle(chamfer: 3)
                .fill(Color.black.opacity(0.28))
        }
    }

    @ViewBuilder
    private var border: some View {
        switch style {
        case .primary:
            ChamferedRectangle(chamfer: 4)
                .stroke(TacticalHUD.iceCyan.opacity(0.85), lineWidth: 1)
        case .muted:
            ChamferedRectangle(chamfer: 4)
                .stroke(TacticalHUD.slateBlue.opacity(0.35), lineWidth: 0.9)
        case .ghost:
            ChamferedRectangle(chamfer: 3)
                .stroke(TacticalHUD.slateBlue.opacity(0.4), lineWidth: 0.8)
        }
    }
}

/// 底部详情子模块：对角微栅格标题条 + 暗青 shimmer 骨架 / 真实提交（宽度由父级等分）
struct TacticalCommitSubCard: View {
    var commit: GitCommit?
    var skeleton: Bool = false

    @State private var shimmerPhase: CGFloat = -0.4

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .leading) {
                Canvas { ctx, size in
                    let step: CGFloat = 4
                    for x in stride(from: -size.height, through: size.width, by: step) {
                        var p = Path()
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x + size.height, y: size.height))
                        ctx.stroke(p, with: .color(TacticalHUD.iceCyan.opacity(0.12)), lineWidth: 0.6)
                    }
                }
                .frame(height: 13)
                .clipped()

                HStack(spacing: 5) {
                    Text("◆")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundStyle(TacticalHUD.iceCyan.opacity(0.75))
                    Text(skeleton ? "COMMIT" : (commit.map { "[\($0.hash)]" } ?? "COMMIT"))
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(TacticalHUD.slateBlue)
                        .tracking(0.5)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if let commit, !skeleton {
                        Text(commit.relativeTime)
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(TacticalHUD.slateBlue.opacity(0.85))
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 8)
            }
            .frame(height: 16)
            .overlay(alignment: .bottom) {
                LinearGradient(
                    colors: [.clear, TacticalHUD.iceCyan.opacity(0.28), TacticalHUD.slateBlue.opacity(0.15), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 0.5)
            }

            VStack(alignment: .leading, spacing: 5) {
                if skeleton || commit == nil {
                    tacticalSkeletonBar(fraction: 0.92, height: 9)
                    tacticalSkeletonBar(fraction: 0.72, height: 9)
                    tacticalSkeletonBar(fraction: 0.48, height: 7)
                } else if let commit {
                    Text(commit.subject)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.92))
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 7)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, minHeight: 64, idealHeight: 68, maxHeight: 72, alignment: .topLeading)
        .background(
            ChamferedRectangle(chamfer: 5)
                .fill(Color(red: 8 / 255, green: 10 / 255, blue: 14 / 255).opacity(0.72))
        )
        .overlay(
            ChamferedRectangle(chamfer: 5)
                .stroke(
                    LinearGradient(
                        colors: [
                            TacticalHUD.iceCyan.opacity(0.35),
                            TacticalHUD.slateBlue.opacity(0.45),
                            TacticalHUD.iceBlue.opacity(0.25)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .clipShape(ChamferedRectangle(chamfer: 5))
        .onAppear {
            guard skeleton || commit == nil else { return }
            withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) {
                shimmerPhase = 1.35
            }
        }
    }

    private func tacticalSkeletonBar(fraction: CGFloat, height: CGFloat) -> some View {
        GeometryReader { geo in
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(TacticalHUD.iceCyan.opacity(0.06))
                .frame(width: max(24, geo.size.width * fraction), height: height)
                .overlay(
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: max(0, shimmerPhase - 0.3)),
                                    .init(color: TacticalHUD.iceCyan.opacity(0.22), location: shimmerPhase),
                                    .init(color: TacticalHUD.iceBlue.opacity(0.08), location: min(1, shimmerPhase + 0.18)),
                                    .init(color: .clear, location: min(1, shimmerPhase + 0.35))
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                )
                .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
        }
        .frame(height: height)
    }
}

// MARK: - Map control dock（左下）

struct TacticalMapToolbar: View {
    @Binding var darkBasemap: Bool
    @Binding var buildingsOn: Bool
    @Binding var arcsOn: Bool
    @Binding var windOn: Bool
    var onZoom: (Double) -> Void
    var onMapDark: (Bool) -> Void
    var onMapBuildings: (Bool) -> Void
    var onMapArcs: (Bool) -> Void
    var onMapWind: (Bool) -> Void
    var onReset: () -> Void

    var body: some View {
        HStack(spacing: 7) {
            HStack(spacing: 3) {
                zoomBtn("minus", tooltip: "缩小") { onZoom(-1) }
                zoomBtn("plus", tooltip: "放大") { onZoom(1) }
            }

            angledHairline

            toggleChip(
                title: darkBasemap ? "暗色底图" : "浅色底图",
                icon: darkBasemap ? "moon.stars.fill" : "sun.max.fill",
                isOn: darkBasemap
            ) {
                darkBasemap.toggle()
                onMapDark(darkBasemap)
            }
            toggleChip(title: "3D 建筑", icon: "building.2.fill", isOn: buildingsOn) {
                buildingsOn.toggle()
                onMapBuildings(buildingsOn)
            }
            toggleChip(title: "飞线", icon: "point.3.connected.trianglepath.dotted", isOn: arcsOn) {
                arcsOn.toggle()
                onMapArcs(arcsOn)
            }
            toggleChip(title: "风场", icon: "wind", isOn: windOn) {
                windOn.toggle()
                onMapWind(windOn)
            }
            .help(windOn ? "关闭 Open-Meteo 风场粒子" : "开启实时风场")

            angledHairline

            resetBtn
        }
        .padding(.horizontal, 11)
        .frame(height: 42)
        .background(
            ChamferedRectangle(chamfer: 8)
                .fill(TacticalHUD.obsidian)
                .background(.ultraThinMaterial, in: ChamferedRectangle(chamfer: 8))
                .shadow(color: TacticalHUD.iceCyan.opacity(0.12), radius: 14, y: 3)
        )
        .overlay(
            ChamferedRectangle(chamfer: 8)
                .stroke(TacticalHUD.rim, lineWidth: 1)
        )
        .overlay(endBracketOverlay)
        .clipShape(ChamferedRectangle(chamfer: 8))
    }

    /// 仅左右端头 L 角标（与上方 HUD 面板一致的精密标线）
    private var endBracketOverlay: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let inset: CGFloat = 3.5
            let len: CGFloat = 10
            let thick: CGFloat = 1.15
            let c = TacticalHUD.iceCyan
            ZStack {
                Path { p in
                    p.move(to: CGPoint(x: inset, y: inset + len))
                    p.addLine(to: CGPoint(x: inset, y: inset))
                    p.addLine(to: CGPoint(x: inset + len, y: inset))
                }
                .stroke(c.opacity(0.95), style: StrokeStyle(lineWidth: thick, lineCap: .square, lineJoin: .miter))
                .shadow(color: c.opacity(0.55), radius: 3)

                Path { p in
                    p.move(to: CGPoint(x: inset, y: h - inset - len))
                    p.addLine(to: CGPoint(x: inset, y: h - inset))
                    p.addLine(to: CGPoint(x: inset + len, y: h - inset))
                }
                .stroke(c.opacity(0.9), style: StrokeStyle(lineWidth: thick, lineCap: .square, lineJoin: .miter))
                .shadow(color: c.opacity(0.45), radius: 3)

                Path { p in
                    p.move(to: CGPoint(x: w - inset - len, y: inset))
                    p.addLine(to: CGPoint(x: w - inset, y: inset))
                    p.addLine(to: CGPoint(x: w - inset, y: inset + len))
                }
                .stroke(c.opacity(0.9), style: StrokeStyle(lineWidth: thick, lineCap: .square, lineJoin: .miter))
                .shadow(color: c.opacity(0.45), radius: 3)

                Path { p in
                    p.move(to: CGPoint(x: w - inset - len, y: h - inset))
                    p.addLine(to: CGPoint(x: w - inset, y: h - inset))
                    p.addLine(to: CGPoint(x: w - inset, y: h - inset - len))
                }
                .stroke(c.opacity(0.95), style: StrokeStyle(lineWidth: thick, lineCap: .square, lineJoin: .miter))
                .shadow(color: c.opacity(0.55), radius: 3)
            }
        }
        .allowsHitTesting(false)
    }

    private var angledHairline: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [.clear, TacticalHUD.iceCyan.opacity(0.7), TacticalHUD.iceBlue.opacity(0.35), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: 1, height: 20)
            .rotationEffect(.degrees(14))
            .shadow(color: TacticalHUD.iceCyan.opacity(0.35), radius: 2)
            .padding(.horizontal, 3)
    }

    private func zoomBtn(_ systemName: String, tooltip: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.92))
                .frame(width: 26, height: 26)
                .background(
                    ChamferedRectangle(chamfer: 3)
                        .fill(Color.black.opacity(0.35))
                )
                .overlay(
                    ChamferedRectangle(chamfer: 3)
                        .stroke(TacticalHUD.slateBlue.opacity(0.55), lineWidth: 0.9)
                )
                .overlay(
                    ChamferedRectangle(chamfer: 2.5)
                        .stroke(TacticalHUD.iceCyan.opacity(0.22), lineWidth: 0.6)
                        .padding(1.5)
                )
        }
        .tacticalInteractive()
        .help(tooltip)
    }

    private func toggleChip(title: String, icon: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundStyle(TacticalHUD.iceCyan)
                        .shadow(color: TacticalHUD.iceCyan.opacity(0.7), radius: 2)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(TacticalHUD.slateBlue)
                }
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(isOn ? Color.white.opacity(0.96) : Color.white.opacity(0.58))
            }
            .padding(.horizontal, 9)
            .frame(height: 26)
            .background(
                ZStack {
                    ChamferedRectangle(chamfer: 4)
                        .fill(
                            isOn
                                ? TacticalHUD.iceCyan.opacity(0.12)
                                : Color.white.opacity(0.035)
                        )
                    if isOn {
                        // 横向 cyan 微光扫线
                        LinearGradient(
                            colors: [
                                .clear,
                                TacticalHUD.iceCyan.opacity(0.22),
                                TacticalHUD.iceBlue.opacity(0.1),
                                .clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(height: 10)
                        .blur(radius: 0.5)
                    }
                }
            )
            .overlay(
                ChamferedRectangle(chamfer: 4)
                    .stroke(
                        isOn ? TacticalHUD.iceCyan.opacity(0.82) : TacticalHUD.slateBlue.opacity(0.32),
                        lineWidth: 1
                    )
            )
            .shadow(color: isOn ? TacticalHUD.iceCyan.opacity(0.32) : .clear, radius: 6, y: 0)
        }
        .tacticalInteractive()
        .help(title)
    }

    private var resetBtn: some View {
        Button(action: { onReset() }) {
            HStack(spacing: 5) {
                Image(systemName: "viewfinder")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.88))
                Text("重置视角")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.92))
            }
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(
                ChamferedRectangle(chamfer: 4)
                    .fill(Color.black.opacity(0.32))
            )
            .overlay(
                ChamferedRectangle(chamfer: 4)
                    .stroke(
                        LinearGradient(
                            colors: [
                                TacticalHUD.slateBlue.opacity(0.7),
                                TacticalHUD.iceCyan.opacity(0.28)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
            )
        }
        .tacticalInteractive()
        .help("重置视角")
    }
}
