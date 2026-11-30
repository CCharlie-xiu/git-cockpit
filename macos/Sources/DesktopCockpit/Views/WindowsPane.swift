import SwiftUI

struct WindowsPane: View {
    @ObservedObject var catalog: WindowCatalog
    @ObservedObject var switcher: SwitcherController

    var body: some View {
        VStack(spacing: 0) {
            if !catalog.canResolveTitles {
                TitlePermissionBanner(
                    onScreenCapture: { catalog.requestScreenCaptureTrust() },
                    onAccessibility: { catalog.requestAccessibilityTrust() }
                )
            } else if !catalog.isAccessibilityTrusted {
                AccessibilityBanner {
                    catalog.requestAccessibilityTrust()
                }
            }

            if let message = catalog.lastFocusMessage {
                Text(message)
                    .font(.system(size: CockpitTheme.captionSize))
                    .foregroundStyle(CockpitToken.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                    .background(CockpitToken.iceCyan.opacity(0.08))
            }

            HStack(spacing: 16) {
                Label("⌥Space 唤起", systemImage: "keyboard")
                Label("↑↓ 选择 · ↩ 切换", systemImage: "return")
                Label("⌘1–9 直达", systemImage: "command")
                Spacer(minLength: 0)
                Text("\(catalog.filteredWindows.count) 个窗口")
                    .font(.system(size: CockpitTheme.captionSize).monospacedDigit())
                    .foregroundStyle(CockpitToken.textTertiary)
            }
            .font(.system(size: CockpitTheme.captionSize))
            .foregroundStyle(CockpitToken.textSecondary)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .overlay(alignment: .bottom) {
                Rectangle().fill(CockpitTheme.hairline).frame(height: 1)
            }

            Group {
                if catalog.isLoading && catalog.windows.isEmpty {
                    ProgressView("正在读取窗口…")
                        .font(.system(size: CockpitTheme.bodySize))
                        .tint(CockpitToken.iceCyan)
                        .foregroundStyle(CockpitToken.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if catalog.filteredWindows.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "macwindow.on.rectangle")
                            .font(.system(size: 28, weight: .light))
                            .foregroundStyle(CockpitToken.textTertiary)
                        Text("没有可显示的窗口")
                            .font(.system(size: CockpitTheme.bodySize))
                            .foregroundStyle(CockpitToken.textSecondary)
                        Text(catalog.searchText.isEmpty ? "打开一些应用窗口后再刷新" : "换个关键词试试")
                            .font(.system(size: CockpitTheme.captionSize))
                            .foregroundStyle(CockpitToken.textTertiary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVGrid(
                                columns: [GridItem(.adaptive(minimum: 240, maximum: 340), spacing: 12)],
                                spacing: 12
                            ) {
                                ForEach(Array(catalog.filteredWindows.enumerated()), id: \.element.id) { index, item in
                                    WindowCard(
                                        item: item,
                                        slot: index < 9 ? index + 1 : nil,
                                        isSelected: index == switcher.selectedIndex
                                    ) {
                                        switcher.selectedIndex = index
                                        _ = catalog.focus(item)
                                    }
                                    .id(item.id)
                                }
                            }
                            .padding(20)
                        }
                        .onChange(of: switcher.selectedIndex) { _, idx in
                            let list = catalog.filteredWindows
                            guard list.indices.contains(idx) else { return }
                            withAnimation(.easeOut(duration: 0.12)) {
                                proxy.scrollTo(list[idx].id, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
        .background(CockpitTheme.contentBackground)
        .onChange(of: catalog.searchText) { _, _ in
            switcher.selectedIndex = 0
        }
        .onChange(of: catalog.filteredWindows.count) { _, count in
            switcher.clampSelection(to: count)
        }
        .onAppear {
            switcher.clampSelection(to: catalog.filteredWindows.count)
        }
        .switcherKeyboardHook(switcher: switcher, catalog: catalog)
    }
}

private struct TitlePermissionBanner: View {
    let onScreenCapture: () -> Void
    let onAccessibility: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "text.magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.orange.opacity(0.95))

            VStack(alignment: .leading, spacing: 2) {
                Text("窗口标题需要权限才能显示项目名 / 网页标题")
                    .font(.system(size: CockpitTheme.bodySize, weight: .medium))
                    .foregroundStyle(CockpitToken.textPrimary)
                Text("授权「屏幕录制」读取系统窗口名，或授权「辅助功能」用 AX 补全标题。")
                    .font(.system(size: CockpitTheme.captionSize))
                    .foregroundStyle(CockpitToken.textSecondary)
            }

            Spacer(minLength: 8)

            Button("屏幕录制", action: onScreenCapture)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(CockpitToken.iceCyan)
            Button("辅助功能", action: onAccessibility)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(CockpitToken.iceCyan)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.orange.opacity(0.12))
        .overlay(alignment: .bottom) {
            Rectangle().fill(CockpitTheme.hairline).frame(height: 1)
        }
    }
}

private struct AccessibilityBanner: View {
    let onAuthorize: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.orange.opacity(0.95))
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text("当前进程未获得辅助功能信任")
                    .font(.system(size: CockpitTheme.bodySize, weight: .medium))
                    .foregroundStyle(CockpitToken.textPrimary)
                Text("列表里即使有 git驾驶舱 且已打开，也可能是旧构建。每次重新编译签名会变：请删掉旧条目 → 点授权 → 再打开开关 → 重启 App。")
                    .font(.system(size: CockpitTheme.captionSize))
                    .foregroundStyle(CockpitToken.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button("授权", action: onAuthorize)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(CockpitToken.iceCyan)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.orange.opacity(0.12))
        .overlay(alignment: .bottom) {
            Rectangle().fill(CockpitTheme.hairline).frame(height: 1)
        }
    }
}

private struct WindowCard: View {
    let item: OpenWindowItem
    let slot: Int?
    let isSelected: Bool
    let action: () -> Void

    @State private var hovering = false
    @State private var pressing = false

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                ZStack(alignment: .topLeading) {
                    Image(nsImage: item.appIcon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 40, height: 40)

                    if let slot {
                        Text("\(slot)")
                            .font(.system(size: 9, weight: .bold).monospacedDigit())
                            .foregroundStyle(Color.black.opacity(0.85))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(CockpitToken.iceCyan))
                            .offset(x: -6, y: -6)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.displayTitle)
                        .font(.system(size: CockpitTheme.bodySize, weight: .semibold))
                        .foregroundStyle(CockpitToken.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    Text(item.subtitle)
                        .font(.system(size: CockpitTheme.captionSize))
                        .foregroundStyle(CockpitToken.textSecondary)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        Text(item.sizeLabel)
                            .font(.system(size: CockpitTheme.captionSize, weight: .medium).monospacedDigit())
                            .foregroundStyle(CockpitToken.textTertiary)
                        if !item.hasRealTitle {
                            Text("无标题")
                                .font(.system(size: CockpitTheme.captionSize))
                                .foregroundStyle(Color.orange.opacity(0.9))
                        }
                    }
                }

                Spacer(minLength: 0)

                if let slot {
                    Text("⌘\(slot)")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(isSelected ? CockpitToken.iceCyan : CockpitToken.textTertiary)
                } else {
                    Image(systemName: "arrow.up.forward.app")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(CockpitToken.textTertiary)
                        .opacity(hovering || isSelected ? 1 : 0)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: CockpitTheme.cardRadius, style: .continuous)
                    .fill(isSelected ? CockpitTheme.selectionFill : CockpitTheme.contentBackgroundPure)
                    .shadow(color: .black.opacity(hovering || isSelected ? 0.35 : 0.22), radius: hovering ? 12 : 8, x: 0, y: 3)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CockpitTheme.cardRadius, style: .continuous)
                    .strokeBorder(
                        isSelected
                            ? CockpitToken.iceCyan.opacity(0.65)
                            : (hovering ? CockpitToken.iceCyan.opacity(0.35) : CockpitTheme.hairline),
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
            .scaleEffect(pressing ? 0.985 : 1)
            .animation(.easeOut(duration: CockpitTheme.hoverDuration), value: hovering)
            .animation(.easeOut(duration: CockpitTheme.hoverDuration), value: pressing)
            .animation(.easeOut(duration: CockpitTheme.hoverDuration), value: isSelected)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in pressing = true }
                .onEnded { _ in pressing = false }
        )
        .help("唤起：\(item.ownerName) · \(item.displayTitle)")
    }
}
