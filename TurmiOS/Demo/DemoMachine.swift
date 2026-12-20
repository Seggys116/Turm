#if targetEnvironment(simulator)
import Foundation
import TurmCore

final class DemoMachine {
    struct Reply {
        var output: [String] = []
        var exitCode: Int32 = 0
    }

    enum Flavor {
        case zsh
        case bash
    }

    let user: String
    let host: String
    let home: String
    let flavor: Flavor
    private(set) var directory: String
    private let projectRoot: String?
    private(set) var branch: String?
    private let branches: [String]
    private let git: CompanionGit?

    init(user: String, host: String, home: String, flavor: Flavor, directory: String, git: CompanionGit? = nil, branches: [String] = []) {
        self.user = user
        self.host = host
        self.home = home
        self.flavor = flavor
        self.directory = directory
        self.git = git
        projectRoot = git == nil ? nil : directory
        branch = git?.branch
        self.branches = git.map { Array(Set(branches + [$0.branch])).sorted() } ?? []
    }

    var location: String {
        PathDisplay.abbreviate(directory, home: home)
    }

    var branchNames: [String] { branches }

    var currentGit: CompanionGit? {
        guard let git, let branch, let projectRoot, directory == projectRoot || directory.hasPrefix(projectRoot + "/") else { return nil }
        return CompanionGit(branch: branch, files: git.files, added: git.added, removed: git.removed)
    }

    func switchBranch(to name: String) -> String? {
        guard branches.contains(name) else { return "error: pathspec '\(name)' did not match any file(s) known to git" }
        branch = name
        return nil
    }

    func run(_ line: String) -> Reply {
        let words = Self.words(line)
        guard let command = words.first else { return Reply() }
        let arguments = Array(words.dropFirst())
        switch command {
        case "cd":
            return changeDirectory(arguments.first)
        case "pwd":
            return Reply(output: [directory])
        case "ls":
            return Reply(output: listing(long: arguments.contains { $0.hasPrefix("-") && $0.contains("l") }))
        case "echo":
            return Reply(output: [arguments.joined(separator: " ")])
        case "whoami":
            return Reply(output: [user])
        case "hostname":
            return Reply(output: [host])
        case "date":
            return Reply(output: [Date().formatted(.dateTime.weekday().day().month().hour().minute().second().year())])
        case "uname":
            return Reply(output: [flavor == .zsh ? (arguments.isEmpty ? "Darwin" : "Darwin \(host) 25.0.0 Darwin Kernel arm64") : (arguments.isEmpty ? "Linux" : "Linux \(host) 6.8.0-45-generic x86_64 GNU/Linux")])
        case "git":
            return gitCommand(arguments)
        case "swift", "npm", "terraform":
            return toolCommand(command, arguments)
        case "clear", "true", "sleep", "exit", "logout":
            return Reply()
        case "false":
            return Reply(exitCode: 1)
        default:
            let message = flavor == .zsh ? "zsh: command not found: \(command)" : "bash: \(command): command not found"
            return Reply(output: [message], exitCode: 127)
        }
    }

    private func changeDirectory(_ target: String?) -> Reply {
        guard let target, target != "~" else {
            directory = home
            return Reply()
        }
        let expanded = target.hasPrefix("~/") ? home + target.dropFirst(1) : target
        let base = expanded.hasPrefix("/") ? [] : directory.split(separator: "/").map(String.init)
        var parts = base
        for part in expanded.split(separator: "/").map(String.init) {
            switch part {
            case ".": continue
            case "..": if !parts.isEmpty { parts.removeLast() }
            default: parts.append(part)
            }
        }
        directory = "/" + parts.joined(separator: "/")
        return Reply()
    }

    private var entries: [(name: String, folder: Bool)] {
        if currentGit != nil {
            [("Packages", true), ("README.md", false), ("Turm", true), ("Turm.xcodeproj", true), ("TurmiOS", true), ("docs", true)]
        } else if directory == home {
            [("Desktop", true), ("Documents", true), ("Downloads", true), ("Projects", true)]
        } else {
            [("README.md", false), ("src", true)]
        }
    }

    private func listing(long: Bool) -> [String] {
        let entries = entries
        let styled = entries.map { $0.folder ? "\u{1B}[34m\($0.name)\u{1B}[0m" : $0.name }
        guard long else { return [styled.joined(separator: "  ")] }
        return zip(entries, styled).map { entry, name in
            (entry.folder ? "drwxr-xr-x  5 " : "-rw-r--r--  1 ") + "\(user)  staff  \(entry.folder ? 160 : 2048)  Oct  1 17:44 \(name)"
        }
    }

    private enum Project {
        case swift
        case node
        case terraform
    }

    private var project: Project? {
        if directory.hasSuffix("/api") { return .node }
        if directory.hasSuffix("/infra") { return .terraform }
        return currentGit != nil ? .swift : nil
    }

    func actions() -> [CompanionAction] {
        func action(_ id: String, _ title: String, _ symbol: String, _ command: String, _ group: String, featured: Bool = true) -> CompanionAction {
            CompanionAction(id: id, title: title, symbol: symbol, command: command, group: group, featured: featured)
        }
        switch project {
        case .swift:
            return [
                action("swiftpm.build", "Build", "hammer.fill", "swift build", "Swift Package"),
                action("swiftpm.test", "Test", "checkmark.seal.fill", "swift test", "Swift Package"),
                action("swiftpm.run", "Run", "play.fill", "swift run", "Swift Package"),
                action("swiftpm.clean", "Clean", "trash", "swift package clean", "Swift Package", featured: false),
            ]
        case .node:
            return [
                action("node.install", "Install", "shippingbox", "npm install", "Node"),
                action("node.build", "Build", "hammer.fill", "npm run build", "Node"),
                action("node.test", "Test", "checkmark.seal.fill", "npm test", "Node"),
                action("node.dev", "Dev", "play.fill", "npm run dev", "Node", featured: false),
            ]
        case .terraform:
            return [
                action("terraform.init", "Init", "shippingbox", "terraform init", "Terraform"),
                action("terraform.validate", "Validate", "checklist", "terraform validate", "Terraform"),
                action("terraform.plan", "Plan", "doc.text.magnifyingglass", "terraform plan", "Terraform"),
                action("terraform.apply", "Apply", "play.fill", "terraform apply", "Terraform", featured: false),
            ]
        case nil:
            return []
        }
    }

    private func toolCommand(_ tool: String, _ arguments: [String]) -> Reply {
        switch (tool, arguments.first) {
        case ("swift", "build"):
            return Reply(output: ["Building for debugging...", "[3/3] Compiling TurmCore ShellEvent.swift", "Build complete! (2.31s)"])
        case ("swift", "test"):
            return Reply(output: ["Building for debugging...", "Build complete! (1.84s)", "\u{1B}[32m✔\u{1B}[0m Test run with 11 tests in 1 suite passed after 0.930 seconds."])
        case ("swift", "run"):
            return Reply(output: ["Building for debugging...", "Build complete! (0.42s)", "turm 2.1.8"])
        case ("swift", "package"):
            return Reply()
        case ("npm", "install"):
            return Reply(output: ["", "up to date, audited 412 packages in 1s", "", "found \u{1B}[32m0\u{1B}[0m vulnerabilities"])
        case ("npm", "test"):
            return Reply(output: ["", "> api@2.4.0 test", "> vitest run", "", " \u{1B}[32m✓\u{1B}[0m src/routes/billing/invoices.test.ts (12 tests)", "", " Test Files  1 passed (1)", "      Tests  12 passed (12)"])
        case ("npm", "run"):
            return Reply(output: ["", "> api@2.4.0 \(arguments.dropFirst().first ?? "")", "", "\u{1B}[36mvite v5.4.8\u{1B}[0m \u{1B}[32mbuilding for production...\u{1B}[0m", "\u{1B}[32m✓\u{1B}[0m 412 modules transformed.", "\u{1B}[32m✓ built in 2.84s\u{1B}[0m"])
        case ("terraform", "init"):
            return Reply(output: ["Initializing the backend...", "", "\u{1B}[32mTerraform has been successfully initialized!\u{1B}[0m"])
        case ("terraform", "validate"):
            return Reply(output: ["\u{1B}[32mSuccess!\u{1B}[0m The configuration is valid."])
        case ("terraform", "plan"), ("terraform", "apply"):
            return Reply(output: ["aws_cloudfront_distribution.cdn: Refreshing state... [id=E2QX7RZ1K8LMNO]", "", "No changes. Your infrastructure matches the configuration."])
        default:
            let message = flavor == .zsh ? "zsh: command not found: \(tool)" : "bash: \(tool): command not found"
            return Reply(output: [message], exitCode: 127)
        }
    }

    // what tab offers on the demo mac: commands first, git's own subcommands, folders after cd, otherwise the folder's entries
    func completions(line: String, cursor: Int) -> (start: Int, end: Int, items: [CompanionCompletion]) {
        let units = Array(line.utf16)
        let end = min(max(cursor, 0), units.count)
        let head = String(decoding: units[..<end], as: UTF16.self)
        let wordStart = head.lastIndex(of: " ").map { head.index(after: $0) } ?? head.startIndex
        let word = String(head[wordStart...])
        let start = head[..<wordStart].utf16.count
        let before = Self.words(String(head[..<wordStart]))
        let items: [CompanionCompletion]
        if before.isEmpty {
            items = Self.commandNames.filter { $0.hasPrefix(word) }
                .map { CompanionCompletion(insert: $0, display: $0, detail: "command", symbol: "terminal") }
        } else if before == ["git"] {
            items = ["branch", "checkout", "commit", "diff", "log", "pull", "push", "status", "switch"].filter { $0.hasPrefix(word) }
                .map { CompanionCompletion(insert: $0, display: $0, detail: "subcommand", symbol: "chevron.right.square") }
        } else {
            let folders = before.first == "cd"
            items = entries.filter { (!folders || $0.folder) && $0.name.hasPrefix(word) }
                .map { CompanionCompletion(insert: $0.name + ($0.folder ? "/" : ""), display: $0.name, detail: $0.folder ? "folder" : "file", symbol: $0.folder ? "folder" : "doc") }
        }
        return (start, end, items)
    }

    private static let commandNames = ["cat", "cd", "clear", "date", "echo", "git", "hostname", "ls", "npm", "pwd", "swift", "terraform", "uname", "whoami"]

    private func gitCommand(_ arguments: [String]) -> Reply {
        guard let git = currentGit else {
            return Reply(output: ["fatal: not a git repository (or any of the parent directories): .git"], exitCode: 128)
        }
        switch arguments.first {
        case "status":
            return Reply(output: [
                "On branch \(git.branch)",
                "Changes not staged for commit:",
                "\t\u{1B}[31mmodified:   TurmiOS/Blocks/CommandField.swift\u{1B}[0m",
                "",
                "no changes added to commit (use \"git add\" and/or \"git commit -a\")",
            ])
        case "branch":
            return Reply(output: branches.map { $0 == git.branch ? "* \u{1B}[32m\($0)\u{1B}[0m" : "  \($0)" })
        case "switch", "checkout":
            guard let name = arguments.dropFirst().first else { return Reply(output: ["fatal: missing branch name"], exitCode: 128) }
            if let failure = switchBranch(to: name) { return Reply(output: [failure], exitCode: 1) }
            return Reply(output: ["Switched to branch '\(name)'"])
        case nil:
            return Reply(output: ["usage: git [-v | --version] [-h | --help] <command> [<args>]"], exitCode: 1)
        default:
            return Reply()
        }
    }

    private static func words(_ line: String) -> [String] {
        var words: [String] = []
        var current = ""
        var quote: Character?
        for character in line {
            if let open = quote {
                if character == open { quote = nil } else { current.append(character) }
            } else if character == "\"" || character == "'" {
                quote = character
            } else if character.isWhitespace {
                if !current.isEmpty { words.append(current) }
                current = ""
            } else {
                current.append(character)
            }
        }
        if !current.isEmpty { words.append(current) }
        return words
    }
}
#endif
