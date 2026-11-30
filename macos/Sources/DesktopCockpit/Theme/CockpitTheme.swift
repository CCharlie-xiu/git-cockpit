import SwiftUI

/// 语义化色彩 / 尺寸 Token（暗黑驾驶舱）
enum CockpitToken {
    // MARK: Surfaces
    static let canvas = Color(red: 11 / 255, green: 13 / 255, blue: 17 / 255) // #0B0D11
    static let surface = Color.white.opacity(0.06)
    static let surfaceRaised = Color(nsColor: NSColor(calibratedWhite: 0.12, alpha: 0.88))
    static let surfaceRail = Color(nsColor: NSColor(calibratedRed: 18 / 255, green: 20 / 255, blue: 26 / 255, alpha: 0.75))
    static let surfaceHover = Color.white.opacity(0.08)
    static let surfaceSelected = signal.opacity(0.16)

    // MARK: Borders（灰度/半透明模拟物理边界，禁止纯色实线）
    static let borderHairline = Color.white.opacity(0.08)
    static let borderSoft = Color.white.opacity(0.12)
    static let borderFocus = signal.opacity(0.45)
    static let borderLight = Color.black.opacity(0.08)

    // MARK: Text
    static let textPrimary = Color.white.opacity(0.92)
    static let textSecondary = Color.white.opacity(0.55)
    static let textTertiary = Color.white.opacity(0.40)
    static let textMuted = Color.white.opacity(0.32)

    // MARK: Signal
    static let signal = Color(red: 59 / 255, green: 130 / 255, blue: 242 / 255) // #3B82F6
    static let signalSoft = signal.opacity(0.22)
    /// 战术 HUD：冰青 / 石板蓝
    static let iceCyan = Color(red: 125 / 255, green: 211 / 255, blue: 252 / 255) // #7DD3FC
    static let iceCyanBright = Color(red: 165 / 255, green: 243 / 255, blue: 252 / 255) // #A5F3FC
    static let slateBlue = Color(red: 100 / 255, green: 116 / 255, blue: 139 / 255) // #64748B
    static let steel = Color(red: 186 / 255, green: 198 / 255, blue: 214 / 255) // #BAC6D6
    static let obsidian = Color(nsColor: NSColor(calibratedRed: 12 / 255, green: 14 / 255, blue: 18 / 255, alpha: 0.82))
    static let warning = Color.orange.opacity(0.92)
    static let danger = Color.red.opacity(0.85)

    // MARK: Skeleton
    static let skeletonBase = Color.white.opacity(0.06)
    static let skeletonHighlight = Color.white.opacity(0.14)

    // MARK: Shadow
    static let shadowCard = Color.black.opacity(0.28)
    static let shadowSoft = Color.black.opacity(0.18)
}

enum CockpitTheme {
    // 次级页（运行中 / 窗口 / 设置）与驾驶舱统一暗色底，避免硬切出白页
    static let contentBackground = CockpitToken.canvas
    static let contentBackgroundPure = Color(red: 18 / 255, green: 20 / 255, blue: 26 / 255) // #12141A 卡片面
    static let sidebarTint = Color.white.opacity(0.04)
    static let floatingRailFill = CockpitToken.obsidian
    static let floatingRailStroke = CockpitToken.iceCyan.opacity(0.35)
    static let floatingRailStrokeAlt = CockpitToken.slateBlue.opacity(0.55)
    static let floatingRailRadius: CGFloat = 12
    static let iceCyan = CockpitToken.iceCyan
    static let iceCyanBright = CockpitToken.iceCyanBright
    static let steelIcon = CockpitToken.steel
    static let hairline = CockpitToken.borderHairline
    static let hairlineDark = CockpitToken.borderHairline
    static let selectionFill = CockpitToken.iceCyan.opacity(0.14)
    static let selectionFillActive = CockpitToken.iceCyan.opacity(0.22)
    static let selectionFillOnDark = CockpitToken.surfaceSelected
    static let hoverFill = CockpitToken.surfaceHover
    static let hoverFillDark = CockpitToken.surfaceHover
    static let signalBlue = CockpitToken.iceCyan

    /// 圆角
    static let controlRadius: CGFloat = 7
    static let navItemRadius: CGFloat = 6
    static let cardRadius: CGFloat = 11
    static let windowCorner: CGFloat = 12
    static let floatingCardRadius: CGFloat = 12

    /// 字号
    static let bodySize: CGFloat = 13
    static let captionSize: CGFloat = 11
    static let titleSize: CGFloat = 22

    /// 等高组件
    static let chromeBarHeight: CGFloat = 44
    static let rowHeight: CGFloat = 54
    static let iconCircle: CGFloat = 18
    static let controlHeight: CGFloat = 28
    static let chipHeight: CGFloat = 22

    /// 黄金分割：左侧主列占内容可视宽 ≈ 0.382
    static let goldenMinor: CGFloat = 0.382
    static let goldenMajor: CGFloat = 0.618
    static let leftColumnWidth: CGFloat = 280
    /// 右上搜索 + 实时动态共用列宽（两者等宽）
    static let rightColumnWidth: CGFloat = 340
    /// 左侧 HUD 卡片（KPI / POI）统一间距
    static let hudCardGap: CGFloat = 10

    /// 工具栏 / 交通灯
    static let toolbarHeight: CGFloat = 48
    static let trafficLightInset: CGFloat = 72
    static let chromeTopInset: CGFloat = 10

    static let iconRailWidth: CGFloat = 60
    static let sidebarExpandedWidth: CGFloat = 220

    /// 动效：表达空间从属，而非装饰
    static let hoverDuration: Double = 0.12
    static let foldDuration: Double = 0.22
    static let revealDuration: Double = 0.28
    static let shimmerDuration: Double = 1.35

    /// 等宽数字字体（时间 1/0 同宽）
    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static func monoDigit(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight).monospacedDigit()
    }
}
