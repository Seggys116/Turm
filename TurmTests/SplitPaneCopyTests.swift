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

    private func window(holding selections: [BlockSelection]) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let content = NSView(frame: window.contentRect(forFrameRect: window.frame))
        window.contentView = content
        for selection in selections {
            let responder = SelectionResponderView()
            responder.selection = selection
            selection.responder = responder
            content.addSubview(responder)
        }
        return window
    }

    private func output(_ session: TerminalSession, _ text: String) async -> Bool {
        guard await wait(until: { session.phase == .ready }) else { return false }
        session.submit("echo \(text)")
        return await wait { session.blocks.first?.isRunning == false }
    }

    @Test func aSelectionInAnotherPaneCopiesAndSelectingAgainClearsTheFirst() async throws {
        let first = TerminalSession()
        let second = TerminalSession()
        defer {
            first.terminate()
            second.terminate()
        }
        let window = window(holding: [first.selection, second.selection])
        defer { window.close() }
        #expect(await output(first, "left-pane-text"))
        #expect(await output(second, "right-pane-text"))
        first.selection.selectAll()
        #expect(BlockSelection.anySelection(in: window))
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("turm-test-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        #expect(BlockSelection.copyAny(in: window, to: pasteboard))
        #expect(pasteboard.string(forType: .string)?.contains("left-pane-text") == true)

        second.selection.press(at: CGPoint(x: 1, y: 1), clicks: 1, extend: false)
        #expect(!first.selection.hasSelection)
    }

    @Test func aSelectionInAnotherWindowIsNotCopied() async throws {
        let session = TerminalSession()
        defer { session.terminate() }
        let owner = window(holding: [session.selection])
        let other = window(holding: [])
        defer {
            owner.close()
            other.close()
        }
        #expect(await output(session, "kept-in-its-window"))
        session.selection.selectAll()
        #expect(BlockSelection.anySelection(in: owner))
        #expect(!BlockSelection.anySelection(in: other))
        #expect(!BlockSelection.copyAny(in: other, to: NSPasteboard(name: NSPasteboard.Name("turm-test-\(UUID().uuidString)"))))
    }

    @Test func copyIsEnabledInTheInputWhileAnotherPaneHoldsASelection() async throws {
        let session = TerminalSession()
        defer { session.terminate() }
        let window = window(holding: [session.selection])
        defer { window.close() }
        let view = EditorTextView()
        window.contentView?.addSubview(view)
        let item = NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        #expect(await output(session, "enabled-copy"))
        #expect(!view.validateUserInterfaceItem(item))
        session.selection.selectAll()
        #expect(view.validateUserInterfaceItem(item))
        session.selection.clear()
        #expect(!view.validateUserInterfaceItem(item))
    }
}
