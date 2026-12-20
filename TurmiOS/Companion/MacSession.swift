import CoreGraphics
import Foundation
import Observation
import TurmCore

struct ShortcutTarget: Identifiable {
    enum Kind {
        case directory(String)
        case command(String)
    }

    let id = UUID()
    let kind: Kind
}

@Observable
final class MacSession: TerminalTab, BlockSession {
    private static let fitDelay: Duration = .milliseconds(250)

    let id: UUID
    let shell: MacShell
    private(set) var fitsDevice = false
    var editor: ShortcutTarget?
    var showsBranches = false
    var files: String?

    @ObservationIgnored private weak var connection: MacConnection?
    @ObservationIgnored private var viewport = CGSize.zero
    @ObservationIgnored private var fontSize = TerminalPreferences.defaultSize
    @ObservationIgnored private var fitTask: Task<Void, Never>?

    init(connection: MacConnection, shell: MacShell) {
        self.connection = connection
        self.shell = shell
        id = shell.id
        shell.link(to: connection)
        shell.add(self)
    }

    var phase: CompanionPhase { shell.phase }
    var hasEnded: Bool { shell.hasEnded }
    var macColumns: Int { shell.macColumns }
    var macRows: Int { shell.macRows }
    var macName: String { connection?.name ?? "Mac" }
    var link: MacConnection.State { connection?.state ?? .offline }
    var notice: String? { connection?.notice }
    var summary: SessionSummary? { connection?.summary(of: id) }
    var title: String { summary?.title ?? "Shell" }
    var subtitle: String { macName + (summary.map { "  " + $0.location } ?? "") }
    var location: String { summary?.location ?? shell.blocks.last?.location ?? "" }
    var directory: String { summary?.directory ?? shell.blocks.last?.directory ?? "" }
    var branch: String? { summary?.branch }
    var activeEnvironment: ActiveEnvironment? { summary?.environment }
    var remoteLabel: String? { summary?.remoteLabel }
    var shortcuts: [Shortcut] { connection?.shortcuts ?? [] }

    func directoryShortcut(at path: String) -> Shortcut? {
        shortcuts.first { $0.kind == .directory && $0.value == path }
    }

    func commandShortcut(for command: String) -> Shortcut? {
        let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
        return shortcuts.first { $0.kind == .command && $0.value.trimmingCharacters(in: .whitespacesAndNewlines) == trimmed }
    }

    func perform(_ work: @escaping (MacConnection) async throws -> Void) {
        guard let connection else { return }
        Task {
            do {
                try await work(connection)
            } catch {
                connection.report((error as? MacRequestError)?.text ?? error.localizedDescription)
            }
        }
    }

    func reveal(_ path: String) {
        perform { try await $0.revealInFinder(path: path) }
    }

    func removeShortcut(_ shortcut: Shortcut) {
        perform { try await $0.removeShortcut(shortcut.id) }
    }

    func changeDirectory(to path: String) {
        guard phase == .ready else { return }
        submit("cd " + Self.quoted(path))
    }

    func listFiles(in path: String) async throws -> [RemoteFileEntry] {
        guard let connection else { throw MacRequestError(text: "Not connected to \(macName).") }
        return try await connection.listFiles(of: id, path: path)
    }

    func readFile(at path: String) async throws -> Data {
        guard let connection else { throw MacRequestError(text: "Not connected to \(macName).") }
        return try await connection.readFile(of: id, path: path)
    }

    func upload(data: Data, named name: String, to directory: String) async throws {
        guard let connection else { throw MacRequestError(text: "Not connected to \(macName).") }
        let entries = try await connection.listFiles(of: id, path: directory)
        let unique = FileNames.suffixed(name, existing: Set(entries.map(\.name)))
        let path = (directory as NSString).appendingPathComponent(unique)
        try await connection.upload(of: id, data: data, to: path)
    }

    func branches() async throws -> (names: [String], current: String?) {
        guard let connection else { throw MacRequestError(text: "Not connected to \(macName).") }
        return try await connection.branches(of: id)
    }

    func diff(scope: CompanionDiffScope) async throws -> (text: String, truncated: Bool) {
        guard let connection else { throw MacRequestError(text: "Not connected to \(macName).") }
        return try await connection.diff(of: id, scope: scope)
    }

    func complete(line: String, cursor: Int) async throws -> CompletionReply {
        guard let connection else { throw MacRequestError(text: "Not connected to \(macName).") }
        return try await connection.complete(in: id, line: line, cursor: cursor)
    }

    func actions() async throws -> [CompanionAction] {
        guard let connection else { throw MacRequestError(text: "Not connected to \(macName).") }
        return try await connection.actions(of: id)
    }

    func switchBranch(to name: String) async throws -> String? {
        guard let connection else { throw MacRequestError(text: "Not connected to \(macName).") }
        return try await connection.switchBranch(of: id, to: name)
    }

    func shortcutInfo(for target: ShortcutTarget) async throws -> (existing: Shortcut?, draft: Shortcut) {
        guard let connection else { throw MacRequestError(text: "Not connected to \(macName).") }
        switch target.kind {
        case .directory(let path): return try await connection.directoryShortcut(path: path)
        case .command(let command): return try await connection.commandShortcut(command: command)
        }
    }

    func save(_ shortcut: Shortcut) async throws {
        guard let connection else { throw MacRequestError(text: "Not connected to \(macName).") }
        try await connection.saveShortcut(shortcut)
    }

    func remove(_ shortcut: Shortcut) async throws {
        guard let connection else { throw MacRequestError(text: "Not connected to \(macName).") }
        try await connection.removeShortcut(shortcut.id)
    }

    private static func quoted(_ path: String) -> String {
        let plain = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_./-+@%:,=~")
        if !path.isEmpty, path.unicodeScalars.allSatisfy(plain.contains) { return path }
        return "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    var indicator: TabIndicator {
        if hasEnded || link != .connected { return .down }
        return phase == .running ? .busy : .live
    }

    var program: RunningProgram? { summary?.program }

    var programActivity: CompanionActivity {
        hasEnded || link != .connected ? .inactive : summary?.activity ?? .inactive
    }

    var blocks: [MacBlock] { shell.blocks }
    var runningBlock: MacBlock? { shell.runningBlock }
    var commands: [String] { shell.commands }
    var fullScreen: TerminalSurface? { shell.fullScreen }
    var acceptsInput: Bool { link == .connected && !hasEnded }
    var supportsShortcuts: Bool { true }
    var supportsBranches: Bool { true }
    var supportsDiff: Bool { connection?.supports(.diff) ?? false }
    var supportsCompletion: Bool { connection?.supports(.complete) ?? false }
    var supportsActions: Bool { connection?.supports(.listActions) ?? false }
    var revealTitle: String? { "Reveal in Finder on Mac" }

    var banner: BlockSessionBanner? {
        if hasEnded { return .problem("This shell was closed on the Mac.", systemImage: "xmark.circle") }
        switch link {
        case .connecting: return .progress("Connecting to \(macName)")
        case .retrying(let reason): return .progress(reason + " Retrying.")
        case .failed(let reason): return .problem(reason, systemImage: "exclamationmark.triangle")
        case .offline: return .problem("Not connected to \(macName).", systemImage: "bolt.slash")
        case .connected: return notice.map(BlockSessionBanner.notice)
        }
    }

    func close() {
        shell.remove(self)
        connection?.release(shell)
    }

    func submit(_ text: String) {
        connection?.send(.submit(id: id, text: text))
    }

    func input(_ bytes: Data) {
        shell.sendInput(bytes)
    }

    func interrupt() {
        connection?.send(.interrupt(id: id))
    }

    func dismissNotice() {
        connection?.dismissNotice()
    }

    func setFitsDevice(_ on: Bool) {
        guard on != fitsDevice else { return }
        fitsDevice = on
        if on { applyFit() } else { shell.releaseFit() }
    }

    func setViewport(_ size: CGSize, fontSize: Double) {
        let sameShape = size.width == viewport.width && fontSize == self.fontSize
        let next = CGSize(width: size.width, height: sameShape ? max(size.height, viewport.height) : size.height)
        guard next != viewport || fontSize != self.fontSize else { return }
        viewport = next
        self.fontSize = fontSize
        guard fitsDevice else { return }
        fitTask?.cancel()
        fitTask = Task { [weak self] in
            try? await Task.sleep(for: Self.fitDelay)
            guard !Task.isCancelled else { return }
            self?.applyFit()
        }
    }

    func applyFit() {
        guard fitsDevice, viewport.width > 0, viewport.height > 0 else { return }
        let cell = BlockStyle.cellSize(fontSize: fontSize)
        let cols = Int(viewport.width / cell.width)
        let rows = Int(viewport.height / cell.height)
        guard cols >= 2, rows >= 2 else { return }
        shell.fit(cols: cols, rows: rows)
    }
}
