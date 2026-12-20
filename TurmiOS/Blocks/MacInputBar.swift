import SwiftUI
import TurmCore

struct MacInputBar<Session: BlockSession>: View {
    let session: Session
    let fontSize: Double
    @State private var command = ""
    @State private var recalled: Int?
    @State private var draft = ""
    @State private var focus = CommandFieldFocus()
    @State private var completion: CompletionReply?
    @State private var completionRequest = 0
    @State private var actions: [CompanionAction] = []

    private var canRecallOlder: Bool {
        (recalled ?? -1) + 1 < session.commands.count
    }

    private var running: Bool {
        session.phase != .ready
    }

    private var suggestion: String? {
        if session.supportsShortcuts, InputAssist.token(in: command) != nil { return nil }
        return InputAssist.suggestion(for: command, commands: session.commands)
    }

    var body: some View {
        let suggestion = suggestion
        VStack(alignment: .leading, spacing: 8) {
            if !running {
                if let completion {
                    CompletionStrip(reply: completion, pick: pick, dismiss: { self.completion = nil })
                } else {
                    InputAssistStrip(session: session, text: $command)
                }
                chips
                if !actions.isEmpty {
                    ProjectActionBar(actions: actions, run: run)
                        .padding(.horizontal, -12)
                }
            }
            ChromeGlassGroup(spacing: 8) {
                HStack(alignment: .bottom, spacing: 8) {
                    composer(suggestion: suggestion)
                    if running {
                        interruptButton
                    } else {
                        sendButton
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .bottom) {
            LinearGradient(
                stops: [
                    .init(color: Chrome.terminalBackground.opacity(0), location: 0),
                    .init(color: Chrome.terminalBackground.opacity(0.94), location: 0.22),
                    .init(color: Chrome.terminalBackground, location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea(.container, edges: [.bottom, .horizontal])
            .allowsHitTesting(false)
        }
        .animation(.spring(duration: 0.28, bounce: 0.12), value: running)
        .animation(.snappy(duration: 0.2), value: completion)
        .onChange(of: command) { _, text in
            if let shown = completion, shown.line != text { completion = nil }
        }
        .task(id: session.supportsActions ? session.directory : nil) {
            guard session.supportsActions, !session.directory.isEmpty else {
                actions = []
                return
            }
            actions = (try? await session.actions()) ?? []
        }
    }

    // one match is typed straight in; several fill what they share and stay offered, as tab does in a shell
    private func complete() {
        guard session.supportsCompletion, !running else { return }
        let line = command
        let cursor = focus.cursor ?? line.utf16.count
        completionRequest += 1
        let request = completionRequest
        Task {
            let reply = try? await session.complete(line: line, cursor: cursor)
            guard request == completionRequest else { return }
            guard let reply, command == line, !reply.items.isEmpty else {
                Haptics.warn()
                return
            }
            if reply.items.count == 1 {
                pick(reply.items[0], from: reply)
            } else if let shared = reply.commonInsert,
                      let filled = reply.applying(CompanionCompletion(insert: shared, display: shared, symbol: "")) {
                command = filled.text
                focus.placeCursor(at: filled.cursor)
                completion = CompletionReply(line: filled.text, start: reply.start, end: filled.cursor, items: reply.items)
            } else {
                completion = reply
            }
        }
    }

    private func pick(_ item: CompanionCompletion) {
        guard let completion else { return }
        pick(item, from: completion)
    }

    private func pick(_ item: CompanionCompletion, from reply: CompletionReply) {
        guard command == reply.line, let applied = reply.applying(item) else { return }
        completion = nil
        command = applied.text
        focus.placeCursor(at: applied.cursor)
    }

    private func run(_ action: CompanionAction) {
        guard !running else { return }
        session.submit(action.command)
    }

    private func composer(suggestion: String?) -> some View {
        VStack(spacing: 0) {
            if running, let progress = session.runningBlock?.progress {
                BlockProgressStrip(report: progress)
                    .clipShape(Capsule())
                    .padding(.horizontal, 18)
                    .padding(.top, 5)
            }
            HStack(spacing: 4) {
                // the field stays mounted in both phases so the keyboard never dismisses
                ZStack(alignment: .leading) {
                    CommandField(
                        text: $command, fontSize: fontSize, running: running, focus: focus,
                        onSubmit: send, onRecall: recall, onBytes: session.input,
                        kittyFlags: { session.runningBlock?.kittyFlags ?? 0 },
                        suggestion: suggestion,
                        onAcceptSuggestion: { if let suggestion { command = suggestion } },
                        onTab: complete
                    )
                    .frame(minHeight: 40)
                    .opacity(running ? 0 : 1)
                    .allowsHitTesting(!running)
                    if running { runningLabel }
                }
                if !running {
                    recallButton("chevron.up", label: "Previous Command", enabled: canRecallOlder) { recall(-1) }
                    recallButton("chevron.down", label: "Next Command", enabled: recalled != nil) { recall(1) }
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 6)
            .padding(.vertical, 2)
        }
        .frame(minHeight: 46)
        .chromeGlass(in: RoundedRectangle(cornerRadius: 23, style: .continuous))
    }

    private var sendButton: some View {
        Button(action: send) {
            Image(systemName: "arrow.up")
                .font(.system(size: 16, weight: .bold))
                .frame(width: 46, height: 46)
        }
        .buttonStyle(GlassButtonStyle(kind: command.isEmpty ? .plain : .prominent, circle: true))
        .disabled(command.isEmpty)
        .accessibilityLabel("Send")
    }

    private var runningLabel: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            if let started = session.runningBlock?.startedAt {
                TimelineView(.periodic(from: started, by: 1)) { timeline in
                    Text(MacBlock.formatDuration(timeline.date.timeIntervalSince(started)))
                        .font(.system(.footnote, design: .monospaced).weight(.semibold))
                        .foregroundStyle(Chrome.text)
                        .monospacedDigit()
                }
            }
            Text("Keys go to the program")
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(Chrome.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { focus.activate() }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows the keyboard")
    }

    private var interruptButton: some View {
        Button {
            Haptics.warn()
            session.interrupt()
        } label: {
            Label("Stop", systemImage: "stop.fill")
                .labelStyle(.titleAndIcon)
                .frame(height: 46)
        }
        .buttonStyle(GlassButtonStyle(kind: .destructive))
        .accessibilityLabel("Interrupt")
    }

    @ViewBuilder
    private var chips: some View {
        if !session.location.isEmpty {
            ChipFlow(spacing: 6) {
                if let remote = session.remoteLabel {
                    HostChip(host: remote)
                    staticFolder
                } else if !session.directory.isEmpty {
                    FolderChip(session: session, path: session.directory, label: session.location)
                } else {
                    staticFolder
                }
                if let branch = session.branch, session.remoteLabel == nil {
                    BranchChip(session: session, branch: branch)
                }
                if let environment = session.activeEnvironment {
                    EnvironmentChip(session: session, environment: environment)
                }
            }
        }
    }

    private var staticFolder: some View {
        HStack(spacing: 4) {
            Image(systemName: "folder").imageScale(.small)
            Text(session.location).lineLimit(1).truncationMode(.head)
        }
        .chipStyle()
    }

    private func recallButton(_ symbol: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(enabled ? Chrome.text : Chrome.secondaryText.opacity(0.6))
                .frame(width: 34, height: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(ChromePressStyle())
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func recall(_ step: Int) {
        let history = session.commands
        if step < 0 {
            let next = (recalled ?? -1) + 1
            guard next < history.count else { return }
            if recalled == nil { draft = command }
            recalled = next
            command = history[next]
        } else {
            guard let current = recalled else { return }
            if current == 0 {
                recalled = nil
                command = draft
            } else {
                recalled = current - 1
                command = history[current - 1]
            }
        }
    }

    private func send() {
        let text = command
        guard !text.isEmpty else { return }
        command = ""
        draft = ""
        recalled = nil
        session.submit(text)
    }
}
