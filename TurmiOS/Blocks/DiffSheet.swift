import SwiftUI
import TurmCore

struct DiffSheet<Session: BlockSession>: View {
    private enum Choice: String, CaseIterable, Identifiable {
        case unstaged = "Unstaged"
        case staged = "Staged"

        var id: String { rawValue }

        var scope: CompanionDiffScope {
            switch self {
            case .unstaged: .unstaged
            case .staged: .staged
            }
        }
    }

    private struct Request: Hashable {
        var choice: Choice
        var generation: Int
    }

    private struct Loaded {
        var document: GitDiffDocument
        var truncated: Bool
    }

    let session: Session
    @Environment(\.dismiss) private var dismiss
    @State private var choice = Choice.unstaged
    @State private var generation = 0
    @State private var loaded: Loaded?
    @State private var failure: String?
    @State private var expanded: Set<String> = []

    var body: some View {
        NavigationStack {
            ChromeScroll {
                Picker("Changes", selection: $choice) {
                    ForEach(Choice.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                content
            }
            .navigationTitle("Changes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        generation += 1
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("Refresh")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task(id: Request(choice: choice, generation: generation)) { await load() }
        .chromeSheet()
    }

    @ViewBuilder
    private var content: some View {
        if let failure {
            Text(failure)
                .font(Chrome.Typeface.caption)
                .foregroundStyle(Chrome.failure)
                .padding(.horizontal, 6)
                .fixedSize(horizontal: false, vertical: true)
        } else if let loaded {
            if loaded.document.files.isEmpty {
                Text("No \(choice.rawValue.lowercased()) changes.")
                    .font(Chrome.Typeface.caption)
                    .foregroundStyle(Chrome.secondaryText)
                    .padding(.horizontal, 6)
            } else {
                summary(loaded.document)
                ForEach(loaded.document.files) { file in
                    fileGroup(file)
                }
                if loaded.truncated {
                    Text("The diff was too large to show in full. Some files or lines are missing.")
                        .font(Chrome.Typeface.caption)
                        .foregroundStyle(Chrome.secondaryText)
                        .padding(.horizontal, 6)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } else {
            ProgressView().frame(maxWidth: .infinity).padding(.vertical, 32)
        }
    }

    private func summary(_ document: GitDiffDocument) -> some View {
        let added = document.files.reduce(0) { $0 + Self.count(.added, in: $1) }
        let removed = document.files.reduce(0) { $0 + Self.count(.removed, in: $1) }
        let count = document.files.count
        return HStack(spacing: 8) {
            Text(count == 1 ? "1 file changed" : "\(count) files changed")
                .foregroundStyle(Chrome.secondaryText)
            Text("+\(added)").foregroundStyle(Color(BlockTheme.added))
            Text("-\(removed)").foregroundStyle(Chrome.failure)
        }
        .font(Chrome.Typeface.mono)
        .padding(.horizontal, 6)
        .accessibilityElement(children: .combine)
    }

    private func fileGroup(_ file: GitDiffFile) -> some View {
        let isOpen = expanded.contains(file.id)
        return ChromeGroup {
            Button {
                Haptics.select()
                withAnimation(.snappy(duration: 0.2)) {
                    if isOpen { expanded.remove(file.id) } else { expanded.insert(file.id) }
                }
            } label: {
                fileHeader(file, isOpen: isOpen)
            }
            .buttonStyle(RowPressStyle())
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(isOpen ? "Collapses the diff" : "Expands the diff")
            if isOpen {
                DiffFileBody(file: file)
            }
        }
    }

    private func fileHeader(_ file: GitDiffFile, isOpen: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Chrome.secondaryText)
                .rotationEffect(.degrees(isOpen ? 90 : 0))
                .frame(width: 12)
            VStack(alignment: .leading, spacing: 2) {
                Text(file.path)
                    .font(Chrome.Typeface.mono)
                    .foregroundStyle(Chrome.text)
                    .lineLimit(1)
                    .truncationMode(.head)
                if let caption = Self.caption(for: file) {
                    Text(caption)
                        .font(Chrome.Typeface.caption)
                        .foregroundStyle(Chrome.secondaryText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                Text("+\(Self.count(.added, in: file))").foregroundStyle(Color(BlockTheme.added))
                Text("-\(Self.count(.removed, in: file))").foregroundStyle(Chrome.failure)
            }
            .font(Chrome.Typeface.mono)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func load() async {
        loaded = nil
        failure = nil
        do {
            let result = try await session.diff(scope: choice.scope)
            guard !Task.isCancelled else { return }
            let document = GitDiffParser.parse(result.text)
            expanded = Set(document.files.filter { $0.shownLines <= 300 }.map(\.id))
            loaded = Loaded(document: document, truncated: result.truncated)
        } catch {
            guard !Task.isCancelled else { return }
            failure = (error as? MacRequestError)?.text ?? error.localizedDescription
        }
    }

    private static func count(_ kind: GitDiffLineKind, in file: GitDiffFile) -> Int {
        file.hunks.reduce(0) { total, hunk in total + hunk.lines.filter { $0.kind == kind }.count }
    }

    private static func caption(for file: GitDiffFile) -> String? {
        switch file.status {
        case .added: "Added"
        case .deleted: "Deleted"
        case .binary: "Binary"
        case .renamed: file.oldPath.map { "Renamed from \($0)" } ?? "Renamed"
        case .modified: nil
        }
    }
}

private struct DiffFileBody: View {
    let file: GitDiffFile
    @State private var width: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if file.hunks.isEmpty {
                Text(file.status == .binary ? "Binary file changed." : "No content changes.")
                    .font(Chrome.Typeface.caption)
                    .foregroundStyle(Chrome.secondaryText)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
            } else {
                ScrollView(.horizontal) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(file.hunks) { hunk in
                            row(prefix: "", text: hunk.header, color: Chrome.secondaryText, fill: Chrome.chipFill)
                            ForEach(Array(hunk.lines.enumerated()), id: \.offset) { _, line in
                                diffLine(line)
                            }
                        }
                    }
                    .frame(minWidth: width, alignment: .leading)
                }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            }
            if file.truncated {
                Text("Showing the first \(file.shownLines) lines of this file.")
                    .font(Chrome.Typeface.caption)
                    .foregroundStyle(Chrome.secondaryText)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func diffLine(_ line: GitDiffLine) -> some View {
        switch line.kind {
        case .added:
            row(prefix: "+", text: line.text, color: Color(BlockTheme.added), fill: Color(BlockTheme.added).opacity(0.14))
        case .removed:
            row(prefix: "-", text: line.text, color: Chrome.failure, fill: Chrome.failure.opacity(0.14))
        case .context:
            row(prefix: " ", text: line.text, color: Chrome.text, fill: .clear)
        }
    }

    private func row(prefix: String, text: String, color: Color, fill: Color) -> some View {
        Text(prefix + text)
            .font(Chrome.Typeface.mono)
            .foregroundStyle(color)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 12)
            .padding(.vertical, 1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill, in: Rectangle())
    }
}
