import SwiftUI
import TurmCore

struct TerminalDetail: View {
    let workspace: Workspace
    @Environment(\.splitLayout) private var splitLayout
    @Environment(\.splitSettled) private var splitSettled

    var body: some View {
        ZStack {
            if let tab = workspace.selected {
                content(of: tab)
                    .id(tab.id)
                    .transition(.opacity)
                    .modifier(SessionBar(workspace: workspace))
                    .environment(\.blockFind, workspace.find)
            } else {
                EmptyDetail(workspace: workspace)
            }
        }
        // an empty title here blanks the collapsed sidebar's own
        .navigationTitle("Turm")
        .navigationBarTitleDisplayMode(.inline)
        // The session strip is the header: back, tabs, keyboard and menu. The system bar would sit
        // above it as a second header. On a phone that bar was also the way back to the session list,
        // so the strip draws that button once the bar is hidden.
        // Moving between one column and two hands this view to another navigation controller, which shows its bar again
        // until the visibility changes.
        .toolbarVisibility(workspace.selected == nil || !splitSettled ? .automatic : .hidden, for: .navigationBar)
        .background(Chrome.terminalBackground.ignoresSafeArea())
        .toolbarBackground(Chrome.terminalBackground, for: .navigationBar)
        .containerBackground(Chrome.terminalBackground, for: .navigation)
        .sessionDrop(into: workspace)
    }

    @ViewBuilder
    private func content(of tab: any TerminalTab) -> some View {
        if let ssh = tab as? SSHTerminalSession {
            SessionScreen(session: ssh)
        } else if let mac = tab as? MacSession {
            BlockSessionScreen(session: mac)
        }
    }
}

private struct EmptyDetail: View {
    let workspace: Workspace
    var hosts = SSHHostStore.shared
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content
                    .padding(Chrome.Metrics.margin(for: sizeClass))
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var content: some View {
        VStack(spacing: 28) {
            VStack(spacing: 10) {
                Wordmark()
                Text("Open a shell on a paired Mac, or connect to a server over SSH.")
                    .font(Chrome.Typeface.label)
                    .foregroundStyle(Chrome.secondaryText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { actions }
                VStack(spacing: 10) { actions }
            }
            if !hosts.hosts.isEmpty {
                VStack(spacing: 8) {
                    Text("RECENT HOSTS")
                        .font(Chrome.Typeface.section)
                        .tracking(0.6)
                        .foregroundStyle(Chrome.secondaryText)
                    ForEach(hosts.hosts.prefix(4)) { host in
                        Button {
                            Haptics.tap()
                            workspace.open(host)
                        } label: {
                            HostRow(host: host)
                                .padding(.horizontal, 14)
                                .frame(maxWidth: 360, minHeight: 52)
                                .background(Chrome.chipFill, in: RoundedRectangle(cornerRadius: Chrome.Radius.chip))
                                .overlay(RoundedRectangle(cornerRadius: Chrome.Radius.chip).stroke(Chrome.chipStroke, lineWidth: 1))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(ChromePressStyle())
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        Button { workspace.showsHostPicker = true } label: {
            Label("New Session", systemImage: "plus")
        }
        .buttonStyle(ChromeButtonStyle(kind: .prominent))
        Button { workspace.showsPairing = true } label: {
            Label("Pair a Mac", systemImage: "link")
        }
        .buttonStyle(ChromeButtonStyle())
    }
}

private struct Wordmark: View {
    var body: some View {
        VStack(spacing: 14) {
            Image("TurmMark")
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
                .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
            wordmark
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Turm")
    }

    private var wordmark: some View {
        HStack(alignment: .lastTextBaseline, spacing: 4) {
            Text("Turm")
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .foregroundStyle(Chrome.text)
            RoundedRectangle(cornerRadius: 2)
                .fill(Chrome.accent)
                .frame(width: 22, height: 7)
                .phaseAnimator([1.0, 0.15]) { bar, opacity in
                    bar.opacity(opacity)
                } animation: { _ in
                    .easeInOut(duration: 0.7)
                }
        }
    }
}

private struct SessionBar: ViewModifier {
    let workspace: Workspace
    @State private var system = SystemBars()
    @State private var insets = EdgeInsets()
    @State private var bottom = CGFloat.infinity
    @State private var railEnd = CGFloat.infinity

    func body(content: Content) -> some View {
        ToolbarVerticalEdgeReader { edge in
            if let edge, !system.foldable, let place = railPlace(on: edge) {
                content
                    .environment(\.tabRail, TabRailExtent(edge: edge, width: place.width, end: railEnd))
                    .overlay {
                        TabRail(workspace: workspace, showsTabs: place.height >= TabRail.heightWithTabs) { railEnd = $0 }
                            .frame(width: place.width, height: place.height)
                            .position(x: place.midX, y: place.midY)
                            .ignoresSafeArea()
                    }
            } else if let edge, let island = islandRect(on: edge) {
                content
                    .ignoresSafeArea(.container, edges: edge == .leading ? .leading : .trailing)
                    .modifier(FloatingTopBar { TabStrip(workspace: workspace) })
                    .overlay {
                        RoundedRectangle(cornerRadius: min(island.width / 2, 28), style: .continuous)
                            .fill(.black)
                            .frame(width: island.width, height: island.height)
                            .position(x: island.midX, y: island.midY)
                            .ignoresSafeArea()
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
            } else if let band = topBand {
                content
                    .overlay(alignment: .top) {
                        TabStrip(workspace: workspace)
                            .padding(.leading, band.leading)
                            .padding(.trailing, band.trailing)
                            .frame(height: band.height)
                            .frame(maxWidth: .infinity)
                            .background {
                                LinearGradient(
                                    stops: [
                                        .init(color: Chrome.terminalBackground.opacity(0.94), location: 0),
                                        .init(color: Chrome.terminalBackground.opacity(0.94), location: 0.8),
                                        .init(color: Chrome.terminalBackground.opacity(0), location: 1),
                                    ],
                                    startPoint: .top, endPoint: .bottom
                                )
                                .padding(.bottom, -12)
                            }
                            .ignoresSafeArea(edges: [.top, .horizontal])
                    }
            } else {
                content.modifier(FloatingTopBar { TabStrip(workspace: workspace) })
            }
        }
        .background(SystemBarReader { system = $0 }.ignoresSafeArea())
        .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { insets = $0 }
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { bottom = $0 }
    }

    private var topBand: (height: CGFloat, leading: CGFloat, trailing: CGFloat)? {
        let height = Chrome.Metrics.target + 8
        guard insets.top >= height, let status = system.statusSpan(inTopInset: insets.top) else { return nil }
        let width = system.window.maxX
        let gap: CGFloat = 8
        let leading = status.lowerBound < width / 2 ? max(0, status.upperBound + gap) : 0
        let trailing = status.lowerBound >= width / 2 ? max(0, width - status.lowerBound + gap) : 0
        guard width - leading - trailing >= 160 else { return nil }
        return (insets.top, leading, trailing)
    }

    private func strip(on edge: HorizontalEdge) -> (bar: CGRect, width: CGFloat)? {
        let width = edge == .leading ? insets.leading : insets.trailing
        guard let bar = edge == .leading ? system.leadingBar : system.trailingBar, width >= Chrome.Metrics.railWidth else { return nil }
        return (bar, width)
    }

    private func railPlace(on edge: HorizontalEdge) -> CGRect? {
        guard let (bar, width) = strip(on: edge), bar.height >= 240 else { return nil }
        let x = edge == .leading ? system.window.minX : system.window.maxX - width
        let end = min(bar.maxY, bottom)
        return CGRect(x: x, y: bar.minY, width: width, height: max(0, end - bar.minY))
    }

    private func islandRect(on edge: HorizontalEdge) -> CGRect? {
        guard strip(on: edge) != nil else { return nil }
        let occluded = system.occlusion.first { rect in
            rect.minY <= system.window.minY + 1
                && (edge == .trailing ? abs(rect.maxX - system.window.maxX) < 1 : abs(rect.minX - system.window.minX) < 1)
        }
        guard let occluded, occluded.height > 0 else { return nil }
        let inset: CGFloat = 8
        let centre = edge == .trailing ? occluded.maxX - Self.statusCentreInset : occluded.minX + Self.statusCentreInset
        let half = min(centre - occluded.minX, occluded.maxX - centre) - inset
        let middle = occluded.maxY - Self.statusCentreAboveBottom
        let halfHeight = min(middle - occluded.minY, occluded.maxY - middle) - inset
        guard half > 0, halfHeight > 0 else { return nil }
        return CGRect(x: centre - half, y: middle - halfHeight, width: half * 2, height: halfHeight * 2)
    }

    // measured on the iphone duo, open and closed: the status cluster's centre from the edge and the corner's foot
    private static let statusCentreInset: CGFloat = 48
    private static let statusCentreAboveBottom: CGFloat = 58
}

/// The column a vertical rail takes from the session, and how far down the window its buttons reach.
struct TabRailExtent: Equatable {
    let edge: HorizontalEdge
    let width: CGFloat
    let end: CGFloat
}

/// Lets a bar at the foot of a session run under the rail's column once it sits below the last button.
struct ClearOfTabRail: ViewModifier {
    @Environment(\.tabRail) private var rail
    @State private var top: CGFloat = 0

    func body(content: Content) -> some View {
        let reach = rail.map { top >= $0.end ? -$0.width : 0 } ?? 0
        content
            .padding(rail?.edge == .leading ? .leading : .trailing, reach)
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { top = $0 }
    }
}

private struct TabRail: View {
    let workspace: Workspace
    let showsTabs: Bool
    let onEnd: (CGFloat) -> Void
    static let heightWithTabs: CGFloat = 3 * 44 + 4 * 8 + 8 + 56
    @Environment(\.splitLayout) private var splitLayout
    @Namespace private var selection

    var body: some View {
        VStack(spacing: 8) {
            if !splitLayout {
                SessionsBackButton(workspace: workspace)
            } else if workspace.sidebarHidden {
                SidebarToggleButton(workspace: workspace)
            }
            if showsTabs {
                ViewThatFits(in: .vertical) {
                    tabs
                    ScrollView(.vertical, showsIndicators: false) { tabs }
                        .scrollClipDisabled(false)
                }
                .chromeGlass(in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .transition(.opacity)
            }
            if let tab = workspace.selected {
                SessionButtons(workspace: workspace, tab: tab)
            }
            ChromeIconButton(systemImage: "plus", label: "New Session") { workspace.showsHostPicker = true }
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { onEnd($0) }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .animation(.spring(duration: 0.3, bounce: 0.18), value: workspace.selectedID)
    }

    private var tabs: some View {
        VStack(spacing: 2) {
            ForEach(workspace.sessions, id: \.id) { tab in
                RailTab(tab: tab, selected: tab.id == workspace.selectedID, workspace: workspace, namespace: selection)
            }
        }
        .padding(3)
    }
}

private struct RailTab: View {
    let tab: any TerminalTab
    let selected: Bool
    let workspace: Workspace
    let namespace: Namespace.ID

    var body: some View {
        VStack(spacing: 4) {
            TabStatusMark(tab: tab, dotSize: 7, markSize: 14)
            Text(tab.title)
                .font(.system(size: 11, design: .monospaced))
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .foregroundStyle(selected ? Chrome.text : Chrome.secondaryText)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, minHeight: 50)
        .background {
            if selected {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Chrome.text.opacity(0.13))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Chrome.text.opacity(0.08), lineWidth: 0.5))
                    .matchedGeometryEffect(id: "selected-tab", in: namespace)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture {
            guard !selected else { return }
            Haptics.select()
            workspace.select(tab)
        }
        .sessionDrag(tab)
        .chromeContextMenu {
            workspace.windowMenuItems(for: tab) + [
                ChromeMenuItem(title: "Close Session", systemImage: "xmark", role: .destructive) { workspace.close(tab) },
            ]
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

private struct FloatingTopBar<Bar: View>: ViewModifier {
    @ViewBuilder let bar: Bar

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.safeAreaBar(edge: .top, spacing: 0) { bar }
        } else {
            content.safeAreaInset(edge: .top, spacing: 0) {
                bar.background(Chrome.terminalBackground.opacity(0.92).ignoresSafeArea(edges: [.top, .horizontal]))
            }
        }
    }
}

private struct TabStrip: View {
    let workspace: Workspace
    @Environment(\.splitLayout) private var splitLayout
    @State private var atTop = false
    @State private var frame = CGRect.zero
    @State private var origin = CGPoint.zero
    @Namespace private var selection

    var body: some View {
        let shift = besideSidebar
        ToolbarVerticalEdgeReader { rail in
            strip(rail: rail)
                .padding(.top, max(0, shift))
                .offset(y: min(0, shift))
        }
        .onGeometryChange(for: Bool.self) { $0.safeAreaInsets.top < 1 } action: { atTop = $0 }
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin = $0 }
        .background(WindowFrameProbe(origin: origin) { if frame != $0 { frame = $0 } })
    }

    private var besideSidebar: CGFloat {
        guard splitLayout, !workspace.sidebarHidden, let centre = workspace.sidebarBarCentre, frame.height > 0 else { return 0 }
        return centre - (Chrome.Metrics.target + 8) / 2 - frame.minY
    }

    // beside a vertical bar the strip reaches the top edge, so its outer end clears the display's corner
    private func strip(rail: HorizontalEdge?) -> some View {
        let leadingCorner = atTop && rail == .trailing && (!splitLayout || workspace.sidebarHidden)
        let trailingCorner = atTop && rail == .leading
        return HStack(spacing: 6) {
            if !splitLayout {
                SessionsBackButton(workspace: workspace)
            } else if workspace.sidebarHidden {
                SidebarToggleButton(workspace: workspace)
            }
            tabs
            if let tab = workspace.selected {
                SessionButtons(workspace: workspace, tab: tab)
            }
            ChromeIconButton(systemImage: "plus", label: "New Session") { workspace.showsHostPicker = true }
        }
        .padding(.horizontal, 6)
        .padding(.leading, leadingCorner ? Chrome.Metrics.cornerClearance : 0)
        .padding(.trailing, trailingCorner ? Chrome.Metrics.cornerClearance : 0)
        .windowControlsOffset()
        .frame(height: Chrome.Metrics.target + 8)
    }

    private var tabs: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(workspace.sessions, id: \.id) { tab in
                        SessionTab(tab: tab, selected: tab.id == workspace.selectedID, workspace: workspace, namespace: selection)
                            .id(tab.id)
                    }
                }
                .padding(3)
            }
            .scrollClipDisabled(false)
            .clipShape(Capsule())
            .chromeGlassCapsule()
            .onChange(of: workspace.selectedID) { _, id in
                guard let id else { return }
                withAnimation(.snappy) { proxy.scrollTo(id) }
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.spring(duration: 0.3, bounce: 0.18), value: workspace.selectedID)
    }
}

private struct SessionTab: View {
    let tab: any TerminalTab
    let selected: Bool
    let workspace: Workspace
    let namespace: Namespace.ID

    var body: some View {
        HStack(spacing: 7) {
            TabStatusMark(tab: tab, dotSize: 7, markSize: 14)
            Text(tab.title)
                .font(Chrome.Typeface.label)
                .lineLimit(1)
                .frame(maxWidth: 150)
            if selected {
                Button {
                    Haptics.tap()
                    withAnimation(.snappy) { workspace.close(tab) }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Chrome.secondaryText)
                        .frame(width: 22, height: 22)
                        .background(Chrome.chipFill, in: Circle())
                        .frame(width: 32, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close \(tab.title)")
                .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
        }
        .foregroundStyle(selected ? Chrome.text : Chrome.secondaryText)
        .padding(.leading, 12)
        .padding(.trailing, selected ? 0 : 12)
        .frame(height: 36)
        .background {
            if selected {
                Capsule()
                    .fill(Chrome.text.opacity(0.13))
                    .overlay(Capsule().strokeBorder(Chrome.text.opacity(0.08), lineWidth: 0.5))
                    .matchedGeometryEffect(id: "selected-tab", in: namespace)
            }
        }
        .contentShape(Capsule())
        .onTapGesture {
            guard !selected else { return }
            Haptics.select()
            workspace.select(tab)
        }
        .sessionDrag(tab)
        .chromeContextMenu {
            workspace.windowMenuItems(for: tab) + [
                ChromeMenuItem(title: "Close Session", systemImage: "xmark", role: .destructive) { workspace.close(tab) },
            ]
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

private struct SessionScreen: View {
    let session: SSHTerminalSession
    private let preferences = TerminalPreferences.shared

    var body: some View {
        VStack(spacing: 0) {
            StatusBar(session: session)
            ReconnectBanner(session: session)
            IntegrationBanner(session: session)
            ZStack {
                Chrome.terminalBackground.ignoresSafeArea()
                if session.usesBlocks {
                    BlockSessionScreen(session: session)
                } else {
                    TerminalRepresentable(surface: session.surface, fontSize: preferences.fontSize)
                }
            }
        }
        .overlay { SessionPromptView(session: session) }
        .animation(.snappy(duration: 0.25), value: session.prompt == nil)
        .animation(.snappy(duration: 0.25), value: session.state)
    }
}

private struct IntegrationBanner: View {
    let session: SSHTerminalSession

    var body: some View {
        if let activity = session.integrationActivity {
            row {
                ProgressView().controlSize(.small)
                Text(activity)
                    .font(Chrome.Typeface.caption)
                    .foregroundStyle(Chrome.text)
                    .lineLimit(2)
                Spacer(minLength: 8)
            }
        } else if let notice = session.integrationNotice {
            row {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(Chrome.secondaryText)
                Text(notice.text)
                    .font(Chrome.Typeface.caption)
                    .foregroundStyle(Chrome.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if notice.offersDecline {
                    Button("Never") { session.dismissIntegrationNotice(forever: true) }
                        .buttonStyle(ChromeButtonStyle(compact: true))
                        .accessibilityLabel("Never for This Host")
                }
                Button("Dismiss") { session.dismissIntegrationNotice(forever: false) }
                    .buttonStyle(ChromeButtonStyle(compact: true))
            }
        }
    }

    private func row<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 10) { content() }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
            .background(Chrome.topBar.ignoresSafeArea(edges: .horizontal))
            .overlay(alignment: .bottom) { Chrome.divider.frame(height: 1) }
            .transition(.move(edge: .top).combined(with: .opacity))
    }
}

private struct StatusBar: View {
    let session: SSHTerminalSession

    private var label: (text: String, color: Color)? {
        switch session.state {
        case .idle: ("Idle", Chrome.secondaryText)
        case .connecting: ("Connecting", Chrome.warning)
        case .connected, .disconnected, .failed: nil
        }
    }

    var body: some View {
        if let label {
            HStack(spacing: 8) {
                if case .connecting = session.state {
                    ProgressView().controlSize(.mini)
                } else {
                    StatusDot(color: label.color, size: 6)
                }
                Text(label.text)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(label.color)
                Text(session.subtitle)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Chrome.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .padding(.horizontal, 14)
            .frame(height: 30)
            .chromeGlassCapsule()
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}

private struct ReconnectBanner: View {
    let session: SSHTerminalSession

    private var message: String? {
        switch session.state {
        case .disconnected(let message), .failed(let message): message
        default: nil
        }
    }

    var body: some View {
        if let message {
            HStack(spacing: 10) {
                Image(systemName: "bolt.horizontal.circle")
                    .foregroundStyle(Chrome.failure)
                Text(message)
                    .font(Chrome.Typeface.caption)
                    .foregroundStyle(Chrome.text)
                    .lineLimit(2)
                Spacer(minLength: 8)
                Button("Reconnect") {
                    Haptics.tap()
                    session.reconnect()
                }
                .buttonStyle(ChromeButtonStyle(kind: .prominent, compact: true))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(Chrome.topBar.ignoresSafeArea(edges: .horizontal))
            .overlay(alignment: .bottom) { Chrome.divider.frame(height: 1) }
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}

private struct WindowFrameProbe: UIViewRepresentable {
    // a view that only moves is not laid out again, so a new origin is what asks for another measurement
    let origin: CGPoint
    let report: (CGRect) -> Void

    func makeUIView(context: Context) -> WindowFrameProbeView {
        let view = WindowFrameProbeView()
        view.isUserInteractionEnabled = false
        view.report = report
        return view
    }

    func updateUIView(_ view: WindowFrameProbeView, context: Context) {
        view.report = report
        view.measure()
    }
}

final class WindowFrameProbeView: UIView {
    var report: ((CGRect) -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
        measure()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        measure()
    }

    func measure() {
        // swiftui asks before it has moved the view, so the frame is only right on the next turn
        DispatchQueue.main.async { [weak self] in
            guard let self, let window else { return }
            report?(convert(bounds, to: window))
        }
    }
}
