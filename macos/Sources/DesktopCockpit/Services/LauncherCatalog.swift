import AppKit
import Combine
import Foundation

enum LauncherProtocol: String, CaseIterable, Identifiable, Hashable {
    case shortcuts
    case kmMacro
    case shell
    case axWindow
    case sopOnly

    var id: String { rawValue }

    var label: String {
        switch self {
        case .shortcuts: return "Shortcuts"
        case .kmMacro: return "KM Macro"
        case .shell: return "Shell"
        case .axWindow: return "AX Window"
        case .sopOnly: return "SOP Only"
        }
    }

    var symbol: String {
        switch self {
        case .shortcuts: return "square.stack.3d.up.fill"
        case .kmMacro: return "hammer.fill"
        case .shell: return "terminal.fill"
        case .axWindow: return "macwindow"
        case .sopOnly: return "checklist"
        }
    }
}

enum LauncherCategory: String, CaseIterable, Identifiable, Hashable {
    case all
    case combo
    case external
    case window
    case sop

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部指令"
        case .combo: return "高频连招"
        case .external: return "外部宏 & 快捷指令"
        case .window: return "窗口调度"
        case .sop: return "防遗忘 SOP"
        }
    }

    func matches(_ action: LauncherAction) -> Bool {
        switch self {
        case .all: return true
        case .combo: return action.tags.contains("连招") || action.isCombo
        case .external: return action.protocolKind == .shortcuts || action.protocolKind == .kmMacro
        case .window: return action.protocolKind == .axWindow
        case .sop: return action.protocolKind == .sopOnly || action.tags.contains("SOP")
        }
    }
}

struct LauncherStep: Identifiable, Hashable {
    let id: String
    var title: String
    var note: String?
    var command: String?
}

struct LauncherAction: Identifiable, Hashable {
    let id: String
    var name: String
    var summary: String
    var protocolKind: LauncherProtocol
    var shortcutBadge: String?
    var contextLabel: String
    var triggerCount: Int
    var invokeURI: String
    var lastRunAt: Date?
    var tags: [String]
    var isCombo: Bool
    var steps: [LauncherStep]

    var primaryButtonTitle: String {
        protocolKind == .sopOnly ? "查看步骤" : "触发"
    }
}

@MainActor
final class LauncherCatalog: ObservableObject {
    @Published private(set) var actions: [LauncherAction] = []
    @Published var selectedID: String?
    @Published var category: LauncherCategory = .all
    @Published var searchText = ""
    @Published var checkedStepIDs: Set<String> = []
    @Published var triggerFlashID: String?
    @Published var statusToast: String?

    private let defaultsKey = "launcher.triggerCounts"

    var filtered: [LauncherAction] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return actions.filter { action in
            guard category.matches(action) else { return false }
            guard !q.isEmpty else { return true }
            return action.name.lowercased().contains(q)
                || action.summary.lowercased().contains(q)
                || action.contextLabel.lowercased().contains(q)
                || action.protocolKind.label.lowercased().contains(q)
                || action.tags.contains(where: { $0.lowercased().contains(q) })
        }
    }

    var selected: LauncherAction? {
        guard let selectedID else { return filtered.first }
        return actions.first { $0.id == selectedID } ?? filtered.first
    }

    func start() {
        guard actions.isEmpty else { return }
        var seed = Self.seedActions()
        let counts = UserDefaults.standard.dictionary(forKey: defaultsKey) as? [String: Int] ?? [:]
        for i in seed.indices {
            if let n = counts[seed[i].id] {
                seed[i].triggerCount = n
            }
        }
        actions = seed
        selectedID = seed.first?.id
    }

    func select(_ action: LauncherAction) {
        selectedID = action.id
    }

    func selectOffset(_ delta: Int) {
        let list = filtered
        guard !list.isEmpty else { return }
        let idx = list.firstIndex(where: { $0.id == selectedID }) ?? 0
        let next = max(0, min(list.count - 1, idx + delta))
        selectedID = list[next].id
    }

    func resetChecks(for actionID: String) {
        checkedStepIDs = checkedStepIDs.filter { !$0.hasPrefix(actionID + "::") }
    }

    func toggleStep(_ actionID: String, stepID: String) {
        let key = actionID + "::" + stepID
        if checkedStepIDs.contains(key) {
            checkedStepIDs.remove(key)
        } else {
            checkedStepIDs.insert(key)
        }
    }

    func isStepChecked(_ actionID: String, stepID: String) -> Bool {
        checkedStepIDs.contains(actionID + "::" + stepID)
    }

    @discardableResult
    func triggerSelected() -> Bool {
        guard let action = selected else { return false }
        return trigger(action)
    }

    @discardableResult
    func trigger(_ action: LauncherAction) -> Bool {
        select(action)
        bumpCount(action.id)

        switch action.protocolKind {
        case .sopOnly:
            withToast("已打开步骤清单 · \(action.name)")
            return true
        case .shortcuts, .kmMacro:
            if let url = URL(string: action.invokeURI) {
                NSWorkspace.shared.open(url)
                flash(action.id, toast: "已调用 \(action.protocolKind.label)")
                return true
            }
            withToast("URI 无效")
            return false
        case .shell:
            runShell(action.invokeURI)
            flash(action.id, toast: "已派发 Shell")
            return true
        case .axWindow:
            activateWindow(matching: action.contextLabel)
            flash(action.id, toast: "已请求前置窗口")
            return true
        }
    }

    private func bumpCount(_ id: String) {
        guard let idx = actions.firstIndex(where: { $0.id == id }) else { return }
        actions[idx].triggerCount += 1
        actions[idx].lastRunAt = Date()
        var map = UserDefaults.standard.dictionary(forKey: defaultsKey) as? [String: Int] ?? [:]
        map[id] = actions[idx].triggerCount
        UserDefaults.standard.set(map, forKey: defaultsKey)
    }

    private func flash(_ id: String, toast: String) {
        triggerFlashID = id
        withToast(toast)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            if triggerFlashID == id { triggerFlashID = nil }
        }
    }

    private func withToast(_ text: String) {
        statusToast = text
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if statusToast == text { statusToast = nil }
        }
    }

    private func runShell(_ command: String) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/zsh")
        proc.arguments = ["-lc", command]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try? proc.run()
    }

    private func activateWindow(matching hint: String) {
        let apps = NSWorkspace.shared.runningApplications
        if let app = apps.first(where: {
            ($0.localizedName?.localizedCaseInsensitiveContains(hint) ?? false)
                || ($0.bundleIdentifier?.localizedCaseInsensitiveContains(hint) ?? false)
        }) {
            app.activate()
            return
        }
        // 退而求其次：按提示打开已安装 app
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: hint) {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    private static func seedActions() -> [LauncherAction] {
        let now = Date()
        return [
            LauncherAction(
                id: "combo-desk-morning",
                name: "晨间作战台连招",
                summary: "一键拉起驾驶舱 + TraceMemo + 终端分屏，进入上午交付节奏。",
                protocolKind: .kmMacro,
                shortcutBadge: "⌥ 1",
                contextLabel: "DesktopCockpit",
                triggerCount: 18,
                invokeURI: "kmtrigger://macro=Morning%20Cockpit",
                lastRunAt: now.addingTimeInterval(-3600 * 5),
                tags: ["连招", "晨间"],
                isCombo: true,
                steps: [
                    .init(id: "s1", title: "确认外接屏排列为「地图左 / IDE 右」", note: "勿颠倒主屏，避免 AX 置顶错位", command: nil),
                    .init(id: "s2", title: "触发 KM：Morning Cockpit", note: nil, command: nil),
                    .init(id: "s3", title: "核对 TraceMemo Local API 端口", note: "默认 6131，勿占用", command: "lsof -i :6131 | head"),
                    .init(id: "s4", title: "打开今日 neverfogetlog 追加条", note: "只记变更事实", command: nil)
                ]
            ),
            LauncherAction(
                id: "sh-git-status-lab",
                name: "扫描 lab 脏仓库",
                summary: "对 ~/至关重要的lab 下一级目录快速 git status，防遗忘未提交。",
                protocolKind: .shell,
                shortcutBadge: "⌥ 2",
                contextLabel: "至关重要的lab",
                triggerCount: 42,
                invokeURI: #"cd ~/至关重要的lab && for d in */; do [ -d "$d/.git" ] && echo "=== $d ===" && git -C "$d" status -sb; done"#,
                lastRunAt: now.addingTimeInterval(-86000),
                tags: ["SOP", "git"],
                isCombo: false,
                steps: [
                    .init(id: "s1", title: "确认当前终端代理已关闭（国内仓）", note: "避免 HTTPS 超时误判脏状态", command: "echo $https_proxy"),
                    .init(id: "s2", title: "执行扫描脚本", note: "输出仅看 status -sb", command: #"cd ~/至关重要的lab && for d in */; do [ -d "$d/.git" ] && echo "=== $d ===" && git -C "$d" status -sb; done"#),
                    .init(id: "s3", title: "有脏仓则记入今日备忘，不强制提交", note: nil, command: nil)
                ]
            ),
            LauncherAction(
                id: "sc-focus-mode",
                name: "专注模式 · 系统快捷指令",
                summary: "调用 macOS 快捷指令关闭通知并切深色，进入写作/代码专注。",
                protocolKind: .shortcuts,
                shortcutBadge: "⌥ 3",
                contextLabel: "Shortcuts",
                triggerCount: 11,
                invokeURI: "shortcuts://run-shortcut?name=Focus%20Cockpit",
                lastRunAt: now.addingTimeInterval(-7200),
                tags: ["外部"],
                isCombo: false,
                steps: [
                    .init(id: "s1", title: "确认快捷指令 App 已授权自动化", note: "首次需在系统设置放行", command: nil),
                    .init(id: "s2", title: "运行 Focus Cockpit", note: "名称需与快捷指令库完全一致", command: nil),
                    .init(id: "s3", title: "检查勿扰状态指示灯", note: nil, command: nil)
                ]
            ),
            LauncherAction(
                id: "ax-tracememo",
                name: "前置 TraceMemo 主窗",
                summary: "精确激活 TraceMemo，避免被 Electron 幽灵窗抢走焦点。",
                protocolKind: .axWindow,
                shortcutBadge: "⌥ 4",
                contextLabel: "TraceMemo",
                triggerCount: 67,
                invokeURI: "ax://bundle/com.tracememo.app",
                lastRunAt: now.addingTimeInterval(-1200),
                tags: ["窗口"],
                isCombo: false,
                steps: [
                    .init(id: "s1", title: "确认 TraceMemo 已启动", note: "未启动则先开 App", command: nil),
                    .init(id: "s2", title: "AX 前置主窗", note: "忽略「未命名」辅助窗", command: nil),
                    .init(id: "s3", title: "核对 Local API http://127.0.0.1:6131", note: nil, command: "curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:6131/api/v1 || true")
                ]
            ),
            LauncherAction(
                id: "sop-deploy-bt",
                name: "宝塔发布核对单",
                summary: "纯 SOP：上线前必过清单，不执行录制宏，只防遗忘。",
                protocolKind: .sopOnly,
                shortcutBadge: "⌥ 5",
                contextLabel: "BT Deploy",
                triggerCount: 9,
                invokeURI: "sop://bt-deploy-checklist",
                lastRunAt: now.addingTimeInterval(-172000),
                tags: ["SOP"],
                isCombo: false,
                steps: [
                    .init(id: "s1", title: "确认目标环境（prod / pre / test）", note: "禁止凭记忆切换", command: nil),
                    .init(id: "s2", title: "核对 neverfogetlog 域名/端口条目", note: "密钥不写明文", command: nil),
                    .init(id: "s3", title: "构建产物 hash 记入发布单", note: "UTF-8 无 BOM", command: "shasum -a 256 ./dist/* 2>/dev/null | head"),
                    .init(id: "s4", title: "回源健康检查", note: "先预发后生产", command: nil),
                    .init(id: "s5", title: "回写 neverfogetlog 变更一行", note: nil, command: nil)
                ]
            ),
            LauncherAction(
                id: "combo-ship-h5",
                name: "H5 落地页连招",
                summary: "打开海外落地页工程 + 预览端口 + 相关快捷指令截图流。",
                protocolKind: .kmMacro,
                shortcutBadge: "⌥ 6",
                contextLabel: "海外游戏落地页",
                triggerCount: 7,
                invokeURI: "kmtrigger://macro=H5%20Landing%20Ship",
                lastRunAt: nil,
                tags: ["连招", "H5"],
                isCombo: true,
                steps: [
                    .init(id: "s1", title: "切到「重要不可删除/海外游戏落地页」", note: nil, command: "open ~/重要不可删除/海外游戏落地页"),
                    .init(id: "s2", title: "触发 KM H5 Landing Ship", note: nil, command: nil),
                    .init(id: "s3", title: "浏览器只留预览页一窗", note: "关掉多余调试窗降低 AX 噪音", command: nil)
                ]
            ),
            LauncherAction(
                id: "sh-port-kill-5173",
                name: "释放 Vite 5173",
                summary: "查出并结束占用 5173 的进程，避免本地预览起不来。",
                protocolKind: .shell,
                shortcutBadge: "⌥ 7",
                contextLabel: "localhost:5173",
                triggerCount: 23,
                invokeURI: #"lsof -ti :5173 | xargs kill -9 2>/dev/null; echo done"#,
                lastRunAt: now.addingTimeInterval(-40000),
                tags: ["Shell"],
                isCombo: false,
                steps: [
                    .init(id: "s1", title: "确认不是在生产机执行", note: "仅本机开发", command: "hostname"),
                    .init(id: "s2", title: "列出占用", note: nil, command: "lsof -i :5173 || true"),
                    .init(id: "s3", title: "结束进程", note: "kill -9", command: #"lsof -ti :5173 | xargs kill -9 2>/dev/null; echo done"#)
                ]
            ),
            LauncherAction(
                id: "sc-screenshot-sop",
                name: "交付截图归档",
                summary: "快捷指令：截屏 → 命名 → 丢进今日交付文件夹。",
                protocolKind: .shortcuts,
                shortcutBadge: "⌥ 8",
                contextLabel: "Shortcuts",
                triggerCount: 15,
                invokeURI: "shortcuts://run-shortcut?name=Ship%20Screenshot",
                lastRunAt: now.addingTimeInterval(-900),
                tags: ["外部", "SOP"],
                isCombo: false,
                steps: [
                    .init(id: "s1", title: "框选交付界面，避开密钥", note: nil, command: nil),
                    .init(id: "s2", title: "运行 Ship Screenshot", note: nil, command: nil),
                    .init(id: "s3", title: "核对文件名含日期与环境", note: "例 2026-11-27-prod", command: nil)
                ]
            )
        ]
    }
}
