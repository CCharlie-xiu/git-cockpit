import AppKit
import Combine
import Foundation

extension Notification.Name {
    static let cockpitSummonSwitcher = Notification.Name("cockpitSummonSwitcher")
    static let cockpitFocusWindowSearch = Notification.Name("cockpitFocusWindowSearch")
}

/// Power Switcher：热键唤起、选中态、键盘直达
@MainActor
final class SwitcherController: ObservableObject {
    @Published var selectedIndex: Int = 0
    @Published private(set) var isArmed = false

    weak var windowCatalog: WindowCatalog?

    func bind(windowCatalog: WindowCatalog) {
        self.windowCatalog = windowCatalog
    }

    func installHotKey() {
        HotKeyCenter.shared.registerOptionSpace { [weak self] in
            Task { @MainActor in
                self?.summon()
            }
        }
        isArmed = true
    }

    func summon() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { $0.isVisible }) ?? NSApp.windows.first {
            window.makeKeyAndOrderFront(nil)
        }
        windowCatalog?.searchText = ""
        selectedIndex = 0
        Task { @MainActor in
            await windowCatalog?.reload()
            selectedIndex = 0
            NotificationCenter.default.post(name: .cockpitSummonSwitcher, object: nil)
            NotificationCenter.default.post(name: .cockpitFocusWindowSearch, object: nil)
        }
    }

    func clampSelection(to count: Int) {
        guard count > 0 else {
            selectedIndex = 0
            return
        }
        selectedIndex = min(max(0, selectedIndex), count - 1)
    }

    func moveSelection(delta: Int, count: Int) {
        guard count > 0 else { return }
        selectedIndex = (selectedIndex + delta + count) % count
    }

    @discardableResult
    func activateSelected() -> Bool {
        guard let catalog = windowCatalog else { return false }
        let list = catalog.filteredWindows
        clampSelection(to: list.count)
        guard list.indices.contains(selectedIndex) else { return false }
        _ = catalog.focus(list[selectedIndex])
        return true
    }

    @discardableResult
    func activateSlot(_ oneBased: Int) -> Bool {
        guard let catalog = windowCatalog else { return false }
        let list = catalog.filteredWindows
        let idx = oneBased - 1
        guard list.indices.contains(idx) else { return false }
        selectedIndex = idx
        _ = catalog.focus(list[idx])
        return true
    }
}
