import AppKit
import Foundation
import Combine

struct CatalogApp: Identifiable, Hashable {
    let id: String
    let name: String
    let url: URL
    let bundleIdentifier: String?
    var isRunning: Bool

    var icon: NSImage {
        NSWorkspace.shared.icon(forFile: url.path)
    }
}

@MainActor
final class AppCatalog: ObservableObject {
    @Published private(set) var apps: [CatalogApp] = []
    @Published private(set) var isLoading = false
    @Published var searchText = ""
    @Published var segment: CockpitSegment = .overview

    private var refreshTask: Task<Void, Never>?

    var filteredApps: [CatalogApp] {
        let base: [CatalogApp]
        switch segment {
        case .apps:
            base = apps
        case .running:
            base = apps.filter(\.isRunning)
        case .overview:
            base = apps
        }

        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.name.lowercased().contains(q)
                || ($0.bundleIdentifier?.lowercased().contains(q) ?? false)
        }
    }

    var runningCount: Int { apps.filter(\.isRunning).count }
    var installedCount: Int { apps.count }

    func start() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            await self?.reload()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                await self?.syncRunningFlags()
            }
        }
    }

    func stop() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    func reload() async {
        isLoading = true
        defer { isLoading = false }

        let urls = Self.scanApplicationURLs()
        let running = Set(
            NSWorkspace.shared.runningApplications.compactMap { app -> String? in
                guard app.activationPolicy == .regular else { return nil }
                return app.bundleURL?.standardizedFileURL.path
            }
        )

        var seen = Set<String>()
        var result: [CatalogApp] = []
        result.reserveCapacity(urls.count)

        for url in urls {
            let path = url.standardizedFileURL.path
            guard seen.insert(path).inserted else { continue }
            let bundle = Bundle(url: url)
            let name = FileManager.default.displayName(atPath: path)
            result.append(
                CatalogApp(
                    id: path,
                    name: name,
                    url: url,
                    bundleIdentifier: bundle?.bundleIdentifier,
                    isRunning: running.contains(path)
                )
            )
        }

        apps = result.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    func syncRunningFlags() async {
        let running = Set(
            NSWorkspace.shared.runningApplications.compactMap { app -> String? in
                guard app.activationPolicy == .regular else { return nil }
                return app.bundleURL?.standardizedFileURL.path
            }
        )
        var changed = false
        for i in apps.indices {
            let flag = running.contains(apps[i].id)
            if apps[i].isRunning != flag {
                apps[i].isRunning = flag
                changed = true
            }
        }
        if changed {
            objectWillChange.send()
        }
    }

    func launch(_ app: CatalogApp) {
        NSWorkspace.shared.openApplication(
            at: app.url,
            configuration: NSWorkspace.OpenConfiguration()
        ) { _, _ in }
    }

    private static func scanApplicationURLs() -> [URL] {
        let roots = [
            "/Applications",
            NSHomeDirectory() + "/Applications",
            "/System/Applications"
        ]
        var urls: [URL] = []
        let fm = FileManager.default

        for root in roots {
            let rootURL = URL(fileURLWithPath: root, isDirectory: true)
            guard let enumerator = fm.enumerator(
                at: rootURL,
                includingPropertiesForKeys: [.isApplicationKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for case let item as URL in enumerator {
                let values = try? item.resourceValues(forKeys: [.isApplicationKey])
                if values?.isApplication == true {
                    urls.append(item)
                    enumerator.skipDescendants()
                    continue
                }
                // 限制深度：Applications 下一层目录里的 .app
                let relative = item.path.replacingOccurrences(of: root, with: "")
                let depth = relative.split(separator: "/").count
                if depth > 2 {
                    enumerator.skipDescendants()
                }
            }
        }
        return urls
    }
}

enum CockpitSegment: String, CaseIterable, Identifiable {
    case overview
    case apps
    case running

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "作战地图"
        case .apps: return "全部应用"
        case .running: return "运行中"
        }
    }
}
