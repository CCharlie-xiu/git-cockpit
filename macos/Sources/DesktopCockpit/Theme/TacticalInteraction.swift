import AppKit
import SwiftUI

/// 按下缩放：0.97 / 0.08s easeOut
struct TacticalPressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

/// 悬停：边框/整体微亮 + pointingHand
private struct TacticalHoverCursorModifier: ViewModifier {
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .brightness(hovering ? 0.08 : 0)
            .animation(.easeOut(duration: 0.12), value: hovering)
            .onHover { hot in
                guard hovering != hot else { return }
                hovering = hot
                if hot {
                    NSCursor.pointingHand.push()
                } else {
                    NSCursor.pop()
                }
            }
    }
}

extension View {
    /// 悬停手型光标 + 0.12s 微亮
    func tacticalHoverCursor() -> some View {
        modifier(TacticalHoverCursorModifier())
    }

    /// 统一可点控件：Pressable + Hover Cursor
    func tacticalInteractive() -> some View {
        buttonStyle(TacticalPressableStyle())
            .tacticalHoverCursor()
    }
}
