import AppKit
import SwiftUI

/// 在窗口调度页生效：不抢 TextField 焦点，用 local monitor 吃 ⌘1–9 / 方向键
final class LocalKeyMonitor {
    private var monitor: Any?

    func start(handler: @escaping (NSEvent) -> NSEvent?) {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: handler)
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }

    deinit {
        stop()
    }
}

struct SwitcherKeyboardHook: ViewModifier {
    @ObservedObject var switcher: SwitcherController
    @ObservedObject var catalog: WindowCatalog
    @State private var monitor = LocalKeyMonitor()

    func body(content: Content) -> some View {
        content
            .onAppear {
                monitor.start { event in
                    Self.handle(event, switcher: switcher, catalog: catalog)
                }
            }
            .onDisappear {
                monitor.stop()
            }
    }

    private static func handle(
        _ event: NSEvent,
        switcher: SwitcherController,
        catalog: WindowCatalog
    ) -> NSEvent? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let chars = event.charactersIgnoringModifiers ?? ""

        // ⌘1–9 直达（吞掉，避免系统蜂鸣）
        if flags.contains(.command),
           !flags.contains(.shift),
           !flags.contains(.option),
           !flags.contains(.control),
           let ch = chars.first,
           let n = Int(String(ch)),
           (1...9).contains(n) {
            _ = switcher.activateSlot(n)
            return nil
        }

        // 纯方向键 / Esc：调度选中（有修饰键时放行）
        if flags.isEmpty || flags == [.numericPad] {
            switch event.keyCode {
            case 125: // down
                switcher.moveSelection(delta: 1, count: catalog.filteredWindows.count)
                return nil
            case 126: // up
                switcher.moveSelection(delta: -1, count: catalog.filteredWindows.count)
                return nil
            case 53: // escape
                catalog.searchText = ""
                switcher.selectedIndex = 0
                return nil
            default:
                break
            }
        }

        // 回车：若搜索框为空或已有选中，切换窗口；有输入时也切换当前选中（Power Launcher 语义）
        if event.keyCode == 36 || event.keyCode == 76 {
            if switcher.activateSelected() {
                return nil
            }
        }

        return event
    }
}

extension View {
    func switcherKeyboardHook(switcher: SwitcherController, catalog: WindowCatalog) -> some View {
        modifier(SwitcherKeyboardHook(switcher: switcher, catalog: catalog))
    }
}
