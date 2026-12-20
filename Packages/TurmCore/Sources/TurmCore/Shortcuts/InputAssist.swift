import Foundation

public nonisolated enum InputAssist {
    public static let maxShortcuts = 12

    public static func suggestion(for text: String, commands: [String]) -> String? {
        guard !text.isEmpty else { return nil }
        return commands.first { $0.count > text.count && $0.hasPrefix(text) && !$0.contains("\n") }
    }

    public static func remainder(of suggestion: String, after text: String) -> String? {
        guard !text.isEmpty, suggestion.count > text.count, suggestion.hasPrefix(text) else { return nil }
        return String(suggestion.dropFirst(text.count))
    }

    public static func token(in text: String) -> ShortcutPartial? {
        guard let partial = Shortcuts.partial(atEndOf: text), partial.subpath == nil else { return nil }
        return partial
    }

    public static func matches(in text: String, shortcuts: [Shortcut]) -> [Shortcut] {
        guard let partial = token(in: text) else { return [] }
        let typed = partial.key.lowercased()
        return shortcuts
            .filter { $0.kind == partial.kind && $0.key.lowercased().hasPrefix(typed) && $0.key.lowercased() != typed }
            .sorted { $0.key.lowercased() < $1.key.lowercased() }
    }

    public static func apply(_ shortcut: Shortcut, to text: String) -> String {
        guard let partial = token(in: text) else { return text }
        let tail = shortcut.kind == .directory ? "" : " "
        return String(text[..<partial.range.lowerBound]) + shortcut.token + tail
    }
}
