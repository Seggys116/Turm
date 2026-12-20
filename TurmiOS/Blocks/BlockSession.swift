import CoreGraphics
import Foundation
import Observation
import TurmCore

enum BlockSessionBanner: Equatable {
    case progress(String)
    case problem(String, systemImage: String)
    case notice(String)
}

struct BlockSessionError: LocalizedError {
    let text: String

    var errorDescription: String? { text }
}

/// What the block list, input bar and chips need from a shell, whether it lives on a paired Mac or behind a direct SSH connection.
@MainActor
protocol BlockSession: AnyObject, Observable {
    var blocks: [MacBlock] { get }
    var runningBlock: MacBlock? { get }
    var commands: [String] { get }
    var fullScreen: TerminalSurface? { get }
    var phase: CompanionPhase { get }
    var acceptsInput: Bool { get }
    var banner: BlockSessionBanner? { get }
    var location: String { get }
    var directory: String { get }
    var branch: String? { get }
    var activeEnvironment: ActiveEnvironment? { get }
    var remoteLabel: String? { get }
    var editor: ShortcutTarget? { get set }
    var showsBranches: Bool { get set }

    func submit(_ text: String)
    func input(_ bytes: Data)
    func interrupt()
    func setViewport(_ size: CGSize, fontSize: Double)
    func changeDirectory(to path: String)
    func dismissNotice()

    var supportsShortcuts: Bool { get }
    var shortcuts: [Shortcut] { get }
    func commandShortcut(for command: String) -> Shortcut?
    func directoryShortcut(at path: String) -> Shortcut?
    func removeShortcut(_ shortcut: Shortcut)
    func shortcutInfo(for target: ShortcutTarget) async throws -> (existing: Shortcut?, draft: Shortcut)
    func save(_ shortcut: Shortcut) async throws
    func remove(_ shortcut: Shortcut) async throws

    var supportsBranches: Bool { get }
    func branches() async throws -> (names: [String], current: String?)
    func switchBranch(to name: String) async throws -> String?

    var supportsDiff: Bool { get }
    var supportsCompletion: Bool { get }
    var supportsActions: Bool { get }
    func complete(line: String, cursor: Int) async throws -> CompletionReply
    func actions() async throws -> [CompanionAction]
    func diff(scope: CompanionDiffScope) async throws -> (text: String, truncated: Bool)

    var revealTitle: String? { get }
    func reveal(_ path: String)

    var files: String? { get set }
    func listFiles(in path: String) async throws -> [RemoteFileEntry]
    func readFile(at path: String) async throws -> Data
    func upload(data: Data, named name: String, to directory: String) async throws
}

extension BlockSession {
    func dismissNotice() {}

    var supportsShortcuts: Bool { false }
    var shortcuts: [Shortcut] { [] }
    func commandShortcut(for command: String) -> Shortcut? { nil }
    func directoryShortcut(at path: String) -> Shortcut? { nil }
    func removeShortcut(_ shortcut: Shortcut) {}

    func shortcutInfo(for target: ShortcutTarget) async throws -> (existing: Shortcut?, draft: Shortcut) {
        throw BlockSessionError(text: "Shortcuts are not available in this session.")
    }

    func save(_ shortcut: Shortcut) async throws {
        throw BlockSessionError(text: "Shortcuts are not available in this session.")
    }

    func remove(_ shortcut: Shortcut) async throws {
        throw BlockSessionError(text: "Shortcuts are not available in this session.")
    }

    var supportsBranches: Bool { false }

    func branches() async throws -> (names: [String], current: String?) {
        throw BlockSessionError(text: "Branches are not available in this session.")
    }

    func switchBranch(to name: String) async throws -> String? {
        throw BlockSessionError(text: "Branches are not available in this session.")
    }

    var supportsDiff: Bool { false }
    var supportsCompletion: Bool { false }
    var supportsActions: Bool { false }

    func complete(line: String, cursor: Int) async throws -> CompletionReply {
        throw BlockSessionError(text: "Completion is not available in this session.")
    }

    func actions() async throws -> [CompanionAction] {
        throw BlockSessionError(text: "Project actions are not available in this session.")
    }

    func diff(scope: CompanionDiffScope) async throws -> (text: String, truncated: Bool) {
        throw BlockSessionError(text: "Changes are not available in this session.")
    }

    var revealTitle: String? { nil }
    func reveal(_ path: String) {}

    var files: String? {
        get { nil }
        set { }
    }

    func listFiles(in path: String) async throws -> [RemoteFileEntry] {
        throw BlockSessionError(text: "Files are not available in this session.")
    }

    func readFile(at path: String) async throws -> Data {
        throw BlockSessionError(text: "Files are not available in this session.")
    }

    func upload(data: Data, named name: String, to directory: String) async throws {
        throw BlockSessionError(text: "Files are not available in this session.")
    }
}
