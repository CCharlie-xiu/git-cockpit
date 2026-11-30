# git驾驶舱

常驻桌面层「git驾驶舱」调研与原型目录。目标平台：**macOS（优先）**。

- 产品页：[https://ccharlie-xiu.github.io/git-cockpit/](https://ccharlie-xiu.github.io/git-cockpit/)
- 下载：`docs/download/git-cockpit-latest.zip`（或产品页「下载 macOS 版」）

## 目标能力

1. 常驻桌面：开机/登录后可驻留
2. 窗口层级：比壁纸高一点，比所有普通 App 窗口低（最下层可视层）
3. 驾驶舱 UI：仪表盘式面板（可交互或可切穿透）
4. 枚举本机 App：列出已安装 / 可启动应用，并支持打开

## 结论（先读）

**可以做。** macOS 官方没有「Desktop Widget App」专用公开产品 API，但用 AppKit `NSWindow.level` + 无边框窗口，社区已有成熟做法（Plash / TileTop / DeskLand / Übersicht 同层）。

**最轻量好用推荐：原生 Swift + AppKit（壳）+ SwiftUI（面板）**。常驻场景下内存和进程数远优于 Electron / Tauri。

详见 `research/mac-desktop-layer.md`。

## 运行（macOS UI 原型）

```bash
cd desktop-cockpit/macos
./run.sh
```

或：

```bash
cd desktop-cockpit/macos && ./run.sh
# 产物：.build/git驾驶舱.app
```

首版：Unified Titlebar + Sidebar Vibrancy + 应用扫描/启动。桌面底层 level 开关在「设置」中预留，下一阶段接入。

侧栏「窗口调度」：
- 标题：屏幕录制解锁 kCGWindowName；辅助功能用 AX 补全标题 + 精确置顶
- ⌥Space 全局唤起并聚焦搜索；↑↓ 选择；↩ 切换；⌘1–9 直达前 9 个

驾驶舱「作战地图」：
- 引擎：MapLibre GL JS（免 Key；Carto Positron / Dark Matter）
- Icon Rail + 全出血底图 + 高对比悬浮 HUD；呼吸光环 POI + flyTo
- 图层：浅色/暗色底图、3D 建筑白模、飞线、重置视角
- 扫描 `~/至关重要的lab`、`~/至关重要`；坐标缓存 `~/Library/Application Support/DesktopCockpit/project-geo.json`
