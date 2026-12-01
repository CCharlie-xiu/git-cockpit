2026-12-01 | change | docs 设计体系：语义色 Token、tabular-nums、hero 高精度骨架+shimmer、φ 分栏+等高垂直居中、下载渐进展开+行内复制反馈、半透明边框；缓存戳 ?v=20261201g
2026-12-01 | change | docs 能力区转场：blur/scale 仅作用左侧截图，右侧文案独立 stagger；缓存戳 ?v=20261201f
2026-12-01 | change | docs 能力区动效：Tab 弹簧胶囊、分栏 blur-fade 错峰、文案 stagger、地图脉冲/飞线/抽屉入场、截图 1–2° 视差、链接下划线；缓存戳 ?v=20261201e
2026-12-01 | change | docs 截图框去 16/10+contain 黑边，按图片自然宽高比；缓存戳 ?v=20261201d
2026-12-01 | change | docs 真机截图替换 CSS 示意：hero/mission-map/launcher/windows/settings（COCKPIT_DEMO 脱敏）；缓存戳 ?v=20261201c；截图 object-fit:contain
2026-12-01 | change | Pages 切换到 VendBase 版式：site-v2 → docs（旧深色版删除，见 git 历史）；缓存戳 styles.css/app.js?v=20261201b；下载包去重为 docs/download 一份
2026-11-30 | change | 新增 site-v2/ 产品页（VendBase 版式 + 本产品内容）：浅色版式/深色产品界面、薄荷氛围光+颗粒、22px 卡片；首屏改为 CSS 重建的驾驶舱窗口示意（侧栏+KPI+POI+风场地信标+实时动态），不再使用含国界标注的底图截图（合规）；四标签能力区、⌘K 指令区、下载区+权限表、四组功能清单、深浅色切换；docs/ 旧版保持不变
2026-11-30 | change | Pages 视觉重构：设计变量体系（深炭表层/单一冷蓝强调/发丝描边/自定义缓动）；首屏列宽与字阶重排 + 光晕去 blur；能力区 Tab 改为 2x2 磁贴+右侧面板（修 grid 隐式列错位）、要点改单列；卡片指针柔光、滚动入场 stagger、移动端抽屉导航、代码块小屏折行、hero/mission-map 转 WebP（454KB→67KB）+ icon-32/180；a11y：skip link、tab roving、reduced-motion
2026-11-30 | change | Pages 重构：media-frame 16/10 contain；hero/mission-map 拆图；防闪白；炭灰质感；kbd/安装提示/页脚
2026-11-30 | change | Pages 样式修复：CSS/JS 缓存戳 ?v=20261130c；.nojekyll；中文标题去掉 11ch；按钮强制白底
2026-11-30 | change | Pages 参照 dovetail.com/enterprise 重设计：纯黑左对齐 Hero、白底主按钮、左功能列表+右大图
2026-11-30 | change | Pages 整页重设计：居中品牌 Hero + 全宽真机截图主角；Schibsted Grotesk / Source Serif；去霓虹侧栏模板
2026-11-30 | change | Pages Hero 换真机截图 docs/assets/shot-map-real.png（demo 脱敏 + 风场可见）
2026-11-30 | change | 风场：setSuspended 恢复时清除 canvas 内联 opacity=0（此前切页后粒子不可见）
2026-11-30 | change | Pages 产品页去霓虹/整屏空白：炭灰质感 + Tab 真机感 UI 示意 + Gatekeeper 提示/页脚 Releases·Issues
2026-11-30 | change | 发布包 dist/git驾驶舱-0.2.0-20261130.zip（+ latest）；version 0.2.0 build 20261130；package.sh
2026-11-30 | change | AppIcon 换 3D 哑光 yoke+git branch 雕塑风；AppIcon-1024.png → icns
2026-11-30 | change | 软件名改为「git驾驶舱」；CFBundleDisplayName/Name；包路径=.build/git驾驶舱.app
2026-11-30 | change | AppIcon 原创：Matter同手法（黑底弱字纹+白光节点），造型为地图信标座标；AppIcon-1024.png → icns
2026-11-30 | change | 扫仓支持嵌套.git(深1–2)；点选基地按需 git log；缓存 version=2；抽屉空态区分无仓/无提交
2026-11-29 | change | 运行中/窗口/设置改暗色HUD；切页保活地图WebView+挂起风场；窗口枚举后台化；去yieldActivation防退出；AppIcon.icns打包
2026-11-29 | config | App 包路径=.build/git驾驶舱.app（旧 DesktopCockpit.app 已弃用）；CFBundleIconFile=AppIcon；DisplayName=git驾驶舱
2026-11-29 | change | 扫仓并发8：status --porcelain=v1 -b → isDirty/ahead/behind；KPI待处理；POI筛选；信标色+triggerFlightPulse
2026-11-29 | change | 远程打开：通用 git@host:path / ssh:// → https://host/path（兼容 Codeup/GitLab）；抽屉增 Cursor/终端 open -a
2026-11-27 | change | 控制栏移除「自然事件」；风场默认开启
2026-11-27 | change | 风场重构：可视域动态12×12网格（pad9°，moveend/zoomend防抖400ms）；经纬度trail+clearRect；纯白半透明流线
2026-11-27 | config | Open-Meteo URL=https://api.open-meteo.com/v1/forecast?current=wind_speed_10m,wind_direction_10m&wind_speed_unit=ms（免 Key）
2026-11-27 | change | 地图 EONET 态势层：NASA v3 GeoJSON（status=open&limit=100）；开关「自然事件」；⌥强制刷新；独立于 POI 聚合
2026-11-27 | config | EONET URL=https://eonet.gsfc.nasa.gov/api/v3/events/geojson?status=open&limit=100（免 Key，首次开启缓存）
2026-11-27 | change | 启动器页 LauncherPane：Dark HUD 双区（磁贴矩阵+SOP 抽屉）；协议 Shortcuts/KM/Shell/AX/SOP；⌘K/方向键/Enter
2026-11-27 | change | 地图混合层：GeoJSON circle/symbol + 单选中 pulse Marker；flyTo duration800；HUD Equatable 防重绘；禁双 flyTo

2026-11-27 | change | 地图改 GeoJSON 撒点去 DOM 脉冲；飞线默认关且限 12；资料库磁盘缓存 6h（project-catalog-cache.json）；禁双 start
2026-11-27 | config | 资料库 56 点人工地名/坐标写入 seedGeo + ~/Library/Application Support/DesktopCockpit/project-geo.json
2026-11-27 | change | MapLibre：GCJ-02→WGS-84 纠偏；flyTo/padding 视觉中心；去白底控件；3D建筑石板蓝；POI 卡片 fit-content；git %ct 相对时间
2026-11-27 | config | 资料库扫描根：~/至关重要 + ~/至关重要的lab + ~/重要不可删除（一级文件夹全收录）

2026-11-30 | prod-url | GitHub Pages 产品站：https://ccharlie-xiu.github.io/git-cockpit/（docs/）
2026-11-30 | change | docs/ 产品落地页 + 脱敏假截图 assets/shot-*.jpg；下载包 docs/download/git-cockpit-latest.zip
