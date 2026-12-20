import Observation
import SwiftUI

@Observable
final class BlockFind {
    var sessionID: UUID?
    var query = ""
    var current = 0

    func begin(_ id: UUID) {
        sessionID = id
        current = 0
    }

    func end() {
        sessionID = nil
        query = ""
        current = 0
    }

    static func matches(_ blocks: [MacBlock], query: String) -> [UUID] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return [] }
        return blocks.filter { $0.command.localizedCaseInsensitiveContains(needle) || $0.plainOutput.localizedCaseInsensitiveContains(needle) }
            .map(\.id)
    }
}

extension EnvironmentValues {
    @Entry var blockFind: BlockFind?
}
