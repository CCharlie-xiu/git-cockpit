import AppKit
import SwiftUI

/// 无系统滚动条 + 边缘渐隐；可选缓慢自动滚动（POI 列表）
struct DarkFadeScroll<Content: View>: View {
    enum Axis {
        case vertical
        case horizontal
    }

    var axis: Axis = .vertical
    var fadeStart: CGFloat = 0.86
    /// 垂直列表慢速自动滚动；用户滚轮/拖动后暂停片刻
    var autoScroll: Bool = false
    /// 每秒滚动像素
    var autoScrollSpeed: CGFloat = 22
    @ViewBuilder var content: () -> Content

    var body: some View {
        NoBarAppKitScroll(
            axis: axis,
            autoScroll: autoScroll,
            autoScrollSpeed: autoScrollSpeed,
            content: content
        )
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0),
                        .init(color: .black, location: fadeStart),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: axis == .vertical ? .top : .leading,
                    endPoint: axis == .vertical ? .bottom : .trailing
                )
            )
            .clipped()
    }
}

private final class FlippedDoc: NSView {
    override var isFlipped: Bool { true }
}

private struct NoBarAppKitScroll<Content: View>: NSViewRepresentable {
    var axis: DarkFadeScroll<Content>.Axis
    var autoScroll: Bool
    var autoScrollSpeed: CGFloat
    @ViewBuilder var content: () -> Content

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> BareScrollView {
        let scroll = BareScrollView(frame: .zero)
        scroll.drawsBackground = false
        scroll.backgroundColor = .clear
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = false
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.automaticallyAdjustsContentInsets = false
        scroll.contentInsets = .init()
        scroll.scrollerInsets = .init()
        scroll.horizontalScrollElasticity = axis == .horizontal ? .allowed : .none
        scroll.verticalScrollElasticity = axis == .vertical ? .allowed : .none
        scroll.axisMode = axis == .vertical ? .vertical : .horizontal
        scroll.verticalScroller = nil
        scroll.horizontalScroller = nil
        scroll.autoScrollEnabled = autoScroll && axis == .vertical
        scroll.autoScrollSpeed = autoScrollSpeed
        scroll.onUserInteract = { [weak scroll] in
            scroll?.pauseAutoScroll(seconds: 4)
        }
        // 禁止把 document 内容高度回传给 SwiftUI，否则会撑开卡片下方间距
        scroll.setContentHuggingPriority(.required, for: .vertical)
        scroll.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        scroll.setContentHuggingPriority(.defaultLow, for: .horizontal)
        scroll.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let doc = FlippedDoc()
        let host = NSHostingView(rootView: content())
        if #available(macOS 13.0, *) {
            host.sizingOptions = [.intrinsicContentSize]
        }
        host.translatesAutoresizingMaskIntoConstraints = false
        doc.addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: doc.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: doc.trailingAnchor),
            host.topAnchor.constraint(equalTo: doc.topAnchor),
            host.bottomAnchor.constraint(equalTo: doc.bottomAnchor),
            host.widthAnchor.constraint(greaterThanOrEqualToConstant: 1),
            host.heightAnchor.constraint(greaterThanOrEqualToConstant: 1)
        ])
        scroll.documentView = doc
        context.coordinator.host = host
        context.coordinator.doc = doc

        DispatchQueue.main.async {
            scroll.relayoutDocument()
            scroll.syncAutoScrollTimer()
        }
        return scroll
    }

    func updateNSView(_ scroll: BareScrollView, context: Context) {
        context.coordinator.host?.rootView = content()
        scroll.axisMode = axis == .vertical ? .vertical : .horizontal
        scroll.hasVerticalScroller = false
        scroll.hasHorizontalScroller = false
        scroll.verticalScroller = nil
        scroll.horizontalScroller = nil
        scroll.autoScrollEnabled = autoScroll && axis == .vertical
        scroll.autoScrollSpeed = autoScrollSpeed
        scroll.relayoutDocument()
        scroll.syncAutoScrollTimer()
    }

    static func dismantleNSView(_ scroll: BareScrollView, coordinator: Coordinator) {
        scroll.stopAutoScrollTimer()
    }

    final class Coordinator {
        var host: NSHostingView<Content>?
        var doc: FlippedDoc?
    }
}

/// 自绘 tile：clip 占满 bounds，绝不给 scroller 留槽
private final class BareScrollView: NSScrollView {
    enum AxisMode { case vertical, horizontal }
    var axisMode: AxisMode = .vertical
    var autoScrollEnabled = false
    var autoScrollSpeed: CGFloat = 22
    var onUserInteract: (() -> Void)?

    private var autoTimer: Timer?
    private var pauseUntil: Date = .distantPast
    private var holdingAtEnd = false
    private var holdAtEndUntil: Date = .distantPast
    private var lastTick: TimeInterval = 0

    /// 不把文档固有高度泄漏到 SwiftUI 布局（否则 POI 卡下方会出现额外空隙）
    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }

    override func tile() {
        contentView.frame = bounds
        contentView.postsBoundsChangedNotifications = true
        relayoutDocument()
        for sub in subviews where sub is NSScroller {
            sub.removeFromSuperview()
        }
        verticalScroller = nil
        horizontalScroller = nil
        hasVerticalScroller = false
        hasHorizontalScroller = false
    }

    override func reflectScrolledClipView(_ cView: NSClipView) {
        let origin = cView.bounds.origin
        if let doc = documentView {
            var f = doc.frame
            _ = f
            _ = origin
        }
        super.reflectScrolledClipView(cView)
        for sub in subviews where sub is NSScroller {
            sub.removeFromSuperview()
        }
    }

    override func scrollWheel(with event: NSEvent) {
        onUserInteract?()
        super.scrollWheel(with: event)
    }

    override func mouseDown(with event: NSEvent) {
        onUserInteract?()
        super.mouseDown(with: event)
    }

    func relayoutDocument() {
        guard let doc = documentView else { return }
        let viewport = contentView.bounds.size
        guard viewport.width > 0, viewport.height > 0 else { return }
        doc.layoutSubtreeIfNeeded()
        let fitting = doc.fittingSize
        switch axisMode {
        case .vertical:
            let w = viewport.width
            let h = max(fitting.height, 1)
            let frame = NSRect(x: 0, y: 0, width: w, height: h)
            if doc.frame != frame { doc.setFrameSize(frame.size); doc.setFrameOrigin(.zero) }
        case .horizontal:
            let h = viewport.height
            let w = max(fitting.width, 1)
            let frame = NSRect(x: 0, y: 0, width: w, height: h)
            if doc.frame != frame { doc.setFrameSize(frame.size); doc.setFrameOrigin(.zero) }
        }
    }

    func pauseAutoScroll(seconds: TimeInterval) {
        pauseUntil = Date().addingTimeInterval(seconds)
    }

    func syncAutoScrollTimer() {
        if autoScrollEnabled {
            if autoTimer == nil {
                lastTick = ProcessInfo.processInfo.systemUptime
                let t = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                    self?.tickAutoScroll()
                }
                RunLoop.main.add(t, forMode: .common)
                autoTimer = t
            }
        } else {
            stopAutoScrollTimer()
        }
    }

    func stopAutoScrollTimer() {
        autoTimer?.invalidate()
        autoTimer = nil
        holdingAtEnd = false
    }

    private func tickAutoScroll() {
        guard autoScrollEnabled, axisMode == .vertical else { return }
        guard let doc = documentView else { return }
        let now = Date()
        if now < pauseUntil { return }

        let viewportH = contentView.bounds.height
        let contentH = doc.bounds.height
        let maxY = max(0, contentH - viewportH)
        guard maxY > 8 else { return }

        let t = ProcessInfo.processInfo.systemUptime
        let dt = min(0.08, max(0, t - lastTick))
        lastTick = t

        var origin = contentView.bounds.origin

        if holdingAtEnd {
            if now < holdAtEndUntil { return }
            origin.y = 0
            contentView.setBoundsOrigin(origin)
            reflectScrolledClipView(contentView)
            holdingAtEnd = false
            holdAtEndUntil = .distantPast
            pauseUntil = now.addingTimeInterval(0.7)
            return
        }

        if origin.y >= maxY - 0.5 {
            holdingAtEnd = true
            holdAtEndUntil = now.addingTimeInterval(1.2)
            return
        }

        origin.y = min(maxY, origin.y + autoScrollSpeed * CGFloat(dt))
        contentView.setBoundsOrigin(origin)
        reflectScrolledClipView(contentView)
    }

    deinit {
        stopAutoScrollTimer()
    }
}
