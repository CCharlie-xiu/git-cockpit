import Foundation

/// 产品页截图临时脱敏：`COCKPIT_DEMO=1` 或参数 `--demo`，或存在 Application Support 旗标文件。
enum MarketingDemo {
    private static let flagName = "marketing-demo.flag"

    static var isEnabled: Bool {
        if ProcessInfo.processInfo.environment["COCKPIT_DEMO"] == "1" { return true }
        if CommandLine.arguments.contains("--demo") { return true }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("DesktopCockpit", isDirectory: true)
            .appendingPathComponent(flagName)
        if let support, FileManager.default.fileExists(atPath: support.path) { return true }
        return false
    }

    private static let fakeNames = [
        "alpha-core", "nexus-deploy", "aurora-web", "signal-kit", "atlas-ops",
        "pixel-forge", "nebula-api", "orbit-ui", "harbor-cli", "lattice-ml",
        "quartz-docs", "cedar-site", "vector-lab", "prism-tools", "nova-desk",
    ]

    private static let fakePlaces = [
        "杭州 · 云谷", "上海 · 张江", "深圳 · 南山", "新加坡 · 滨海湾",
        "东京 · 涩谷", "柏林 · 米特", "旧金山 · SoMa", "伦敦 · 金丝雀码头",
    ]

    private static let fakeSubjects = [
        "feat: sync map beacons",
        "fix: drawer padding",
        "chore: bump cache v2",
        "feat: window hotkeys",
        "refactor: poi filter chips",
        "docs: update readme",
        "fix: status ahead count",
        "feat: search ⌘K",
    ]

    static func scrubIfNeeded(_ project: GitProject) -> GitProject {
        isEnabled ? scrub(project) : project
    }

    static func scrub(_ project: GitProject) -> GitProject {
        let idx = abs(project.id.hashValue) % fakeNames.count
        let name = fakeNames[idx]
        let place = fakePlaces[idx % fakePlaces.count]
        let rootFolder: String = {
            switch project.rootShortLabel {
            case "LAB": return "lab"
            case "核心": return "core"
            case "永存": return "archive"
            default: return "lab"
            }
        }()
        // 保留标签语义：路径仍匹配 rootShortLabel 的前缀规则
        let taggedRoot: String = {
            switch rootFolder {
            case "lab": return "至关重要的lab"
            case "core": return "至关重要"
            default: return "重要不可删除"
            }
        }()
        let path = "/Users/demo/\(taggedRoot)/\(name)"
        let gitRoot = project.gitRootPath.map { _ in path }

        func scrubCommit(_ c: GitCommit, projectName: String, projectPath: String) -> GitCommit {
            let si = abs(c.hash.hashValue) % fakeSubjects.count
            return GitCommit(
                id: c.id,
                hash: String(c.hash.prefix(7)),
                date: c.date,
                author: "demo.dev",
                subject: fakeSubjects[si],
                projectName: projectName,
                projectPath: projectPath
            )
        }

        let last = project.lastCommit.map { scrubCommit($0, projectName: name, projectPath: path) }
        let recent = project.recentCommits.map { scrubCommit($0, projectName: name, projectPath: path) }

        return GitProject(
            id: project.id,
            name: name,
            path: path,
            gitRootPath: gitRoot ?? (project.hasGit ? path : nil),
            remoteURL: project.remoteURL.map { _ in "https://github.com/demo/\(name).git" },
            branch: project.branch == "—" ? "—" : (project.branch.isEmpty ? "main" : project.branch),
            latitude: project.latitude,
            longitude: project.longitude,
            placeLabel: place,
            lastCommit: last,
            recentCommits: recent,
            aheadBehind: project.aheadBehind,
            isDirty: project.isDirty,
            aheadCount: project.aheadCount,
            behindCount: project.behindCount
        )
    }

    static func enableFlag() throws {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("DesktopCockpit", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data().write(to: dir.appendingPathComponent(flagName))
    }

    static func disableFlag() {
        let path = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("DesktopCockpit", isDirectory: true)
            .appendingPathComponent(flagName)
        if let path { try? FileManager.default.removeItem(at: path) }
    }
}
