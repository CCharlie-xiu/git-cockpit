import AppKit
import ApplicationServices
import Combine
import CoreGraphics
import Foundation
import UniformTypeIdentifiers

struct OpenWindowItem: Identifiable, Hashable {
    let id: CGWindowID
    let windowNumber: CGWindowID
    let ownerPID: pid_t
    let ownerName: String
    /// CG 层标题（需屏幕录制权限才稳定有值）
    let cgTitle: String
    /// Accessibility 补全的标题
    let axTitle: String
    let bounds: CGRect
    let layer: Int32
    let isOnScreen: Bool

    var title: String {
        let cg = cgTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cg.isEmpty { return cg }
        return axTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var displayTitle: String {
        let t = title
        if !t.isEmpty { return t }
        return ownerName.isEmpty ? "未命名窗口" : ownerName
    }

    var subtitle: String {
        let t = title
        if !t.isEmpty, t != ownerName {
            return ownerName
        }
        return ownerName
    }

    var hasRealTitle: Bool {
        !cgTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !axTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var appIcon: NSImage {
        if let app = NSRunningApplication(processIdentifier: ownerPID),
           let url = app.bundleURL {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSWorkspace.shared.icon(for: .application)
    }

    var sizeLabel: String {
        let w = Int(bounds.width.rounded())
        let h = Int(bounds.height.rounded())
        return "\(w)×\(h)"
    }
}

enum WindowFocusResult: Equatable {
    case raised
    case activatedAppOnly
    case needsAccessibility
    case failed(String)
}

@MainActor
final class WindowCatalog: ObservableObject {
    @Published private(set) var windows: [OpenWindowItem] = []
    @Published private(set) var isLoading = false
    @Published var searchText = ""
    @Published private(set) var isAccessibilityTrusted = AXIsProcessTrusted()
    @Published private(set) var canReadCGWindowNames = false
    @Published private(set) var isScreenCaptureTrusted = CGPreflightScreenCaptureAccess()
    @Published var lastFocusMessage: String?

    private var refreshTask: Task<Void, Never>?
    private let selfPID = ProcessInfo.processInfo.processIdentifier

    var filteredWindows: [OpenWindowItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return windows }
        return windows.filter {
            $0.displayTitle.lowercased().contains(q)
                || $0.ownerName.lowercased().contains(q)
                || $0.cgTitle.lowercased().contains(q)
                || $0.axTitle.lowercased().contains(q)
        }
    }

    var windowCount: Int { windows.count }

    /// 标题可读：屏幕录制（CG 名）或辅助功能（AX 名）任一即可
    var canResolveTitles: Bool {
        canReadCGWindowNames || isAccessibilityTrusted
    }

    func start() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            await self?.reload()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                await self?.reload(quiet: true)
                self?.refreshTrustFlags()
            }
        }
    }

    func stop() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    func reload(quiet: Bool = false) async {
        if !quiet { isLoading = true }
        defer { if !quiet { isLoading = false } }

        refreshTrustFlags()
        let enrichAX = isAccessibilityTrusted
        let pid = selfPID

        // CG / AX 枚举放到后台，避免切到「窗口」页时主线程卡顿
        let scanned = await Task.detached(priority: .utility) { () -> (items: [OpenWindowItem], sawNamed: Bool) in
            Self.scanWindows(selfPID: pid, enrichAX: enrichAX)
        }.value

        canReadCGWindowNames = scanned.sawNamed
        windows = scanned.items
    }

    nonisolated private static func scanWindows(selfPID: pid_t, enrichAX: Bool) -> (items: [OpenWindowItem], sawNamed: Bool) {
        let options = CGWindowListOption(arrayLiteral: .optionOnScreenOnly, .excludeDesktopElements)
        guard let info = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return ([], false)
        }

        var items: [OpenWindowItem] = []
        items.reserveCapacity(info.count)
        var sawNamedWindow = false

        for entry in info {
            guard
                let number = entry[kCGWindowNumber as String] as? CGWindowID,
                let pid = entry[kCGWindowOwnerPID as String] as? pid_t,
                let layer = entry[kCGWindowLayer as String] as? Int32
            else { continue }

            guard layer == 0 else { continue }
            if pid == selfPID { continue }

            let owner = (entry[kCGWindowOwnerName as String] as? String) ?? "未知应用"
            let cgTitle = (entry[kCGWindowName as String] as? String) ?? ""
            if !cgTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                sawNamedWindow = true
            }

            let alpha = (entry[kCGWindowAlpha as String] as? CGFloat) ?? 1
            guard alpha > 0.05 else { continue }

            let bounds = Self.rect(from: entry[kCGWindowBounds as String] as? [String: CGFloat])
            guard bounds.width >= 80, bounds.height >= 60 else { continue }

            let systemOwners: Set<String> = [
                "Window Server", "WindowManager", "Dock",
                "Control Center", "Notification Center", "Spotlight",
                "SystemUIServer", "loginwindow"
            ]
            if cgTitle.isEmpty && systemOwners.contains(owner) { continue }

            items.append(
                OpenWindowItem(
                    id: number,
                    windowNumber: number,
                    ownerPID: pid,
                    ownerName: owner,
                    cgTitle: cgTitle,
                    axTitle: "",
                    bounds: bounds,
                    layer: layer,
                    isOnScreen: true
                )
            )
        }

        if enrichAX {
            items = Self.enrichTitlesWithAccessibility(items)
        }
        return (items, sawNamedWindow)
    }

    @discardableResult
    func focus(_ item: OpenWindowItem) -> WindowFocusResult {
        refreshTrustFlags()

        guard let running = NSRunningApplication(processIdentifier: item.ownerPID) else {
            lastFocusMessage = "无法唤起：进程已退出"
            return .failed("进程已退出")
        }

        Self.activate(running)

        guard isAccessibilityTrusted else {
            lastFocusMessage = "已激活应用。授权「辅助功能」后可精确置顶到指定窗口。"
            return .needsAccessibility
        }

        if raiseAXWindow(matching: item) {
            lastFocusMessage = nil
            return .raised
        }

        lastFocusMessage = "已激活 \(item.ownerName)，未能精确匹配到该窗口"
        return .activatedAppOnly
    }

    func requestAccessibilityTrust() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        isAccessibilityTrusted = AXIsProcessTrustedWithOptions(opts)
        Task { await reload() }
    }

    func requestScreenCaptureTrust() {
        _ = CGRequestScreenCaptureAccess()
        isScreenCaptureTrusted = CGPreflightScreenCaptureAccess()
        Task { await reload() }
    }

    func openScreenRecordingSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Private

    private func refreshTrustFlags() {
        isAccessibilityTrusted = AXIsProcessTrusted()
        isScreenCaptureTrusted = CGPreflightScreenCaptureAccess()
    }

    private static func activate(_ running: NSRunningApplication) {
        // 不用 yieldActivation：部分系统上会连带把本 App 窗口序列拆掉，表现为「切窗后退出」
        _ = running.activate()
    }

    /// 用 AX 窗口标题补全空的 CG 名；按 PID + 尺寸匹配
    nonisolated private static func enrichTitlesWithAccessibility(_ items: [OpenWindowItem]) -> [OpenWindowItem] {
        let grouped = Dictionary(grouping: items, by: \.ownerPID)
        var axPools: [pid_t: [(title: String, size: CGSize)]] = [:]

        for pid in grouped.keys {
            let appEl = AXUIElementCreateApplication(pid)
            var windowsRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(appEl, kAXWindowsAttribute as CFString, &windowsRef) == .success,
                  let axWindows = windowsRef as? [AXUIElement]
            else { continue }

            var pool: [(title: String, size: CGSize)] = []
            for axWindow in axWindows {
                let title = axString(axWindow, kAXTitleAttribute as CFString)?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !title.isEmpty else { continue }
                let size = axFrame(axWindow)?.size ?? .zero
                pool.append((title, size))
            }
            axPools[pid] = pool
        }

        return items.map { item in
            let existing = item.cgTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            if !existing.isEmpty {
                return item
            }
            guard var pool = axPools[item.ownerPID], !pool.isEmpty else { return item }

            var bestIndex: Int?
            var bestScore = Int.min
            let target = item.bounds.size
            for (idx, candidate) in pool.enumerated() {
                var score = 0
                if candidate.size != .zero, target != .zero {
                    if abs(candidate.size.width - target.width) < 6,
                       abs(candidate.size.height - target.height) < 6 {
                        score += 50
                    } else if abs(candidate.size.width - target.width) < 40,
                              abs(candidate.size.height - target.height) < 40 {
                        score += 20
                    }
                }
                // 保底：按顺序消费标题
                score += max(0, 10 - idx)
                if score > bestScore {
                    bestScore = score
                    bestIndex = idx
                }
            }

            guard let bestIndex, bestScore >= 10 else { return item }
            let picked = pool.remove(at: bestIndex)
            axPools[item.ownerPID] = pool
            return OpenWindowItem(
                id: item.id,
                windowNumber: item.windowNumber,
                ownerPID: item.ownerPID,
                ownerName: item.ownerName,
                cgTitle: item.cgTitle,
                axTitle: picked.title,
                bounds: item.bounds,
                layer: item.layer,
                isOnScreen: item.isOnScreen
            )
        }
    }

    private func raiseAXWindow(matching item: OpenWindowItem) -> Bool {
        let appEl = AXUIElementCreateApplication(item.ownerPID)
        var windowsRef: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(
            appEl,
            kAXWindowsAttribute as CFString,
            &windowsRef
        )
        guard status == .success, let axWindows = windowsRef as? [AXUIElement], !axWindows.isEmpty else {
            return false
        }

        let targetTitle = item.title
        var best: AXUIElement?
        var bestScore = Int.min

        for axWindow in axWindows {
            var score = 0
            let axTitle = Self.axString(axWindow, kAXTitleAttribute as CFString)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

            if !targetTitle.isEmpty, axTitle == targetTitle {
                score += 100
            } else if !targetTitle.isEmpty, !axTitle.isEmpty,
                      axTitle.localizedCaseInsensitiveContains(targetTitle)
                        || targetTitle.localizedCaseInsensitiveContains(axTitle) {
                score += 40
            } else if targetTitle.isEmpty, axTitle.isEmpty {
                score += 10
            }

            if let axBounds = Self.axFrame(axWindow) {
                if abs(axBounds.width - item.bounds.width) < 6,
                   abs(axBounds.height - item.bounds.height) < 6 {
                    score += 35
                } else if abs(axBounds.width - item.bounds.width) < 40,
                          abs(axBounds.height - item.bounds.height) < 40 {
                    score += 15
                }
            }

            if score > bestScore {
                bestScore = score
                best = axWindow
            }
        }

        guard let window = best, bestScore >= 20 else { return false }

        AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
        AXUIElementSetAttributeValue(window, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        AXUIElementPerformAction(window, kAXRaiseAction as CFString)

        if let running = NSRunningApplication(processIdentifier: item.ownerPID) {
            Self.activate(running)
        }
        return true
    }

    nonisolated private static func rect(from dict: [String: CGFloat]?) -> CGRect {
        guard let dict else { return .zero }
        return CGRect(
            x: dict["X"] ?? 0,
            y: dict["Y"] ?? 0,
            width: dict["Width"] ?? 0,
            height: dict["Height"] ?? 0
        )
    }

    nonisolated private static func axString(_ el: AXUIElement, _ attr: CFString) -> String? {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, attr, &ref) == .success else { return nil }
        return ref as? String
    }

    nonisolated private static func axFrame(_ el: AXUIElement) -> CGRect? {
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(el, kAXSizeAttribute as CFString, &sizeRef) == .success
        else { return nil }

        var pos = CGPoint.zero
        var size = CGSize.zero
        guard let posVal = posRef, let sizeVal = sizeRef,
              CFGetTypeID(posVal) == AXValueGetTypeID(),
              CFGetTypeID(sizeVal) == AXValueGetTypeID()
        else { return nil }
        AXValueGetValue(posVal as! AXValue, .cgPoint, &pos)
        AXValueGetValue(sizeVal as! AXValue, .cgSize, &size)
        return CGRect(origin: pos, size: size)
    }
}
