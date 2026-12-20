import Foundation

public nonisolated enum Companion {
    public static let defaultPort: UInt16 = 7337
    public static let serviceType = "_turm._tcp"
    public static let maxFrame = 4 * 1024 * 1024
}

public nonisolated enum CompanionErrorCode {
    public static let unauthorized = "unauthorized"
    public static let notFound = "notFound"
    public static let notReady = "notReady"
    public static let failed = "failed"
    public static let busy = "busy"
    public static let malformed = "malformed"
}

public nonisolated enum CompanionPhase: String, Codable, Sendable, Equatable {
    case ready
    case running
}

public nonisolated enum CompanionActivity: Codable, Sendable, Equatable {
    case inactive
    case working
    case progress(percent: Double)
    case succeeded
    case failed
}

public nonisolated struct SessionSummary: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var title: String
    public var location: String
    public var phase: CompanionPhase
    public var activity: CompanionActivity
    public var remoteLabel: String?
    public var windowTitle: String?
    public var branch: String?
    public var directory: String?
    public var program: RunningProgram?
    public var spaceID: UUID?
    public var spaceName: String?
    public var spaceSymbol: String?
    public var environment: ActiveEnvironment?

    public init(
        id: UUID, title: String, location: String, phase: CompanionPhase, activity: CompanionActivity = .inactive,
        remoteLabel: String? = nil, windowTitle: String? = nil, branch: String? = nil, directory: String? = nil,
        program: RunningProgram? = nil, spaceID: UUID? = nil, spaceName: String? = nil, spaceSymbol: String? = nil,
        environment: ActiveEnvironment? = nil
    ) {
        self.environment = environment
        self.program = program
        self.id = id
        self.title = title
        self.location = location
        self.phase = phase
        self.activity = activity
        self.remoteLabel = remoteLabel
        self.windowTitle = windowTitle
        self.branch = branch
        self.directory = directory
        self.spaceID = spaceID
        self.spaceName = spaceName
        self.spaceSymbol = spaceSymbol
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, location, phase, activity, remoteLabel, windowTitle, branch, directory, program
        case spaceID, spaceName, spaceSymbol, environment
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        location = try container.decode(String.self, forKey: .location)
        phase = try container.decode(CompanionPhase.self, forKey: .phase)
        activity = try container.decodeIfPresent(CompanionActivity.self, forKey: .activity) ?? .inactive
        remoteLabel = try container.decodeIfPresent(String.self, forKey: .remoteLabel)
        windowTitle = try container.decodeIfPresent(String.self, forKey: .windowTitle)
        branch = try container.decodeIfPresent(String.self, forKey: .branch)
        directory = try container.decodeIfPresent(String.self, forKey: .directory)
        program = try container.decodeIfPresent(RunningProgram.self, forKey: .program)
        spaceID = try container.decodeIfPresent(UUID.self, forKey: .spaceID)
        spaceName = try container.decodeIfPresent(String.self, forKey: .spaceName)
        spaceSymbol = try container.decodeIfPresent(String.self, forKey: .spaceSymbol)
        environment = try container.decodeIfPresent(ActiveEnvironment.self, forKey: .environment)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(location, forKey: .location)
        try container.encode(phase, forKey: .phase)
        try container.encode(activity, forKey: .activity)
        try container.encodeIfPresent(remoteLabel, forKey: .remoteLabel)
        try container.encodeIfPresent(windowTitle, forKey: .windowTitle)
        try container.encodeIfPresent(branch, forKey: .branch)
        try container.encodeIfPresent(directory, forKey: .directory)
        try container.encodeIfPresent(program, forKey: .program)
        try container.encodeIfPresent(spaceID, forKey: .spaceID)
        try container.encodeIfPresent(spaceName, forKey: .spaceName)
        try container.encodeIfPresent(spaceSymbol, forKey: .spaceSymbol)
        try container.encodeIfPresent(environment, forKey: .environment)
    }
}

/// The git line of a block header: branch, changed files, lines added and removed.
public nonisolated struct CompanionGit: Codable, Sendable, Equatable {
    public var branch: String
    public var files: Int
    public var added: Int
    public var removed: Int

    public init(branch: String, files: Int, added: Int, removed: Int) {
        self.branch = branch
        self.files = files
        self.added = added
        self.removed = removed
    }

    public var isDirty: Bool { files > 0 }
}

public nonisolated struct BlockSummary: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var command: String
    public var location: String
    public var exitCode: Int32?
    public var text: String
    public var directory: String
    public var git: CompanionGit?
    public var host: String?
    public var connectedTo: String?
    public var duration: Double?
    /// The output as SGR-styled text (see StyledOutput); absent when the sender kept only plain text.
    public var styled: Data?

    public init(
        id: UUID, command: String, location: String, exitCode: Int32?, text: String, directory: String = "",
        git: CompanionGit? = nil, host: String? = nil, connectedTo: String? = nil, duration: Double? = nil, styled: Data? = nil
    ) {
        self.styled = styled
        self.id = id
        self.command = command
        self.location = location
        self.exitCode = exitCode
        self.text = text
        self.directory = directory
        self.git = git
        self.host = host
        self.connectedTo = connectedTo
        self.duration = duration
    }
}

public nonisolated struct RunningBlock: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var command: String
    public var location: String
    public var bytes: Data
    public var directory: String
    public var git: CompanionGit?
    public var host: String?

    public init(
        id: UUID, command: String, location: String, bytes: Data, directory: String = "", git: CompanionGit? = nil, host: String? = nil
    ) {
        self.id = id
        self.command = command
        self.location = location
        self.bytes = bytes
        self.directory = directory
        self.git = git
        self.host = host
    }
}

public nonisolated enum CompanionDiffScope: Codable, Sendable, Equatable {
    case unstaged
    case staged
    case commit(String)
}

public nonisolated struct CompanionCompletion: Codable, Sendable, Equatable {
    public var insert: String
    public var display: String
    public var detail: String?
    public var symbol: String

    public init(insert: String, display: String, detail: String? = nil, symbol: String) {
        self.insert = insert
        self.display = display
        self.detail = detail
        self.symbol = symbol
    }
}

public nonisolated struct CompletionReply: Sendable, Equatable {
    public var line: String
    public var start: Int
    public var end: Int
    public var items: [CompanionCompletion]

    public init(line: String, start: Int, end: Int, items: [CompanionCompletion]) {
        self.line = line
        self.start = start
        self.end = end
        self.items = items
    }

    private var bounds: Range<String.Index>? {
        let units = line.utf16
        guard start >= 0, start <= end, end <= units.count,
              let lower = units.index(units.startIndex, offsetBy: start).samePosition(in: line),
              let upper = units.index(units.startIndex, offsetBy: end).samePosition(in: line)
        else { return nil }
        return lower..<upper
    }

    public func applying(_ item: CompanionCompletion) -> (text: String, cursor: Int)? {
        guard let bounds else { return nil }
        var text = line
        text.replaceSubrange(bounds, with: item.insert)
        return (text, start + item.insert.utf16.count)
    }

    public var commonInsert: String? {
        guard let bounds, let first = items.first?.insert else { return nil }
        var shared = first
        for item in items.dropFirst() {
            shared = shared.commonPrefix(with: item.insert)
            if shared.isEmpty { return nil }
        }
        let typed = line[bounds]
        return shared.count > typed.count && shared.hasPrefix(typed) ? shared : nil
    }
}

public nonisolated struct CompanionAction: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var symbol: String
    public var command: String
    public var group: String
    public var featured: Bool

    public init(id: String, title: String, symbol: String, command: String, group: String, featured: Bool) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.command = command
        self.group = group
        self.featured = featured
    }
}

public nonisolated struct RemoteFileEntry: Codable, Sendable, Equatable {
    public var name: String
    public var isDirectory: Bool
    public var size: Int64?
    public var modified: TimeInterval?

    public init(name: String, isDirectory: Bool, size: Int64? = nil, modified: TimeInterval? = nil) {
        self.name = name
        self.isDirectory = isDirectory
        self.size = size
        self.modified = modified
    }
}

public nonisolated enum CompanionSessionEvent: Sendable, Equatable {
    case blockStarted(blockID: UUID, command: String, location: String)
    case output(blockID: UUID, bytes: Data)
    case blockFinished(blockID: UUID, exitCode: Int32?)
    case phase(CompanionPhase, directory: String)
    case notice(text: String)
    case title(text: String)
    case terminated
}

public nonisolated enum CompanionMessage: Codable, Sendable, Equatable {
    case pairBegin(deviceID: UUID, name: String, commitment: Data, confirms: Bool? = nil)
    case pairKey(macID: UUID, macName: String, publicKey: Data, awaitsConfirm: Bool? = nil)
    case pairReveal(publicKey: Data, nonce: Data, confirmation: Data)
    case pairDone(confirmation: Data)
    case pairConfirm

    case hello(version: CompanionVersion, deviceID: UUID, name: String, proof: Data)
    case ping
    case listSessions
    case attach(id: UUID)
    case detach(id: UUID)
    case submit(id: UUID, text: String)
    case input(id: UUID, bytes: Data)
    case interrupt(id: UUID)
    case resize(id: UUID, cols: Int, rows: Int)
    case create(directory: String?, command: String?, space: UUID?)
    case close(id: UUID, force: Bool)
    case directoryShortcut(path: String)
    case commandShortcut(command: String)
    case listShortcuts
    case saveShortcut(Shortcut)
    case removeShortcut(id: UUID)
    case listBranches(id: UUID)
    case switchBranch(id: UUID, name: String)
    case revealInFinder(path: String)
    case diff(id: UUID, scope: CompanionDiffScope)
    case diffResult(id: UUID, text: String, truncated: Bool)
    case listDirectory(id: UUID, path: String)
    case directoryListing(id: UUID, path: String, entries: [RemoteFileEntry])
    case readFile(id: UUID, path: String)
    case fileContents(id: UUID, path: String, data: Data, truncated: Bool)
    case writeFile(id: UUID, path: String, data: Data, overwrite: Bool)
    case cancelTransfer(id: UUID)
    case complete(id: UUID, line: String, cursor: Int)
    case listActions(id: UUID)

    case welcome(version: CompanionVersion, macName: String)
    case incompatible(version: CompanionVersion)
    case addresses(hosts: [String], port: UInt16)
    case pong
    case sessions([SessionSummary])
    case sessionChanged(SessionSummary)
    case sessionClosed(id: UUID)
    case snapshot(id: UUID, cols: Int, rows: Int, history: [BlockSummary], running: RunningBlock?)
    case blockStarted(id: UUID, blockID: UUID, command: String, location: String, directory: String, git: CompanionGit?, host: String?)
    case output(id: UUID, blockID: UUID, bytes: Data)
    case blockFinished(id: UUID, blockID: UUID, exitCode: Int32?)
    case phase(id: UUID, phase: CompanionPhase, directory: String)
    case title(id: UUID, text: String)
    case confirmClose(id: UUID, message: String)
    case completions(id: UUID, line: String, cursor: Int, start: Int, end: Int, items: [CompanionCompletion])
    case actions(id: UUID, items: [CompanionAction])
    case directoryShortcutInfo(path: String, existing: Shortcut?, draft: Shortcut)
    case commandShortcutInfo(command: String, existing: Shortcut?, draft: Shortcut)
    case shortcuts([Shortcut])
    case branches(id: UUID, names: [String], current: String?)
    case branchSwitched(id: UUID, name: String, failure: String?)
    case ok(request: String)
    case error(code: String, text: String)
}

extension CompanionMessage {
    // raw values are the wire keys, so a kind is named exactly like its case
    public nonisolated enum Kind: String, CaseIterable, Sendable {
        case pairBegin
        case pairKey
        case pairReveal
        case pairDone
        case pairConfirm
        case hello
        case ping
        case listSessions
        case attach
        case detach
        case submit
        case input
        case interrupt
        case resize
        case create
        case close
        case directoryShortcut
        case commandShortcut
        case listShortcuts
        case saveShortcut
        case removeShortcut
        case listBranches
        case switchBranch
        case revealInFinder
        case diff
        case diffResult
        case listDirectory
        case directoryListing
        case readFile
        case fileContents
        case writeFile
        case cancelTransfer
        case complete
        case listActions
        case welcome
        case incompatible
        case addresses
        case pong
        case sessions
        case sessionChanged
        case sessionClosed
        case snapshot
        case blockStarted
        case output
        case blockFinished
        case phase
        case title
        case confirmClose
        case completions
        case actions
        case directoryShortcutInfo
        case commandShortcutInfo
        case shortcuts
        case branches
        case branchSwitched
        case ok
        case error

        // a peer lacking any of these cannot run a session at all
        public var isEssential: Bool {
            switch self {
            case .hello, .ping, .listSessions, .attach, .detach, .submit, .input, .interrupt, .welcome, .incompatible, .pong, .sessions, .sessionChanged, .sessionClosed, .snapshot, .blockStarted, .output, .blockFinished, .phase, .ok, .error: true
            case .pairBegin, .pairKey, .pairReveal, .pairDone, .pairConfirm, .resize, .create, .close, .directoryShortcut, .commandShortcut, .listShortcuts, .saveShortcut, .removeShortcut, .listBranches, .switchBranch, .revealInFinder, .diff, .diffResult, .listDirectory, .directoryListing, .readFile, .fileContents, .writeFile, .cancelTransfer, .complete, .listActions, .completions, .actions, .title, .confirmClose, .directoryShortcutInfo, .commandShortcutInfo, .shortcuts, .branches, .branchSwitched, .addresses: false
            }
        }
    }

    public var kind: Kind {
        switch self {
        case .pairBegin: .pairBegin
        case .pairKey: .pairKey
        case .pairReveal: .pairReveal
        case .pairDone: .pairDone
        case .pairConfirm: .pairConfirm
        case .hello: .hello
        case .ping: .ping
        case .listSessions: .listSessions
        case .attach: .attach
        case .detach: .detach
        case .submit: .submit
        case .input: .input
        case .interrupt: .interrupt
        case .resize: .resize
        case .create: .create
        case .close: .close
        case .directoryShortcut: .directoryShortcut
        case .commandShortcut: .commandShortcut
        case .listShortcuts: .listShortcuts
        case .saveShortcut: .saveShortcut
        case .removeShortcut: .removeShortcut
        case .listBranches: .listBranches
        case .switchBranch: .switchBranch
        case .revealInFinder: .revealInFinder
        case .diff: .diff
        case .diffResult: .diffResult
        case .listDirectory: .listDirectory
        case .directoryListing: .directoryListing
        case .readFile: .readFile
        case .fileContents: .fileContents
        case .writeFile: .writeFile
        case .cancelTransfer: .cancelTransfer
        case .complete: .complete
        case .listActions: .listActions
        case .completions: .completions
        case .actions: .actions
        case .welcome: .welcome
        case .incompatible: .incompatible
        case .addresses: .addresses
        case .pong: .pong
        case .sessions: .sessions
        case .sessionChanged: .sessionChanged
        case .sessionClosed: .sessionClosed
        case .snapshot: .snapshot
        case .blockStarted: .blockStarted
        case .output: .output
        case .blockFinished: .blockFinished
        case .phase: .phase
        case .title: .title
        case .confirmClose: .confirmClose
        case .directoryShortcutInfo: .directoryShortcutInfo
        case .commandShortcutInfo: .commandShortcutInfo
        case .shortcuts: .shortcuts
        case .branches: .branches
        case .branchSwitched: .branchSwitched
        case .ok: .ok
        case .error: .error
        }
    }
}
