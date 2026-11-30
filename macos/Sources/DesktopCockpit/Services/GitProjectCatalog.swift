import AppKit
import Combine
import CoreLocation
import Foundation

struct GitCommit: Identifiable, Hashable, Codable {
    let id: String
    let hash: String
    let date: Date
    let author: String
    let subject: String
    let projectName: String
    let projectPath: String

    var relativeTime: String {
        Self.formatRelative(date)
    }

    /// 正确处理秒级 Unix / Date，避免解析失败落到 distantPast 显示「2,025年前」
    static func formatRelative(_ date: Date, now: Date = Date()) -> String {
        let interval = now.timeIntervalSince(date)
        // 明显非法（未来过远或早于 2001）直接回退
        if date.timeIntervalSince1970 < 1_000_000_000 || interval < -3600 {
            return "—"
        }

        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            let tf = DateFormatter()
            tf.locale = Locale(identifier: "zh_CN")
            tf.dateFormat = "今天 HH:mm"
            return tf.string(from: date)
        }
        if calendar.isDateInYesterday(date) {
            let tf = DateFormatter()
            tf.locale = Locale(identifier: "zh_CN")
            tf.dateFormat = "昨天 HH:mm"
            return tf.string(from: date)
        }

        let seconds = Int(interval)
        if seconds < 60 { return "刚刚" }
        if seconds < 3600 { return "\(seconds / 60)分钟前" }
        if seconds < 86_400 { return "\(seconds / 3600)小时前" }
        if seconds < 86_400 * 7 { return "\(seconds / 86_400)天前" }

        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        if calendar.component(.year, from: date) == calendar.component(.year, from: now) {
            df.dateFormat = "M月d日 HH:mm"
        } else {
            df.dateFormat = "yyyy年M月d日"
        }
        return df.string(from: date)
    }
}

struct GitProject: Identifiable, Hashable, Codable {
    let id: String
    var name: String
    var path: String
    /// 实际执行 git 的工作树（一级目录或其下嵌套仓）
    var gitRootPath: String?
    var remoteURL: String?
    var branch: String
    var latitude: Double
    var longitude: Double
    var placeLabel: String
    var lastCommit: GitCommit?
    var recentCommits: [GitCommit]
    /// 兼容旧展示：`ahead 2, behind 1`；结构化数字见 aheadCount / behindCount
    var aheadBehind: String?
    var isDirty: Bool
    var aheadCount: Int
    var behindCount: Int

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// 待处理：有未提交改动或领先远端
    var isPending: Bool { isDirty || aheadCount > 0 }

    var hasGit: Bool { gitRootPath != nil }

    /// 嵌套仓相对一级目录的短名（同层则 nil）
    var nestedRepoLabel: String? {
        guard let gitRootPath, gitRootPath != path else { return nil }
        if gitRootPath.hasPrefix(path + "/") {
            return String(gitRootPath.dropFirst(path.count + 1))
        }
        return URL(fileURLWithPath: gitRootPath).lastPathComponent
    }

    enum CodingKeys: String, CodingKey {
        case id, name, path, gitRootPath, remoteURL, branch
        case latitude, longitude, placeLabel
        case lastCommit, recentCommits, aheadBehind
        case isDirty, aheadCount, behindCount
    }

    init(
        id: String,
        name: String,
        path: String,
        gitRootPath: String? = nil,
        remoteURL: String?,
        branch: String,
        latitude: Double,
        longitude: Double,
        placeLabel: String,
        lastCommit: GitCommit?,
        recentCommits: [GitCommit],
        aheadBehind: String? = nil,
        isDirty: Bool = false,
        aheadCount: Int = 0,
        behindCount: Int = 0
    ) {
        self.id = id
        self.name = name
        self.path = path
        self.gitRootPath = gitRootPath
        self.remoteURL = remoteURL
        self.branch = branch
        self.latitude = latitude
        self.longitude = longitude
        self.placeLabel = placeLabel
        self.lastCommit = lastCommit
        self.recentCommits = recentCommits
        self.aheadBehind = aheadBehind
        self.isDirty = isDirty
        self.aheadCount = aheadCount
        self.behindCount = behindCount
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        path = try c.decode(String.self, forKey: .path)
        gitRootPath = try c.decodeIfPresent(String.self, forKey: .gitRootPath)
        remoteURL = try c.decodeIfPresent(String.self, forKey: .remoteURL)
        branch = try c.decode(String.self, forKey: .branch)
        latitude = try c.decode(Double.self, forKey: .latitude)
        longitude = try c.decode(Double.self, forKey: .longitude)
        placeLabel = try c.decode(String.self, forKey: .placeLabel)
        lastCommit = try c.decodeIfPresent(GitCommit.self, forKey: .lastCommit)
        recentCommits = try c.decodeIfPresent([GitCommit].self, forKey: .recentCommits) ?? []
        aheadBehind = try c.decodeIfPresent(String.self, forKey: .aheadBehind)
        isDirty = try c.decodeIfPresent(Bool.self, forKey: .isDirty) ?? false
        aheadCount = try c.decodeIfPresent(Int.self, forKey: .aheadCount) ?? 0
        behindCount = try c.decodeIfPresent(Int.self, forKey: .behindCount) ?? 0
        // 旧缓存：有提交/分支但没记 gitRootPath 时，回退为一级 path
        if gitRootPath == nil, lastCommit != nil || (branch != "—" && !branch.isEmpty) {
            gitRootPath = path
        }
    }

    var displayRemote: String {
        guard let remoteURL, !remoteURL.isEmpty else { return "无远程" }
        return Self.shortRemoteName(from: remoteURL)
    }

    /// 可复制 / 浏览器打开的完整远程 URL（通用 ssh → https）
    var copyableRemoteURL: String? {
        guard let remoteURL, !remoteURL.isEmpty else { return nil }
        return Self.browserRemoteURL(from: remoteURL)
    }

    /// 三棵根目录短标：核心 / LAB / 永存
    var rootShortLabel: String {
        let home = NSHomeDirectory()
        let relative = path.hasPrefix(home + "/")
            ? String(path.dropFirst(home.count + 1))
            : path
        if relative == "至关重要的lab" || relative.hasPrefix("至关重要的lab/") {
            return "LAB"
        }
        if relative == "重要不可删除" || relative.hasPrefix("重要不可删除/") {
            return "永存"
        }
        if relative == "至关重要" || relative.hasPrefix("至关重要/") {
            return "核心"
        }
        return "—"
    }

    /// 通用规则：`git@host:path.git` / `ssh://git@host/path` → `https://host/path`；https 直通
    static func browserRemoteURL(from remote: String) -> String? {
        var s = remote.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }

        if s.hasPrefix("git@"), !s.contains("://"),
           let colon = s.firstIndex(of: ":") {
            let host = String(s[s.index(s.startIndex, offsetBy: 4)..<colon])
            var pathPart = String(s[s.index(after: colon)...])
            if pathPart.hasSuffix(".git") { pathPart = String(pathPart.dropLast(4)) }
            guard !host.isEmpty, !pathPart.isEmpty else { return nil }
            return "https://\(host)/\(pathPart)"
        }

        if s.hasPrefix("ssh://") {
            var rest = String(s.dropFirst("ssh://".count))
            if rest.hasPrefix("git@") {
                rest = String(rest.dropFirst(4))
            } else if let at = rest.firstIndex(of: "@") {
                rest = String(rest[rest.index(after: at)...])
            }
            if rest.hasSuffix(".git") { rest = String(rest.dropLast(4)) }
            guard !rest.isEmpty else { return nil }
            return "https://\(rest)"
        }

        if s.hasPrefix("http://") || s.hasPrefix("https://") {
            if s.hasSuffix(".git") { s = String(s.dropLast(4)) }
            return s
        }

        if s.hasSuffix(".git") { s = String(s.dropLast(4)) }
        return s
    }

    static func shortRemoteName(from remote: String) -> String {
        guard let https = browserRemoteURL(from: remote) else { return "无远程" }
        var s = https
        if let scheme = s.range(of: "://") {
            s = String(s[scheme.upperBound...])
            if let slash = s.firstIndex(of: "/") {
                s = String(s[s.index(after: slash)...])
            }
        }
        let parts = s.split(separator: "/").map(String.init)
        if parts.count >= 2 {
            return parts.suffix(2).joined(separator: "/")
        }
        return s.isEmpty ? "无远程" : s
    }
}

struct GeoSeed: Codable, Hashable {
    var path: String
    var placeLabel: String
    var latitude: Double
    var longitude: Double
}

private struct CatalogDiskCache: Codable {
    /// v2：支持嵌套 gitRootPath；旧缓存无 version 视为 1 并丢弃重扫
    var version: Int
    var savedAt: Date
    var projects: [GitProject]

    enum CodingKeys: String, CodingKey { case version, savedAt, projects }

    init(version: Int, savedAt: Date, projects: [GitProject]) {
        self.version = version
        self.savedAt = savedAt
        self.projects = projects
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        savedAt = try c.decode(Date.self, forKey: .savedAt)
        projects = try c.decode([GitProject].self, forKey: .projects)
    }
}

enum POIListFilter: String, CaseIterable, Identifiable {
    case all
    case pending
    case core
    case lab
    case persistent

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部"
        case .pending: return "待处理"
        case .core: return "核心"
        case .lab: return "LAB"
        case .persistent: return "永存"
        }
    }
}

@MainActor
final class GitProjectCatalog: ObservableObject {
    @Published private(set) var projects: [GitProject] = []
    @Published private(set) var activityFeed: [GitCommit] = []
    @Published private(set) var isLoading = false
    /// 详情抽屉正在按需拉取该项目的 git log
    @Published private(set) var detailGitLoadingID: String?
    @Published var selectedID: String?
    @Published var searchText = ""
    @Published var poiFilter: POIListFilter = .all

    /// 磁盘缓存有效期；手动刷新无视
    private let cacheTTL: TimeInterval = 6 * 60 * 60
    private static let cacheVersion = 2
    /// 逐仓 git 并发上限（不 fetch，仅本地 status/log）
    private static let scanConcurrency = 8
    private var didStart = false
    private var detailRefreshTask: Task<Void, Never>?

    /// 资料库根：~/至关重要、~/至关重要的lab、~/重要不可删除 下所有一级文件夹
    private let scanRoots: [String] = [
        NSHomeDirectory() + "/至关重要",
        NSHomeDirectory() + "/至关重要的lab",
        NSHomeDirectory() + "/重要不可删除"
    ]

    /// 人工标注的「基地」坐标（GCJ-02；海外为 WGS-84）
    private let seedGeo: [GeoSeed] = [
        .init(path: "至关重要/_meta", placeLabel: "杭州 · 未来科技城", latitude: 30.2812, longitude: 120.0085),
        .init(path: "至关重要/assets", placeLabel: "西安 · 高新软件园", latitude: 34.2215, longitude: 108.8825),
        .init(path: "至关重要/capabilities", placeLabel: "青岛 · 崂山金家岭", latitude: 36.1018, longitude: 120.4652),
        .init(path: "至关重要/capabilities-pro", placeLabel: "重庆 · 解放碑CBD", latitude: 29.5568, longitude: 106.5772),
        .init(path: "至关重要/capabilities-retired", placeLabel: "厦门 · 鼓浪屿", latitude: 24.4446, longitude: 118.0672),
        .init(path: "至关重要/capabilities-unstable", placeLabel: "厦门 · 沙坡尾", latitude: 24.4368, longitude: 118.0885),
        .init(path: "至关重要/follow", placeLabel: "青岛 · 五四广场", latitude: 36.0671, longitude: 120.3826),
        .init(path: "至关重要/ga4", placeLabel: "深圳 · 粤海街道", latitude: 22.5285, longitude: 113.9432),
        .init(path: "至关重要/scripts", placeLabel: "西安 · 曲江新区", latitude: 34.2054, longitude: 108.9665),
        .init(path: "至关重要/web", placeLabel: "成都 · 天府软件园", latitude: 30.5428, longitude: 104.0695),
        .init(path: "至关重要的lab/3d建模", placeLabel: "上海 · 徐汇滨江", latitude: 31.1785, longitude: 121.4582),
        .init(path: "至关重要的lab/ai接单", placeLabel: "青岛 · 市南动漫产业园", latitude: 36.0715, longitude: 120.4125),
        .init(path: "至关重要的lab/aoci-home-skillry-preview", placeLabel: "北京 · 中关村", latitude: 39.9834, longitude: 116.3168),
        .init(path: "至关重要的lab/desktop-cockpit", placeLabel: "苏州 · 工业园区金鸡湖", latitude: 31.3185, longitude: 120.6824),
        .init(path: "至关重要的lab/githubstartup", placeLabel: "北京 · 望京SOHO", latitude: 39.9965, longitude: 116.4812),
        .init(path: "至关重要的lab/koubo-assets", placeLabel: "厦门 · 软件园二期", latitude: 24.4872, longitude: 118.1815),
        .init(path: "至关重要的lab/kuaishou", placeLabel: "武汉 · 光谷软件园", latitude: 30.4815, longitude: 114.4128),
        .init(path: "至关重要的lab/meadowbell-hero", placeLabel: "广州 · 珠江新城", latitude: 23.1192, longitude: 113.3248),
        .init(path: "至关重要的lab/mobireelz-tagging", placeLabel: "南京 · 建邺河西", latitude: 31.9962, longitude: 118.7285),
        .init(path: "至关重要的lab/openui-lab", placeLabel: "深圳 · 前海深港合作区", latitude: 22.5182, longitude: 113.8985),
        .init(path: "至关重要的lab/promo-hook", placeLabel: "深圳 · 华强北", latitude: 22.5468, longitude: 114.0865),
        .init(path: "至关重要的lab/remotion-video", placeLabel: "成都 · 东郊记忆", latitude: 30.6685, longitude: 104.1225),
        .init(path: "至关重要的lab/reports", placeLabel: "重庆 · 江北嘴", latitude: 29.5742, longitude: 106.5725),
        .init(path: "至关重要的lab/TraceMemo", placeLabel: "杭州 · 西湖", latitude: 30.2741, longitude: 120.1551),
        .init(path: "至关重要的lab/workbuddy-skills-publish", placeLabel: "成都 · 金融城", latitude: 30.5785, longitude: 104.0642),
        .init(path: "至关重要的lab/wuch-ai", placeLabel: "上海 · 张江科学城", latitude: 31.2015, longitude: 121.6025),
        .init(path: "至关重要的lab/口播", placeLabel: "青岛 · 栈桥海滨", latitude: 36.0605, longitude: 120.3195),
        .init(path: "至关重要的lab/微信切ai助手文件夹", placeLabel: "武汉 · 汉口江滩", latitude: 30.5885, longitude: 114.3052),
        .init(path: "至关重要的lab/游戏空间", placeLabel: "广州 · 天河科韵路", latitude: 23.1285, longitude: 113.3752),
        .init(path: "至关重要的lab/短视频", placeLabel: "成都 · 太古里", latitude: 30.6538, longitude: 104.0815),
        .init(path: "重要不可删除/aiAgent", placeLabel: "武汉 · 东湖高新", latitude: 30.5062, longitude: 114.4385),
        .init(path: "重要不可删除/aoci-wuch-work", placeLabel: "上海 · 陆家嘴", latitude: 31.2385, longitude: 121.5016),
        .init(path: "重要不可删除/iosXcode", placeLabel: "杭州 · 滨江物联网街", latitude: 30.2085, longitude: 120.2115),
        .init(path: "重要不可删除/ios农场", placeLabel: "重庆 · 洪崖洞", latitude: 29.5625, longitude: 106.5792),
        .init(path: "重要不可删除/kg_data", placeLabel: "杭州 · 云栖小镇", latitude: 30.1325, longitude: 120.0835),
        .init(path: "重要不可删除/mobile-template", placeLabel: "深圳 · 蛇口海上世界", latitude: 22.4852, longitude: 113.9165),
        .init(path: "重要不可删除/rpa", placeLabel: "深圳 · 深圳湾科技生态园", latitude: 22.5315, longitude: 113.9528),
        .init(path: "重要不可删除/ruanzhu-code-tool", placeLabel: "武汉 · 武昌街道口", latitude: 30.5285, longitude: 114.3542),
        .init(path: "重要不可删除/下载页", placeLabel: "重庆 · 观音桥", latitude: 29.5758, longitude: 106.5332),
        .init(path: "重要不可删除/创作中心", placeLabel: "武汉 · 楚河汉街", latitude: 30.5562, longitude: 114.3415),
        .init(path: "重要不可删除/南非游戏", placeLabel: "约翰内斯堡 · 桑顿", latitude: -26.1076, longitude: 28.0545),
        .init(path: "重要不可删除/后端-kairo", placeLabel: "北京 · 后厂村软件园", latitude: 40.0482, longitude: 116.2985),
        .init(path: "重要不可删除/后端-ticket-agent", placeLabel: "北京 · 国贸CBD", latitude: 39.9085, longitude: 116.4618),
        .init(path: "重要不可删除/国内中台内容中心", placeLabel: "广州 · 琶洲人工智能区", latitude: 23.1012, longitude: 113.3685),
        .init(path: "重要不可删除/国内游戏", placeLabel: "成都 · 高新孵化园", latitude: 30.5582, longitude: 104.0615),
        .init(path: "重要不可删除/孟加拉游戏", placeLabel: "达卡 · 古尔山", latitude: 23.7925, longitude: 90.4152),
        .init(path: "重要不可删除/尝试ios", placeLabel: "厦门 · 观音山商务区", latitude: 24.4968, longitude: 118.1965),
        .init(path: "重要不可删除/尼日利亚短剧上海", placeLabel: "拉各斯 · 维多利亚岛", latitude: 6.4281, longitude: 3.4218),
        .init(path: "重要不可删除/尼日利亚短剧华为", placeLabel: "阿布贾 · 中心区", latitude: 9.0579, longitude: 7.4951),
        .init(path: "重要不可删除/快趣玩", placeLabel: "杭州 · 钱江新城", latitude: 30.2468, longitude: 120.2145),
        .init(path: "重要不可删除/泰国短剧", placeLabel: "曼谷 · 素坤逸", latitude: 13.7367, longitude: 100.5612),
        .init(path: "重要不可删除/海外后台", placeLabel: "香港 · 中环", latitude: 22.2819, longitude: 114.1588),
        .init(path: "重要不可删除/海外游戏落地页", placeLabel: "广州 · 大学城", latitude: 23.0485, longitude: 113.3925),
        .init(path: "重要不可删除/海外知识库", placeLabel: "新加坡 · 滨海湾", latitude: 1.2830, longitude: 103.8545),
        .init(path: "重要不可删除/海外短剧南非", placeLabel: "开普敦 · 海滨", latitude: -33.9249, longitude: 18.4241),
        .init(path: "重要不可删除/落地页", placeLabel: "杭州 · 拱墅运河", latitude: 30.3185, longitude: 120.1425)
    ]

    private let cityPool: [(String, Double, Double)] = [
        ("杭州", 30.2741, 120.1551),
        ("上海", 31.2304, 121.4737),
        ("深圳", 22.5431, 114.0579),
        ("北京", 39.9042, 116.4074),
        ("广州", 23.1291, 113.2644),
        ("成都", 30.5728, 104.0668),
        ("重庆", 29.5630, 106.5516),
        ("南京", 32.0603, 118.7969),
        ("武汉", 30.5928, 114.3055),
        ("西安", 34.3416, 108.9398),
        ("厦门", 24.4798, 118.0894),
        ("青岛", 36.0671, 120.3826)
    ]

    var filteredProjects: [GitProject] {
        var list: [GitProject]
        switch poiFilter {
        case .all:
            list = projects
        case .pending:
            list = projects.filter(\.isPending)
        case .core:
            list = projects.filter { $0.rootShortLabel == "核心" }
        case .lab:
            list = projects.filter { $0.rootShortLabel == "LAB" }
        case .persistent:
            list = projects.filter { $0.rootShortLabel == "永存" }
        }

        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return list }
        return list.filter {
            $0.name.lowercased().contains(q)
                || $0.placeLabel.lowercased().contains(q)
                || $0.displayRemote.lowercased().contains(q)
                || $0.path.lowercased().contains(q)
        }
    }

    /// 待处理仓库数：dirty 或 ahead > 0
    var pendingCount: Int {
        projects.filter(\.isPending).count
    }

    var selectedProject: GitProject? {
        guard let selectedID else { return nil }
        return projects.first { $0.id == selectedID }
    }

    func start() {
        guard !didStart else { return }
        didStart = true
        Task { await bootstrap() }
    }

    /// 启动：先吃磁盘缓存秒开，再后台静默并发重扫（补 dirty / ahead / 嵌套仓）
    private func bootstrap() async {
        var hadCache = false
        var age: TimeInterval = .infinity
        if let cached = Self.loadCatalogCache(), cached.version >= Self.cacheVersion {
            apply(cached.projects)
            hadCache = true
            age = Date().timeIntervalSince(cached.savedAt)
        }
        // 有缓存也静默刷新 git 状态；仅缓存缺失/过期时强制写回 geo
        await reload(force: !hadCache || age >= cacheTTL)
    }

    func reload() async {
        await reload(force: true)
    }

    func reload(force: Bool) async {
        if isLoading { return }
        isLoading = true
        defer { isLoading = false }

        let overrides = Self.loadOverrides()
        let roots = scanRoots
        let seedGeo = self.seedGeo
        let cityPool = self.cityPool
        let concurrency = Self.scanConcurrency

        // 重扫描放后台；仓内 git 用 TaskGroup 限流并发，不做 fetch
        let built: [GitProject] = await Task.detached(priority: .utility) {
            let paths = Self.discoverRepos(roots: roots)
            return await Self.scanProjectsConcurrently(
                paths: paths,
                overrides: overrides,
                seedGeo: seedGeo,
                cityPool: cityPool,
                concurrency: concurrency
            )
        }.value

        apply(built)
        Self.saveCatalogCache(built)
        // 仅在强制刷新时写回 geo，避免启动反复刷盘
        if force {
            persistResolvedGeo(built)
        }
    }

    private func apply(_ built: [GitProject]) {
        let display = built.map(MarketingDemo.scrubIfNeeded)
        projects = display
        activityFeed = display.flatMap(\.recentCommits)
            .sorted { $0.date > $1.date }
            .prefix(40)
            .map { $0 }

        if let selectedID, !built.contains(where: { $0.id == selectedID }) {
            self.selectedID = nil
        }
    }

    func select(_ project: GitProject) {
        selectedID = project.id
        // 点选 / 飞入后立刻按需查该仓 git log（含嵌套仓），不再只吃启动缓存
        refreshSelectedGitDetails()
    }

    func clearSelection() {
        selectedID = nil
        detailRefreshTask?.cancel()
        detailGitLoadingID = nil
    }

    /// 选中基地后强制重读 git status + log（解决嵌套仓 / 空缓存骨架）
    func refreshSelectedGitDetails() {
        guard let id = selectedID else { return }
        detailRefreshTask?.cancel()
        detailRefreshTask = Task { [weak self] in
            await self?.refreshGitDetails(for: id)
        }
    }

    func refreshGitDetails(for projectID: String) async {
        guard let idx = projects.firstIndex(where: { $0.id == projectID }) else { return }
        detailGitLoadingID = projectID
        defer {
            if detailGitLoadingID == projectID {
                detailGitLoadingID = nil
            }
        }

        let folderPath = projects[idx].path
        let overrides = Self.loadOverrides()
        let seedGeo = self.seedGeo
        let cityPool = self.cityPool

        let updated = await Task.detached(priority: .userInitiated) {
            Self.scanOneProject(
                path: folderPath,
                overrides: overrides,
                seedGeo: seedGeo,
                cityPool: cityPool
            )
        }.value

        guard !Task.isCancelled else { return }
        guard let i = projects.firstIndex(where: { $0.id == projectID }) else { return }
        projects[i] = MarketingDemo.scrubIfNeeded(updated)
        activityFeed = projects.flatMap(\.recentCommits)
            .sorted { $0.date > $1.date }
            .prefix(40)
            .map { $0 }
        Self.saveCatalogCache(projects)
    }

    func revealInFinder(_ project: GitProject) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: project.path)])
    }

    /// 打开远程网页；成功返回 nil，失败返回可读错误文案
    @discardableResult
    func openRemote(_ project: GitProject) -> String? {
        guard let remote = project.remoteURL, !remote.isEmpty else {
            return "无远程地址"
        }
        guard let urlString = project.copyableRemoteURL else {
            return "远程地址无法转换为 HTTPS"
        }
        guard let url = URL(string: urlString) else {
            return "远程 URL 无效"
        }
        let ok = NSWorkspace.shared.open(url)
        return ok ? nil : "无法打开远程链接"
    }

    /// 用 Cursor 打开项目目录；找不到应用时返回 false
    @discardableResult
    func openInCursor(_ project: GitProject) -> Bool {
        openPath(project.gitRootPath ?? project.path, withAppName: "Cursor")
    }

    /// 用终端打开项目目录；找不到应用时返回 false
    @discardableResult
    func openInTerminal(_ project: GitProject) -> Bool {
        openPath(project.gitRootPath ?? project.path, withAppName: "Terminal")
    }

    @discardableResult
    private func openPath(_ path: String, withAppName name: String) -> Bool {
        let candidates = [
            "/Applications/\(name).app",
            NSHomeDirectory() + "/Applications/\(name).app"
        ]
        guard candidates.contains(where: { FileManager.default.fileExists(atPath: $0) }) else {
            return false
        }
        // `open -a App <dir>`：Cursor 打开目录；Terminal 会以该目录起新窗
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        proc.arguments = ["-a", name, path]
        proc.standardOutput = Pipe()
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
            return proc.terminationStatus == 0
        } catch {
            return false
        }
    }

    // MARK: - Geo

    nonisolated private static func resolveGeoStatic(
        path: String,
        overrides: [String: GeoSeed],
        seedGeo: [GeoSeed],
        cityPool: [(String, Double, Double)]
    ) -> (label: String, lat: Double, lon: Double) {
        let home = NSHomeDirectory()
        let relative = path.hasPrefix(home + "/")
            ? String(path.dropFirst(home.count + 1))
            : path

        if let o = overrides[path] ?? overrides[relative] {
            return (o.placeLabel, o.latitude, o.longitude)
        }

        if let seed = seedGeo.first(where: { relative == $0.path || relative.hasSuffix($0.path) }) {
            return (seed.placeLabel, seed.latitude, seed.longitude)
        }

        let idx = abs(relative.hashValue) % cityPool.count
        let city = cityPool[idx]
        let jitter = Double(abs(relative.hashValue % 1000)) / 10000.0
        return ("\(city.0) · 自动落点", city.1 + jitter, city.2 - jitter)
    }

    private func persistResolvedGeo(_ projects: [GitProject]) {
        let seeds = projects.map {
            GeoSeed(path: $0.path, placeLabel: $0.placeLabel, latitude: $0.latitude, longitude: $0.longitude)
        }
        Self.saveOverrides(seeds)
    }

    private static func supportDir() -> URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("DesktopCockpit", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static func overridesURL() -> URL {
        supportDir().appendingPathComponent("project-geo.json")
    }

    private static func catalogCacheURL() -> URL {
        supportDir().appendingPathComponent("project-catalog-cache.json")
    }

    private static func loadCatalogCache() -> CatalogDiskCache? {
        let url = catalogCacheURL()
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(CatalogDiskCache.self, from: data)
    }

    private static func saveCatalogCache(_ projects: [GitProject]) {
        let cache = CatalogDiskCache(version: cacheVersion, savedAt: Date(), projects: projects)
        guard let data = try? JSONEncoder().encode(cache) else { return }
        try? data.write(to: catalogCacheURL(), options: .atomic)
    }

    private static func loadOverrides() -> [String: GeoSeed] {
        let url = overridesURL()
        guard let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([GeoSeed].self, from: data)
        else { return [:] }
        var map: [String: GeoSeed] = [:]
        for item in list {
            map[item.path] = item
            let home = NSHomeDirectory()
            if item.path.hasPrefix(home + "/") {
                map[String(item.path.dropFirst(home.count + 1))] = item
            }
        }
        return map
    }

    private static func saveOverrides(_ list: [GeoSeed]) {
        let url = overridesURL()
        guard let data = try? JSONEncoder().encode(list) else { return }
        try? data.write(to: url, options: .atomic)
    }

    // MARK: - Discover / git

    /// 三个根下的所有一级文件夹（含非 git）；隐藏目录跳过
    nonisolated private static func discoverRepos(roots: [String]) -> [String] {
        var found = Set<String>()
        let fm = FileManager.default
        let skipNames = Set(["node_modules", ".build", "dist", ".pnpm", "vendor", "Pods", ".git"])

        for root in roots {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: root, isDirectory: &isDir), isDir.boolValue else { continue }
            guard let children = try? fm.contentsOfDirectory(
                at: URL(fileURLWithPath: root),
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for child in children {
                let name = child.lastPathComponent
                if skipNames.contains(name) { continue }
                let vals = try? child.resourceValues(forKeys: [.isDirectoryKey])
                guard vals?.isDirectory == true else { continue }
                found.insert(child.path)
            }
        }

        return found.sorted()
    }

    nonisolated private static func git(_ path: String, _ args: [String]) -> String {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        proc.arguments = ["-C", path] + args
        let out = Pipe()
        let err = Pipe()
        proc.standardOutput = out
        proc.standardError = err
        do {
            try proc.run()
            proc.waitUntilExit()
        } catch {
            return ""
        }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    nonisolated private static func parseCommits(_ raw: String, projectName: String, projectPath: String) -> [GitCommit] {
        guard !raw.isEmpty else { return [] }

        return raw.split(separator: "\n").compactMap { line -> GitCommit? in
            let parts = line.split(separator: "\t", maxSplits: 3, omittingEmptySubsequences: false).map(String.init)
            guard parts.count >= 4 else { return nil }
            guard let epoch = TimeInterval(parts[1]), epoch > 1_000_000_000 else { return nil }
            // git %ct 为秒；若误传毫秒则归一
            let seconds = epoch > 10_000_000_000 ? epoch / 1000.0 : epoch
            let date = Date(timeIntervalSince1970: seconds)
            let short = String(parts[0].prefix(7))
            return GitCommit(
                id: parts[0] + projectPath,
                hash: short,
                date: date,
                author: parts[2],
                subject: parts[3],
                projectName: projectName,
                projectPath: projectPath
            )
        }
    }

    /// 限流并发扫仓：最多 `concurrency` 路同时跑 git
    nonisolated private static func scanProjectsConcurrently(
        paths: [String],
        overrides: [String: GeoSeed],
        seedGeo: [GeoSeed],
        cityPool: [(String, Double, Double)],
        concurrency: Int
    ) async -> [GitProject] {
        guard !paths.isEmpty else { return [] }
        let limit = max(1, concurrency)

        return await withTaskGroup(of: GitProject.self, returning: [GitProject].self) { group in
            var nextIndex = 0
            var result: [GitProject] = []
            result.reserveCapacity(paths.count)

            // 先填满并发窗口
            let initial = min(limit, paths.count)
            for i in 0..<initial {
                let path = paths[i]
                group.addTask {
                    Self.scanOneProject(
                        path: path,
                        overrides: overrides,
                        seedGeo: seedGeo,
                        cityPool: cityPool
                    )
                }
            }
            nextIndex = initial

            while let project = await group.next() {
                result.append(project)
                if nextIndex < paths.count {
                    let path = paths[nextIndex]
                    nextIndex += 1
                    group.addTask {
                        Self.scanOneProject(
                            path: path,
                            overrides: overrides,
                            seedGeo: seedGeo,
                            cityPool: cityPool
                        )
                    }
                }
            }

            result.sort {
                ($0.lastCommit?.date ?? .distantPast) > ($1.lastCommit?.date ?? .distantPast)
            }
            return result
        }
    }

    /// 一级目录本身或深度 1–2 的嵌套仓；多仓时取 HEAD 最新的那个
    nonisolated private static func resolveGitRoot(for folderPath: String) -> String? {
        let fm = FileManager.default
        let selfGit = (folderPath as NSString).appendingPathComponent(".git")
        if fm.fileExists(atPath: selfGit) { return folderPath }

        let skip = Set([
            "node_modules", ".build", "dist", ".pnpm", "vendor", "Pods", ".git",
            "DerivedData", "build", "Coverage", "tmp", "temp", ".turbo", ".next"
        ])

        func childDirs(of root: String) -> [URL] {
            guard let children = try? fm.contentsOfDirectory(
                at: URL(fileURLWithPath: root),
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { return [] }
            return children.filter { url in
                let name = url.lastPathComponent
                if skip.contains(name) { return false }
                return (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
            }
        }

        var candidates: [String] = []
        for child in childDirs(of: folderPath) {
            if fm.fileExists(atPath: child.appendingPathComponent(".git").path) {
                candidates.append(child.path)
                continue
            }
            for grand in childDirs(of: child.path) {
                if fm.fileExists(atPath: grand.appendingPathComponent(".git").path) {
                    candidates.append(grand.path)
                }
            }
        }

        guard !candidates.isEmpty else { return nil }
        if candidates.count == 1 { return candidates[0] }

        var best: String?
        var bestEpoch: TimeInterval = -1
        for c in candidates {
            let raw = git(c, ["log", "-1", "--pretty=format:%ct"])
            let epoch = TimeInterval(raw) ?? 0
            if epoch >= bestEpoch {
                bestEpoch = epoch
                best = c
            }
        }
        return best ?? candidates[0]
    }

    nonisolated private static func scanOneProject(
        path: String,
        overrides: [String: GeoSeed],
        seedGeo: [GeoSeed],
        cityPool: [(String, Double, Double)]
    ) -> GitProject {
        let name = URL(fileURLWithPath: path).lastPathComponent
        let geo = resolveGeoStatic(
            path: path,
            overrides: overrides,
            seedGeo: seedGeo,
            cityPool: cityPool
        )

        let gitRoot = resolveGitRoot(for: path)

        var remote: String?
        var branch = "—"
        var commits: [GitCommit] = []
        var aheadBehind: String?
        var isDirty = false
        var aheadCount = 0
        var behindCount = 0

        if let workTree = gitRoot {
            let remoteRaw = git(workTree, ["remote", "get-url", "origin"])
            remote = remoteRaw.isEmpty ? nil : remoteRaw

            // 单次：分支头 + porcelain 脏文件（无 fetch）
            let statusRaw = git(workTree, ["status", "--porcelain=v1", "-b"])
            let statusLines = statusRaw
                .split(separator: "\n", omittingEmptySubsequences: false)
                .map(String.init)
            let branchLine = statusLines.first(where: { $0.hasPrefix("## ") }) ?? ""
            branch = branchLine
                .replacingOccurrences(of: "## ", with: "")
                .components(separatedBy: "...")
                .first ?? "—"
            isDirty = statusLines.contains { line in
                !line.isEmpty && !line.hasPrefix("## ")
            }
            let counts = parseAheadBehindCounts(branchLine)
            aheadCount = counts.ahead
            behindCount = counts.behind
            aheadBehind = formatAheadBehind(ahead: aheadCount, behind: behindCount)

            let logRaw = git(
                workTree,
                ["log", "-5", "--pretty=format:%H%x09%ct%x09%an%x09%s"]
            )
            commits = parseCommits(logRaw, projectName: name, projectPath: path)
        }

        return GitProject(
            id: path,
            name: name,
            path: path,
            gitRootPath: gitRoot,
            remoteURL: remote,
            branch: branch,
            latitude: geo.lat,
            longitude: geo.lon,
            placeLabel: geo.label,
            lastCommit: commits.first,
            recentCommits: commits,
            aheadBehind: aheadBehind,
            isDirty: isDirty,
            aheadCount: aheadCount,
            behindCount: behindCount
        )
    }

    nonisolated private static func parseAheadBehindCounts(_ branchLine: String) -> (ahead: Int, behind: Int) {
        // ## main...origin/main [ahead 2, behind 1]
        var ahead = 0
        var behind = 0
        guard let regex = try? NSRegularExpression(pattern: #"(ahead|behind)\s+(\d+)"#) else {
            return (0, 0)
        }
        let ns = branchLine as NSString
        let matches = regex.matches(in: branchLine, range: NSRange(location: 0, length: ns.length))
        for match in matches where match.numberOfRanges >= 3 {
            let kind = ns.substring(with: match.range(at: 1))
            let num = Int(ns.substring(with: match.range(at: 2))) ?? 0
            if kind == "ahead" { ahead = num }
            else if kind == "behind" { behind = num }
        }
        return (ahead, behind)
    }

    nonisolated private static func formatAheadBehind(ahead: Int, behind: Int) -> String? {
        var parts: [String] = []
        if ahead > 0 { parts.append("ahead \(ahead)") }
        if behind > 0 { parts.append("behind \(behind)") }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}
