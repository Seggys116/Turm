import AppKit
import SwiftUI
import Testing
@testable import Turm

@MainActor
struct SplitPaneCopyTests {
    private func wait(until condition: () -> Bool) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(60)
        while ContinuousClock.now < deadline {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return condition()
    }

    @Test func aSelectionInAnotherPaneCopiesAndSelectingAgainClearsTheFirst() async throws {
        let first = TerminalSession()
        let second = TerminalSession()
        defer {
            first.terminate()
            second.terminate()
        }
        #expect(await wait { first.phase == .ready && second.phase == .ready })
        first.submit("echo left-pane-text")
        #expect(await wait { first.blocks.first?.isRunning == false })
        first.selection.selectAll()
        #expect(BlockSelection.anySelection)
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("turm-test-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        #expect(BlockSelection.copyAny(to: pasteboard))
        #expect(pasteboard.string(forType: .string)?.contains("left-pane-text") == true)

        second.submit("echo right-pane-text")
        #expect(await wait { second.blocks.first?.isRunning == false })
        second.selection.selectAll()
        second.selection.press(at: CGPoint(x: 1, y: 1), clicks: 1, extend: false)
        #expect(!first.selection.hasSelection)
    }

    @Test func copyIsEnabledInTheInputWhileAnotherPaneHoldsASelection() async throws {
        let session = TerminalSession()
        defer { session.terminate() }
        #expect(await wait { session.phase == .ready })
        session.submit("echo enabled-copy")
        #expect(await wait { session.blocks.first?.isRunning == false })
        let view = EditorTextView()
        let item = NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        session.selection.selectAll()
        #expect(view.validateUserInterfaceItem(item))
    }
}
