import SwiftUI
import TurmCore

enum HomeRoute: Hashable {
    case mac(String)
    case space(mac: String, space: String)
}

struct AppSidebar: View {
    @Bindable var workspace: Workspace
    let macs: MacManager
    @Binding var path: [HomeRoute]
    #if targetEnvironment(simulator)
    var hosts = DemoContent.hosts ?? SSHHostStore.shared
    #else
    var hosts = SSHHostStore.shared
    #endif
    @State private var query = ""
    @Environment(\.splitLayout) private var splitLayout

    var body: some View {
        List {
            sessionsSection
            hostsSection
            macsSection
        }
        .chromeList()
        .navigationTitle("Turm")
        .modifier(SidebarTitleMode())
        .searchable(
            text: $query,
            placement: splitLayout ? .navigationBarDrawer(displayMode: .always) : .automatic,
            prompt: "Search hosts and devices"
        )
        .modifier(BottomSearch(enabled: !splitLayout))
        .toolbar { sidebarToolbar }
        .sessionDrop(into: workspace)
        .background(SidebarBarProbe { workspace.sidebarBarCentre = $0 })
        .animation(.snappy(duration: 0.25), value: workspace.sessions.count)
    }

    @ToolbarContentBuilder
    private var sidebarToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Menu("New", systemImage: "plus") {
                Button("New Session", systemImage: "terminal") { workspace.showsHostPicker = true }
                Button("New SSH Host", systemImage: "network") { workspace.editingHost = SSHHost(key: "", hostname: "") }
                Button("Pair a Mac", systemImage: "link") { workspace.showsPairing = true }
            }
            Button("Settings", systemImage: "gearshape") { workspace.showsSettings = true }
        }
    }

    @ViewBuilder
    private var sessionsSection: some View {
        let shown = filteredSessions
        if !shown.isEmpty {
            Section("Open Sessions") {
                ForEach(shown, id: \.id) { tab in
                    Button {
                        workspace.select(tab)
                    } label: {
                        SessionRow(tab: tab)
                    }
                    .buttonStyle(.plain)
                    .chromeListRow(selected: workspace.selectedID == tab.id)
                    .sessionDrag(tab)
                    .swipeActions(edge: .trailing) {
                        Button("Close", role: .destructive) { workspace.close(tab) }
                            .tint(Chrome.failure)
                    }
                    .contextMenu {
                        Button("Close Session", systemImage: "xmark", role: .destructive) { workspace.close(tab) }
                    }
                }
            }
        }
    }

    private var filteredSessions: [any TerminalTab] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return workspace.sessions }
        return workspace.sessions.filter {
            $0.title.localizedStandardContains(needle) || $0.subtitle.localizedStandardContains(needle)
        }
    }

    private var macsSection: some View {
        Section {
            if visibleMacs.isEmpty {
                Button("Pair a Mac", systemImage: "link") { workspace.showsPairing = true }
                    .buttonStyle(.plain)
                    .chromeListRow()
            } else {
                ForEach(visibleMacs) { entry in
                    if let connection = macs.connection(for: entry.id) {
                        Button {
                            path.append(.mac(entry.id))
                        } label: {
                            HStack(spacing: 8) {
                                MacRow(mac: entry)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .buttonStyle(.plain)
                        .chromeListRow()
                    } else {
                        Button {
                            workspace.showsPairing = true
                        } label: {
                            MacRow(mac: entry)
                        }
                        .buttonStyle(.plain)
                        .chromeListRow()
                    }
                }
            }
        } header: {
            HStack {
                Text("Mac")
                Spacer()
                Button("Pair a Mac", systemImage: "plus") { workspace.showsPairing = true }
                    .labelStyle(.iconOnly)
            }
        }
    }

    private var visibleMacs: [MacEntry] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return macs.macs }
        return macs.macs.filter {
            $0.name.localizedStandardContains(needle) || $0.detail.localizedStandardContains(needle)
        }
    }

    private var hostsSection: some View {
        Section {
            if visibleHosts.isEmpty {
                Button("Add an SSH Host", systemImage: "plus") { addHost() }
                    .buttonStyle(.plain)
                    .chromeListRow()
            } else {
                ForEach(visibleHosts) { host in
                    Button {
                        workspace.open(host)
                    } label: {
                        HostRow(host: host, connected: isConnected(host))
                    }
                    .buttonStyle(.plain)
                    .chromeListRow()
                    .swipeActions(edge: .trailing) {
                        Button("Delete", role: .destructive) { hosts.remove(host.id) }
                            .tint(Chrome.failure)
                    }
                    .swipeActions(edge: .leading) {
                        Button("Edit") { workspace.editingHost = host }
                    }
                    .contextMenu {
                        Button("Connect", systemImage: "terminal") { workspace.open(host) }
                        Button("Edit", systemImage: "pencil") { workspace.editingHost = host }
                        Button("Delete", systemImage: "trash", role: .destructive) { hosts.remove(host.id) }
                    }
                }
            }
        } header: {
            HStack {
                Text("SSH Hosts")
                Spacer()
                Button("Add SSH Host", systemImage: "plus") { addHost() }
                    .labelStyle(.iconOnly)
            }
        }
    }

    private var visibleHosts: [SSHHost] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return hosts.hosts }
        return hosts.hosts.filter {
            $0.key.localizedStandardContains(needle) || $0.hostname.localizedStandardContains(needle)
        }
    }

    private func isConnected(_ host: SSHHost) -> Bool {
        workspace.sessions.contains { ($0 as? SSHTerminalSession)?.host.id == host.id }
    }

    private func addHost() {
        workspace.editingHost = SSHHost(key: "", hostname: "")
    }
}

private struct SidebarTitleMode: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.toolbarTitleDisplayMode(.inlineLarge)
        } else {
            content.navigationBarTitleDisplayMode(.large)
        }
    }
}

// in a sidebar column a search bar at the foot covers the last rows
private struct BottomSearch: ViewModifier {
    let enabled: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26, *), enabled {
            content.toolbar {
                DefaultToolbarItem(kind: .search, placement: .bottomBar)
            }
        } else {
            content
        }
    }
}

struct HostPicker: View {
    let workspace: Workspace
    #if targetEnvironment(simulator)
    var hosts = DemoContent.hosts ?? SSHHostStore.shared
    #else
    var hosts = SSHHostStore.shared
    #endif
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
        ChromeScroll {
            ChromeSection("SSH Hosts") {
                ForEach(hosts.hosts) { host in
                    Button {
                        dismiss()
                        workspace.open(host)
                    } label: {
                        HStack {
                            HostRow(host: host)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Chrome.secondaryText)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 56)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(RowPressStyle())
                }
                ChromeActionRow("Add SSH Host", systemImage: "plus") {
                    dismiss()
                    addHost()
                }
            }
        }
        .navigationTitle("New Session")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        }
        .chromeSheet()
    }

    private func addHost() {
        workspace.editingHost = SSHHost(key: "", hostname: "")
    }
}


// the centre line of the sidebar's bar buttons in window space, so the session strip beside it can line up with it
private struct SidebarBarProbe: UIViewRepresentable {
    let report: (CGFloat?) -> Void

    func makeUIView(context: Context) -> SidebarBarProbeView {
        let view = SidebarBarProbeView()
        view.isUserInteractionEnabled = false
        view.report = report
        return view
    }

    func updateUIView(_ view: SidebarBarProbeView, context: Context) {
        view.report = report
    }
}

final class SidebarBarProbeView: UIView {
    var report: ((CGFloat?) -> Void)?
    private var reported: CGFloat??

    override func layoutSubviews() {
        super.layoutSubviews()
        measure()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        measure()
    }

    private func measure() {
        guard let window else { return }
        var row: CGFloat?
        var controller = next
        while let responder = controller, !(responder is UIViewController) { controller = responder.next }
        if let bar = (controller as? UIViewController)?.navigationController?.navigationBar, !bar.isHidden {
            row = Self.firstButton(in: bar).map { $0.convert($0.bounds, to: window).midY }
        }
        guard reported != .some(row) else { return }
        reported = .some(row)
        // layout runs inside swiftui's update, so hand the value over on the next turn
        DispatchQueue.main.async { [weak self] in self?.report?(row) }
    }

    private static func firstButton(in view: UIView) -> UIView? {
        for child in view.subviews where !(child is UISearchBar) && !child.isHidden {
            if child is UIControl, child.bounds.height >= 24, child.bounds.width >= 24 { return child }
            if let found = firstButton(in: child) { return found }
        }
        return nil
    }
}
