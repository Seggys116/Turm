import AppKit
import Foundation

enum CurlyUnderlineKey: AttributedStringKey, ObjectiveCConvertibleAttributedStringKey {
    typealias Value = Bool
    typealias ObjectiveCValue = NSNumber
    static let name = "turm.curlyUnderline"

    static func objectiveCValue(for value: Bool) throws -> NSNumber { NSNumber(value: value) }
    static func value(for object: NSNumber) throws -> Bool { object.boolValue }
}

enum BlinkKey: AttributedStringKey, ObjectiveCConvertibleAttributedStringKey {
    typealias Value = Bool
    typealias ObjectiveCValue = NSNumber
    static let name = "turm.blink"

    static func objectiveCValue(for value: Bool) throws -> NSNumber { NSNumber(value: value) }
    static func value(for object: NSNumber) throws -> Bool { object.boolValue }
}

enum FontStyleKey: AttributedStringKey, ObjectiveCConvertibleAttributedStringKey {
    typealias Value = Int
    typealias ObjectiveCValue = NSNumber
    static let name = "turm.fontStyle"

    static func objectiveCValue(for value: Int) throws -> NSNumber { NSNumber(value: value) }
    static func value(for object: NSNumber) throws -> Int { object.intValue }
}

enum CellSpanKey: AttributedStringKey, ObjectiveCConvertibleAttributedStringKey {
    typealias Value = Int
    typealias ObjectiveCValue = NSNumber
    static let name = "turm.cellSpan"

    static func objectiveCValue(for value: Int) throws -> NSNumber { NSNumber(value: value) }
    static func value(for object: NSNumber) throws -> Int { object.intValue }
}

extension AttributeScopes {
    struct TurmTextAttributes: AttributeScope {
        let curlyUnderline: CurlyUnderlineKey
        let blink: BlinkKey
        let fontStyle: FontStyleKey
        let cellSpan: CellSpanKey
        let appKit: AttributeScopes.AppKitAttributes
    }

    var turmText: TurmTextAttributes.Type { TurmTextAttributes.self }
}

extension NSAttributedString.Key {
    static let curlyUnderline = NSAttributedString.Key(CurlyUnderlineKey.name)
    static let blink = NSAttributedString.Key(BlinkKey.name)
    static let fontStyle = NSAttributedString.Key(FontStyleKey.name)
    static let cellSpan = NSAttributedString.Key(CellSpanKey.name)
}

enum TerminalFonts {
    static func fonts(size: CGFloat) -> [NSFont] {
        (0..<4).map { index in
            let base = NSFont.monospacedSystemFont(ofSize: size, weight: index & 1 != 0 ? .bold : .regular)
            guard index & 2 != 0 else { return base }
            let descriptor = base.fontDescriptor.withSymbolicTraits(.italic)
            return NSFont(descriptor: descriptor, size: size) ?? base
        }
    }

    private static var cached = (size: TerminalZoom.shared.size, fonts: fonts(size: TerminalZoom.shared.size))

    static func font(for style: Int) -> NSFont {
        let size = TerminalZoom.shared.size
        if cached.size != size { cached = (size, fonts(size: size)) }
        return cached.fonts[min(max(style, 0), 3)]
    }
}

extension NSAttributedString {
    static func terminalText(_ text: AttributedString) -> NSAttributedString {
        guard let converted = try? NSAttributedString(text, including: \.turmText) else {
            return NSAttributedString(string: String(text.characters))
        }
        let result = NSMutableAttributedString(attributedString: converted)
        let whole = NSRange(location: 0, length: result.length)
        result.beginEditing()
        result.enumerateAttribute(.fontStyle, in: whole) { value, range, _ in
            result.addAttribute(.font, value: TerminalFonts.font(for: (value as? NSNumber)?.intValue ?? 0), range: range)
        }
        result.removeAttribute(.fontStyle, range: whole)
        result.endEditing()
        return result
    }
}
