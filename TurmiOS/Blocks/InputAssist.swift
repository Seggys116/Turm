import SwiftUI
import TurmCore

struct InputAssistStrip<Session: BlockSession>: View {
    let session: Session
    @Binding var text: String

    private var shortcutMatches: [Shortcut] {
        guard session.supportsShortcuts else { return [] }
        return Array(InputAssist.matches(in: text, shortcuts: session.shortcuts).prefix(InputAssist.maxShortcuts))
    }

    private var remainder: (full: String, rest: String)? {
        guard session.runningBlock == nil, InputAssist.token(in: text) == nil || !session.supportsShortcuts,
              let full = InputAssist.suggestion(for: text, commands: session.commands),
              let rest = InputAssist.remainder(of: full, after: text)
        else { return nil }
        return (full, rest)
    }

    @ViewBuilder
    var body: some View {
        if session.runningBlock == nil, !shortcutMatches.isEmpty {
            strip { shortcutChips(shortcutMatches) }
        } else if let remainder {
            strip { acceptChip(full: remainder.full, rest: remainder.rest) }
        }
    }

    private func strip<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView(.horizontal) {
            ChromeGlassGroup(spacing: 6) {
                HStack(spacing: 6) { content() }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 2)
            }
        }
        .scrollIndicators(.hidden)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private func shortcutChips(_ shortcuts: [Shortcut]) -> some View {
        ForEach(shortcuts) { shortcut in
            Button {
                text = InputAssist.apply(shortcut, to: text)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: shortcut.kind.symbol)
                        .imageScale(.small)
                        .foregroundStyle(Chrome.secondaryText)
                    Text(shortcut.token)
                        .foregroundStyle(Chrome.text)
                        .lineLimit(1)
                        .fixedSize()
                    Text(detail(of: shortcut))
                        .foregroundStyle(Chrome.secondaryText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: 140, alignment: .leading)
                }
                .font(.system(.footnote, design: .monospaced))
                .padding(.horizontal, 11)
                .frame(minHeight: 34)
                .contentShape(Capsule())
                .chromeGlassCapsule(interactive: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(shortcut.kind.title) shortcut \(shortcut.token)")
            .accessibilityHint(detail(of: shortcut))
        }
    }

    private func acceptChip(full: String, rest: String) -> some View {
        Button {
            text = full
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "arrow.right.to.line")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Chrome.secondaryText)
                Text("\(Text(String(full.dropLast(rest.count))).foregroundStyle(Chrome.secondaryText))\(Text(rest).foregroundStyle(Chrome.text))")
                    .font(.system(.footnote, design: .monospaced))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: 240, alignment: .leading)
                Text("tab")
                    .font(.system(.caption2, design: .monospaced).weight(.medium))
                    .foregroundStyle(Chrome.secondaryText)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Chrome.chipFill, in: RoundedRectangle(cornerRadius: 4))
            }
            .padding(.horizontal, 11)
            .frame(minHeight: 34)
            .contentShape(Capsule())
            .chromeGlassCapsule(interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Accept suggestion \(full)")
    }

    private func detail(of shortcut: Shortcut) -> String {
        let name = shortcut.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty, name != shortcut.key { return name }
        return shortcut.value.replacingOccurrences(of: "\n", with: " ")
    }
}
