import AppKit
import SwiftUI

/// 启动器：外部自动化聚合触发器 + 防遗忘 SOP 备忘台（Dark HUD）
struct LauncherPane: View {
    @ObservedObject var catalog: LauncherCatalog
    var chromeLeading: CGFloat = 14

    @FocusState private var searchFocused: Bool
    @State private var copyToast: String?

    var body: some View {
        ZStack {
            // 碳黑底 + 极微弱科技蓝径向光晕
            CockpitToken.canvas
                .overlay(
                    RadialGradient(
                        colors: [
                            CockpitToken.signal.opacity(0.10),
                            Color.clear
                        ],
                        center: .topTrailing,
                        startRadius: 40,
                        endRadius: 520
                    )
                    .allowsHitTesting(false)
                )
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topChrome
                    .padding(.leading, chromeLeading)
                    .padding(.trailing, 14)
                    .padding(.top, CockpitTheme.chromeTopInset)

                HStack(alignment: .top, spacing: 12) {
                    tileMatrix
                        .frame(maxWidth: .infinity)
                    sopDrawer
                        .frame(width: sopWidth)
                }
                .padding(.leading, chromeLeading)
                .padding(.trailing, 14)
                .padding(.top, 12)
                .padding(.bottom, 14)
            }

            if let toast = catalog.statusToast ?? copyToast {
                Text(toast)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(CockpitToken.textPrimary)
                    .padding(.horizontal, 14)
                    .frame(height: CockpitTheme.controlHeight)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.black.opacity(0.72))
                            .overlay(Capsule().strokeBorder(CockpitToken.borderSoft, lineWidth: 0.5))
                    )
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .padding(.bottom, 28)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .allowsHitTesting(false)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { catalog.start() }
        .onExitCommand { searchFocused = false }
        .background(LauncherKeyMonitor(
            onCommandK: { searchFocused = true },
            onArrow: { catalog.selectOffset($0) },
            onEnter: { _ = catalog.triggerSelected() },
            searchFocused: searchFocused
        ))
        .animation(.easeOut(duration: 0.18), value: catalog.statusToast)
        .animation(.easeOut(duration: 0.18), value: copyToast)
    }

    private var sopWidth: CGFloat { 340 }

    // MARK: - Top chrome（与驾驶舱 44px 基线对齐）

    private var topChrome: some View {
        HStack(spacing: 10) {
            categoryPills
            Spacer(minLength: 8)
            searchField
            newActionButton
        }
        .frame(height: CockpitTheme.chromeBarHeight)
    }

    private var categoryPills: some View {
        HStack(spacing: 6) {
            ForEach(LauncherCategory.allCases) { cat in
                Button {
                    catalog.category = cat
                } label: {
                    Text(cat.title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(catalog.category == cat ? CockpitToken.signal : CockpitToken.textSecondary)
                        .padding(.horizontal, 10)
                        .frame(height: CockpitTheme.chipHeight)
                        .background(
                            Capsule(style: .continuous)
                                .fill(catalog.category == cat ? CockpitToken.signalSoft : CockpitToken.surface)
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(
                                    catalog.category == cat ? CockpitToken.signal.opacity(0.45) : CockpitToken.borderHairline,
                                    lineWidth: 0.5
                                )
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: CockpitTheme.chromeBarHeight)
        .background(LauncherGlassBackground())
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(CockpitToken.textSecondary)
            TextField("搜索动作 / 协议 / 场景", text: $catalog.searchText)
                .textFieldStyle(.plain)
                .font(.system(size: CockpitTheme.bodySize))
                .focused($searchFocused)
                .frame(minWidth: 140, idealWidth: 180, maxWidth: 220)
            Text("⌘K")
                .font(CockpitTheme.mono(10, weight: .semibold))
                .foregroundStyle(CockpitToken.textMuted)
                .padding(.horizontal, 5)
                .frame(height: 18)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(CockpitToken.surface)
                )
        }
        .padding(.horizontal, 10)
        .frame(height: CockpitTheme.chromeBarHeight)
        .background(LauncherGlassBackground())
    }

    private var newActionButton: some View {
        Button {
            copyToast = "新建动作：后续接入本地编排文件"
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                if copyToast?.contains("新建") == true { copyToast = nil }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .bold))
                Text("新建动作")
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(height: CockpitTheme.chromeBarHeight)
            .background(
                RoundedRectangle(cornerRadius: CockpitTheme.floatingCardRadius, style: .continuous)
                    .fill(CockpitToken.signal.opacity(0.92))
            )
            .overlay(
                RoundedRectangle(cornerRadius: CockpitTheme.floatingCardRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
        .help("新建动作（编排入口预留）")
    }

    // MARK: - Tile matrix（左 8 列语义 → 2 列磁贴）

    private var tileMatrix: some View {
        LauncherGlassCard {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("动作磁贴")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(CockpitToken.textPrimary)
                    Text("\(catalog.filtered.count)")
                        .font(CockpitTheme.monoDigit(10, weight: .bold))
                        .foregroundStyle(CockpitToken.textSecondary)
                        .padding(.horizontal, 6)
                        .frame(height: CockpitTheme.chipHeight)
                        .background(Capsule().fill(CockpitToken.surface))
                    Spacer()
                }
                .padding(.horizontal, 14)
                .frame(height: 40)

                if catalog.filtered.isEmpty {
                    Text("无匹配动作")
                        .font(.system(size: CockpitTheme.captionSize))
                        .foregroundStyle(CockpitToken.textTertiary)
                        .padding(16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    DarkFadeScroll(axis: .vertical, fadeStart: 0.88) {
                        LazyVGrid(
                            columns: [
                                GridItem(.flexible(), spacing: 10),
                                GridItem(.flexible(), spacing: 10)
                            ],
                            spacing: 10
                        ) {
                            ForEach(catalog.filtered) { action in
                                LauncherTileCard(
                                    action: action,
                                    selected: action.id == catalog.selected?.id,
                                    flashing: action.id == catalog.triggerFlashID,
                                    onSelect: { catalog.select(action) },
                                    onTrigger: { _ = catalog.trigger(action) }
                                )
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 24)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - SOP drawer（右 4 列）

    private var sopDrawer: some View {
        Group {
            if let action = catalog.selected {
                LauncherGlassCard {
                    VStack(alignment: .leading, spacing: 0) {
                        sopHeader(action)
                        Divider().overlay(CockpitToken.borderHairline)
                        stepsList(action)
                        Divider().overlay(CockpitToken.borderHairline)
                        triggerBar(action)
                    }
                }
                .frame(maxHeight: .infinity)
            } else {
                LauncherGlassCard {
                    Text("选择左侧动作查看 SOP")
                        .font(.system(size: CockpitTheme.captionSize))
                        .foregroundStyle(CockpitToken.textTertiary)
                        .padding(16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
        }
    }

    private func sopHeader(_ action: LauncherAction) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                protocolChip(action.protocolKind)
                Spacer()
                if let t = action.lastRunAt {
                    Text("最近 " + relativeTime(t))
                        .font(CockpitTheme.monoDigit(10))
                        .foregroundStyle(CockpitToken.textTertiary)
                } else {
                    Text("尚未执行")
                        .font(.system(size: 10))
                        .foregroundStyle(CockpitToken.textMuted)
                }
            }
            Text(action.name)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(CockpitToken.textPrimary)
                .lineLimit(2)
            uriRow(action.invokeURI)
        }
        .padding(14)
    }

    private func uriRow(_ uri: String) -> some View {
        HStack(spacing: 6) {
            Text(uri)
                .font(CockpitTheme.mono(10))
                .foregroundStyle(CockpitToken.signal.opacity(0.9))
                .lineLimit(1)
                .textSelection(.enabled)
            Spacer(minLength: 4)
            Button {
                copyText(uri, toast: "已复制调用 URI")
            } label: {
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(CockpitToken.textSecondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help("复制 URI")
        }
        .padding(.horizontal, 8)
        .frame(height: 28)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(CockpitToken.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(CockpitToken.borderHairline, lineWidth: 0.5)
        )
    }

    private func stepsList(_ action: LauncherAction) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("交互式步骤核对")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(CockpitToken.textSecondary)
                Spacer()
                Button("重置勾选") {
                    catalog.resetChecks(for: action.id)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(CockpitToken.signal)
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 6)

            DarkFadeScroll(axis: .vertical, fadeStart: 0.88) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(action.steps.enumerated()), id: \.element.id) { idx, step in
                        stepRow(actionID: action.id, index: idx + 1, step: step)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 24)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func stepRow(actionID: String, index: Int, step: LauncherStep) -> some View {
        let checked = catalog.isStepChecked(actionID, stepID: step.id)
        return VStack(alignment: .leading, spacing: 6) {
            Button {
                catalog.toggleStep(actionID, stepID: step.id)
            } label: {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(checked ? CockpitToken.signal : CockpitToken.textTertiary)
                        .frame(width: 18, height: 18)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(String(format: "%02d", index))
                                .font(CockpitTheme.monoDigit(10, weight: .bold))
                                .foregroundStyle(CockpitToken.textMuted)
                            Text(step.title)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(checked ? CockpitToken.textMuted : CockpitToken.textPrimary)
                                .strikethrough(checked, color: CockpitToken.textMuted)
                                .multilineTextAlignment(.leading)
                        }
                        if let note = step.note, !note.isEmpty {
                            Text(note)
                                .font(.system(size: 10))
                                .foregroundStyle(CockpitToken.warning.opacity(0.9))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(CockpitToken.warning.opacity(0.12))
                                )
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)

            if let cmd = step.command, !cmd.isEmpty {
                HStack(alignment: .top, spacing: 6) {
                    Text(cmd)
                        .font(CockpitTheme.mono(10))
                        .foregroundStyle(CockpitToken.textSecondary)
                        .textSelection(.enabled)
                        .lineLimit(3)
                    Spacer(minLength: 4)
                    Button {
                        copyText(cmd, toast: "已复制命令")
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(CockpitToken.textTertiary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.black.opacity(0.35))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(CockpitToken.borderHairline, lineWidth: 0.5)
                )
                .padding(.leading, 26)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(CockpitToken.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(CockpitToken.borderHairline, lineWidth: 0.5)
        )
    }

    private func triggerBar(_ action: LauncherAction) -> some View {
        Button {
            _ = catalog.trigger(action)
        } label: {
            HStack {
                Spacer()
                if catalog.triggerFlashID == action.id {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                    Text("执行中…")
                        .font(.system(size: 13, weight: .semibold))
                } else {
                    Image(systemName: action.protocolKind == .sopOnly ? "checklist" : "bolt.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text(action.protocolKind == .sopOnly ? "核对步骤并就绪" : "立即触发")
                        .font(.system(size: 13, weight: .semibold))
                }
                Spacer()
            }
            .foregroundStyle(.white)
            .frame(height: 40)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(CockpitToken.signal.opacity(catalog.triggerFlashID == action.id ? 0.55 : 0.92))
            )
        }
        .buttonStyle(.plain)
        .padding(12)
        .disabled(catalog.triggerFlashID == action.id)
    }

    private func protocolChip(_ kind: LauncherProtocol) -> some View {
        HStack(spacing: 4) {
            Image(systemName: kind.symbol)
                .font(.system(size: 9, weight: .bold))
            Text(kind.label)
                .font(.system(size: 10, weight: .semibold))
        }
        .foregroundStyle(CockpitToken.signal)
        .padding(.horizontal, 8)
        .frame(height: CockpitTheme.chipHeight)
        .background(Capsule().fill(CockpitToken.signalSoft))
        .overlay(Capsule().strokeBorder(CockpitToken.signal.opacity(0.35), lineWidth: 0.5))
    }

    private func copyText(_ text: String, toast: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copyToast = toast
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            if copyToast == toast { copyToast = nil }
        }
    }

    private func relativeTime(_ date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.unitsStyle = .short
        return f.localizedString(for: date, relativeTo: Date())
    }
}

// MARK: - Tile card

private struct LauncherTileCard: View {
    let action: LauncherAction
    let selected: Bool
    let flashing: Bool
    let onSelect: () -> Void
    let onTrigger: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    Image(systemName: action.protocolKind.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(CockpitToken.signal)
                        .frame(width: 28, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(CockpitToken.signalSoft)
                        )
                    Text(action.protocolKind.label)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(CockpitToken.textSecondary)
                        .padding(.horizontal, 6)
                        .frame(height: 20)
                        .background(Capsule().fill(CockpitToken.surface))
                    Spacer(minLength: 4)
                    if let badge = action.shortcutBadge {
                        Text(badge)
                            .font(CockpitTheme.mono(10, weight: .semibold))
                            .foregroundStyle(CockpitToken.textPrimary)
                            .padding(.horizontal, 6)
                            .frame(height: 20)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(CockpitToken.surfaceHover)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .strokeBorder(CockpitToken.borderSoft, lineWidth: 0.5)
                            )
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(action.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(CockpitToken.textPrimary)
                        .lineLimit(1)
                    Text(action.summary)
                        .font(.system(size: 11))
                        .foregroundStyle(CockpitToken.textTertiary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 8) {
                    Text(action.contextLabel)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(CockpitToken.textSecondary)
                        .lineLimit(1)
                    Text("×\(action.triggerCount)")
                        .font(CockpitTheme.monoDigit(10))
                        .foregroundStyle(CockpitToken.textMuted)
                    Spacer(minLength: 4)
                    Button(action: onTrigger) {
                        Text(action.primaryButtonTitle)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .frame(height: 24)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(CockpitToken.signal.opacity(flashing ? 0.5 : 0.92))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(red: 20 / 255, green: 23 / 255, blue: 29 / 255).opacity(0.82))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        selected
                            ? Color(red: 59 / 255, green: 130 / 255, blue: 242 / 255).opacity(0.6)
                            : CockpitToken.borderHairline,
                        lineWidth: 0.5
                    )
            )
            .shadow(color: selected ? CockpitToken.signal.opacity(0.12) : .clear, radius: 10, y: 0)
            .opacity(hovering || selected ? 1 : 0.94)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: CockpitTheme.hoverDuration), value: selected)
        .animation(.easeOut(duration: CockpitTheme.hoverDuration), value: hovering)
    }
}

// MARK: - Glass chrome

private struct LauncherGlassBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color(red: 20 / 255, green: 23 / 255, blue: 29 / 255).opacity(0.82))
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(CockpitToken.borderHairline, lineWidth: 0.5)
            )
    }
}

private struct LauncherGlassCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(red: 20 / 255, green: 23 / 255, blue: 29 / 255).opacity(0.82))
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: CockpitToken.shadowCard, radius: 20, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(CockpitToken.borderHairline, lineWidth: 0.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Key monitor（⌘K / 方向键 / Enter）

private struct LauncherKeyMonitor: NSViewRepresentable {
    var onCommandK: () -> Void
    var onArrow: (Int) -> Void
    var onEnter: () -> Void
    var searchFocused: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(onCommandK: onCommandK, onArrow: onArrow, onEnter: onEnter)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.attach()
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.onCommandK = onCommandK
        context.coordinator.onArrow = onArrow
        context.coordinator.onEnter = onEnter
        context.coordinator.searchFocused = searchFocused
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class Coordinator {
        var onCommandK: () -> Void
        var onArrow: (Int) -> Void
        var onEnter: () -> Void
        var searchFocused = false
        private var monitor: Any?

        init(onCommandK: @escaping () -> Void, onArrow: @escaping (Int) -> Void, onEnter: @escaping () -> Void) {
            self.onCommandK = onCommandK
            self.onArrow = onArrow
            self.onEnter = onEnter
        }

        func attach() {
            detach()
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self else { return event }
                let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                // ⌘K
                if flags.contains(.command),
                   event.charactersIgnoringModifiers?.lowercased() == "k" {
                    self.onCommandK()
                    return nil
                }
                if self.searchFocused { return event }
                switch event.keyCode {
                case 125, 124: // down / right
                    self.onArrow(1)
                    return nil
                case 126, 123: // up / left
                    self.onArrow(-1)
                    return nil
                case 36, 76: // return / keypad enter
                    self.onEnter()
                    return nil
                default:
                    return event
                }
            }
        }

        func detach() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }

        deinit { detach() }
    }
}
