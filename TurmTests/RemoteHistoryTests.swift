import Foundation
import Testing
@testable import Turm

@MainActor
struct RemoteHistoryTests {
    @Test func eachHostKeepsItsOwnHistory() {
        let marker = "uptime-\(UUID().uuidString)"
        let one = RemoteHistories.shared.history(for: "zak@one-\(UUID().uuidString)")
        let two = RemoteHistories.shared.history(for: "zak@two-\(UUID().uuidString)")
        one.record(marker, directory: "/home/zak")
        #expect(one.entries.contains(marker))
        #expect(!two.entries.contains(marker))
        #expect(!CommandHistory.shared.entries.contains(marker))
    }

    @Test func aHostReturnsTheSameHistoryEachTime() {
        let host = "zak@same-\(UUID().uuidString)"
        #expect(RemoteHistories.shared.history(for: host) === RemoteHistories.shared.history(for: host))
    }

    @Test func aRemoteHistoryDoesNotStartFromTheLocalShellHistory() {
        let history = RemoteHistories.shared.history(for: "zak@fresh-\(UUID().uuidString)")
        #expect(history.entries.isEmpty)
    }
}
