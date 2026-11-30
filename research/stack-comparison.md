# 技术栈对比（mac 常驻驾驶舱）

| 维度 | 原生 Swift | Tauri | Electron |
|------|------------|-------|----------|
| 常驻内存 | 最优 | 中（多 WebKit 进程） | 差 |
| 设桌面 level | 直接 AppKit | 需原生插件 | 需原生扩展 |
| 枚举/启动 App | NSWorkspace 原生 | 同左（插件） | 同左（插件） |
| UI 灵活度 | SwiftUI 足够；复杂仪表可嵌 WKWebView | Web 最熟 | Web 最熟 |
| 分发 | .app / 公证 | .app | .app 更大 |
| 结论 | **选这个** | 仅 Web UI 强依赖时 | 排除 |

一句话：常驻 + 压层是系统窗口能力，不是 Web 能力；壳必须是原生，UI 能原生就原生。
