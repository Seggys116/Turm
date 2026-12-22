import SwiftUI
import TurmCore
import UIKit

private let inset: CGFloat = 16

struct MacBlockList<Session: BlockSession>: View {
    let session: Session
    let fontSize: Double
    @State private var position = ScrollPosition(edge: .bottom)
    @State private var follow = BottomFollow()
    @State private var opened = false
    @State private var userScrolling = false
    @State private var area = CGSize.zero
    @Environment(\.blockFind) private var find

    private var finding: Bool {
        guard let find, let id = (session as? any TerminalTab)?.id else { return false }
        return find.sessionID == id
    }

    private var matches: [UUID] {
        guard finding, let find else { return [] }
        return BlockFind.matches(session.blocks, query: find.query)
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                let matches = matches
                let current = matches.isEmpty ? nil : matches[min(find?.current ?? 0, matches.count - 1)]
                ForEach(session.blocks) { block in
                    MacBlockRow(
                        block: block, session: session, fontSize: fontSize,
                        highlight: !finding || find?.query.isEmpty != false ? nil : (block.id == current ? .current : matches.contains(block.id) ? .match : .dimmed)
                    )
                    .id(block.id)
                }
            }
        }
        .scrollPosition($position)
        .defaultScrollAnchor(.bottom, for: .initialOffset)
        .defaultScrollAnchor(.bottom, for: .alignment)
        .defaultScrollAnchor(follow.following ? .bottom : .top, for: .sizeChanges)
        .scrollDismissesKeyboard(.interactively)
        .onScrollPhaseChange { old, phase, context in
            let user = Self.isUser(phase)
            guard user || Self.isUser(old) else { return }
            userScrolling = user
            apply { $0.userScrolled(to: Self.extent(context.geometry)) }
        }
        .onScrollGeometryChange(for: ScrollExtent.self, of: Self.extent) { old, new in
            if userScrolling || (opened && Self.scrolledUp(from: old, to: new)) {
                apply { $0.userScrolled(to: new) }
            } else {
                var pin = false
                apply { pin = $0.layoutChanged(from: old, to: new) }
                if pin { position.scrollTo(edge: .bottom) }
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            area = CGSize(width: size.width - inset * 2, height: size.height)
            session.setViewport(area, fontSize: fontSize)
        }
        .onChange(of: fontSize) {
            session.setViewport(area, fontSize: fontSize)
        }
        // while the first rows are measured the offset moves by itself, which looks the same as a wheel tick upwards
        .task {
            guard (try? await Task.sleep(for: .milliseconds(700))) != nil else { return }
            opened = true
        }
        .overlay(alignment: .bottomTrailing) {
            if !follow.following {
                Button {
                    Haptics.tap()
                    jump()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.down")
                        if follow.unseen { Text("New Content") }
                    }
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Chrome.text)
                    .padding(.horizontal, follow.unseen ? 14 : 0)
                    .frame(minWidth: 40, minHeight: 40)
                    .background(Chrome.topBar, in: Capsule())
                    .overlay(Capsule().stroke(Chrome.chipStroke, lineWidth: 1))
                    .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
                }
                .buttonStyle(ChromePressStyle())
                .accessibilityLabel(follow.unseen ? "New Content, Jump to Bottom" : "Jump to Bottom")
                .padding(12)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.15), value: follow)
        .safeAreaInset(edge: .top, spacing: 0) {
            if finding, let find {
                FindBar(find: find, count: matches.count) { step in
                    let list = matches
                    guard !list.isEmpty else { return }
                    find.current = (find.current + step + list.count) % list.count
                    reveal(list[find.current])
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .onChange(of: find?.query) { _, _ in
            guard finding, let find else { return }
            find.current = max(0, matches.count - 1)
            if let last = matches.last { reveal(last) }
        }
        .animation(.snappy(duration: 0.25), value: finding)
    }

    private func reveal(_ id: UUID) {
        // stop pinning to the bottom so the match stays where it was scrolled to
        apply { $0.userScrolled(to: ScrollExtent(top: 0, height: 1, content: 2)) }
        withAnimation(.easeOut(duration: 0.25)) { position.scrollTo(id: id, anchor: .center) }
    }

    // the visible rect already accounts for the keyboard, the input bar inset and bottom alignment
    private static func extent(_ geometry: ScrollGeometry) -> ScrollExtent {
        ScrollExtent(top: geometry.visibleRect.minY, height: geometry.visibleRect.height, content: geometry.contentSize.height)
    }

    // a wheel tick can move the offset after its scroll phase already ended, and layout changes never move it alone
    private static func scrolledUp(from old: ScrollExtent, to new: ScrollExtent) -> Bool {
        new.top < old.top && new.height == old.height && new.content == old.content
    }

    private static func isUser(_ phase: ScrollPhase) -> Bool {
        phase == .tracking || phase == .interacting || phase == .decelerating
    }

    private func apply(_ change: (inout BottomFollow) -> Void) {
        var next = follow
        change(&next)
        if next != follow { follow = next }
    }

    private func jump() {
        follow.jump()
        withAnimation(.easeOut(duration: 0.2)) { position.scrollTo(edge: .bottom) }
    }
}

enum BlockHighlight {
    case current
    case match
    case dimmed
}

private struct MacBlockRow<Session: BlockSession>: View {
    let block: MacBlock
    let session: Session
    let fontSize: Double
    var highlight: BlockHighlight?

    private var rerun: (() -> Void)? {
        guard session.phase == .ready, !block.command.isEmpty else { return nil }
        return { session.submit(block.command) }
    }

    private var savedShortcut: Shortcut? {
        session.commandShortcut(for: block.command)
    }

    private var saveShortcut: (title: String, run: () -> Void)? {
        guard session.supportsShortcuts, !block.command.isEmpty, block.host == nil else { return nil }
        let title = savedShortcut == nil ? "Save as Command Shortcut" : "Edit Command Shortcut"
        return (title, { session.editor = ShortcutTarget(kind: .command(block.command)) })
    }

    private var actions: BlockActions {
        BlockActions(
            copyCommand: { UIPasteboard.general.string = block.command },
            copyOutput: { UIPasteboard.general.string = block.plainOutput },
            rerun: rerun,
            shortcutTitle: saveShortcut?.title,
            shortcut: saveShortcut?.run
        )
    }

    private func menuItems() -> [ChromeMenuItem] {
        var items = [
            ChromeMenuItem(title: "Copy Command", systemImage: "terminal", isEnabled: !block.command.isEmpty) {
                actions.copyCommand()
            },
            ChromeMenuItem(title: "Copy Output", systemImage: "doc.on.doc", isEnabled: block.hasOutput) {
                actions.copyOutput()
            },
        ]
        if let rerun = actions.rerun {
            items.append(ChromeMenuItem(title: "Run Again", systemImage: "arrow.clockwise", action: rerun))
        }
        if let save = saveShortcut {
            items.append(ChromeMenuItem(title: save.title, systemImage: "at", action: save.run).separatedFromPrevious())
        }
        return items
    }

    private var promptColor: Color {
        if block.isRunning { return Chrome.warning }
        if block.failed { return Chrome.failure }
        return block.exitCode == nil ? Chrome.secondaryText : Color(BlockTheme.added)
    }

    @ViewBuilder
    var body: some View {
        if !block.command.isEmpty || block.hasOutput {
            VStack(alignment: .leading, spacing: 6) {
                header
                if block.command.isEmpty {
                    HStack { Spacer(minLength: 0); status }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: fontSize * 0.75, weight: .heavy))
                            .foregroundStyle(promptColor)
                            .accessibilityHidden(true)
                        Text(block.command)
                            .font(.system(size: fontSize, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color(BlockTheme.text))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                        status
                    }
                }
                if block.hasOutput {
                    OutputTextView(
                        id: block.id, text: block.output, revision: block.revision, fontSize: fontSize, graphics: block.graphics,
                        actions: actions
                    )
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(block.failed ? Chrome.failure.opacity(0.07) : Color.clear)
            .overlay(alignment: .leading) {
                if block.failed { Rectangle().fill(Chrome.failure).frame(width: 2) }
            }
            .overlay(alignment: .top) {
                Rectangle().fill(Chrome.subtleDivider).frame(height: 1)
            }
            .overlay {
                if highlight == .current {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Chrome.warning, lineWidth: 1.5)
                        .padding(3)
                } else if highlight == .match {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Chrome.warning.opacity(0.35), lineWidth: 1)
                        .padding(3)
                }
            }
            .opacity(highlight == .dimmed ? 0.35 : 1)
            .contentShape(Rectangle())
            .chromeContextMenu(menuItems)
            .accessibilityElement(children: .contain)
        }
    }

    private var header: some View {
        ChipFlow(spacing: 6) {
            if let host = block.host {
                HostChip(host: host)
                staticFolder(block.directory.isEmpty ? block.location : block.directory)
            } else if !block.directory.isEmpty {
                FolderChip(session: session, path: block.directory, label: block.location.isEmpty ? block.directory : block.location)
            } else if !block.location.isEmpty {
                staticFolder(block.location)
            }
            if let git = block.git {
                BranchChip(session: session, branch: git.branch)
                GitStatsChip(session: session, git: git)
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        HStack(spacing: 6) {
            if let code = block.exitCode, code != 0 {
                Text("exit \(code)")
                    .font(.system(.caption2, design: .monospaced).weight(.semibold))
                    .foregroundStyle(Chrome.failure)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Chrome.failure.opacity(0.14), in: Capsule())
            }
            if let target = block.connectedTo {
                statusText("connected to \(target)", color: Color(BlockTheme.added))
            } else if let duration = block.duration {
                statusText(MacBlock.formatDuration(duration), color: Chrome.secondaryText)
            } else if block.isRunning {
                // the spinner has no baseline, so only the text lines up with the command
                statusText("running", color: Chrome.secondaryText)
                    .padding(.leading, 20)
                    .overlay(alignment: .leading) { ProgressView().controlSize(.mini) }
            }
        }
        .fixedSize()
    }

    private func staticFolder(_ text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "folder").imageScale(.small)
            Text(text).lineLimit(1).truncationMode(.head)
        }
        .chipStyle()
    }

    private func statusText(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(.caption2, design: .monospaced))
            .foregroundStyle(color)
            .lineLimit(1)
    }
}

private struct FindBar: View {
    @Bindable var find: BlockFind
    let count: Int
    let step: (Int) -> Void
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Chrome.secondaryText)
                TextField("Find in session", text: $find.query)
                    .font(Chrome.Typeface.monoBody)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .focused($focused)
                    .onSubmit { step(-1) }
                if !find.query.isEmpty {
                    Text(count == 0 ? "No matches" : "\(find.current + 1) of \(count)")
                        .font(.system(.caption, design: .rounded).weight(.medium))
                        .foregroundStyle(Chrome.secondaryText)
                        .monospacedDigit()
                        .fixedSize()
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 40)
            .chromeGlassCapsule()
            ChromeGlassGroup(spacing: 0) {
                HStack(spacing: 0) {
                    stepButton("chevron.up", label: "Previous Match") { step(-1) }
                    stepButton("chevron.down", label: "Next Match") { step(1) }
                }
                .chromeGlassCapsule(interactive: true)
            }
            Button {
                Haptics.tap()
                find.end()
            } label: {
                Text("Done").font(Chrome.Typeface.label).padding(.horizontal, 4)
            }
            .buttonStyle(GlassButtonStyle())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background {
            LinearGradient(
                stops: [
                    .init(color: Chrome.terminalBackground, location: 0),
                    .init(color: Chrome.terminalBackground.opacity(0.94), location: 0.75),
                    .init(color: Chrome.terminalBackground.opacity(0), location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .padding(.bottom, -14)
            .allowsHitTesting(false)
        }
        .onAppear { focused = true }
    }

    private func stepButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(count == 0 ? Chrome.secondaryText : Chrome.text)
                .frame(width: 38, height: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(ChromePressStyle())
        .disabled(count == 0)
        .accessibilityLabel(label)
    }
}
