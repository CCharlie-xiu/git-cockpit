import SwiftUI

struct ToolbarChrome: View {
    let title: String
    @Binding var searchText: String
    var searchPlaceholder: String = "搜索"
    var showSegment: Bool = false
    var segment: Binding<CockpitSegment>? = nil
    var onRefresh: (() -> Void)?
    var refreshHelp: String = "刷新"
    var focusSearchToken: Int = 0

    @FocusState private var searchFocused: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(CockpitToken.textPrimary)
                .lineLimit(1)

            Spacer(minLength: 8)

            if showSegment, let segment {
                Picker("", selection: segment) {
                    ForEach(CockpitSegment.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 280)
                .controlSize(.regular)
            }

            if !searchPlaceholder.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(CockpitToken.iceCyan.opacity(0.85))

                    TextField(searchPlaceholder, text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: CockpitTheme.bodySize))
                        .foregroundStyle(CockpitToken.textPrimary)
                        .frame(minWidth: 120, idealWidth: 160, maxWidth: 220)
                        .focused($searchFocused)
                        .onSubmit {
                            NotificationCenter.default.post(name: .cockpitSwitcherSubmitSearch, object: nil)
                        }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: CockpitTheme.controlRadius, style: .continuous)
                        .fill(Color.black.opacity(0.35))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: CockpitTheme.controlRadius, style: .continuous)
                        .strokeBorder(
                            searchFocused ? CockpitToken.iceCyan.opacity(0.55) : CockpitTheme.hairline,
                            lineWidth: 1
                        )
                )
            }

            if onRefresh != nil {
                Button {
                    onRefresh?()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(CockpitToken.iceCyan)
                        .frame(width: 28, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: CockpitTheme.controlRadius, style: .continuous)
                                .fill(Color.black.opacity(0.35))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: CockpitTheme.controlRadius, style: .continuous)
                                .strokeBorder(CockpitToken.iceCyan.opacity(0.35), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .help(refreshHelp)
            }
        }
        .padding(.leading, 20)
        .padding(.trailing, 16)
        .frame(height: CockpitTheme.toolbarHeight)
        .background(CockpitToken.canvas.opacity(0.94))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CockpitTheme.hairline)
                .frame(height: 1)
        }
        .onChange(of: focusSearchToken) { _, _ in
            searchFocused = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .cockpitFocusWindowSearch)) { _ in
            searchFocused = true
        }
    }
}

extension Notification.Name {
    static let cockpitSwitcherSubmitSearch = Notification.Name("cockpitSwitcherSubmitSearch")
}
