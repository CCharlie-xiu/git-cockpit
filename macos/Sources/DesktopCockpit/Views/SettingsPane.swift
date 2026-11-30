import SwiftUI

struct SettingsPane: View {
    @ObservedObject var windowCatalog: WindowCatalog
    @ObservedObject var switcher: SwitcherController
    @AppStorage("desktopLayerEnabled") private var desktopLayerEnabled = false
    @AppStorage("clickThroughEnabled") private var clickThroughEnabled = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("设置")
                    .font(.system(size: CockpitTheme.titleSize, weight: .bold))
                    .foregroundStyle(CockpitToken.textPrimary)

                VStack(alignment: .leading, spacing: 0) {
                    SettingRow(
                        title: "桌面底层模式",
                        subtitle: "窗口置于壁纸之上、普通 App 之下（后续接入）",
                        isOn: $desktopLayerEnabled
                    )
                    Divider().overlay(CockpitTheme.hairline)
                    SettingRow(
                        title: "默认识穿",
                        subtitle: "底层模式下点击穿透到桌面与图标",
                        isOn: $clickThroughEnabled
                    )
                }
                .modifier(CardChrome())

                VStack(alignment: .leading, spacing: 0) {
                    PermissionStatusRow(
                        title: "辅助功能",
                        ok: windowCatalog.isAccessibilityTrusted,
                        detailOK: "已授权：可读 AX 标题 + 精确置顶窗口",
                        detailBad: "未授权：无法精确切窗，标题可能不全",
                        primaryTitle: "授权",
                        primaryAction: { windowCatalog.requestAccessibilityTrust() },
                        secondaryTitle: "系统设置",
                        secondaryAction: { windowCatalog.openAccessibilitySettings() }
                    )
                    Divider().overlay(CockpitTheme.hairline)
                    PermissionStatusRow(
                        title: "屏幕录制",
                        ok: windowCatalog.isScreenCaptureTrusted || windowCatalog.canReadCGWindowNames,
                        detailOK: "已授权：可读取系统窗口名（项目名 / 网页标题）",
                        detailBad: "未授权：kCGWindowName 常为空，卡片会显示「未命名」",
                        primaryTitle: "授权",
                        primaryAction: { windowCatalog.requestScreenCaptureTrust() },
                        secondaryTitle: "系统设置",
                        secondaryAction: { windowCatalog.openScreenRecordingSettings() }
                    )
                }
                .modifier(CardChrome())

                VStack(alignment: .leading, spacing: 10) {
                    Text("窗口调度快捷键")
                        .font(.system(size: CockpitTheme.bodySize, weight: .semibold))
                        .foregroundStyle(CockpitToken.textPrimary)
                    VStack(alignment: .leading, spacing: 6) {
                        shortcutRow("⌥Space", "唤起窗口调度台并聚焦搜索")
                        shortcutRow("↑ / ↓", "在结果中移动选中项")
                        shortcutRow("↩", "切换到选中窗口")
                        shortcutRow("⌘1 … ⌘9", "直达当前列表前 9 个窗口")
                    }
                    HStack(spacing: 8) {
                        Circle()
                            .fill(switcher.isArmed
                                  ? Color(red: 52 / 255, green: 211 / 255, blue: 153 / 255)
                                  : Color.orange.opacity(0.9))
                            .frame(width: 8, height: 8)
                        Text(switcher.isArmed ? "全局热键已注册" : "热键未注册")
                            .font(.system(size: CockpitTheme.captionSize))
                            .foregroundStyle(CockpitToken.textSecondary)
                    }
                    .padding(.top, 4)
                }
                .padding(14)
                .modifier(CardChrome())

                VStack(alignment: .leading, spacing: 6) {
                    Text("调试说明")
                        .font(.system(size: CockpitTheme.bodySize, weight: .semibold))
                        .foregroundStyle(CockpitToken.textPrimary)
                    Text("本 App 为 adhoc 签名。每次 `./run.sh` 重建后，系统可能仍保留「旧 git驾驶舱」的辅助功能开关；当前进程对不上就会显示未授权。处理：系统设置 → 辅助功能 → 用 − 删掉旧条目 → App 内点授权 → 打开新开关 → 完全退出再打开。")
                        .font(.system(size: CockpitTheme.captionSize))
                        .foregroundStyle(CockpitToken.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(Bundle.main.bundlePath)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(CockpitToken.textTertiary)
                        .textSelection(.enabled)
                }
                .padding(14)
                .modifier(CardChrome())
            }
            .padding(20)
            .frame(maxWidth: 560, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(CockpitTheme.contentBackground)
    }

    private func shortcutRow(_ key: String, _ desc: String) -> some View {
        HStack {
            Text(key)
                .font(.system(size: CockpitTheme.captionSize, weight: .semibold).monospacedDigit())
                .foregroundStyle(CockpitToken.iceCyan)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color.black.opacity(0.35))
                )
            Text(desc)
                .font(.system(size: CockpitTheme.captionSize))
                .foregroundStyle(CockpitToken.textSecondary)
            Spacer(minLength: 0)
        }
    }
}

private struct SettingRow: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: CockpitTheme.bodySize, weight: .medium))
                    .foregroundStyle(CockpitToken.textPrimary)
                Text(subtitle)
                    .font(.system(size: CockpitTheme.captionSize))
                    .foregroundStyle(CockpitToken.textSecondary)
            }
            .padding(.vertical, 10)
        }
        .toggleStyle(.switch)
        .tint(CockpitToken.iceCyan)
        .padding(.horizontal, 14)
    }
}

private struct PermissionStatusRow: View {
    let title: String
    let ok: Bool
    let detailOK: String
    let detailBad: String
    let primaryTitle: String
    let primaryAction: () -> Void
    let secondaryTitle: String
    let secondaryAction: () -> Void

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: CockpitTheme.bodySize, weight: .medium))
                    .foregroundStyle(CockpitToken.textPrimary)
                Text(ok ? detailOK : detailBad)
                    .font(.system(size: CockpitTheme.captionSize))
                    .foregroundStyle(CockpitToken.textSecondary)
            }
            Spacer(minLength: 8)
            if ok {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color(red: 52 / 255, green: 211 / 255, blue: 153 / 255))
            } else {
                Button(secondaryTitle, action: secondaryAction)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(CockpitToken.iceCyan)
                Button(primaryTitle, action: primaryAction)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .tint(CockpitToken.iceCyan)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}

private struct CardChrome: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: CockpitTheme.cardRadius, style: .continuous)
                    .fill(CockpitTheme.contentBackgroundPure)
                    .shadow(color: .black.opacity(0.28), radius: 10, x: 0, y: 3)
            )
            .overlay(
                RoundedRectangle(cornerRadius: CockpitTheme.cardRadius, style: .continuous)
                    .strokeBorder(CockpitTheme.hairline, lineWidth: 1)
            )
    }
}
