import Testing
@testable import TurmCore

struct InputAssistTests {
    private let shortcuts = [
        Shortcut(kind: .directory, key: "turm", name: "Turm", value: "/Users/dev/Projects/turm"),
        Shortcut(kind: .directory, key: "api", name: "API", value: "/Users/dev/Projects/api"),
        Shortcut(kind: .directory, key: "Apps", name: "Apps", value: "/Applications"),
        Shortcut(kind: .command, key: "test", name: "Tests", value: "swift test"),
        Shortcut(kind: .file, key: "plan", name: "Plan", value: "/Users/dev/PLAN.md"),
    ]

    @Test func suggestsTheNewestCommandThatExtendsTheText() {
        let commands = ["swift build -c release", "swift test", "git status"]
        #expect(InputAssist.suggestion(for: "sw", commands: commands) == "swift build -c release")
        #expect(InputAssist.suggestion(for: "swift t", commands: commands) == "swift test")
    }

    @Test func noSuggestionForEmptyIdenticalOrMultilineText() {
        #expect(InputAssist.suggestion(for: "", commands: ["ls"]) == nil)
        #expect(InputAssist.suggestion(for: "ls", commands: ["ls"]) == nil)
        #expect(InputAssist.suggestion(for: "echo", commands: ["echo a\necho b"]) == nil)
        #expect(InputAssist.suggestion(for: "make", commands: ["ls", "cd /"]) == nil)
    }

    @Test func remainderIsWhatIsLeftToType() {
        #expect(InputAssist.remainder(of: "git status", after: "git s") == "tatus")
        #expect(InputAssist.remainder(of: "git status", after: "git status") == nil)
        #expect(InputAssist.remainder(of: "git status", after: "ls") == nil)
    }

    @Test func findsTheSigilTokenAtTheEnd() {
        #expect(InputAssist.token(in: "cd @tu")?.kind == .directory)
        #expect(InputAssist.token(in: "cd @tu")?.key == "tu")
        #expect(InputAssist.token(in: "!te")?.kind == .command)
        #expect(InputAssist.token(in: "cat #pl")?.kind == .file)
        #expect(InputAssist.token(in: "cd @")?.key == "")
        #expect(InputAssist.token(in: "cd ~/Projects") == nil)
    }

    @Test func pathsBelowAShortcutAreNotOffered() {
        #expect(InputAssist.token(in: "cd @turm/Sources") == nil)
    }

    @Test func matchesKeepTheKindAndSortCaseInsensitively() {
        let matches = InputAssist.matches(in: "cd @a", shortcuts: shortcuts).map(\.key)
        #expect(matches == ["api", "Apps"])
        #expect(InputAssist.matches(in: "cd @", shortcuts: shortcuts).map(\.key) == ["api", "Apps", "turm"])
        #expect(InputAssist.matches(in: "!t", shortcuts: shortcuts).map(\.key) == ["test"])
    }

    @Test func aKeyTypedInFullOffersNothingMore() {
        #expect(InputAssist.matches(in: "cd @turm", shortcuts: shortcuts).isEmpty)
        #expect(InputAssist.matches(in: "cd @API", shortcuts: shortcuts).isEmpty)
    }

    @Test func applyingInsertsTheTokenNotTheExpansion() {
        let directory = shortcuts[0]
        let command = shortcuts[3]
        let file = shortcuts[4]
        #expect(InputAssist.apply(directory, to: "cd @tu") == "cd @turm")
        #expect(InputAssist.apply(command, to: "!t") == "!test ")
        #expect(InputAssist.apply(file, to: "cat #p") == "cat #plan ")
        #expect(InputAssist.apply(directory, to: "cd ~/Projects") == "cd ~/Projects")
    }
}
