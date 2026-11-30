import Combine
import SwiftUI
import WebKit

struct MapPOIPayload: Codable {
    let id: String
    let name: String
    let place: String
    let lng: Double
    let lat: Double
    let isDirty: Bool
    let aheadCount: Int
    let behindCount: Int
}

final class MapLibreBridge: NSObject, ObservableObject, WKScriptMessageHandler, WKNavigationDelegate {
    weak var webView: WKWebView?
    @Published var isReady = false
    @Published var hoveredID: String?

    var onSelect: ((String) -> Void)?
    var onBlank: (() -> Void)?
    var onHover: ((String?) -> Void)?

    private var lastPOIJSON: String?
    private var pendingPOIJSON: String?

    func setPOIs(_ projects: [GitProject]) {
        let payload = projects.map {
            MapPOIPayload(
                id: $0.id,
                name: $0.name,
                place: $0.placeLabel,
                lng: $0.longitude,
                lat: $0.latitude,
                isDirty: $0.isDirty,
                aheadCount: $0.aheadCount,
                behindCount: $0.behindCount
            )
        }
        guard let data = try? JSONEncoder().encode(payload),
              let json = String(data: data, encoding: .utf8)
        else { return }
        pendingPOIJSON = json
        flushPOIs(force: false)
    }

    /// 地图 ready 后必须再刷一次；用 base64 避开中文路径在 evaluateJavaScript 中被吞
    func flushPOIs(force: Bool) {
        guard let json = pendingPOIJSON else { return }
        if !force, json == lastPOIJSON { return }
        lastPOIJSON = json
        guard let data = json.data(using: .utf8) else { return }
        let b64 = data.base64EncodedString()
        eval("window.CockpitMap && CockpitMap.setPOIsBase64 && CockpitMap.setPOIsBase64('\(b64)');")
    }

    private func eval(_ js: String, logError: Bool = true) {
        DispatchQueue.main.async { [weak self] in
            guard let webView = self?.webView else {
                NSLog("[DesktopCockpit] eval skipped: webView nil")
                return
            }
            webView.evaluateJavaScript(js) { _, err in
                if logError, let err {
                    NSLog("[DesktopCockpit] JS error: \(err.localizedDescription)")
                }
            }
        }
    }

    func flyTo(id: String) {
        let escaped = Self.escape(id)
        eval("window.CockpitMap && CockpitMap.flyTo('\(escaped)');")
    }

    /// 从固定主枢纽向目标基地发射一条单次高光脉冲飞线
    func triggerFlightPulse(id: String) {
        let escaped = Self.escape(id)
        eval("window.CockpitMap && CockpitMap.triggerFlightPulse && CockpitMap.triggerFlightPulse('\(escaped)');")
    }

    func highlight(id: String?) {
        if let id {
            eval("window.CockpitMap && CockpitMap.highlight('\(Self.escape(id))');")
        } else {
            eval("window.CockpitMap && CockpitMap.highlight(null);")
        }
    }

    func setDetailOpen(_ on: Bool) {
        eval("window.CockpitMap && CockpitMap.setDetailOpen(\(on ? "true" : "false"));")
    }

    func zoomBy(_ delta: Double) {
        eval("window.CockpitMap && CockpitMap.zoomBy(\(delta));")
    }

    func setDark(_ on: Bool) {
        eval("window.CockpitMap && CockpitMap.setDark(\(on ? "true" : "false"));")
    }

    func setBuildings(_ on: Bool) {
        eval("window.CockpitMap && CockpitMap.setBuildings(\(on ? "true" : "false"));")
    }

    func setArcs(_ on: Bool) {
        eval("window.CockpitMap && CockpitMap.setArcs(\(on ? "true" : "false"));")
    }

    func setEonet(_ on: Bool, forceRefresh: Bool = false) {
        eval("window.CockpitMap && CockpitMap.setEonet(\(on ? "true" : "false"), \(forceRefresh ? "true" : "false"));")
    }

    func setWind(_ on: Bool) {
        eval("window.CockpitMap && CockpitMap.setWind(\(on ? "true" : "false"));")
    }

    /// 切到其他一级页时挂起风场/飞线 RAF，避免后台空转卡 UI
    func setSuspended(_ on: Bool) {
        eval("window.CockpitMap && CockpitMap.setSuspended(\(on ? "true" : "false"));")
    }

    func resetView() {
        eval("window.CockpitMap && CockpitMap.resetView();")
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        switch message.name {
        case "cockpitReady":
            DispatchQueue.main.async {
                self.isReady = true
                // ready 瞬间把挂起的 POI 强制写入
                self.flushPOIs(force: true)
            }
        case "cockpitDebug":
            break
        case "cockpitSelect":
            if let body = message.body as? [String: Any], let id = body["id"] as? String {
                DispatchQueue.main.async { self.onSelect?(id) }
            }
        case "cockpitBlank":
            DispatchQueue.main.async { self.onBlank?() }
        case "cockpitHover":
            let id = (message.body as? [String: Any])?["id"] as? String
            DispatchQueue.main.async {
                self.hoveredID = id
                self.onHover?(id)
            }
        default:
            break
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(.allow)
    }

    private static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
    }
}

struct MapLibreCanvas: NSViewRepresentable {
    @ObservedObject var bridge: MapLibreBridge

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let uc = config.userContentController
        for name in ["cockpitReady", "cockpitSelect", "cockpitBlank", "cockpitHover", "cockpitDebug"] {
            uc.removeScriptMessageHandler(forName: name)
            uc.add(bridge, name: name)
        }

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        webView.navigationDelegate = bridge
        bridge.webView = webView

        if let url = Self.resolveHTMLURL() {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            let html = "<html><body style='background:#111;color:#eee;font:13px -apple-system'>地图资源缺失：maplibre-cockpit.html</body></html>"
            webView.loadHTMLString(html, baseURL: nil)
        }

        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}

    /// 不使用 Bundle.module（.app 包装下会断言崩溃），按常见落点解析 HTML
    private static func resolveHTMLURL() -> URL? {
        let fm = FileManager.default
        var candidates: [URL] = []

        if let u = Bundle.main.url(forResource: "maplibre-cockpit", withExtension: "html") {
            candidates.append(u)
        }
        if let res = Bundle.main.resourceURL {
            candidates.append(res.appendingPathComponent("maplibre-cockpit.html"))
        }
        if let exeDir = Bundle.main.executableURL?.deletingLastPathComponent() {
            candidates.append(
                exeDir.appendingPathComponent(
                    "DesktopCockpit_DesktopCockpit.bundle/Contents/Resources/maplibre-cockpit.html"
                )
            )
            candidates.append(exeDir.appendingPathComponent("maplibre-cockpit.html"))
            // 开发态：从 .build/... 回退到 Sources/.../Resources
            let srcGuess = exeDir
                .deletingLastPathComponent() // release
                .deletingLastPathComponent() // .build
                .appendingPathComponent("Sources/DesktopCockpit/Resources/maplibre-cockpit.html")
            candidates.append(srcGuess)
        }

        for url in candidates where fm.fileExists(atPath: url.path) {
            return url
        }
        return nil
    }
}
