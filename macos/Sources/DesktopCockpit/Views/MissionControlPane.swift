import AppKit
import SwiftUI

struct MissionControlPane: View {
    @ObservedObject var git: GitProjectCatalog
    var chromeLeading: CGFloat = 14

    @StateObject private var mapBridge = MapLibreBridge()

    @State private var projectsExpanded = true
    @State private var activityExpanded = true
    @State private var darkBasemap = true
    @State private var buildingsOn = true
    @State private var arcsOn = true
    @State private var windOn = true
    @State private var listHoverID: String?
    @State private var poiPushTask: Task<Void, Never>?
    @State private var copyToast: String?
    @State private var searchHint: String?
    @State private var searchFocusToken = 0
    @State private var searchResignToken = 0
    /// 详情抽屉延迟展示（与 flyTo 节奏对齐）
    @State private var detailDockVisible = false
    @State private var detailDelayTask: Task<Void, Never>?
    /// 冷启动交错入场
    @State private var revealTop = false
    @State private var revealLists = false
    @State private var revealToolbar = false
    @State private var didColdStart = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                MapLibreCanvas(bridge: mapBridge)
                    .id("cockpit-maplibre-host")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea()

                CockpitHUDOverlay(
                    chromeLeading: chromeLeading,
                    maxListHeight: geo.size.height * CockpitTheme.goldenMinor,
                    projects: git.filteredProjects,
                    activity: Array(git.activityFeed.prefix(24)),
                    selectedID: git.selectedID,
                    selectedProject: detailDockVisible ? git.selectedProject : nil,
                    detailGitLoading: git.detailGitLoadingID != nil
                        && git.detailGitLoadingID == git.selectedID,
                    listHoverID: listHoverID,
                    isLoading: git.isLoading,
                    projectCount: git.projects.count,
                    activityCount: git.activityFeed.count,
                    pendingCount: git.pendingCount,
                    searchHint: searchHint,
                    searchFocusToken: searchFocusToken,
                    searchResignToken: searchResignToken,
                    revealTop: revealTop,
                    revealLists: revealLists,
                    revealToolbar: revealToolbar,
                    searchText: $git.searchText,
                    poiFilter: $git.poiFilter,
                    projectsExpanded: $projectsExpanded,
                    activityExpanded: $activityExpanded,
                    darkBasemap: $darkBasemap,
                    buildingsOn: $buildingsOn,
                    arcsOn: $arcsOn,
                    windOn: $windOn,
                    onRefresh: { Task { await refreshCatalog() } },
                    onSelect: { git.select($0) },
                    onHoverList: { listHoverID = $0 },
                    onReveal: { git.revealInFinder($0) },
                    onRemote: { openRemote(of: $0) },
                    onOpenCursor: { openCursor(of: $0) },
                    onOpenTerminal: { openTerminal(of: $0) },
                    onCopyRemote: { copyRemote(of: $0) },
                    onClearSelection: {
                        git.clearSelection()
                        mapBridge.highlight(id: nil)
                    },
                    onMapDark: { mapBridge.setDark($0) },
                    onMapBuildings: { mapBridge.setBuildings($0) },
                    onMapArcs: { mapBridge.setArcs($0) },
                    onMapWind: { mapBridge.setWind($0) },
                    onZoom: { mapBridge.zoomBy($0) },
                    onReset: {
                        git.clearSelection()
                        mapBridge.setDetailOpen(false)
                        mapBridge.resetView()
                    },
                    onSearchValidate: { q in
                        applySearchHint(q)
                    }
                )
                .equatable()

                if let copyToast {
                    Text(copyToast)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(CockpitToken.textPrimary)
                        .padding(.horizontal, 14)
                        .frame(height: CockpitTheme.controlHeight)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.black.opacity(0.72))
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(CockpitToken.borderSoft, lineWidth: 0.5)
                                )
                        )
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                        .padding(.bottom, 28)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .allowsHitTesting(false)
                }
            }
        }
        .background(CockpitToken.canvas)
        .preferredColorScheme(.dark)
        .background(
            MissionControlKeyMonitor(
                onCommandK: {
                    searchFocusToken += 1
                    ensureKeyboardHighlight()
                },
                onArrow: { delta in
                    moveKeyboardHighlight(delta: delta)
                },
                onEnter: {
                    activateKeyboardHighlight()
                },
                onEscape: {
                    git.searchText = ""
                    searchHint = nil
                    searchResignToken += 1
                    listHoverID = nil
                }
            )
        )
        .onAppear {
            wireBridge()
            if mapBridge.isReady {
                pushPOIsDebounced(git.filteredProjects)
            }
            runColdStartEntranceIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: .cockpitPageVisibility)) { note in
            let active = (note.userInfo?["active"] as? Bool) ?? true
            mapBridge.setSuspended(!active)
        }
        .onChange(of: mapBridge.isReady) { _, ready in
            guard ready else { return }
            mapBridge.setDark(darkBasemap)
            mapBridge.setBuildings(buildingsOn)
            mapBridge.setArcs(arcsOn)
            mapBridge.setWind(windOn)
            mapBridge.setDetailOpen(git.selectedID != nil)
            // ready 后立即强制推送，不用防抖，避免空层
            mapBridge.setPOIs(git.filteredProjects)
            mapBridge.flushPOIs(force: true)
        }
        .onChange(of: git.filteredProjects) { _, projects in
            if mapBridge.isReady {
                mapBridge.setPOIs(projects)
            } else {
                pushPOIsDebounced(projects)
            }
            // 过滤结果变化时校正键盘高亮
            if let id = listHoverID, !projects.contains(where: { $0.id == id }) {
                listHoverID = projects.first?.id
            }
        }
        .onChange(of: git.selectedID) { _, newID in
            detailDelayTask?.cancel()
            // 动态已在右上，选中时不再强制折叠
            if let newID {
                mapBridge.setDetailOpen(true)
                mapBridge.flyTo(id: newID)
                mapBridge.triggerFlightPulse(id: newID)
                // 抽屉延后 ~140ms，贴近 flyTo 到达节奏
                detailDelayTask = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 140_000_000)
                    guard !Task.isCancelled, git.selectedID == newID else { return }
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.88)) {
                        detailDockVisible = true
                    }
                }
            } else {
                mapBridge.setDetailOpen(false)
                mapBridge.highlight(id: nil)
                withAnimation(.spring(response: 0.34, dampingFraction: 0.88)) {
                    detailDockVisible = false
                }
            }
        }
        .onChange(of: git.searchText) { _, q in
            applySearchHint(q)
        }
        .animation(.easeInOut(duration: CockpitTheme.foldDuration), value: projectsExpanded)
        .animation(.easeInOut(duration: CockpitTheme.foldDuration), value: activityExpanded)
        .animation(.easeInOut(duration: 0.2), value: copyToast)
    }

    private func runColdStartEntranceIfNeeded() {
        guard !didColdStart else { return }
        didColdStart = true
        withAnimation(.easeOut(duration: 0.24).delay(0.06)) {
            revealTop = true
        }
        withAnimation(.easeOut(duration: 0.24).delay(0.12)) {
            revealLists = true
        }
        withAnimation(.easeOut(duration: 0.24).delay(0.16)) {
            revealToolbar = true
        }
    }

    private func refreshCatalog() async {
        await git.reload()
        showToast("已同步 \(git.projects.count) 个基地")
    }

    private func applySearchHint(_ q: String) {
        let t = q.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty {
            searchHint = nil
        } else if git.filteredProjects.isEmpty {
            searchHint = "无匹配基地"
        } else {
            searchHint = "\(git.filteredProjects.count) 个匹配"
        }
    }

    private func ensureKeyboardHighlight() {
        if listHoverID == nil || !git.filteredProjects.contains(where: { $0.id == listHoverID }) {
            listHoverID = git.filteredProjects.first?.id
        }
    }

    private func moveKeyboardHighlight(delta: Int) {
        let items = git.filteredProjects
        guard !items.isEmpty else { return }
        if let id = listHoverID, let idx = items.firstIndex(where: { $0.id == id }) {
            let next = max(0, min(items.count - 1, idx + delta))
            listHoverID = items[next].id
        } else {
            listHoverID = delta >= 0 ? items.first?.id : items.last?.id
        }
    }

    private func activateKeyboardHighlight() {
        let items = git.filteredProjects
        guard !items.isEmpty else { return }
        let target: GitProject
        if let id = listHoverID, let hit = items.first(where: { $0.id == id }) {
            target = hit
        } else {
            target = items[0]
        }
        git.select(target)
        searchResignToken += 1
    }

    private func wireBridge() {
        mapBridge.onSelect = { id in
            if let p = git.projects.first(where: { $0.id == id }) {
                git.select(p)
            }
        }
        mapBridge.onBlank = {
            git.clearSelection()
            mapBridge.highlight(id: nil)
        }
        mapBridge.onHover = { id in
            listHoverID = id
        }
    }

    private func pushPOIsDebounced(_ projects: [GitProject]) {
        poiPushTask?.cancel()
        poiPushTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard !Task.isCancelled else { return }
            mapBridge.setPOIs(projects)
        }
    }

    private func copyRemote(of project: GitProject) {
        guard let url = project.copyableRemoteURL else {
            showToast("无可复制的远程地址")
            return
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url, forType: .string)
        showToast("已复制 \(project.displayRemote)")
    }

    private func openRemote(of project: GitProject) {
        if let err = git.openRemote(project) {
            showToast(err)
        } else {
            showToast("已打开 \(project.displayRemote)")
        }
    }

    private func openCursor(of project: GitProject) {
        if git.openInCursor(project) {
            showToast("已用 Cursor 打开")
        } else {
            showToast("未找到 Cursor.app")
        }
    }

    private func openTerminal(of project: GitProject) {
        if git.openInTerminal(project) {
            showToast("已在终端打开")
        } else {
            showToast("未找到 Terminal.app")
        }
    }

    private func showToast(_ message: String) {
        withAnimation(.easeOut(duration: 0.18)) {
            copyToast = message
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            withAnimation(.easeIn(duration: 0.2)) {
                if copyToast == message {
                    copyToast = nil
                }
            }
        }
    }
}

// MARK: - Key monitor（⌘K / ↑↓ / Enter / Esc）

private struct MissionControlKeyMonitor: NSViewRepresentable {
    var onCommandK: () -> Void
    var onArrow: (Int) -> Void
    var onEnter: () -> Void
    var onEscape: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onCommandK: onCommandK,
            onArrow: onArrow,
            onEnter: onEnter,
            onEscape: onEscape
        )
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
        context.coordinator.onEscape = onEscape
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class Coordinator {
        var onCommandK: () -> Void
        var onArrow: (Int) -> Void
        var onEnter: () -> Void
        var onEscape: () -> Void
        private var monitor: Any?

        init(
            onCommandK: @escaping () -> Void,
            onArrow: @escaping (Int) -> Void,
            onEnter: @escaping () -> Void,
            onEscape: @escaping () -> Void
        ) {
            self.onCommandK = onCommandK
            self.onArrow = onArrow
            self.onEnter = onEnter
            self.onEscape = onEscape
        }

        func attach() {
            detach()
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self else { return event }
                let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

                if flags.contains(.command),
                   event.charactersIgnoringModifiers?.lowercased() == "k" {
                    self.onCommandK()
                    return nil
                }

                // 有修饰键时放行（避免抢系统快捷键）
                if !flags.isEmpty, flags != [.numericPad] {
                    return event
                }

                switch event.keyCode {
                case 125: // down
                    self.onArrow(1)
                    return nil
                case 126: // up
                    self.onArrow(-1)
                    return nil
                case 36, 76: // return / keypad enter
                    self.onEnter()
                    return nil
                case 53: // escape
                    self.onEscape()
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

// MARK: - HUD（左侧单向流：扫描 → 选中 → 详情，杜绝左右横跳）

private struct CockpitHUDOverlay: View, Equatable {
    var chromeLeading: CGFloat
    var maxListHeight: CGFloat
    var projects: [GitProject]
    var activity: [GitCommit]
    var selectedID: String?
    var selectedProject: GitProject?
    var detailGitLoading: Bool
    var listHoverID: String?
    var isLoading: Bool
    var projectCount: Int
    var activityCount: Int
    var pendingCount: Int
    var searchHint: String?
    var searchFocusToken: Int
    var searchResignToken: Int
    var revealTop: Bool
    var revealLists: Bool
    var revealToolbar: Bool

    @Binding var searchText: String
    @Binding var poiFilter: POIListFilter
    @Binding var projectsExpanded: Bool
    @Binding var activityExpanded: Bool
    @Binding var darkBasemap: Bool
    @Binding var buildingsOn: Bool
    @Binding var arcsOn: Bool
    @Binding var windOn: Bool

    var onRefresh: () -> Void
    var onSelect: (GitProject) -> Void
    var onHoverList: (String?) -> Void
    var onReveal: (GitProject) -> Void
    var onRemote: (GitProject) -> Void
    var onOpenCursor: (GitProject) -> Void
    var onOpenTerminal: (GitProject) -> Void
    var onCopyRemote: (GitProject) -> Void
    var onClearSelection: () -> Void
    var onMapDark: (Bool) -> Void
    var onMapBuildings: (Bool) -> Void
    var onMapArcs: (Bool) -> Void
    var onMapWind: (Bool) -> Void
    var onZoom: (Double) -> Void
    var onReset: () -> Void
    var onSearchValidate: (String) -> Void

    static func == (lhs: CockpitHUDOverlay, rhs: CockpitHUDOverlay) -> Bool {
        lhs.selectedID == rhs.selectedID
            && lhs.listHoverID == rhs.listHoverID
            && lhs.projectsExpanded == rhs.projectsExpanded
            && lhs.activityExpanded == rhs.activityExpanded
            && lhs.darkBasemap == rhs.darkBasemap
            && lhs.buildingsOn == rhs.buildingsOn
            && lhs.arcsOn == rhs.arcsOn
            && lhs.windOn == rhs.windOn
            && lhs.isLoading == rhs.isLoading
            && lhs.projectCount == rhs.projectCount
            && lhs.activityCount == rhs.activityCount
            && lhs.pendingCount == rhs.pendingCount
            && lhs.poiFilter == rhs.poiFilter
            && lhs.chromeLeading == rhs.chromeLeading
            && lhs.maxListHeight == rhs.maxListHeight
            && lhs.searchText == rhs.searchText
            && lhs.searchHint == rhs.searchHint
            && lhs.searchFocusToken == rhs.searchFocusToken
            && lhs.searchResignToken == rhs.searchResignToken
            && lhs.revealTop == rhs.revealTop
            && lhs.revealLists == rhs.revealLists
            && lhs.revealToolbar == rhs.revealToolbar
            && lhs.projects.map { "\($0.id):\($0.isDirty):\($0.aheadCount):\($0.behindCount)" }
                == rhs.projects.map { "\($0.id):\($0.isDirty):\($0.aheadCount):\($0.behindCount)" }
            && lhs.activity.map(\.id) == rhs.activity.map(\.id)
            && lhs.selectedProject?.id == rhs.selectedProject?.id
            && lhs.selectedProject?.gitRootPath == rhs.selectedProject?.gitRootPath
            && lhs.selectedProject?.recentCommits.map(\.id) == rhs.selectedProject?.recentCommits.map(\.id)
            && lhs.selectedProject?.branch == rhs.selectedProject?.branch
            && lhs.detailGitLoading == rhs.detailGitLoading
    }

    var body: some View {
        VStack(spacing: 0) {
            // 顶区：左列 KPI→POI | 右列 搜索→实时动态（等宽）
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    kpiBoard
                        .frame(width: CockpitTheme.leftColumnWidth, alignment: .topLeading)
                        .compositingGroup()
                        .opacity(revealTop ? 1 : 0)
                        .offset(y: revealTop ? 0 : 6)

                    Color.clear.frame(height: CockpitTheme.hudCardGap)

                    projectsHolder
                        .frame(width: CockpitTheme.leftColumnWidth, alignment: .topLeading)
                        .compositingGroup()
                        .opacity(revealLists ? 1 : 0)
                        .offset(y: revealLists ? 0 : 6)
                }
                .frame(width: CockpitTheme.leftColumnWidth, alignment: .topLeading)

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: CockpitTheme.hudCardGap) {
                    searchClockBoard
                        .frame(
                            width: CockpitTheme.rightColumnWidth,
                            height: CockpitTheme.chromeBarHeight,
                            alignment: .top
                        )
                        .opacity(revealTop ? 1 : 0)
                        .offset(y: revealTop ? 0 : 6)

                    activityHolder
                        .frame(width: CockpitTheme.rightColumnWidth, alignment: .topTrailing)
                        .compositingGroup()
                        .opacity(revealLists ? 1 : 0)
                        .offset(y: revealLists ? 0 : 6)
                }
                .frame(width: CockpitTheme.rightColumnWidth, alignment: .topTrailing)
            }
            .padding(.leading, chromeLeading)
            .padding(.trailing, 14)
            .padding(.top, CockpitTheme.chromeTopInset)

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: CockpitTheme.hudCardGap) {
                HStack {
                    layerToggles
                    Spacer(minLength: 0)
                }
                .opacity(revealToolbar ? 1 : 0)
                .offset(y: revealToolbar ? 0 : 6)

                if let selected = selectedProject {
                    DetailDockCard(
                        project: selected,
                        isLoadingCommits: detailGitLoading,
                        onReveal: { onReveal(selected) },
                        onRemote: { onRemote(selected) },
                        onOpenCursor: { onOpenCursor(selected) },
                        onOpenTerminal: { onOpenTerminal(selected) },
                        onCopyRemote: { onCopyRemote(selected) },
                        onClose: onClearSelection
                    )
                    .equatable()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.leading, chromeLeading)
            .padding(.trailing, selectedID != nil ? 20 : 14)
            .padding(.bottom, 14)
        }
    }

    private var kpiBoard: some View {
        TacticalTelemetryBar(
            projectCount: projectCount,
            activityCount: activityCount,
            pendingCount: pendingCount,
            isLoading: isLoading,
            onRefresh: onRefresh
        )
    }

    private var searchClockBoard: some View {
        TacticalSearchClockBar(
            searchText: $searchText,
            searchHint: searchHint,
            focusToken: searchFocusToken,
            resignToken: searchResignToken,
            onSearchValidate: onSearchValidate
        )
    }

    @ViewBuilder
    private var projectsHolder: some View {
        if projectsExpanded {
            let headerH: CGFloat = 36
            let filterH: CGFloat = 24
            let listMax = max(80, maxListHeight - headerH - filterH)
            let rowH: CGFloat = 44
            let contentH = CGFloat(max(projects.count, isLoading ? 6 : 1)) * rowH + 8
            let listH = min(contentH, listMax)
            TacticalGlassPanel(width: TacticalHUD.panelWidth) {
                VStack(alignment: .leading, spacing: 0) {
                    TacticalPanelHeader(title: "POI 基地落点", count: projects.count) {
                        projectsExpanded = false
                    }
                    POIFilterChipBar(filter: $poiFilter)
                    if isLoading && projects.isEmpty {
                        POIListSkeleton(rows: 6)
                            .frame(width: TacticalHUD.panelWidth, height: listH, alignment: .top)
                    } else if projects.isEmpty {
                        Text(poiFilter == .all ? "未发现文件夹" : "无匹配筛选结果")
                            .font(.system(size: CockpitTheme.captionSize))
                            .foregroundStyle(TacticalHUD.slateBlue)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        DarkFadeScroll(axis: .vertical, fadeStart: 0.92, autoScroll: true, autoScrollSpeed: 24) {
                            VStack(spacing: 2) {
                                ForEach(projects) { project in
                                    TacticalPOIRow(
                                        project: project,
                                        selected: project.id == selectedID,
                                        hovering: project.id == listHoverID
                                    ) {
                                        onSelect(project)
                                    }
                                    .equatable()
                                    .onHover { hot in
                                        onHoverList(hot ? project.id : nil)
                                    }
                                }
                            }
                            .padding(.horizontal, 6)
                            .padding(.bottom, 8)
                        }
                        .frame(width: TacticalHUD.panelWidth, height: listH, alignment: .top)
                        .clipped()
                    }
                }
                .frame(width: TacticalHUD.panelWidth, alignment: .topLeading)
            }
            .frame(width: TacticalHUD.panelWidth, height: headerH + filterH + listH, alignment: .topLeading)
            .clipped()
        } else {
            FloatingCapsuleButton(
                title: "项目落点 (\(projects.count))",
                symbol: "mappin.and.ellipse"
            ) {
                projectsExpanded = true
            }
        }
    }

    @ViewBuilder
    private var activityHolder: some View {
        let colW = CockpitTheme.rightColumnWidth
        if activityExpanded {
            let headerH: CGFloat = 36
            let listH = max(120, maxListHeight * 0.62)
            TacticalGlassPanel(width: colW) {
                VStack(alignment: .leading, spacing: 0) {
                    TacticalPanelHeader(title: "实时动态", count: activity.count, radarPulse: true) {
                        activityExpanded = false
                    }
                    if isLoading && activity.isEmpty {
                        VStack(spacing: 8) {
                            ForEach(0..<4, id: \.self) { _ in
                                VStack(alignment: .leading, spacing: 6) {
                                    CockpitSkeletonBlock(width: 100, height: 11, corner: 3)
                                    CockpitSkeletonBlock(width: 220, height: 10, corner: 3)
                                    CockpitSkeletonBlock(width: 160, height: 10, corner: 3)
                                }
                                .padding(10)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.bottom, 10)
                        .frame(width: colW, height: listH, alignment: .topLeading)
                    } else if activity.isEmpty {
                        Text("暂无提交记录")
                            .font(.system(size: CockpitTheme.captionSize))
                            .foregroundStyle(TacticalHUD.slateBlue)
                            .padding(12)
                            .frame(width: colW, height: listH, alignment: .topLeading)
                    } else {
                        DarkFadeScroll(axis: .vertical, fadeStart: 0.92) {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(activity.enumerated()), id: \.element.id) { idx, commit in
                                    TacticalActivityRow(
                                        commit: commit,
                                        isFirst: idx == 0,
                                        isLast: idx == activity.count - 1
                                    ) {
                                        if let p = projects.first(where: { $0.path == commit.projectPath }) {
                                            onSelect(p)
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.bottom, 8)
                        }
                        .frame(width: colW, height: listH, alignment: .top)
                        .clipped()
                    }
                }
                .frame(width: colW, alignment: .topLeading)
            }
            .frame(width: colW, height: headerH + listH, alignment: .topLeading)
            .clipped()
        } else {
            FloatingCapsuleButton(
                title: "Git 动态 (\(activity.count))",
                symbol: "arrow.triangle.branch"
            ) {
                activityExpanded = true
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var layerToggles: some View {
        TacticalMapToolbar(
            darkBasemap: $darkBasemap,
            buildingsOn: $buildingsOn,
            arcsOn: $arcsOn,
            windOn: $windOn,
            onZoom: onZoom,
            onMapDark: onMapDark,
            onMapBuildings: onMapBuildings,
            onMapArcs: onMapArcs,
            onMapWind: onMapWind,
            onReset: onReset
        )
    }

}

// MARK: - Detail（选中后渐进呈现，战术 HUD 底部闭环）

private struct DetailDockCard: View, Equatable {
    let project: GitProject
    var isLoadingCommits: Bool
    var onReveal: () -> Void
    var onRemote: () -> Void
    var onOpenCursor: () -> Void
    var onOpenTerminal: () -> Void
    var onCopyRemote: () -> Void
    var onClose: () -> Void

    static func == (lhs: DetailDockCard, rhs: DetailDockCard) -> Bool {
        lhs.project == rhs.project && lhs.isLoadingCommits == rhs.isLoadingCommits
    }

    private var hasRemote: Bool { project.remoteURL != nil }

    private var hasCommits: Bool {
        !project.recentCommits.isEmpty || project.lastCommit != nil
    }

    private var displayCommits: [GitCommit] {
        if !project.recentCommits.isEmpty { return Array(project.recentCommits.prefix(3)) }
        if let last = project.lastCommit { return [last] }
        return []
    }

    /// 与标题/路径同一套内容边距，保证三连卡左右对齐
    private let contentInset: CGFloat = 12

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            headerRow
            commitModules
        }
        .padding(.horizontal, contentInset)
        .padding(.top, 10)
        .padding(.bottom, 10)
        .background(
            ChamferedRectangle(chamfer: 9)
                .fill(TacticalHUD.obsidian)
                .background(.ultraThinMaterial, in: ChamferedRectangle(chamfer: 9))
                .shadow(color: TacticalHUD.iceCyan.opacity(0.1), radius: 16, y: 4)
        )
        .overlay(
            ChamferedRectangle(chamfer: 9)
                .stroke(TacticalHUD.rim, lineWidth: 1)
        )
        .overlay(alignment: .top) {
            LinearGradient(
                colors: [
                    .clear,
                    TacticalHUD.iceCyan.opacity(0.55),
                    TacticalHUD.iceBlue.opacity(0.35),
                    .clear
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 1)
            .padding(.horizontal, 14)
            .allowsHitTesting(false)
        }
        .overlay(
            CornerBracketOverlay(
                color: TacticalHUD.iceCyan,
                len: 11,
                thick: 1.15,
                inset: 3.5
            )
        )
        .clipShape(ChamferedRectangle(chamfer: 9))
        .frame(maxWidth: .infinity)
    }

    private var headerRow: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text(project.name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color.white.opacity(0.96))
                        .lineLimit(1)

                    Text(project.placeLabel)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(TacticalHUD.iceCyan.opacity(0.95))
                        .padding(.horizontal, 7)
                        .frame(height: 20)
                        .background(
                            Capsule(style: .continuous)
                                .fill(TacticalHUD.iceCyan.opacity(0.08))
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(TacticalHUD.iceCyan.opacity(0.45), lineWidth: 1)
                        )
                        .lineLimit(1)
                }

                Text(project.path)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.36))
                    .lineLimit(1)
                    .truncationMode(.middle)

                HStack(spacing: 8) {
                    Text(project.branch)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(TacticalHUD.slateBlue)
                    if let nested = project.nestedRepoLabel {
                        Text("仓 · \(nested)")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(TacticalHUD.iceCyan.opacity(0.85))
                            .lineLimit(1)
                    }
                    if let ahead = project.aheadBehind {
                        Text(ahead)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color.orange.opacity(0.9))
                    }
                    remoteStatusTag
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                TacticalHUDActionButton(
                    title: "访达",
                    icon: "folder",
                    style: .primary,
                    action: onReveal
                )
                .help("在访达中显示")

                TacticalHUDActionButton(
                    title: "远程",
                    icon: "link",
                    style: hasRemote ? .primary : .muted,
                    action: onRemote
                )
                .disabled(!hasRemote)
                .opacity(hasRemote ? 1 : 0.55)
                .help(project.copyableRemoteURL ?? "无远程")

                TacticalHUDActionButton(
                    title: "Cursor",
                    icon: "chevron.left.forwardslash.chevron.right",
                    style: .primary,
                    action: onOpenCursor
                )
                .help("用 Cursor 打开项目")

                TacticalHUDActionButton(
                    title: "终端",
                    icon: "terminal",
                    style: .primary,
                    action: onOpenTerminal
                )
                .help("在终端打开项目目录")

                TacticalHUDActionButton(
                    title: "",
                    icon: "xmark",
                    style: .ghost,
                    action: onClose
                )
                .help("关闭")
            }
            .padding(.top, 1)
        }
    }

    @ViewBuilder
    private var remoteStatusTag: some View {
        let label = project.remoteURL == nil ? "— 无远程" : "— \(project.displayRemote)"
        Button(action: onCopyRemote) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(
                    project.remoteURL == nil
                        ? Color.white.opacity(0.32)
                        : TacticalHUD.iceCyan.opacity(0.75)
                )
                .lineLimit(1)
        }
        .buttonStyle(.plain)
        .disabled(project.remoteURL == nil)
        .help(project.copyableRemoteURL ?? "无远程")
    }

    private var commitModules: some View {
        Group {
            if hasCommits {
                HStack(spacing: 8) {
                    ForEach(displayCommits) { commit in
                        TacticalCommitSubCard(commit: commit)
                    }
                    ForEach(0..<max(0, 3 - displayCommits.count), id: \.self) { _ in
                        TacticalCommitSubCard(skeleton: true)
                    }
                }
            } else if isLoadingCommits {
                HStack(spacing: 8) {
                    TacticalCommitSubCard(skeleton: true)
                    TacticalCommitSubCard(skeleton: true)
                    TacticalCommitSubCard(skeleton: true)
                }
            } else {
                HStack(spacing: 10) {
                    Image(systemName: project.hasGit ? "tray" : "questionmark.folder")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(TacticalHUD.slateBlue)
                    Text(project.hasGit ? "暂无提交记录" : "该目录下未发现 Git 仓库（已扫一层/二层子目录）")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.45))
                        .lineLimit(2)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    ChamferedRectangle(chamfer: 6)
                        .fill(Color.black.opacity(0.28))
                )
                .overlay(
                    ChamferedRectangle(chamfer: 6)
                        .stroke(TacticalHUD.slateBlue.opacity(0.35), lineWidth: 0.8)
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

