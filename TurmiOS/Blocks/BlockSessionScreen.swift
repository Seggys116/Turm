import SwiftUI
import TurmCore

struct BlockSessionScreen<Session: BlockSession>: View {
    @Bindable var session: Session
    private let preferences = TerminalPreferences.shared
    @State private var fold: ClosedRange<CGFloat>?
    @State private var height: CGFloat = 0
    @Environment(\.blockFind) private var find

    private var finding: Bool {
        guard let find, let id = (session as? any TerminalTab)?.id else { return false }
        return find.sessionID == id
    }

    var body: some View {
        content
            .background(Chrome.terminalBackground.ignoresSafeArea())
            .safeAreaInset(edge: .top, spacing: 0) { banner }
            .sheet(item: $session.editor) { target in
                ShortcutEditorSheet(session: session, target: target)
            }
            .sheet(isPresented: $session.showsBranches) {
                BranchSheet(session: session)
            }
            .sheet(isPresented: filesPresented) {
                if let path = session.files {
                    SessionFilesSheet(session: session, root: path)
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        if let surface = session.fullScreen {
            TerminalRepresentable(surface: surface, fontSize: preferences.fontSize)
        } else if let fold = tabletopFold {
            VStack(spacing: 0) {
                MacBlockList(session: session, fontSize: preferences.fontSize)
                    .frame(height: fold.lowerBound)
                Color.clear.frame(height: fold.upperBound - fold.lowerBound)
                TabletopDeck(session: session, fontSize: preferences.fontSize)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
            .ignoresSafeArea(.keyboard)
            .measuringFold(into: $fold, height: $height)
        } else {
            MacBlockList(session: session, fontSize: preferences.fontSize)
                .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
                .measuringFold(into: $fold, height: $height)
        }
    }

    // only when both halves have room: a slim band near an edge is not a stand to work on
    private var tabletopFold: ClosedRange<CGFloat>? {
        guard session.acceptsInput, let fold, fold.lowerBound >= 180, height - fold.upperBound >= 180 else { return nil }
        return fold
    }

    @ViewBuilder
    private var bottomBar: some View {
        if session.acceptsInput, !finding {
            MacInputBar(session: session, fontSize: preferences.fontSize)
                .modifier(ClearOfTabRail())
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    @ViewBuilder
    private var banner: some View {
        switch session.banner {
        case .progress(let text):
            note(text, progress: true)
        case .problem(let text, let systemImage):
            note(text, systemImage: systemImage)
        case .notice(let text):
            Button(action: session.dismissNotice) {
                note(text, systemImage: "exclamationmark.circle")
            }
            .buttonStyle(.plain)
        case nil:
            EmptyView()
        }
    }

    private func note(_ text: String, systemImage: String? = nil, progress: Bool = false) -> some View {
        HStack(spacing: 8) {
            if progress { ProgressView().controlSize(.small) }
            if let systemImage { Image(systemName: systemImage) }
            Text(text).lineLimit(2)
            Spacer(minLength: 0)
        }
        .font(.footnote)
        .foregroundStyle(Chrome.text)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
        .background(Chrome.statusBar.ignoresSafeArea(edges: .horizontal))
        .overlay(alignment: .bottom) { Chrome.divider.frame(height: 1) }
    }

    private var filesPresented: Binding<Bool> {
        Binding(get: { session.files != nil }, set: { if !$0 { session.files = nil } })
    }
}

private extension View {
    func measuringFold(into fold: Binding<ClosedRange<CGFloat>?>, height: Binding<CGFloat>) -> some View {
        onGeometryChange(for: ClosedRange<CGFloat>?.self) { ReservedArea.horizontalFold(in: $0) } action: { fold.wrappedValue = $0 }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height.wrappedValue = $0 }
    }
}
