import SwiftUI

struct ContentView: View {
    @StateObject private var catalog = AppCatalog()
    @StateObject private var windowCatalog = WindowCatalog()
    @StateObject private var gitCatalog = GitProjectCatalog()
    @StateObject private var launcherCatalog = LauncherCatalog()
    @StateObject private var switcher = SwitcherController()
    @AppStorage("sidebarExpanded") private var sidebarExpanded = false
    @State private var sidebarSelection: SidebarItem = .cockpit
    @State private var windowSearchFocusToken = 0
    @State private var sidebarReveal = false

    private var railOuterInset: CGFloat { 10 }
    private var railWidth: CGFloat {
        sidebarExpanded ? CockpitTheme.sidebarExpandedWidth : CockpitTheme.iconRailWidth
    }
    private var chromeLeading: CGFloat {
        railOuterInset + railWidth + 12
    }

    private var isSecondaryPage: Bool {
        switch sidebarSelection {
        case .running, .windows, .settings: return true
        case .cockpit, .launcher: return false
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // 保活切换：驾驶舱 WKWebView / 启动器不随切页销毁，避免卡顿与异常退出
            ZStack {
                MissionControlPane(
                    git: gitCatalog,
                    chromeLeading: chromeLeading
                )
                .opacity(sidebarSelection == .cockpit ? 1 : 0)
                .allowsHitTesting(sidebarSelection == .cockpit)
                .accessibilityHidden(sidebarSelection != .cockpit)
                .zIndex(sidebarSelection == .cockpit ? 2 : 0)

                LauncherPane(catalog: launcherCatalog, chromeLeading: chromeLeading)
                    .opacity(sidebarSelection == .launcher ? 1 : 0)
                    .allowsHitTesting(sidebarSelection == .launcher)
                    .accessibilityHidden(sidebarSelection != .launcher)
                    .zIndex(sidebarSelection == .launcher ? 2 : 0)

                secondaryChrome
                    .opacity(isSecondaryPage ? 1 : 0)
                    .allowsHitTesting(isSecondaryPage)
                    .accessibilityHidden(!isSecondaryPage)
                    .zIndex(isSecondaryPage ? 2 : 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()

            SidebarView(
                selection: $sidebarSelection,
                expanded: $sidebarExpanded,
                installedCount: catalog.installedCount,
                runningCount: catalog.runningCount,
                windowCount: windowCatalog.windowCount,
                floating: true
            )
            .padding(.leading, railOuterInset)
            .padding(.top, CockpitTheme.chromeTopInset)
            .padding(.bottom, railOuterInset)
            .opacity(sidebarReveal ? 1 : 0)
            .offset(y: sidebarReveal ? 0 : 6)
            .zIndex(10)
        }
        .preferredColorScheme(.dark)
        .background(CockpitToken.canvas)
        .onAppear {
            catalog.start()
            windowCatalog.start()
            gitCatalog.start()
            launcherCatalog.start()
            switcher.bind(windowCatalog: windowCatalog)
            switcher.installHotKey()
            withAnimation(.easeOut(duration: 0.24)) {
                sidebarReveal = true
            }
        }
        .onDisappear {
            catalog.stop()
            windowCatalog.stop()
            HotKeyCenter.shared.unregister()
        }
        .onChange(of: sidebarSelection) { _, next in
            if next != .windows {
                windowCatalog.lastFocusMessage = nil
            }
            NotificationCenter.default.post(
                name: .cockpitPageVisibility,
                object: nil,
                userInfo: ["active": next == .cockpit]
            )
        }
        .onReceive(NotificationCenter.default.publisher(for: .cockpitSummonSwitcher)) { _ in
            sidebarSelection = .windows
            windowSearchFocusToken += 1
        }
        .onReceive(NotificationCenter.default.publisher(for: .cockpitSwitcherSubmitSearch)) { _ in
            guard sidebarSelection == .windows else { return }
            _ = switcher.activateSelected()
        }
    }

    private var secondaryChrome: some View {
        VStack(spacing: 0) {
            toolbar
            mainPane
        }
        .padding(.leading, chromeLeading)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CockpitTheme.contentBackground)
    }

    @ViewBuilder
    private var toolbar: some View {
        switch sidebarSelection {
        case .windows:
            ToolbarChrome(
                title: "窗口调度",
                searchText: $windowCatalog.searchText,
                searchPlaceholder: "搜索标题 / 应用，回车切换",
                showSegment: false,
                onRefresh: {
                    Task { await windowCatalog.reload() }
                },
                refreshHelp: "刷新窗口列表",
                focusSearchToken: windowSearchFocusToken
            )
        case .settings:
            ToolbarChrome(
                title: "设置",
                searchText: .constant(""),
                searchPlaceholder: "",
                showSegment: false,
                onRefresh: nil
            )
        case .running:
            ToolbarChrome(
                title: "运行中",
                searchText: $catalog.searchText,
                searchPlaceholder: "搜索运行中的应用",
                showSegment: false,
                onRefresh: {
                    Task { await catalog.reload() }
                },
                refreshHelp: "刷新运行列表"
            )
        case .cockpit, .launcher:
            EmptyView()
        }
    }

    @ViewBuilder
    private var mainPane: some View {
        switch sidebarSelection {
        case .cockpit, .launcher:
            EmptyView()
        case .running:
            AppGridView(catalog: catalog, runningOnly: true)
        case .windows:
            WindowsPane(catalog: windowCatalog, switcher: switcher)
        case .settings:
            SettingsPane(windowCatalog: windowCatalog, switcher: switcher)
        }
    }
}

extension Notification.Name {
    static let cockpitPageVisibility = Notification.Name("cockpitPageVisibility")
}
