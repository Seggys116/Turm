import SwiftUI
import TurmCore

struct TabletopDeck<Session: BlockSession>: View {
    let session: Session
    let fontSize: Double

    private var ready: Bool { session.phase == .ready }

    private var recent: [String] {
        var seen = Set<String>()
        return session.commands.filter { seen.insert($0).inserted }.prefix(8).map { $0 }
    }

    private var commandShortcuts: [Shortcut] {
        session.shortcuts.filter { $0.kind == .command }.prefix(8).map { $0 }
    }

    var body: some View {
        VStack(spacing: 0) {
            MacInputBar(session: session, fontSize: fontSize)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !recent.isEmpty {
                        group("Recent") {
                            ForEach(recent, id: \.self) { command in
                                rerun(command, systemImage: "arrow.clockwise", label: command)
                            }
                        }
                    }
                    if !commandShortcuts.isEmpty {
                        group("Shortcuts") {
                            ForEach(commandShortcuts, id: \.key) { shortcut in
                                rerun(shortcut.token, systemImage: shortcut.kind.symbol, label: shortcut.token)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(Chrome.Typeface.section)
                .tracking(0.6)
                .foregroundStyle(Chrome.secondaryText)
            ChipFlow(spacing: 8) { content() }
        }
    }

    private func rerun(_ command: String, systemImage: String, label: String) -> some View {
        Button {
            Haptics.tap()
            session.submit(command)
        } label: {
            Label {
                Text(label).lineLimit(1).truncationMode(.tail)
            } icon: {
                Image(systemName: systemImage).imageScale(.small)
            }
            .font(.system(.footnote, design: .monospaced).weight(.medium))
            .frame(maxWidth: 260)
        }
        .buttonStyle(GlassButtonStyle())
        .disabled(!ready)
        .accessibilityLabel("Run \(command)")
    }
}
