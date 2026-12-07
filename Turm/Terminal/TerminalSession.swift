import AppKit
import Darwin
import Observation
import SwiftTerm
import TurmCore

@Observable
final class TerminalSession: NSObject, LocalProcessDelegate {
    enum Phase {
        case starting
        case ready
        case submitted
        case running
    }

    struct RemoteShell: Equatable {
        let token: String
        let kind: RemoteShellKind
        let host: String
        let alias: String?

        var label: String { alias ?? host }
    }

    let id = UUID()
    @ObservationIgnored var companionTap: ((CompanionSessionEvent) -> Void)?
    private(set) var blocks: [Block] = []
    private(set) var hasSubmittedCommand = false
    private(set) var directory = NSHomeDirectory()
    var showsFiles = false {
        didSet {
            guard oldValue != showsFiles else { return }
            onLayoutChange()
        }
    }
    private(set) var restoredHostID: UUID?
    private(set) var restoredTarget: SSHTarget?
    private var pendingReconnect = false
    private var reconnectDirectory: String?
    var restoreNotice: String?
    private(set) var git: GitStatus?
    private var localEnvironment: ActiveEnvironment?
    private var remoteEnvironment: ActiveEnvironment?
    private(set) var project = ProjectSnapshot.empty
    private(set) var variantChoices: [String: Int] = [:]
    private(set) var toolChoice: String?
    let runner = ActionRunner()
    // like a shell without shared history: what existed at launch plus this pane's own commands
    let localHistory = CommandHistory(items: CommandHistory.shared.items)
    var remoteHistory: CommandHistory? { remote.map { RemoteHistories.shared.history(for: $0.host) } }
    var history: CommandHistory { remoteHistory ?? localHistory }
    var suggestionHistory: CommandHistory { remoteHistory ?? CommandHistory.shared }
    private(set) var isAuxiliary: Bool
    private(set) var phase = Phase.starting
    private(set) var altScreen: AltScreenHost?
    @ObservationIgnored private var leavingAltScreen: Task<Void, Never>?
    private(set) var failure: String?
    private(set) var progress: Terminal.ProgressReport?
    private(set) var textProgress: Double?
    private(set) var seenOutcome: UUID?
    private(set) var programTitle: String?
    private(set) var runningOutputFrame: CGRect?
    private(set) var userTitle: String?
    private(set) var remotes: [RemoteShell] = []
    private(set) var connection: SSHConnection?
    private(set) var sudoOffer: UUID?
    private(set) var localDirectory: String?
    var isDropTargeted = false

    static let paneSpace = "turm.pane"

    let search = BlockSearch()
    let selection = BlockSelection()
    let input = InputModel()

    @ObservationIgnored var onFocus: () -> Void = {}
    @ObservationIgnored var onExit: () -> Void = {}
    @ObservationIgnored var onPopOut: (TerminalSession) -> Void = { _ in }
    @ObservationIgnored var onLayoutChange: () -> Void = {}
    @ObservationIgnored var onBlockFinished: () -> Void = {}

    @ObservationIgnored private var process: LocalProcess!
    @ObservationIgnored private var foregroundProgram: (block: UUID, program: RunningProgram)?
    @ObservationIgnored private var foregroundMiss: (block: UUID, at: Date)?
    private static let foregroundRecheck: TimeInterval = 1
    @ObservationIgnored private var finishedProgram: (block: UUID, program: RunningProgram?)?
    @ObservationIgnored private var parser = ShellStreamParser()
    @ObservationIgnored private var outputProgress = OutputProgress()
    @ObservationIgnored private var didExit = false
    @ObservationIgnored private var cols = 100
    @ObservationIgnored private var paneGrid: (cols: Int, rows: Int)?
    @ObservationIgnored private var sudoWatch: (block: UUID, tail: String, filled: Bool)?
    @ObservationIgnored private var rows = 30
    @ObservationIgnored private var startedAt: ContinuousClock.Instant?
    @ObservationIgnored private var renderPending = false
    @ObservationIgnored private var gitGeneration = 0
    @ObservationIgnored private var projectGeneration = 0
    @ObservationIgnored private var isDark = true
    @ObservationIgnored private var reportsColorScheme = false
    @ObservationIgnored private var reportsFocus = false
    @ObservationIgnored private var reportsInBandResize = false
    @ObservationIgnored private var pointers = PointerStack()
    @ObservationIgnored private var controlHold: [UInt8] = []
    @ObservationIgnored private var publishedWindow: WindowPixels?
    @ObservationIgnored private var publishedInBand: WindowPixels?
    @ObservationIgnored private var paneFocused = false
    private(set) var showsFocusedCursor = false
    @ObservationIgnored private(set) var liveEnvironment: [String: String]?
    @ObservationIgnored var completionEnvironment = SystemCompletionEnvironment.shared
    @ObservationIgnored private static var liveEnvironmentApplied = false
    @ObservationIgnored private var mouseEncoding = MouseEncoding.x10
    @ObservationIgnored private var lastMotion: [UInt8]?
    @ObservationIgnored private var lastReportedFocus = false
    @ObservationIgnored private var appObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var submission = ShellIntegration.Submission.bracketedPaste
    @ObservationIgnored private var shellKind = ShellIntegration.Kind.zsh
    @ObservationIgnored private var pendingCommand: String?
    @ObservationIgnored private var pendingHello: (token: String, kind: String, host: String)?
    @ObservationIgnored private var reloadingToken: String?
    @ObservationIgnored private var strayOutput: [UInt8] = []
    private static let strayLimit = 8192

    init(
        directory: String = NSHomeDirectory(),
        auxiliary: Bool = false,
        restoredHost: UUID? = nil,
        restoredTarget: SSHTarget? = nil,
        remoteDirectory: String? = nil
    ) {
        self.isAuxiliary = auxiliary
        self.restoredHostID = restoredHost
        self.restoredTarget = restoredTarget
        let remote = restoredHost != nil || restoredTarget != nil
        if remote {
            self.localDirectory = directory
            self.directory = remoteDirectory ?? directory
            self.pendingReconnect = true
            self.reconnectDirectory = remoteDirectory
            self.restoreNotice = "Reconnecting…"
        }
        super.init()
        if !remote {
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: directory, isDirectory: &isDirectory), isDirectory.boolValue {
                self.directory = directory
            }
        }
        search.source = { [weak self] in
            guard let self else { return [] }
            return self.search.snapshot(self.blocks)
        }
        selection.source = { [weak self] in
            guard let self else { return [] }
            return self.search.snapshot(self.blocks)
        }
        process = LocalProcess(delegate: self)
        startShell()
        if !auxiliary { refreshProject(for: self.directory) }
        let center = NotificationCenter.default
        for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification] {
            appObservers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.reportFocusIfChanged() }
            })
        }
    }

    deinit {
        appObservers.forEach(NotificationCenter.default.removeObserver)
    }

    var title: String {
        if let userTitle { return userTitle }
        if let programTitle, !programTitle.isEmpty { return programTitle }
        if isRunning, let command = current?.command { return command }
        return location
    }

    var remote: RemoteShell? { remotes.last }

    var launchDirectory: String { localDirectory ?? directory }

    var isRemote: Bool { !remotes.isEmpty || pendingReconnect || restoredHostID != nil || restoredTarget != nil }

    private var insideRemote: Bool { !remotes.isEmpty }
    var activeEnvironment: ActiveEnvironment? { insideRemote ? remoteEnvironment : localEnvironment }

    var archiveShell: ShellKind {
        switch shellKind {
        case .zsh: .zsh
        case .bash: .bash
        case .fish: .fish
        }
    }

    var location: String {
        if let label = remoteLabel ?? restoredRemoteLabel { return label + ":" + directory }
        return ShortcutStore.shared.label(for: directory)
    }

    var remoteLabel: String? {
        guard let remote else { return nil }
        if remotes.count == 1, let saved = savedRemoteHost { return saved.key }
        return remote.label
    }

    var remoteTarget: SSHTarget? {
        if remotes.count <= 1, let target = connection?.target { return target }
        if let restoredTarget { return restoredTarget }
        guard let host = remote?.host, let at = host.lastIndex(of: "@") else { return nil }
        return SSHTarget(user: String(host[..<at]), hostname: String(host[host.index(after: at)...]), port: 22)
    }

    var remoteChannel: RemoteChannel? {
        guard remotes.count == 1, let connection, connection.integrated else { return nil }
        return connection.channel
    }

    var savedRemoteHost: SSHHost? {
        remoteTarget.flatMap(SSHHostStore.shared.host(matching:))
    }

    func rename(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        userTitle = trimmed.isEmpty ? nil : trimmed
        reportTitle()
    }

    private func reportTitle() {
        companionTap?(.title(text: title))
    }

    var keyModes: KeyModes {
        let terminal = current?.emulator.terminal
        return KeyModes(
            applicationCursor: terminal?.applicationCursor ?? false,
            kittyFlags: terminal?.keyboardEnhancementFlags.rawValue ?? 0
        )
    }

    var current: Block? {
        blocks.last(where: \.isRunning)
    }

    var isRunning: Bool {
        phase == .running || phase == .submitted
    }

    var isOpen: Bool {
        !didExit && failure == nil
    }

    var activity: ShellActivity {
        if failure != nil { return .failed }
        if isRunning {
            if let progress {
                guard progress.state != .indeterminate, let value = progress.progress else { return .working }
                return .progress(Double(min(value, 100)))
            }
            return textProgress.map(ShellActivity.progress) ?? .working
        }
        guard let last = blocks.last, let exitCode = last.exitCode, last.id != seenOutcome else { return .inactive }
        return exitCode == 0 ? .succeeded : .failed
    }

    /// The program behind the running command, falling back to the pty's foreground process for aliases.
    var runningProgram: RunningProgram? {
        guard isRunning, let block = current else { return nil }
        if let miss = foregroundMiss, miss.block == block.id, Date().timeIntervalSince(miss.at) < Self.foregroundRecheck { return nil }
        if let program = RunningProgram.resolve(command: block.command) { return program }
        if let cached = foregroundProgram, cached.block == block.id { return cached.program }
        guard process.childfd >= 0 else { return nil }
        let group = tcgetpgrp(process.childfd)
        guard group > 0, group != process.shellPid, let program = RunningProgram.resolve(processID: group) else {
            foregroundMiss = (block.id, Date())
            return nil
        }
        foregroundProgram = (block.id, program)
        return program
    }

    /// The program a shell row shows in place of the status dot, kept after the command finishes.
    var displayedProgram: RunningProgram? {
        if isRunning { return runningProgram }
        guard let last = blocks.last else { return nil }
        if let cached = finishedProgram, cached.block == last.id { return cached.program }
        let program = RunningProgram.displayed(isRunning: false, running: nil, lastCommand: last.command)
        finishedProgram = (last.id, program)
        return program
    }

    func acknowledgeOutcome() {
        runner.acknowledge()
        guard !isRunning, let last = blocks.last, last.id != seenOutcome else { return }
        seenOutcome = last.id
    }

    /// Query at close time: background and suspended jobs can outlive a command block.
    var hasRunningJobs: Bool {
        guard isOpen else { return false }
        if isRunning || phase == .starting || runner.isRunning { return true }
        guard process.shellPid > 0 else { return false }

        var capacity = 16
        while true {
            var children = [pid_t](repeating: 0, count: capacity)
            errno = 0
            let count = children.withUnsafeMutableBytes {
                proc_listchildpids(process.shellPid, $0.baseAddress, Int32($0.count))
            }
            // If inspection fails, keep the confirmation rather than assume the shell is idle.
            guard count >= 0, errno == 0 else { return true }
            if count == capacity {
                capacity *= 2
                continue
            }
            return children.prefix(Int(count)).contains { pid in
                guard pid > 0 else { return false }
                var info = proc_bsdinfo()
                let size = Int32(MemoryLayout<proc_bsdinfo>.stride)
                if proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size {
                    return info.pbi_status != SZOMB
                }
                return kill(pid, 0) == 0 || errno != ESRCH
            }
        }
    }

    var isRunningAction: Bool {
        isOpen && runner.isRunning
    }

    var needsCloseConfirmation: Bool {
        isRunningAction || (hasSubmittedCommand && hasRunningJobs)
    }

    /// How much the shell has written, and its last bytes, to explain a session that never becomes ready.
    @ObservationIgnored private(set) var bytesReceived = 0
    @ObservationIgnored private(set) var recentOutput: [UInt8] = []

    /// The shell's process id, or 0 before it starts.
    var shellPid: pid_t { process.shellPid }

    func terminate() {
        runner.dismiss()
        guard !didExit else { return }
        didExit = true
        companionTap?(.terminated)
        let pid = process.shellPid
        process.terminate()
        // interactive shells ignore SIGTERM, and the pty stays open until the shell hangs up
        if pid > 0 { kill(pid, SIGHUP) }
        ChildReaper.collect(pid)
    }

    func focus() {
        onFocus()
    }

    var shortcuts: [Shortcut] {
        let all = Shortcuts.merged(ShortcutStore.shared.items, project: project.shortcuts)
        return isRemote ? all.filter { $0.kind == .command } : all
    }

    private var activeKind: ShellIntegration.Kind {
        remote?.kind.local ?? shellKind
    }

    func quoted(_ text: String) -> String {
        ShellIntegration.quoted(text, for: activeKind)
    }

    func submitWhenReady(_ text: String) {
        if phase == .ready {
            submit(text)
        } else {
            pendingCommand = text
        }
    }

    func submit(_ text: String) {
        submit(text, recordsHistory: true)
    }

    private func submit(_ text: String, recordsHistory: Bool) {
        let command = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard phase == .ready, !command.isEmpty else { return }
        let kind = activeKind
        let quote = { ShellIntegration.quoted($0, for: kind) }
        let replaced: String?
        if let route = SSHRoute.parse(command, hosts: SSHHostStore.shared.hosts) {
            replaced = route.command(remote: isRemote, quote: quote)
        } else {
            replaced = Shortcuts.expand(command, in: shortcuts, quote: quote)
        }
        let expanded = replaced ?? command
        guard let payload = try? activeSubmission(for: expanded).payload(for: expanded) else { return }
        let emulator = makeEmulator()
        emulator.tracksCursor = true
        let block = Block(
            command: expanded, usedShortcut: replaced != nil, directory: directory, git: git, host: remote?.label, emulator: emulator
        )
        blocks.append(block)
        hasSubmittedCommand = true
        phase = .submitted
        companionTap?(.blockStarted(blockID: block.id, command: expanded, location: block.location))
        companionTap?(.phase(.running, directory: directory))
        if !isAuxiliary, recordsHistory {
            if let remoteHistory {
                remoteHistory.record(command, directory: directory)
            } else {
                CommandHistory.shared.record(command, directory: directory)
                localHistory.record(command, directory: directory)
            }
        }
        write(payload)
    }

    private func activeSubmission(for command: String) -> ShellIntegration.Submission {
        guard let remote else { return submission }
        return remote.kind == .legacyBash ? .typed : .bracketedPaste
    }

    func enableRemoteIntegration() {
        guard let connection, connection.state == .installed, !insideRemote, phase == .running, altScreen == nil else { return }
        write(Array((RemoteShellInstall.enableCommand + "\r").utf8))
    }

    func reloadRemoteShell() {
        guard let remote, phase == .ready else { return }
        reloadingToken = remote.token
        connection?.reloaded()
        submit(RemoteShellInstall.enableCommand, recordsHistory: false)
    }

    func disconnectRemote() {
        guard insideRemote, phase == .ready else { return }
        submit("exit", recordsHistory: false)
    }

    private var restoredRemoteLabel: String? {
        guard remotes.isEmpty, restoredHostID != nil || restoredTarget != nil else { return nil }
        if let id = restoredHostID, let host = SSHHostStore.shared.hosts.first(where: { $0.id == id }) {
            return host.key
        }
        if let target = restoredTarget {
            return target.user.isEmpty ? target.hostname : target.user + "@" + target.hostname
        }
        return "remote"
    }

    private var reconnectCommand: String? {
        let quote = { ShellIntegration.quoted($0, for: self.shellKind) }
        if let id = restoredHostID, let host = SSHHostStore.shared.hosts.first(where: { $0.id == id }) {
            return SSHRoute(token: host.key, remainder: "", host: host).command(remote: false, quote: quote)
        }
        guard let target = restoredTarget else { return nil }
        var words = ["ssh"]
        if target.port != 22 { words += ["-p", String(target.port)] }
        let destination = target.user.isEmpty ? target.hostname : target.user + "@" + target.hostname
        words += ["--", quote(destination)]
        return words.joined(separator: " ")
    }

    private func resumeRemoteIfNeeded() -> Bool {
        guard pendingReconnect, remotes.isEmpty else { return false }
        pendingReconnect = false
        restoreNotice = nil
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil,
              let command = reconnectCommand
        else { return false }
        submit(command, recordsHistory: false)
        return true
    }

    func sendInput(_ bytes: [UInt8]) {
        guard phase == .running else { return }
        if sudoOffer != nil { sudoOffer = nil }
        write(bytes)
    }

    private var sudoHost: SSHHost? {
        guard remotes.count == 1, let host = savedRemoteHost, host.sudoFill != .off else { return nil }
        return host
    }

    private func watchSudo(_ bytes: [UInt8]) {
        guard let block = current, SudoPrompt.isSudo(block.command), let host = sudoHost, let user = remoteTarget?.user else { return }
        if sudoWatch?.block != block.id { sudoWatch = (block.id, "", false) }
        guard var watch = sudoWatch, !watch.filled else { return }
        watch.tail = String((watch.tail + SSHConnection.printable(bytes)).suffix(256))
        sudoWatch = watch
        guard SudoPrompt.matches(watch.tail, user: user) else {
            if sudoOffer != nil { sudoOffer = nil }
            return
        }
        guard SSHSecrets.shared.sudoPassword(for: host) != nil else { return }
        if host.sudoFill == .automatic {
            fillSudo()
        } else if sudoOffer != block.id {
            sudoOffer = block.id
        }
    }

    func fillSudo() {
        guard phase == .running, let block = current, let watch = sudoWatch, watch.block == block.id, !watch.filled,
              let host = sudoHost, let user = remoteTarget?.user, SudoPrompt.matches(watch.tail, user: user),
              let password = SSHSecrets.shared.sudoPassword(for: host)
        else { return }
        sudoWatch?.filled = true
        sudoOffer = nil
        write(Array((password + "\r").utf8))
    }

    var mouseTracking: MouseTracking {
        guard phase == .running, altScreen == nil, let terminal = current?.emulator.terminal else { return .off }
        return MouseTracking(terminal.mouseMode)
    }

    var mouseShiftCaptured: Bool {
        current?.emulator.terminal.mouseShiftCapture ?? false
    }

    func setRunningOutputFrame(_ frame: CGRect, for block: Block) {
        guard block.isRunning, block === current, frame != runningOutputFrame else { return }
        runningOutputFrame = frame
    }

    func reportMouse(_ event: MouseEvent, scale: CGFloat) {
        let grid = MouseGrid(cols: cols, rows: rows, cellWidth: TerminalMetrics.cellWidth, cellHeight: TerminalMetrics.lineHeight, scale: scale)
        guard let bytes = MouseEncoder.encode(event, tracking: mouseTracking, encoding: mouseEncoding, grid: grid) else { return }
        if event.action == .motion {
            guard bytes != lastMotion else { return }
            lastMotion = bytes
        } else {
            lastMotion = nil
        }
        sendInput(bytes)
    }

    func pasteFiles(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        guard let channel = remoteChannel else {
            pasteText(AttachmentStore.pasteText(for: urls))
            return
        }
        Task {
            let paths = await TransferCenter.shared.upload(channel, urls)
            let uploaded = urls.compactMap { paths[$0] }
            guard !uploaded.isEmpty else { return }
            pasteText(uploaded.map(PathCompleter.escape).joined(separator: " ") + " ")
        }
    }

    func pasteText(_ text: String) {
        guard phase == .running, !text.isEmpty else { return }
        let bracketed = altScreen?.view.terminal.bracketedPasteMode
            ?? current?.emulator.terminal.bracketedPasteMode
            ?? false
        var payload = Array(text.utf8)
        if bracketed {
            payload = [0x1B, 0x5B, 0x32, 0x30, 0x30, 0x7E] + payload + [0x1B, 0x5B, 0x32, 0x30, 0x31, 0x7E]
        }
        write(payload)
    }

    func interrupt() {
        guard isRunning else { return }
        write([0x03])
    }

    func clearBlocks() {
        blocks.removeAll { !$0.isRunning }
    }

    func setAppearance(dark: Bool) {
        let changed = isDark != dark
        isDark = dark
        if changed, reportsColorScheme, phase == .running {
            write(TerminalReply.colorScheme(dark: dark))
        }
        current?.emulator.apply(dark: dark)
        altScreen?.apply(dark: dark)
    }

    var isPaneFocused: Bool { paneFocused }

    func setPaneFocused(_ focused: Bool) {
        paneFocused = focused
        if showsFocusedCursor != focused { showsFocusedCursor = focused }
        if focused, process.shellPid > 0 { SystemCompletionEnvironment.shared.setShellProcess(pid: process.shellPid) }
        if focused, let liveEnvironment { completionEnvironment.applyLiveEnvironment(liveEnvironment) }
        reportFocusIfChanged()
    }

    private func reportFocusIfChanged() {
        let focused = paneFocused && (NSApp?.isActive ?? true)
        guard focused != lastReportedFocus else { return }
        lastReportedFocus = focused
        guard reportsFocus, phase == .running, altScreen == nil else { return }
        write(Array((focused ? "\u{1B}[I" : "\u{1B}[O").utf8))
    }

    func resize(cols newCols: Int, rows newRows: Int) {
        guard newCols > 1, newRows > 1 else { return }
        paneGrid = (newCols, newRows)
        guard altScreen == nil, newCols != cols || newRows != rows else { return }
        cols = newCols
        rows = newRows
        applyWindowSize()
    }

    private func applyWindowSize() {
        publishWindowSize()
    }

    private func publishWindowSize() {
        current?.emulator.resize(cols: cols, rows: rows)
        guard process.childfd >= 0 else { return }
        let pixels = gridPixels
        let size = WindowPixels(rows: rows, cols: cols, height: pixels.height, width: pixels.width)
        if publishedWindow != WindowPixels?(size) {
            publishedWindow = size
            var window = getWindowSize()
            _ = PseudoTerminalHelpers.setWinSize(masterPtyDescriptor: process.childfd, windowSize: &window)
        }
        guard reportsInBandResize, publishedInBand != WindowPixels?(size) else { return }
        publishedInBand = size
        write(TerminalReply.inBandResize(rows: rows, columns: cols, height: pixels.height, width: pixels.width))
    }

    private func write(_ bytes: [UInt8]) {
        let cleaned = ResponseFilter.rewrite(bytes, colorSchemeReporting: reportsColorScheme, alternateScreen: altScreen != nil)
        process.send(data: cleaned[...])
    }

    private func startShell() {
        do {
            let launch = try ShellIntegration.launch()
            submission = launch.submission
            shellKind = launch.kind
            SpawnGuard.forking {
                process.startProcess(
                    executable: launch.executable,
                    args: launch.arguments,
                    environment: launch.environment,
                    execName: launch.execName,
                    currentDirectory: launchDirectory
                )
                let flags = fcntl(process.childfd, F_GETFD)
                if flags >= 0 { _ = fcntl(process.childfd, F_SETFD, flags | FD_CLOEXEC) }
            }
            SystemCompletionEnvironment.shared.setShellProcess(pid: process.shellPid)
        } catch {
            failure = "Could not prepare the shell: \(error.localizedDescription)"
        }
    }

    private func makeEmulator() -> BlockEmulator {
        let emulator = BlockEmulator(cols: cols, rows: rows)
        emulator.apply(dark: isDark)
        // once a full-screen view owns the screen it answers terminal queries itself
        emulator.onResponse = { [weak self] data in
            guard let self else { return }
            if self.altScreen != nil { return }
            self.write(Array(data))
        }
        emulator.onBufferSwitch = { [weak self] in self?.bufferSwitched() }
        emulator.onProgress = { [weak self] report in self?.progress = report }
        emulator.onTitle = { [weak self] title in
            self?.programTitle = title
            self?.reportTitle()
        }
        return emulator
    }

    private func handle(_ piece: StreamPiece) {
        switch piece {
        case .output(let bytes):
            route(bytes)
        case .event(.notification(let title, let body)):
            Notifier.post(title: title, body: body)
        case .event(.environment(let variables)):
            guard !variables.isEmpty else { return }
            if insideRemote || pendingHello != nil {
                if remotes.count <= 1 {
                    connection?.channel.environment = variables
                    remoteEnvironment = ActiveEnvironment.detect(in: variables)
                }
                return
            }
            liveEnvironment = variables
            localEnvironment = ActiveEnvironment.detect(in: variables)
            guard paneFocused || !Self.liveEnvironmentApplied else { return }
            Self.liveEnvironmentApplied = true
            completionEnvironment.applyLiveEnvironment(variables)
        case .event(.commandStarted):
            guard phase == .submitted else { return }
            phase = .running
            startedAt = .now
            resetProgramState()
            scheduleRender()
        case .event(.promptReady(let exitCode, let path)):
            let host = remote?.label
            let hadRunning = current != nil
            endRemote()
            finishCommand(exitCode: exitCode)
            if let host, !hadRunning { appendNotice("Disconnected from \(host)", exitCode: exitCode) }
            strayOutput = []
            directory = path
            phase = .ready
            companionTap?(.phase(.ready, directory: path))
            onLayoutChange()
            if resumeRemoteIfNeeded() { return }
            refreshGit(for: path)
            if !isAuxiliary { refreshProject(for: path) }
            runPending()
        case .event(.sshStarted(let socket, let target)):
            guard phase == .running, !insideRemote, connection == nil, SSHConnection.accepts(socket: socket) else { return }
            let connection = SSHConnection(socket: socket, target: SSHTarget(identifier: target))
            self.connection = connection
            connection.start()
        case .event(.remoteHello(let token, let kind, let host)):
            guard phase == .running else { return }
            pendingHello = (token, kind, host)
        case .event(.remotePrompt(let token, let exitCode, let path)):
            remotePrompt(token: token, exitCode: exitCode, directory: path)
        }
    }

    private func runPending() {
        guard let pending = pendingCommand else { return }
        pendingCommand = nil
        submit(pending)
    }

    private func remotePrompt(token: String, exitCode: Int32?, directory path: String) {
        if let index = remotes.lastIndex(where: { $0.token == token }) {
            remotes.removeSubrange(remotes.index(after: index)...)
            reloadingToken = nil
            finishCommand(exitCode: exitCode)
        } else {
            guard phase == .running, let block = current else { return }
            let hello = pendingHello?.token == token ? pendingHello : nil
            let kind = hello.flatMap { RemoteShellKind(rawValue: $0.kind) } ?? .bash
            if let reloading = reloadingToken, remotes.last?.token == reloading { remotes.removeLast() }
            reloadingToken = nil
            let alias = remotes.isEmpty ? connection?.host?.key : nil
            let host = hello?.host ?? connection?.target.map { $0.user + "@" + $0.hostname } ?? "remote"
            let shell = RemoteShell(token: token, kind: kind, host: host, alias: alias)
            if localDirectory == nil { localDirectory = directory }
            remotes.append(shell)
            connection?.markIntegrated()
            finishCommand(exitCode: nil)
            block.markConnected(to: shell.label)
        }
        pendingHello = nil
        strayOutput = []
        if let wanted = reconnectDirectory, path != wanted {
            reconnectDirectory = nil
            directory = wanted
            phase = .ready
            onLayoutChange()
            submit("cd \(quoted(wanted))", recordsHistory: false)
            return
        }
        reconnectDirectory = nil
        directory = path
        phase = .ready
        companionTap?(.phase(.ready, directory: path))
        onLayoutChange()
        refreshRemote(for: path)
        runPending()
    }

    private func refreshRemote(for path: String) {
        gitGeneration += 1
        projectGeneration += 1
        let gitTicket = gitGeneration
        let projectTicket = projectGeneration
        guard let channel = remoteChannel else {
            git = nil
            if project != .empty { project = .empty }
            return
        }
        Task {
            let status = await channel.gitStatus(in: path)
            guard gitTicket == gitGeneration else { return }
            git = status
        }
        guard !isAuxiliary else { return }
        Task {
            let found = await channel.project(in: path)
            guard projectTicket == projectGeneration else { return }
            if found != project {
                project = found
                variantChoices = VariantStore.load(roots: found.roots, variants: found.variants)
                toolChoice = ToolChoiceStore.load(roots: found.roots)
            }
        }
    }

    private func endRemote() {
        remotes.removeAll()
        remoteEnvironment = nil
        localDirectory = nil
        reloadingToken = nil
        pendingHello = nil
        connection?.stop()
        connection = nil
    }

    private func appendNotice(_ text: String, exitCode: Int32?) {
        let emulator = makeEmulator()
        let block = Block(command: "", directory: directory, git: nil, notice: text, emulator: emulator)
        if !strayOutput.isEmpty { block.append(strayOutput) }
        block.finish(exitCode: exitCode == 0 ? nil : exitCode, duration: nil)
        blocks.append(block)
        companionTap?(.notice(text: text))
    }

    private func resetProgramState() {
        reportsColorScheme = false
        reportsFocus = false
        reportsInBandResize = false
        pointers.resetAll()
        controlHold = []
        publishedWindow = nil
        publishedInBand = nil
        mouseEncoding = .x10
        lastMotion = nil
        progress = nil
        outputProgress = OutputProgress()
        textProgress = nil
        let hadTitle = programTitle != nil
        programTitle = nil
        if hadTitle { reportTitle() }
    }

    private func answer(_ requests: [TerminalRequest]) {
        for request in requests {
            switch request {
            case .privateMode(2031, let enabled):
                reportsColorScheme = enabled
            case .privateMode(1004, let enabled):
                reportsFocus = enabled
            case .privateMode(let mode, let enabled):
                guard let encoding = MouseEncoding(privateMode: mode) else { break }
                if enabled {
                    mouseEncoding = encoding
                } else if mouseEncoding == encoding {
                    mouseEncoding = .x10
                }
            case .colorSchemeQuery:
                write(TerminalReply.colorScheme(dark: isDark))
            case .capabilities(let names):
                for name in names { write(TerminalReply.capability(name)) }
            }
        }
    }

    private func route(_ bytes: [UInt8]) {
        if let connection, !insideRemote, let password = connection.observe(bytes) {
            process.send(data: Array((password + "\r").utf8)[...])
        }
        if isRemote, phase == .ready {
            strayOutput.append(contentsOf: bytes)
            if strayOutput.count > Self.strayLimit { strayOutput.removeFirst(strayOutput.count - Self.strayLimit) }
            return
        }
        guard phase == .running, let block = current else { return }
        if isRemote { watchSudo(bytes) }
        let extracted = takeControls(bytes)
        var cursor = 0
        for mark in extracted.controls {
            let end = min(max(mark.at, cursor), extracted.bytes.count)
            if cursor < end { present(Array(extracted.bytes[cursor..<end]), to: block) }
            apply(mark.kind)
            cursor = end
        }
        if cursor < extracted.bytes.count { present(cursor == 0 ? extracted.bytes : Array(extracted.bytes[cursor...]), to: block) }
        scheduleRender()
    }

    private func takeControls(_ bytes: [UInt8]) -> TerminalControlFilter.Extraction {
        let extracted: TerminalControlFilter.Extraction
        if controlHold.isEmpty {
            extracted = TerminalControlFilter.extract(bytes)
        } else {
            controlHold.append(contentsOf: bytes)
            extracted = TerminalControlFilter.extract(controlHold)
        }
        controlHold = extracted.held
        return extracted
    }

    private func present(_ bytes: [UInt8], to block: Block) {
        answer(TerminalRequestScanner.scan(bytes[...]))
        var rest = bytes[...]
        while !rest.isEmpty {
            // while a close is pending, the program coming back to the alternate screen is what to look for
            let entering = altScreen == nil || leavingAltScreen != nil
            guard let end = AltScreenSequence.firstSwitch(in: rest, entering: entering) else {
                deliver(rest.count == bytes.count ? bytes : Array(rest), to: block)
                break
            }
            deliver(Array(rest[..<end]), to: block)
            rest = rest[end...]
            if altScreen == nil {
                enterAltScreen(for: block)
            } else if entering {
                leavingAltScreen?.cancel()
                leavingAltScreen = nil
            } else {
                closeAltScreenSoon()
            }
        }
    }

    private func apply(_ kind: TerminalControlFilter.Control.Kind) {
        switch kind {
        case .inBandResize(let enabled):
            reportsInBandResize = enabled
            if enabled { publishWindowSize() }
        case .inBandResizeQuery:
            write(TerminalReply.inBandResizeMode(enabled: reportsInBandResize))
        case .pointer(let command):
            applyPointer(command)
        case .reset:
            reportsInBandResize = false
            pointers.resetAll()
            showPointer()
        }
    }

    private func applyPointer(_ command: PointerCommand) {
        switch command {
        case .set(let name):
            if name.isEmpty { pointers.clear() } else { pointers.set(name) }
            showPointer()
        case .push(let names):
            pointers.push(names)
            showPointer()
        case .pop:
            pointers.pop()
            showPointer()
        case .query(let names):
            write(TerminalReply.pointerShape(pointers.answer(names)))
        }
    }

    private func showPointer() {
        altScreen?.setPointer(pointers.current)
    }

    private var gridPixels: (width: Int, height: Int) {
        let cell = altScreen?.cellPixels ?? TerminalGrid.cell(
            width: Double(TerminalMetrics.cellWidth), height: Double(TerminalMetrics.lineHeight), scale: Double(BlockEmulator.backingScale)
        )
        return TerminalGrid.pixels(columns: cols, rows: rows, cellWidth: cell.width, cellHeight: cell.height)
    }

    private func closeAltScreen() {
        leavingAltScreen?.cancel()
        leavingAltScreen = nil
        altScreen = nil
        pointers.isAlternate = false
        if let grid = paneGrid, grid.cols != cols || grid.rows != rows {
            cols = grid.cols
            rows = grid.rows
            publishWindowSize()
        }
    }

    private func followFullScreenGrid(_ host: AltScreenHost) {
        let grid = host.grid
        guard grid.cols > 1, grid.rows > 1, grid.cols != cols || grid.rows != rows else { return }
        cols = grid.cols
        rows = grid.rows
        publishWindowSize()
    }

    private func deliver(_ bytes: [UInt8], to block: Block) {
        companionTap?(.output(blockID: block.id, bytes: Data(bytes)))
        if let altScreen {
            // the full-screen view's own engine draws the program's images, so the block keeps only the text
            let plain = altScreen.feed(bytes)
            guard !plain.isEmpty else { return }
            for request in TerminalRequestScanner.scan(plain[...]) {
                if case .privateMode(1016, let enabled) = request { altScreen.reportsPixels = enabled }
            }
            block.append(plain)
        } else {
            block.append(bytes)
            outputProgress.feed(bytes)
            if textProgress != outputProgress.percent { textProgress = outputProgress.percent }
        }
    }

    /// How long a program may stay out of the alternate screen before the full-screen view closes.
    static let altScreenExitGrace: Duration = .milliseconds(250)

    private func bufferSwitched() {
        guard let block = current else { return }
        if block.emulator.isAlternate {
            leavingAltScreen?.cancel()
            leavingAltScreen = nil
            enterAltScreen(for: block)
        } else {
            closeAltScreenSoon()
        }
    }

    /// Closes the full-screen view unless the program returns to the alternate screen within the grace period.
    /// ncurses programs such as nano leave and at once re-enter the alternate screen to redraw after a resize. Closing
    /// straight away would hand them the block grid's size, which differs, so they would redraw again and the pane would
    /// flip between the two views without end, mostly showing a freshly cleared screen.
    private func closeAltScreenSoon() {
        guard let host = altScreen, leavingAltScreen == nil else { return }
        leavingAltScreen = Task { [weak self, weak host] in
            try? await Task.sleep(for: Self.altScreenExitGrace)
            guard !Task.isCancelled, let self, let host, self.altScreen === host else { return }
            self.closeAltScreen()
        }
    }

    private func enterAltScreen(for block: Block) {
        guard altScreen == nil else { return }
        outputProgress = OutputProgress()
        textProgress = nil
        let host = AltScreenHost(cols: cols, rows: rows)
        host.onInput = { [weak self] bytes in self?.write(bytes) }
        host.onFiles = { [weak self] urls in self?.pasteFiles(urls) }
        host.onTitle = { [weak self] title in
            self?.programTitle = title
            self?.reportTitle()
        }
        host.onDragTarget = { [weak self] targeted in self?.isDropTargeted = targeted }
        host.onResize = { [weak self, weak host] _, _ in
            DispatchQueue.main.async { [weak self, weak host] in
                guard let self, let host, self.altScreen === host else { return }
                self.followFullScreenGrid(host)
            }
        }
        host.onWindow = { [weak self, weak host] in
            guard let self, let host, self.altScreen === host else { return }
            self.followFullScreenGrid(host)
            self.publishWindowSize()
        }
        host.apply(dark: isDark)
        host.replay(block.rawBytes)
        pointers.isAlternate = true
        altScreen = host
        host.setPointer(pointers.current)
    }

    private func finishCommand(exitCode: Int32?) {
        sudoOffer = nil
        sudoWatch = nil
        closeAltScreen()
        runningOutputFrame = nil
        resetProgramState()
        guard let block = current else { return }
        let elapsed = startedAt.map { ContinuousClock.now - $0 }
        block.finish(exitCode: exitCode, duration: elapsed)
        companionTap?(.blockFinished(blockID: block.id, exitCode: exitCode))
        onBlockFinished()
        startedAt = nil
        if block.command == "clear" { clearBlocks() }
    }

    private func scheduleRender() {
        guard altScreen == nil, !renderPending else { return }
        renderPending = true
        Task {
            try? await Task.sleep(for: .milliseconds(60))
            renderPending = false
            current?.refreshOutput()
        }
    }

    func switchBranch(to name: String) async -> String? {
        let path = directory
        if let channel = remoteChannel {
            let failure = await channel.switchBranch(to: name, in: path)
            refreshRemote(for: path)
            return failure
        }
        let failure = await GitInspector.switchBranch(to: name, in: path)
        refreshGit(for: path)
        return failure
    }

    func createBranch(named name: String) async -> String? {
        let path = directory
        if let channel = remoteChannel {
            let failure = await channel.createBranch(named: name, in: path)
            refreshRemote(for: path)
            return failure
        }
        let failure = await GitInspector.createBranch(named: name, in: path)
        refreshGit(for: path)
        return failure
    }

    func branches() async -> [String] {
        if let channel = remoteChannel { return await channel.branches(in: directory) }
        return await GitInspector.branches(in: directory)
    }

    func unifiedDiff(staged: Bool) async -> String {
        let path = directory
        if let channel = remoteChannel {
            let body = staged ? "git diff --cached" : "git diff HEAD"
            let script = RemoteGit.script(in: path, body)
            let result = await Task.detached { channel.run(script, timeout: 20) }.value
            return result?.output ?? ""
        }
        return await Task.detached { GitInspector.unifiedDiff(staged: staged, in: path) }.value
    }

    func commitChanges(message: String, push: Bool) {
        let text = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        var command = "git add -A && git commit -m \(quoted(text))"
        if push { command += " && git push" }
        submit(command)
    }

    func pushChanges() {
        submit("git push")
    }

    func pullChanges() {
        submit("git pull")
    }

    private func refreshProject(for path: String) {
        guard !isRemote else { return }
        projectGeneration += 1
        let generation = projectGeneration
        Task {
            let coldCache = DestinationCache.shared.destinations == nil
            let found = await ProjectDetection.detect(in: path)
            guard apply(found, for: path, generation: generation) else { return }
            guard coldCache, ProjectDetection.usesXcode(found) else { return }
            await XcodeDestinations.prepare()
            apply(await ProjectDetection.detect(in: path), for: path, generation: generation)
        }
    }

    @discardableResult
    private func apply(_ found: ProjectSnapshot, for path: String, generation: Int) -> Bool {
        guard generation == projectGeneration else { return false }
        ProjectShortcutIndex.shared.set(found.shortcuts, for: path)
        if found != project {
            project = found
            variantChoices = VariantStore.load(roots: found.roots, variants: found.variants)
            toolChoice = ToolChoiceStore.load(roots: found.roots)
        }
        return true
    }

    func run(_ action: ProjectAction) {
        if !isRemote, ResolvedBar.resolve(project, preferences: .current).subShell {
            runner.start(action, command: project.commandLine(for: action, selection: variantChoices, from: action.root))
        } else {
            submit(project.commandLine(for: action, selection: variantChoices, from: directory))
        }
    }

    func cycle(_ variant: ProjectVariant) {
        let current = variantChoices[variant.id].flatMap { variant.options.indices.contains($0) ? $0 : nil } ?? variant.defaultIndex
        choose(variant, index: (current + 1) % max(variant.options.count, 1))
    }

    /// Turns the hidden action shell into an ordinary shell owned by the workspace.
    func popOutAction() {
        guard let sub = runner.release() else { return }
        onPopOut(sub)
    }

    /// Makes a former action shell behave like any other: history, project detection.
    func adopt() {
        isAuxiliary = false
        refreshProject(for: directory)
    }

    func chooseTool(_ id: String) {
        toolChoice = id
        ToolChoiceStore.save(id, roots: project.roots)
    }

    func choose(_ variant: ProjectVariant, index: Int) {
        guard variant.options.indices.contains(index) else { return }
        variantChoices[variant.id] = index
        VariantStore.save(index: index, variant: variant.id, roots: project.roots, value: variant.options[index].value)
    }

    private func refreshGit(for path: String) {
        guard !isRemote else { return }
        gitGeneration += 1
        let generation = gitGeneration
        Task {
            let status = await GitInspector.status(in: path)
            guard generation == gitGeneration else { return }
            git = status
        }
    }

    func processTerminated(_ source: LocalProcess, exitCode: Int32?) {
        guard !didExit else { return }
        didExit = true
        companionTap?(.terminated)
        onExit()
    }

    func dataReceived(slice: ArraySlice<UInt8>) {
        bytesReceived += slice.count
        recentOutput.append(contentsOf: slice)
        if recentOutput.count > 512 { recentOutput.removeFirst(recentOutput.count - 512) }
        for piece in parser.consume(slice) {
            handle(piece)
        }
    }

    private struct WindowPixels: Equatable {
        var rows: Int
        var cols: Int
        var height: Int
        var width: Int
    }

    func getWindowSize() -> winsize {
        let pixels = gridPixels
        return winsize(
            ws_row: UInt16(clamping: rows), ws_col: UInt16(clamping: cols),
            ws_xpixel: UInt16(clamping: pixels.width), ws_ypixel: UInt16(clamping: pixels.height)
        )
    }
}
