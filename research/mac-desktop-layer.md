# macOS 桌面层驾驶舱调研

日期：2026-11-27

## 1. 需求拆解

| 需求 | 技术含义 |
|------|----------|
| 常驻最下层 | 窗口 level 低于 `.normal`（普通 App），高于系统壁纸 |
| 比壁纸高一点 | 落在 desktop / desktopIcon 附近，或 `normal - 1` |
| 驾驶舱 | 自绘 UI（SwiftUI）或嵌入 WKWebView |
| 获取所有 App | Launch Services / 扫 Applications / NSWorkspace |

## 2. 窗口层级（核心）

macOS 窗口用整数 `level` 排序，越大越靠前。实测量级（约）：

| Level | 约值 | 含义 |
|-------|------|------|
| `.desktopWindow` | 极低（~INT_MIN+25） | 壁纸层 |
| `.desktopIconWindow` | 略高 | Finder 桌面图标 |
| `.normal - 1` | `-1` | 普通窗口之下的空隙层 |
| `.normal` | `0` | 普通 App |
| `.floating` | `3` | 浮动面板 |

### 常见落地写法

**A. 贴壁纸 / 图标之间（Plash、DeskLand 一类）**

```swift
window.styleMask = .borderless
window.level = .desktopIcon + 1   // 或 .desktop
window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
window.isOpaque = false
window.backgroundColor = .clear
window.hasShadow = false
window.isMovable = false
```

- 非交互时：`ignoresMouseEvents = true`（否则挡住桌面图标点击）
- 交互时：临时抬高 level 或关掉 ignore，用完再沉回去（Plash 的 browsing mode）

**B. 永远在普通 App 下面（Ghostmark 类「桌面水印」）**

```swift
window.level = NSWindow.Level(rawValue: NSWindow.Level.normal.rawValue - 1) // -1
```

- 更稳地压在所有普通窗口下；与系统桌面图标/通知中心的抢层问题更少
- 若目标是「点桌面才看见驾驶舱」，A 更像 Rainmeter/Übersicht；若目标是「开着窗口时仍隐约在最底」，B 更合适

**驾驶舱建议**：默认用 **A（desktopIcon+1）+ 可切换穿透**；需要「始终压在 App 下」时再试 B。

### 必配行为

- `canJoinAllSpaces`：多桌面都在
- `stationary`：Spaces 切换时不跟着飘
- `ignoresCycle`：Cmd+Tab / 窗口循环不选中它
- 每块屏幕一个窗口，用 `CGDirectDisplayID`（`NSScreen.deviceDescription["NSScreenNumber"]`）当 key，不要用 `NSScreen` 对象本身

## 3. 现有产品对照（站在谁的肩上）

| 产品 | 层 | 形态 | 对咱们的启示 |
|------|----|------|----------------|
| **Übersicht** | 桌面层 | JSX 小部件 + shell | 脚本化仪表；不是完整自有 App |
| **Plash** | 壁纸/桌面 | 整页网站当地纸 | `DesktopWindow` level 写法可抄 |
| **TileTop** | 桌面层 | 原生 AppKit，钉网页/文件夹 | 轻量原生 + 可交互 tile 最接近「驾驶舱」 |
| **DeskLand** | `desktopWindow+1` | WKWebView 主题页 | Web UI + 原生壳 |
| **Orbl** | 桌面仪表 | 成品 Swift 仪表盘 | 产品形态参考，非自建 |
| **系统 Widget** | 桌面部件 | WidgetKit | 刷新受限、不能当 App 启动器驾驶舱 |

## 4. 技术选型：谁最轻、最好用

| 方案 | 空闲内存量级 | 包体 | 桌面层 API | 推荐 |
|------|--------------|------|------------|------|
| **AppKit / SwiftUI 原生** | ~15–40 MB 级 | 很小 | 一等公民 | **首选** |
| Tauri (WKWebView) | ~70–160 MB（含 helper） | ~8–15 MB | 要写额外原生插件设 level | 仅当 UI 强依赖 Web |
| Electron | 常驻数百 MB | 很大 | 要原生扩展 | **不适合常驻底层** |
| Flutter | 中等 | 中等 | 同样要平台通道 | 不如原生 |
| Übersicht 上挂 widget | 依赖宿主 | — | 已有层 | 只适合脚本试验，不适合产品壳 |

基准参考（公开对比，Hello World 量级）：AppKit ~15 MB、SwiftUI ~18 MB、Tauri ~73 MB、Electron ~83 MB+。常驻驾驶舱应优先原生。

### 推荐架构

```
┌─────────────────────────────────────┐
│  Mac App (Swift)                    │
│  ├─ DesktopShell (AppKit NSWindow)  │  ← level / 穿透 / 多屏
│  ├─ CockpitView (SwiftUI)           │  ← 驾驶舱 UI
│  ├─ AppCatalog                      │  ← 枚举 / 搜索 / 启动
│  └─ (可选) WKWebView 面板           │  ← 复杂仪表再嵌
└─────────────────────────────────────┘
```

不做跨平台，除非后续明确要 Windows；Windows 桌面层是另一套（WorkerW/Progman），与 Mac 不共用。

## 5. 「获取桌面所有 App」

分清三种清单：

| 清单 | API / 做法 | 用途 |
|------|------------|------|
| **正在运行** | `NSWorkspace.shared.runningApplications` | Dock 式切换、状态灯 |
| **用户常用安装** | 扫 `/Applications`、`~/Applications`、`/System/Applications` | 启动器主体，够用且稳 |
| **Launch Services 全库** | 私有 `_LSCopyAllApplicationURLs` | 最全但私有，审核/升级有风险 |

实用策略（驾驶舱）：

1. 主列表：扫上述 Applications 目录（深度 1～2，只认 `.app`）
2. 图标/名：`NSWorkspace.shared.icon(forFile:)` + `FileManager.displayName`
3. 启动：`NSWorkspace.shared.openApplication(at:configuration:completionHandler:)`
4. 运行中标记：与 `runningApplications` 按 `bundleURL` / `bundleIdentifier` 对齐
5. 可选：Spotlight/`MDQuery` 做模糊搜；不要一上来依赖私有 LS API

权限注意：仅枚举/启动一般不需要特殊 TCC；若以后读其他 App 窗口内容才涉及 Accessibility / Screen Recording。

## 6. 交互与体验坑

1. **挡点击**：底层全屏窗默认会吃鼠标 → 默认穿透，热区或快捷键进入「驾驶舱模式」
2. **挡桌面图标**：level 夹在图标附近时尤其明显 → 穿透或避开图标区布局
3. **全屏 App / Stage Manager**：底层窗可能被盖住或行为怪异 → 需真机验证
4. **菜单栏缺口 / 刘海屏**：用 `NSScreen.visibleFrame` 布局，不要硬编码
5. **登录常驻**：Login Item / SMAppService（现代）或 LaunchAgent；App Store 分发有额外约束
6. **能耗**：常驻忌高刷动画；空闲应接近 0% CPU

## 7. MVP 范围建议

**做**

- [ ] 无边框桌面层窗口（单屏先）
- [ ] 穿透开关 + 快捷键唤出交互
- [ ] App 网格：扫 Applications + 图标 + 点击启动
- [ ] 简单状态条（时钟 / 电量可选）

**先不做**

- Electron / 跨平台
- 私有 API 全集 App 枚举
- 复杂 Web 仪表（需要时再嵌 WKWebView）
- Windows 同构

## 8. 下一步

1. 在本目录起 `macos/` 最小 Swift 工程：只验证 level + 穿透 + 列出 `/Applications`
2. 真机确认：相对壁纸、相对 Finder 图标、相对普通窗口的遮挡关系
3. 再扩驾驶舱 UI

## 9. 关键参考

- Plash `DesktopWindow.swift`（level / interactive 切换）
- DeskLand（`desktopWindow + 1` + WKWebView）
- TileTop（轻量原生桌面 tile）
- Apple：`NSWindow.Level`、`NSWorkspace`、`SMAppService`
