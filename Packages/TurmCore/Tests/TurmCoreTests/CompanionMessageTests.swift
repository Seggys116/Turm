import Foundation
import Testing
@testable import TurmCore

struct CompanionMessageTests {
    private let id = UUID()
    private let block = UUID()

    private let git = CompanionGit(branch: "main", files: 3, added: 10, removed: 2)
    private var shortcut: Shortcut { Shortcut(id: id, kind: .directory, key: "proj", name: "Projects", value: "/Users/z/Projects") }

    @Test func anOlderSessionSummaryStillDecodes() throws {
        let raw = """
        {"id":"\(id.uuidString)","title":"build","location":"~/Projects","phase":"running"}
        """
        let decoded = try JSONDecoder().decode(SessionSummary.self, from: Data(raw.utf8))
        #expect(decoded.title == "build")
        #expect(decoded.phase == .running)
        #expect(decoded.spaceID == nil)
        #expect(decoded.spaceName == nil)
    }

    private var summary: SessionSummary {
        SessionSummary(
            id: id, title: "build", location: "~/Projects", phase: .running, activity: .progress(percent: 42),
            remoteLabel: "prod", windowTitle: "Turm", branch: "main", directory: "/Users/z/Projects"
        )
    }

    private var everyMessage: [CompanionMessage] {
        [
            .pairBegin(deviceID: id, name: "Phone", commitment: Data(repeating: 1, count: 32)),
            .pairKey(macID: id, macName: "Mac", publicKey: Data(repeating: 2, count: 32)),
            .pairReveal(publicKey: Data(repeating: 5, count: 32), nonce: Data(repeating: 6, count: 32), confirmation: Data(repeating: 7, count: 32)),
            .pairBegin(deviceID: id, name: "Phone", commitment: Data(repeating: 1, count: 32), confirms: true),
            .pairKey(macID: id, macName: "Mac", publicKey: Data(repeating: 2, count: 32), awaitsConfirm: true),
            .pairDone(confirmation: Data(repeating: 3, count: 32)),
            .pairConfirm,
            .hello(version: .current, deviceID: id, name: "Phone", proof: Data(repeating: 4, count: 32)),
            .ping,
            .listSessions,
            .attach(id: id),
            .detach(id: id),
            .submit(id: id, text: "ls -la"),
            .input(id: id, bytes: Data([3, 27, 91, 65])),
            .interrupt(id: id),
            .resize(id: id, cols: 80, rows: 24),
            .create(directory: "~/Projects", command: "make", space: nil),
            .create(directory: nil, command: nil, space: id),
            .close(id: id, force: true),
            .welcome(version: .current, macName: "Mac"),
            .incompatible(version: CompanionVersion(app: "1.4.0", kinds: ["hello"], essential: ["hello"])),
            .addresses(hosts: ["192.168.1.5", "100.101.102.103", "mac.local"], port: 7337),
            .pong,
            .sessions([summary]),
            .sessionChanged(summary),
            .sessionClosed(id: id),
            .snapshot(
                id: id, cols: 100, rows: 30,
                history: [BlockSummary(
                    id: block, command: "ls", location: "~", exitCode: 0, text: "a\nb", directory: "/Users/z", git: git,
                    host: "prod", connectedTo: "box", duration: 1.5, styled: Data("\u{1B}[31ma\u{1B}[0m\r\nb".utf8)
                ), BlockSummary(id: UUID(), command: "pwd", location: "~", exitCode: 0, text: "/")],
                running: RunningBlock(
                    id: block, command: "top", location: "~", bytes: Data([0x1B, 0x5B, 0x48]), directory: "/Users/z", git: git, host: nil
                )
            ),
            .snapshot(id: id, cols: 100, rows: 30, history: [], running: nil),
            .blockStarted(id: id, blockID: block, command: "ls", location: "~", directory: "/Users/z", git: git, host: "prod"),
            .blockStarted(id: id, blockID: block, command: "ls", location: "~", directory: "/Users/z", git: nil, host: nil),
            .directoryShortcut(path: "/Users/z/Projects"),
            .commandShortcut(command: "make test"),
            .listShortcuts,
            .saveShortcut(shortcut),
            .removeShortcut(id: id),
            .listBranches(id: id),
            .switchBranch(id: id, name: "feature/x"),
            .revealInFinder(path: "/Users/z/Projects"),
            .diff(id: id, scope: .commit("abc123def456")),
            .diffResult(id: id, text: "diff --git a/f b/f\n--- a/f\n+++ b/f", truncated: false),
            .listDirectory(id: id, path: "/tmp"),
            .directoryListing(id: id, path: "/tmp", entries: [RemoteFileEntry(name: "a.txt", isDirectory: false, size: 42, modified: 1_000_000)]),
            .readFile(id: id, path: "/tmp/a.txt"),
            .fileContents(id: id, path: "/tmp/a.txt", data: Data([0x48, 0x69, 0x0A]), truncated: false),
            .writeFile(id: id, path: "/tmp/b.txt", data: Data([0x48, 0x69]), overwrite: false),
            .cancelTransfer(id: id),
            .complete(id: id, line: "git checkout fea", cursor: 16),
            .completions(id: id, line: "git checkout fea", cursor: 16, start: 13, end: 16, items: [
                CompanionCompletion(insert: "feature/x", display: "feature/x", detail: "branch", symbol: "arrow.triangle.branch"),
                CompanionCompletion(insert: "'my file.txt'", display: "my file.txt", symbol: "doc"),
            ]),
            .completions(id: id, line: "", cursor: 0, start: 0, end: 0, items: []),
            .listActions(id: id),
            .actions(id: id, items: [
                CompanionAction(id: "swiftpm.build", title: "Build", symbol: "hammer.fill", command: "swift build", group: "Swift Package", featured: true),
                CompanionAction(id: "swiftpm.clean", title: "Clean", symbol: "trash", command: "cd '/Users/z/p' && swift package clean", group: "Swift Package", featured: false),
            ]),
            .directoryShortcutInfo(path: "/Users/z", existing: shortcut, draft: shortcut),
            .commandShortcutInfo(command: "make", existing: nil, draft: shortcut),
            .shortcuts([shortcut]),
            .branches(id: id, names: ["main", "dev"], current: "main"),
            .branchSwitched(id: id, name: "dev", failure: nil),
            .branchSwitched(id: id, name: "dev", failure: "error: pathspec"),
            .ok(request: "saveShortcut"),
            .output(id: id, blockID: block, bytes: Data([0, 255])),
            .blockFinished(id: id, blockID: block, exitCode: nil),
            .blockFinished(id: id, blockID: block, exitCode: 130),
            .phase(id: id, phase: .ready, directory: "/tmp"),
            .title(id: id, text: "vim"),
            .confirmClose(id: id, message: "Active job"),
            .error(code: CompanionErrorCode.notFound, text: "No such shell"),
        ]
    }

    @Test func everyMessageSurvivesJSON() throws {
        for message in everyMessage {
            let data = try JSONEncoder().encode(message)
            #expect(try JSONDecoder().decode(CompanionMessage.self, from: data) == message)
        }
    }

    @Test func theSampleCoversEveryKindAndEachEncodesUnderItsKind() throws {
        #expect(Set(everyMessage.map(\.kind)) == Set(CompanionMessage.Kind.allCases))
        for message in everyMessage {
            let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(message)) as? [String: Any]
            #expect(object.map { Array($0.keys) } == [message.kind.rawValue])
        }
    }

    @Test func pairingMessagesWithoutTheConfirmFieldsDecodeAndStayUnchanged() throws {
        let commitment = Data(repeating: 1, count: 32).base64EncodedString()
        let begin = #"{"pairBegin":{"deviceID":"\#(id.uuidString)","name":"Phone","commitment":"\#(commitment)"}}"#
        let key = #"{"pairKey":{"macID":"\#(id.uuidString)","macName":"Mac","publicKey":"\#(commitment)"}}"#
        let oldBegin = try JSONDecoder().decode(CompanionMessage.self, from: Data(begin.utf8))
        let oldKey = try JSONDecoder().decode(CompanionMessage.self, from: Data(key.utf8))
        #expect(oldBegin == .pairBegin(deviceID: id, name: "Phone", commitment: Data(repeating: 1, count: 32), confirms: nil))
        #expect(oldKey == .pairKey(macID: id, macName: "Mac", publicKey: Data(repeating: 1, count: 32), awaitsConfirm: nil))
        for message in [oldBegin, oldKey] {
            let object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(message)) as? [String: Any])
            let fields = try #require(object[message.kind.rawValue] as? [String: Any])
            #expect(fields["confirms"] == nil && fields["awaitsConfirm"] == nil)
        }
    }

    @Test func pairingMessagesIgnoreFieldsTheyDoNotKnow() throws {
        let commitment = Data(repeating: 1, count: 32).base64EncodedString()
        let raw = #"{"pairBegin":{"deviceID":"\#(id.uuidString)","name":"Phone","commitment":"\#(commitment)","confirms":true,"future":7}}"#
        let decoded = try JSONDecoder().decode(CompanionMessage.self, from: Data(raw.utf8))
        #expect(decoded == .pairBegin(deviceID: id, name: "Phone", commitment: Data(repeating: 1, count: 32), confirms: true))
    }

    @Test func pairConfirmIsNotEssential() {
        #expect(!CompanionMessage.Kind.pairConfirm.isEssential)
    }

    @Test func everyMessageSurvivesFraming() throws {
        var coder = CompanionFrameCoder()
        var stream = Data()
        let messages = everyMessage
        for message in messages { stream.append(try CompanionFrameCoder.encode(message)) }
        #expect(try coder.feed(stream) == messages)
    }

    @Test func absentOptionalBlockFieldsDecodeAsNil() throws {
        let json = #"{"id":"\#(UUID().uuidString)","command":"ls","location":"~","text":"x","directory":""}"#
        let decoded = try JSONDecoder().decode(BlockSummary.self, from: Data(json.utf8))
        #expect(decoded.git == nil && decoded.host == nil && decoded.exitCode == nil && decoded.styled == nil)
    }

    @Test func styledOutputSurvivesJSONAlongsideThePlainText() throws {
        let styled = Data("\u{1B}[31mred\u{1B}[0m".utf8)
        let summary = BlockSummary(id: block, command: "ls", location: "~", exitCode: 0, text: "red", styled: styled)
        let decoded = try JSONDecoder().decode(BlockSummary.self, from: try JSONEncoder().encode(summary))
        #expect(decoded.styled == styled)
        #expect(decoded.text == "red")
    }

    @Test func gitDirtyFollowsChangedFiles() {
        #expect(!CompanionGit(branch: "main", files: 0, added: 0, removed: 0).isDirty)
        #expect(git.isDirty)
    }

    @Test func bytesTravelAsBase64() throws {
        let data = try JSONEncoder().encode(CompanionMessage.input(id: id, bytes: Data([0xDE, 0xAD])))
        #expect(String(decoding: data, as: UTF8.self).contains("3q0="))
    }

    @Test func unknownMessageFailsToDecode() {
        let data = Data(#"{"launchMissiles":{}}"#.utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(CompanionMessage.self, from: data) }
    }
}

struct CompletionReplyTests {
    private func item(_ insert: String) -> CompanionCompletion {
        CompanionCompletion(insert: insert, display: insert, symbol: "doc")
    }

    @Test func applyingReplacesTheWordAndPutsTheCursorAfterIt() throws {
        let reply = CompletionReply(line: "cat alp | wc", start: 4, end: 7, items: [item("alpha.txt")])
        let applied = try #require(reply.applying(item("alpha.txt")))
        #expect(applied.text == "cat alpha.txt | wc")
        #expect(applied.cursor == 13)
    }

    @Test func offsetsCountUTF16AroundEmoji() throws {
        let reply = CompletionReply(line: "echo 😀 ze", start: 8, end: 10, items: [item("zeta.log")])
        let applied = try #require(reply.applying(item("zeta.log")))
        #expect(applied.text == "echo 😀 zeta.log")
        #expect(applied.cursor == 16)
    }

    @Test func boundsOutsideTheLineOrInsideACharacterAreRefused() {
        #expect(CompletionReply(line: "ls", start: 1, end: 9, items: []).applying(item("x")) == nil)
        #expect(CompletionReply(line: "ls", start: 2, end: 1, items: []).applying(item("x")) == nil)
        #expect(CompletionReply(line: "😀", start: 1, end: 2, items: []).applying(item("x")) == nil)
    }

    @Test func commonInsertIsWhatEveryItemSharesBeyondTheTypedWord() {
        let typedInFull = CompletionReply(line: "cd Pro", start: 3, end: 6, items: [item("Projects/"), item("Programs/")])
        #expect(typedInFull.commonInsert == nil)
        let longer = CompletionReply(line: "cd Pr", start: 3, end: 5, items: [item("Projects/"), item("Programs/")])
        #expect(longer.commonInsert == "Pro")
        let single = CompletionReply(line: "cd Pro", start: 3, end: 6, items: [item("Projects/")])
        #expect(single.commonInsert == "Projects/")
        let none = CompletionReply(line: "cd ", start: 3, end: 3, items: [item("a"), item("b")])
        #expect(none.commonInsert == nil)
    }
}
