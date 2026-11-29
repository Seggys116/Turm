import AppKit
import CoreText

enum GlyphFit {
    private struct Key: Hashable {
        let text: String
        let font: String
        let size: CGFloat
        let span: Int
        let cell: CGFloat
    }

    private struct Fix {
        var font: NSFont?
        var kern: CGFloat = 0
    }

    private static var cache: [Key: Fix] = [:]

    static func apply(to text: NSMutableAttributedString, cellWidth: CGFloat) {
        let string = text.string as NSString
        let length = string.length
        var index = 0
        while index < length {
            let unit = string.character(at: index)
            if unit < 0x80 || unit == 0xA0 || (0x2500...0x259F).contains(unit) {
                index += 1
                continue
            }
            let range = string.rangeOfComposedCharacterSequence(at: index)
            index = NSMaxRange(range)
            guard let font = text.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont else { continue }
            let span = (text.attribute(.cellSpan, at: range.location, effectiveRange: nil) as? NSNumber)?.intValue ?? 1
            let fix = fix(for: string.substring(with: range), font: font, span: span, cellWidth: cellWidth)
            if let adjusted = fix.font { text.addAttribute(.font, value: adjusted, range: range) }
            if fix.kern != 0 { text.addAttribute(.kern, value: fix.kern, range: range) }
        }
    }

    private static func fix(for cluster: String, font: NSFont, span: Int, cellWidth: CGFloat) -> Fix {
        let key = Key(text: cluster, font: font.fontName, size: font.pointSize, span: span, cell: cellWidth)
        if let known = cache[key] { return known }
        let made = measure(cluster, font: font, target: CGFloat(span) * cellWidth)
        if cache.count > 8192 { cache.removeAll() }
        cache[key] = made
        return made
    }

    private static func measure(_ cluster: String, font: NSFont, target: CGFloat) -> Fix {
        guard target > 0 else { return Fix() }
        let textual = prefersText(cluster)
        let shaped = textual ? cluster + "\u{FE0E}" : cluster
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: shaped, attributes: [.font: font]))
        let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        guard width > 0 else { return Fix() }
        var chosen = font
        if let runs = CTLineGetGlyphRuns(line) as? [CTRun], let first = runs.first,
           let attributes = CTRunGetAttributes(first) as? [CFString: Any],
           let resolved = attributes[kCTFontAttributeName] {
            chosen = resolved as! NSFont
        }
        if abs(width - target) < 0.02 { return Fix(font: textual ? chosen : nil) }
        if width > target {
            let scaled = CTFontCreateCopyWithAttributes(chosen, chosen.pointSize * target / width, nil, nil)
            return Fix(font: scaled as NSFont)
        }
        return Fix(font: textual ? chosen : nil, kern: target - width)
    }

    private static func prefersText(_ cluster: String) -> Bool {
        let scalars = cluster.unicodeScalars
        guard scalars.count == 1, let scalar = scalars.first, scalar.value > 0xFF else { return false }
        return scalar.properties.isEmoji && !scalar.properties.isEmojiPresentation
    }
}
