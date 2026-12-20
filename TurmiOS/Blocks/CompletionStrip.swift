import SwiftUI
import TurmCore

struct CompletionStrip: View {
    let reply: CompletionReply
    let pick: (CompanionCompletion) -> Void
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            ScrollView(.horizontal) {
                ChromeGlassGroup(spacing: 6) {
                    HStack(spacing: 6) {
                        ForEach(Array(reply.items.enumerated()), id: \.offset) { _, item in
                            chip(item)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 2)
                }
            }
            .scrollIndicators(.hidden)
            .mask(EdgeFade())
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Chrome.secondaryText)
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ChromePressStyle())
            .accessibilityLabel("Close Completions")
            .padding(.trailing, 6)
        }
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private func chip(_ item: CompanionCompletion) -> some View {
        Button {
            Haptics.select()
            pick(item)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: item.symbol)
                    .imageScale(.small)
                    .foregroundStyle(Chrome.secondaryText)
                Text(item.display)
                    .foregroundStyle(Chrome.text)
                    .lineLimit(1)
                    .fixedSize()
                if let detail = item.detail, !detail.isEmpty {
                    Text(detail.count > 24 ? detail.prefix(23) + "…" : detail)
                        .foregroundStyle(Chrome.secondaryText)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .font(.system(.footnote, design: .monospaced))
            .padding(.horizontal, 11)
            .frame(minHeight: 34)
            .contentShape(Capsule())
            .chromeGlassCapsule(interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.detail.map { "\(item.display), \($0)" } ?? item.display)
    }
}

struct ProjectActionBar: View {
    let actions: [CompanionAction]
    let run: (CompanionAction) -> Void

    private var featured: [CompanionAction] {
        let shown = actions.filter(\.featured)
        return shown.isEmpty ? Array(actions.prefix(3)) : shown
    }

    var body: some View {
        HStack(spacing: 6) {
            ScrollView(.horizontal) {
                ChromeGlassGroup(spacing: 6) {
                    HStack(spacing: 6) {
                        ForEach(featured) { action in
                            Button {
                                Haptics.tap()
                                run(action)
                            } label: {
                                Label(action.title, systemImage: action.symbol)
                                    .labelStyle(.titleAndIcon)
                                    .font(.system(.footnote, design: .rounded).weight(.medium))
                                    .lineLimit(1)
                                    .fixedSize()
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 34)
                                    .foregroundStyle(Chrome.text)
                                    .contentShape(Capsule())
                                    .chromeGlassCapsule(interactive: true)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(action.command)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 2)
                }
            }
            .scrollIndicators(.hidden)
            .mask(EdgeFade())
            if actions.count > featured.count {
                ChromeMenuTrigger(items: menu) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Chrome.text)
                        .frame(width: 34, height: 34)
                        .chromeGlass(in: Circle(), interactive: true)
                        .contentShape(Circle())
                }
                .accessibilityLabel("More Project Actions")
                .padding(.trailing, 12)
            }
        }
    }

    private func menu() -> [ChromeMenuItem] {
        var items: [ChromeMenuItem] = []
        var group: String?
        for action in actions {
            if action.group != group {
                let heading = ChromeMenuItem.note(action.group)
                items.append(group == nil ? heading : heading.separatedFromPrevious())
                group = action.group
            }
            items.append(ChromeMenuItem(title: action.title, systemImage: action.symbol) { run(action) })
        }
        return items
    }
}

// fades chips into the edges so a scrolled row never ends on a hard cut
private struct EdgeFade: View {
    var body: some View {
        HStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing).frame(width: 10)
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 18)
        }
    }
}
